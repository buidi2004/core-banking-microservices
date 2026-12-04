<?php

declare(strict_types=1);

namespace App\Http;

use App\Domain\VasCalculator;
use App\Infrastructure\MariaDbVasRepository;
use App\Ports\PaymentBridgePort;
use App\Ports\VasRepositoryPort;

final class Router
{
    public function __construct(
        private readonly VasRepositoryPort $repo,
        private readonly PaymentBridgePort $paymentBridge
    ) {
    }

    /**
     * @param array<string, string> $headers lowercase keys
     * @param array<string, string> $query
     * @return array{status:int, body:array<string,mixed>}
     */
    public function handle(string $method, string $path, array $headers, array $query, string $rawBody): array
    {
        $normPath = preg_replace('#^/api/v1/(?:lifestyle|vas)#', '/api/v1/lifestyle', $path) ?? $path;

        if ($method === 'GET' && $normPath === '/healthz') {
            return $this->ok('UP', [
                'status' => 'UP',
                'service' => 'lifestyle-vas-service',
                'language' => 'php',
                'database' => 'mariadb-11.4',
            ]);
        }

        if ($method === 'GET' && $normPath === '/api/v1/lifestyle/providers') {
            return $this->ok('Lấy danh sách đối tác VAS thành công', $this->repo->listProviders());
        }

        if ($method === 'GET' && ($normPath === '/api/v1/lifestyle/products' || $normPath === '/api/v1/lifestyle/flights/deals' || $normPath === '/api/v1/lifestyle/telco/packages')) {
            $category = $query['category'] ?? match ($normPath) {
                '/api/v1/lifestyle/flights/deals' => 'FLIGHT',
                '/api/v1/lifestyle/telco/packages' => 'TELCO_DATA',
                default => null,
            };
            return $this->ok('Lấy danh mục sản phẩm VAS thành công', $this->repo->listProducts($category));
        }

        if ($method === 'POST' && $normPath === '/api/v1/lifestyle/insurance/quote') {
            $body = $this->parseJson($rawBody);
            try {
                $quote = VasCalculator::calculateSocialInsurance(
                    (int) ($body['serviceType'] ?? 0),
                    (int) ($body['monthlyIncome'] ?? 2500000),
                    (int) ($body['durationMonths'] ?? 3),
                    (int) ($body['subsidyRate'] ?? 10)
                );
                return $this->ok('Tính phí BHXH/BHYT thành công', $quote);
            } catch (\InvalidArgumentException $e) {
                return $this->err(400, 'VALIDATION_ERROR', $e->getMessage());
            }
        }

        if ($method === 'POST' && $normPath === '/api/v1/lifestyle/flights/book') {
            return $this->handleFlightBooking($headers, $rawBody);
        }

        if ($method === 'POST' && $normPath === '/api/v1/lifestyle/insurance/pay') {
            return $this->handleInsurancePayment($headers, $rawBody);
        }

        if ($method === 'POST' && ($normPath === '/api/v1/lifestyle/telco/orders' || $normPath === '/api/v1/lifestyle/gamecards/orders')) {
            return $this->handleTelcoOrder($headers, $rawBody);
        }

        if ($method === 'GET' && $normPath === '/api/v1/lifestyle/orders') {
            $userId = trim($headers['x-user-id'] ?? '');
            if ($userId === '') {
                return $this->err(401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
            }
            if (($query['all'] ?? '') === 'true') {
                if (!$this->isStaffRole($headers)) {
                    return $this->err(403, 'FORBIDDEN', 'Chỉ Teller/Manager/Admin mới được xem toàn bộ đơn VAS');
                }
                return $this->ok(
                    'Lấy danh sách đơn hàng VAS toàn hệ thống thành công',
                    $this->repo->listAllOrders($query['status'] ?? null, $query['category'] ?? null)
                );
            }
            return $this->ok('Lấy lịch sử đơn hàng VAS thành công', $this->repo->listOrdersByUser($userId));
        }

        if ($method === 'GET' && preg_match('#^/api/v1/lifestyle/orders/([^/]+)$#', $normPath, $m)) {
            $userId = trim($headers['x-user-id'] ?? '');
            if ($userId === '') {
                return $this->err(401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
            }
            $order = $this->repo->findOrderById($m[1]);
            if (!$order) {
                return $this->err(404, 'NOT_FOUND', 'Không tìm thấy đơn hàng');
            }
            if (($order['userId'] ?? '') !== $userId && !$this->isStaffRole($headers)) {
                return $this->err(403, 'FORBIDDEN', 'Không có quyền xem đơn hàng này');
            }
            return $this->ok('Chi tiết đơn hàng VAS', $order);
        }

        if ($method === 'POST' && preg_match('#^/api/v1/lifestyle/webhooks/([^/]+)$#', $normPath, $m)) {
            return $this->handlePartnerWebhook($m[1], $headers, $rawBody);
        }

        return $this->err(404, 'NOT_FOUND', 'Không tìm thấy endpoint ' . $path);
    }

    /** @param array<string, string> $headers */
    private function handleFlightBooking(array $headers, string $rawBody): array
    {
        $userId = trim($headers['x-user-id'] ?? '');
        if ($userId === '') {
            return $this->err(401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
        }
        $body = $this->parseJson($rawBody);
        $sku = trim((string) ($body['sku'] ?? $body['flightCode'] ?? ''));
        if ($sku === '') {
            return $this->err(400, 'VALIDATION_ERROR', 'Thiếu mã chuyến bay sku/flightCode');
        }
        $product = $this->repo->findProductBySku($sku);
        if (!$product || $product['category'] !== 'FLIGHT') {
            return $this->err(404, 'PRODUCT_NOT_FOUND', 'Không tìm thấy vé máy bay ' . $sku);
        }

        $pricing = VasCalculator::calculateFlightPrice(
            (int) $product['priceVnd'],
            (bool) ($body['addInsurance'] ?? false),
            (bool) ($body['addExtraBaggage'] ?? false)
        );
        $idemKey = $this->resolveIdempotency($headers, $body, 'FLT', $userId);
        if ($existing = $this->repo->findOrderByIdempotencyKey($idemKey)) {
            return $this->ok('Đơn đặt vé đã được ghi nhận (idempotent)', $existing);
        }

        $orderCode = 'FLT-' . strtoupper(substr(bin2hex(random_bytes(5)), 0, 10));
        return $this->debitAndSaveOrder(
            $userId,
            $orderCode,
            (string) $product['providerCode'],
            (string) $product['sku'],
            'FLIGHT',
            $pricing['totalVnd'],
            (int) $product['commissionBps'],
            $idemKey,
            'VAS_FLIGHT',
            'Dat ve may bay ' . $sku,
            $body,
            [
                'pnr' => 'SEN' . strtoupper(substr(bin2hex(random_bytes(3)), 0, 6)),
                'pricing' => $pricing,
                'airline' => $product['metadata']['airline'] ?? 'iMedia',
            ],
            'FULFILLED'
        );
    }

    /** @param array<string, string> $headers */
    private function handleInsurancePayment(array $headers, string $rawBody): array
    {
        $userId = trim($headers['x-user-id'] ?? '');
        if ($userId === '') {
            return $this->err(401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
        }
        $body = $this->parseJson($rawBody);
        $bhxhCode = trim((string) ($body['bhxhCode'] ?? ''));
        $fullName = trim((string) ($body['fullName'] ?? ''));
        if ($bhxhCode === '' || $fullName === '') {
            return $this->err(400, 'VALIDATION_ERROR', 'Vui lòng nhập Mã số BHXH và Họ tên');
        }

        $serviceType = (int) ($body['serviceType'] ?? 0);
        try {
            $quote = VasCalculator::calculateSocialInsurance(
                $serviceType,
                (int) ($body['monthlyIncome'] ?? 2500000),
                (int) ($body['durationMonths'] ?? 3),
                (int) ($body['subsidyRate'] ?? 10)
            );
        } catch (\InvalidArgumentException $e) {
            return $this->err(400, 'VALIDATION_ERROR', $e->getMessage());
        }

        $provider = $this->repo->findProviderByCode('VN_SOCIAL_INSURANCE');
        $commissionBps = $provider ? (int) $provider['commissionBps'] : 50;
        $sku = $serviceType === 1 ? 'BHYT-HO-GIA-DINH' : 'BHXH-TU-NGUYEN';
        $idemKey = $this->resolveIdempotency($headers, $body, 'INS', $userId);
        if ($existing = $this->repo->findOrderByIdempotencyKey($idemKey)) {
            return $this->ok('Giao dịch đóng BHXH/BHYT đã tồn tại (idempotent)', $existing);
        }

        $orderCode = 'BHXH-' . strtoupper(substr(bin2hex(random_bytes(5)), 0, 10));
        return $this->debitAndSaveOrder(
            $userId,
            $orderCode,
            'VN_SOCIAL_INSURANCE',
            $sku,
            'INSURANCE',
            $quote['netAmountVnd'],
            $commissionBps,
            $idemKey,
            'VAS_INSURANCE',
            "Dong $sku ma $bhxhCode",
            $body,
            ['receiptCode' => 'VSS-' . date('Ymd') . '-' . substr($orderCode, 5), 'quote' => $quote],
            'FULFILLED'
        );
    }

    /** @param array<string, string> $headers */
    private function handleTelcoOrder(array $headers, string $rawBody): array
    {
        $userId = trim($headers['x-user-id'] ?? '');
        if ($userId === '') {
            return $this->err(401, 'UNAUTHORIZED', 'Thiếu thông tin người dùng X-User-Id');
        }
        $body = $this->parseJson($rawBody);
        $orderType = strtoupper(trim((string) ($body['orderType'] ?? 'DATA')));
        $sku = trim((string) ($body['sku'] ?? $body['packageCode'] ?? ''));
        $phone = trim((string) ($body['phoneNumber'] ?? '0900000000'));
        $requestedAmount = isset($body['amountVnd']) ? (int) $body['amountVnd'] : 0;

        if ($orderType === 'TOPUP' && $sku === '' && $requestedAmount > 0) {
            $sku = 'TOPUP-' . intdiv($requestedAmount, 1000) . 'K';
        }
        if ($orderType === 'GAMECARD' && $sku === '') {
            $publisher = strtoupper(preg_replace('/[^A-Z0-9]/', '', strtoupper((string) ($body['publisher'] ?? 'GARENA'))) ?? 'GARENA');
            $sku = $publisher . '-' . ($requestedAmount > 0 ? intdiv($requestedAmount, 1000) . 'K' : '100K');
        }

        if ($sku === '' || ($orderType !== 'GAMECARD' && strlen($phone) < 9)) {
            return $this->err(400, 'VALIDATION_ERROR', 'Thiếu mã gói cước sku hoặc số điện thoại hợp lệ');
        }

        $product = $this->repo->findProductBySku($sku);
        $effectiveAmount = 0;
        if ($product) {
            $effectiveAmount = $requestedAmount >= 10000 && in_array($orderType, ['TOPUP', 'GAMECARD'], true)
                ? $requestedAmount
                : (int) $product['priceVnd'];
        } elseif ($orderType === 'TOPUP' && $requestedAmount >= 10000 && $requestedAmount <= 5000000) {
            $fallback = $this->repo->findProductBySku('TOPUP-100K');
            $product = $fallback ?: [
                'providerCode' => 'SEN_TELCO_HUB',
                'sku' => $sku,
                'category' => 'TELCO_TOPUP',
                'priceVnd' => $requestedAmount,
                'commissionBps' => 300,
            ];
            $effectiveAmount = $requestedAmount;
        } elseif ($orderType === 'GAMECARD' && $requestedAmount >= 10000 && $requestedAmount <= 5000000) {
            $fallback = $this->repo->findProductBySku('GARENA-100K');
            $product = $fallback ?: [
                'providerCode' => 'SEN_GAMECARD_HUB',
                'sku' => $sku,
                'category' => 'GAME_CARD',
                'priceVnd' => $requestedAmount,
                'commissionBps' => 350,
            ];
            $effectiveAmount = $requestedAmount;
        } else {
            return $this->err(404, 'PRODUCT_NOT_FOUND', 'Không tìm thấy sản phẩm ' . $sku);
        }

        $idemKey = $this->resolveIdempotency($headers, $body, 'VAS', $userId);
        if ($existing = $this->repo->findOrderByIdempotencyKey($idemKey)) {
            return $this->ok('Đơn nạp/data đã được xử lý (idempotent)', $existing);
        }

        $txType = $orderType === 'GAMECARD' ? 'VAS_GAMECARD' : 'VAS_TELCO';
        $orderCode = ($orderType === 'GAMECARD' ? 'GMC-' : 'VAS-') . strtoupper(substr(bin2hex(random_bytes(5)), 0, 10));
        return $this->debitAndSaveOrder(
            $userId,
            $orderCode,
            (string) $product['providerCode'],
            $sku,
            (string) $product['category'],
            $effectiveAmount,
            (int) $product['commissionBps'],
            $idemKey,
            $txType,
            $orderType === 'GAMECARD' ? "Mua the game $sku" : "Mua $sku cho $phone",
            $body,
            [
                'telcoPhone' => $phone,
                'voucherPin' => strtoupper(substr(bin2hex(random_bytes(6)), 0, 12)),
                'serial' => 'SR' . strtoupper(substr(bin2hex(random_bytes(6)), 0, 12)),
            ],
            'FULFILLED'
        );
    }

    /** @param array<string, string> $headers */
    private function handlePartnerWebhook(string $providerCode, array $headers, string $rawBody): array
    {
        $provider = $this->repo->findProviderByCode($providerCode);
        if (!$provider) {
            return $this->err(404, 'PROVIDER_NOT_FOUND', 'Không tìm thấy đối tác ' . $providerCode);
        }
        $sig = $headers['x-partner-signature'] ?? '';
        $valid = VasCalculator::verifyWebhookHmac($rawBody, $sig, (string) $provider['webhookSecret']);
        if (!$valid) {
            return $this->err(401, 'INVALID_WEBHOOK_SIGNATURE', 'Chữ ký HMAC-SHA256 đối tác không hợp lệ');
        }

        $payload = $this->parseJson($rawBody);
        $eventId = trim((string) ($payload['eventId'] ?? ''));
        $orderCode = trim((string) ($payload['orderCode'] ?? ''));
        $targetStatus = strtoupper(trim((string) ($payload['status'] ?? 'FULFILLED')));
        if ($eventId === '' || $orderCode === '' || !in_array($targetStatus, ['FULFILLED', 'FAILED'], true)) {
            return $this->err(400, 'VALIDATION_ERROR', 'Thiếu eventId/orderCode hoặc status webhook không hợp lệ');
        }

        try {
            $res = $this->repo->processWebhookUpdate(
                $provider['code'],
                $eventId,
                $orderCode,
                $targetStatus,
                isset($payload['providerRef']) ? (string) $payload['providerRef'] : null,
                isset($payload['reason']) ? (string) $payload['reason'] : null,
                true,
                $payload
            );
        } catch (\RuntimeException $e) {
            if (str_starts_with($e->getMessage(), 'ORDER_NOT_FOUND')) {
                return $this->err(404, 'ORDER_NOT_FOUND', 'Không tìm thấy đơn hàng ' . $orderCode);
            }
            return $this->err(500, 'WEBHOOK_ERROR', $e->getMessage());
        }

        if (!$res['duplicate'] && $res['requiresRefund']) {
            $order = $res['order'];
            $refund = $this->paymentBridge->refundVnd(
                $orderCode,
                (string) $order['userId'],
                (int) $order['amountVnd'],
                'VAS_REFUND',
                'vas-refund:' . $orderCode,
                "Hoàn tiền tự động đơn $orderCode do đối tác $providerCode thất bại"
            );
            $updated = $this->repo->markOrderRefunded($orderCode, $refund['transactionId']);
            return $this->ok('Đã xử lý webhook đối tác và hoàn tiền tự động về ví khách hàng', $updated ?? $order);
        }

        return $this->ok(
            $res['duplicate'] ? 'Webhook đã được xử lý trước đó (idempotent)' : 'Đã cập nhật trạng thái đơn hàng từ webhook đối tác',
            $res['order']
        );
    }

    /**
     * @param array<string, mixed> $customerInput
     * @param array<string, mixed> $fulfillment
     */
    private function debitAndSaveOrder(
        string $userId,
        string $orderCode,
        string $providerCode,
        string $sku,
        string $category,
        int $amountVnd,
        int $commissionBps,
        string $idemKey,
        string $txType,
        string $note,
        array $customerInput,
        array $fulfillment,
        string $status
    ): array {
        try {
            $debit = $this->paymentBridge->debitVnd(
                $orderCode,
                $userId,
                $amountVnd,
                $txType,
                'debit:' . $idemKey,
                $note
            );
        } catch (\RuntimeException $e) {
            return $this->err(400, 'DEBIT_FAILED', $e->getMessage());
        }

        $commission = VasCalculator::calculateCommission($amountVnd, $commissionBps);
        $saved = $this->repo->createOrder([
            'id' => MariaDbVasRepository::uuidV4(),
            'orderCode' => $orderCode,
            'userId' => $userId,
            'providerCode' => $providerCode,
            'productSku' => $sku,
            'category' => $category,
            'amountVnd' => $amountVnd,
            'commissionVnd' => $commission,
            'status' => $status,
            'idempotencyKey' => $idemKey,
            'walletTransactionId' => $debit['transactionId'],
            'providerRef' => 'PRV-' . substr($orderCode, 4),
            'customerInput' => $customerInput,
            'fulfillmentPayload' => $fulfillment,
        ]);

        return ['status' => 201, 'body' => ['success' => true, 'message' => 'Đặt dịch vụ VAS thành công', 'data' => $saved, 'errorCode' => null]];
    }

    /**
     * @param array<string, string> $headers
     * @param array<string, mixed> $body
     */
    private function resolveIdempotency(array $headers, array $body, string $prefix, string $userId): string
    {
        $h = trim($headers['x-idempotency-key'] ?? '');
        if ($h !== '') return $h;
        $b = trim((string) ($body['idempotencyKey'] ?? ''));
        if ($b !== '') return $b;
        return "$prefix-$userId-" . bin2hex(random_bytes(6));
    }

    /** @param array<string, string> $headers */
    private function isStaffRole(array $headers): bool
    {
        $roles = strtoupper(($headers['x-user-role'] ?? '') . ',' . ($headers['x-user-roles'] ?? ''));
        foreach (['MANAGER', 'ADMIN', 'TELLER', 'AUDITOR', 'COMPLIANCE'] as $r) {
            if (str_contains($roles, $r)) {
                return true;
            }
        }
        return false;
    }

    /** @return array<string, mixed> */
    private function parseJson(string $rawBody): array
    {
        if (trim($rawBody) === '') return [];
        $data = json_decode($rawBody, true);
        return is_array($data) ? $data : [];
    }

    /** @return array{status:int, body:array<string,mixed>} */
    private function ok(string $message, mixed $data): array
    {
        return ['status' => 200, 'body' => ['success' => true, 'message' => $message, 'data' => $data, 'errorCode' => null]];
    }

    /** @return array{status:int, body:array<string,mixed>} */
    private function err(int $status, string $errorCode, string $message): array
    {
        return ['status' => $status, 'body' => ['success' => false, 'message' => $message, 'data' => null, 'errorCode' => $errorCode]];
    }
}
