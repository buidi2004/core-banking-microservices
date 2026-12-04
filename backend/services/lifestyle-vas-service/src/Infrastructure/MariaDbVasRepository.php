<?php

declare(strict_types=1);

namespace App\Infrastructure;

use App\Ports\VasRepositoryPort;
use PDO;

final class MariaDbVasRepository implements VasRepositoryPort
{
    public function __construct(private readonly PDO $pdo)
    {
    }

    public static function connect(string $host, int $port, string $db, string $user, string $pass): self
    {
        $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4', $host, $port, $db);
        $pdo = new PDO($dsn, $user, $pass, [
            PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES => false,
        ]);
        return new self($pdo);
    }

    public function listProviders(): array
    {
        $stmt = $this->pdo->query(
            'SELECT id, code, name, category, commission_bps, is_active, created_at FROM vas_providers WHERE is_active = 1 ORDER BY code'
        );
        return array_map([$this, 'mapProvider'], $stmt->fetchAll());
    }

    public function listProducts(?string $category = null): array
    {
        if ($category !== null && $category !== '') {
            $stmt = $this->pdo->prepare(
                'SELECT p.*, pr.code AS provider_code, pr.commission_bps
                 FROM vas_products p JOIN vas_providers pr ON pr.id = p.provider_id
                 WHERE p.is_active = 1 AND UPPER(p.category) = UPPER(?) ORDER BY p.sku'
            );
            $stmt->execute([$category]);
        } else {
            $stmt = $this->pdo->query(
                'SELECT p.*, pr.code AS provider_code, pr.commission_bps
                 FROM vas_products p JOIN vas_providers pr ON pr.id = p.provider_id
                 WHERE p.is_active = 1 ORDER BY p.category, p.sku'
            );
        }
        return array_map([$this, 'mapProduct'], $stmt->fetchAll());
    }

    public function findProviderByCode(string $providerCode): ?array
    {
        $stmt = $this->pdo->prepare('SELECT * FROM vas_providers WHERE UPPER(code) = UPPER(?) LIMIT 1');
        $stmt->execute([$providerCode]);
        $row = $stmt->fetch();
        return $row ? $this->mapProvider($row, true) : null;
    }

    public function findProductBySku(string $sku): ?array
    {
        $stmt = $this->pdo->prepare(
            'SELECT p.*, pr.code AS provider_code, pr.commission_bps
             FROM vas_products p JOIN vas_providers pr ON pr.id = p.provider_id
             WHERE UPPER(p.sku) = UPPER(?) AND p.is_active = 1 LIMIT 1'
        );
        $stmt->execute([$sku]);
        $row = $stmt->fetch();
        return $row ? $this->mapProduct($row) : null;
    }

    public function findOrderByIdempotencyKey(string $idempotencyKey): ?array
    {
        $stmt = $this->pdo->prepare('SELECT * FROM vas_orders WHERE idempotency_key = ? LIMIT 1');
        $stmt->execute([$idempotencyKey]);
        $row = $stmt->fetch();
        return $row ? $this->mapOrder($row) : null;
    }

    public function findOrderById(string $id): ?array
    {
        $stmt = $this->pdo->prepare('SELECT * FROM vas_orders WHERE id = ? OR order_code = ? LIMIT 1');
        $stmt->execute([$id, $id]);
        $row = $stmt->fetch();
        return $row ? $this->mapOrder($row) : null;
    }

    public function listOrdersByUser(string $userId): array
    {
        $stmt = $this->pdo->prepare('SELECT * FROM vas_orders WHERE user_id = ? ORDER BY created_at DESC LIMIT 100');
        $stmt->execute([$userId]);
        return array_map([$this, 'mapOrder'], $stmt->fetchAll());
    }

    public function listAllOrders(?string $status = null, ?string $category = null): array
    {
        $clauses = [];
        $params = [];
        if ($status !== null && trim($status) !== '') {
            $clauses[] = 'UPPER(status) = UPPER(?)';
            $params[] = trim($status);
        }
        if ($category !== null && trim($category) !== '') {
            $clauses[] = 'UPPER(category) = UPPER(?)';
            $params[] = trim($category);
        }
        $sql = 'SELECT * FROM vas_orders';
        if ($clauses !== []) {
            $sql .= ' WHERE ' . implode(' AND ', $clauses);
        }
        $sql .= ' ORDER BY created_at DESC LIMIT 200';
        $stmt = $this->pdo->prepare($sql);
        $stmt->execute($params);
        return array_map([$this, 'mapOrder'], $stmt->fetchAll());
    }

    public function createOrder(array $orderInput): array
    {
        $stmt = $this->pdo->prepare(
            'INSERT INTO vas_orders (
                id, order_code, user_id, provider_code, product_sku, category,
                amount_vnd, commission_vnd, status, idempotency_key,
                wallet_transaction_id, provider_ref, customer_input_json, fulfillment_payload
             ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        );
        $stmt->execute([
            $orderInput['id'],
            $orderInput['orderCode'],
            $orderInput['userId'],
            $orderInput['providerCode'],
            $orderInput['productSku'],
            $orderInput['category'],
            $orderInput['amountVnd'],
            $orderInput['commissionVnd'],
            $orderInput['status'],
            $orderInput['idempotencyKey'],
            $orderInput['walletTransactionId'],
            $orderInput['providerRef'] ?? null,
            json_encode($orderInput['customerInput'] ?? [], JSON_UNESCAPED_UNICODE),
            json_encode($orderInput['fulfillmentPayload'] ?? null, JSON_UNESCAPED_UNICODE),
        ]);
        return $this->findOrderById((string) $orderInput['id']) ?? $orderInput;
    }

    public function processWebhookUpdate(
        string $providerCode,
        string $eventId,
        string $orderCode,
        string $targetStatus,
        ?string $providerRef,
        ?string $failureReason,
        bool $signatureValid,
        array $rawPayload
    ): array {
        $this->pdo->beginTransaction();
        try {
            $dupStmt = $this->pdo->prepare('SELECT id FROM vas_webhook_logs WHERE event_id = ? LIMIT 1');
            $dupStmt->execute([$eventId]);
            if ($dupStmt->fetch()) {
                $existingOrder = $this->findOrderById($orderCode) ?? ['orderCode' => $orderCode];
                $this->pdo->commit();
                return ['order' => $existingOrder, 'duplicate' => true, 'requiresRefund' => false];
            }

            $lockStmt = $this->pdo->prepare('SELECT * FROM vas_orders WHERE order_code = ? FOR UPDATE');
            $lockStmt->execute([$orderCode]);
            $orderRow = $lockStmt->fetch();
            if (!$orderRow) {
                throw new \RuntimeException("ORDER_NOT_FOUND:$orderCode");
            }

            $logStmt = $this->pdo->prepare(
                'INSERT INTO vas_webhook_logs (id, provider_code, event_id, order_code, signature_valid, raw_payload)
                 VALUES (?, ?, ?, ?, ?, ?)'
            );
            $logStmt->execute([
                self::uuidV4(),
                $providerCode,
                $eventId,
                $orderCode,
                $signatureValid ? 1 : 0,
                json_encode($rawPayload, JSON_UNESCAPED_UNICODE),
            ]);

            $currentStatus = strtoupper((string) $orderRow['status']);
            $requiresRefund = false;
            if (!in_array($currentStatus, ['REFUNDED', 'FULFILLED'], true) || $targetStatus === 'FAILED') {
                if ($targetStatus === 'FAILED' && $currentStatus !== 'REFUNDED') {
                    $requiresRefund = true;
                }
                $upStmt = $this->pdo->prepare(
                    'UPDATE vas_orders SET status = ?, provider_ref = COALESCE(?, provider_ref), failure_reason = ? WHERE order_code = ?'
                );
                $upStmt->execute([$targetStatus, $providerRef, $failureReason, $orderCode]);
            }

            $this->pdo->commit();
            $updated = $this->findOrderById($orderCode) ?? $this->mapOrder($orderRow);
            return ['order' => $updated, 'duplicate' => false, 'requiresRefund' => $requiresRefund];
        } catch (\Throwable $e) {
            if ($this->pdo->inTransaction()) {
                $this->pdo->rollBack();
            }
            throw $e;
        }
    }

    public function markOrderRefunded(string $orderCode, string $refundTransactionId): ?array
    {
        $stmt = $this->pdo->prepare(
            "UPDATE vas_orders SET status = 'REFUNDED', refund_transaction_id = ? WHERE order_code = ?"
        );
        $stmt->execute([$refundTransactionId, $orderCode]);
        return $this->findOrderById($orderCode);
    }

    public static function uuidV4(): string
    {
        $data = random_bytes(16);
        $data[6] = chr((ord($data[6]) & 0x0f) | 0x40);
        $data[8] = chr((ord($data[8]) & 0x3f) | 0x80);
        return vsprintf('%s%s-%s-%s-%s-%s%s%s', str_split(bin2hex($data), 4));
    }

    /** @param array<string, mixed> $r */
    private function mapProvider(array $r, bool $includeSecret = false): array
    {
        $out = [
            'id' => $r['id'],
            'code' => $r['code'],
            'name' => $r['name'],
            'category' => $r['category'],
            'commissionBps' => (int) $r['commission_bps'],
            'active' => (bool) $r['is_active'],
        ];
        if ($includeSecret) {
            $out['webhookSecret'] = $r['webhook_secret'];
        }
        return $out;
    }

    /** @param array<string, mixed> $r */
    private function mapProduct(array $r): array
    {
        $meta = is_string($r['metadata_json'] ?? null)
            ? json_decode((string) $r['metadata_json'], true)
            : ($r['metadata_json'] ?? []);
        return [
            'id' => $r['id'],
            'providerId' => $r['provider_id'],
            'providerCode' => $r['provider_code'] ?? '',
            'sku' => $r['sku'],
            'name' => $r['name'],
            'category' => $r['category'],
            'priceVnd' => (int) $r['price_vnd'],
            'commissionBps' => (int) ($r['commission_bps'] ?? 0),
            'metadata' => is_array($meta) ? $meta : [],
        ];
    }

    /** @param array<string, mixed> $r */
    private function mapOrder(array $r): array
    {
        $input = is_string($r['customer_input_json'] ?? null)
            ? json_decode((string) $r['customer_input_json'], true)
            : ($r['customer_input_json'] ?? []);
        $fulfill = is_string($r['fulfillment_payload'] ?? null)
            ? json_decode((string) $r['fulfillment_payload'], true)
            : ($r['fulfillment_payload'] ?? null);
        return [
            'id' => $r['id'],
            'orderCode' => $r['order_code'],
            'userId' => $r['user_id'],
            'providerCode' => $r['provider_code'],
            'productSku' => $r['product_sku'],
            'category' => $r['category'],
            'amountVnd' => (int) $r['amount_vnd'],
            'commissionVnd' => (int) $r['commission_vnd'],
            'status' => $r['status'],
            'idempotencyKey' => $r['idempotency_key'],
            'walletTransactionId' => $r['wallet_transaction_id'],
            'refundTransactionId' => $r['refund_transaction_id'] ?? null,
            'providerRef' => $r['provider_ref'],
            'customerInput' => is_array($input) ? $input : [],
            'fulfillment' => $fulfill,
            'failureReason' => $r['failure_reason'] ?? null,
            'createdAt' => (string) $r['created_at'],
            'updatedAt' => (string) $r['updated_at'],
        ];
    }
}

