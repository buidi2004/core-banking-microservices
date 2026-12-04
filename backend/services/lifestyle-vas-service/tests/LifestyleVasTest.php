<?php

declare(strict_types=1);

namespace Tests;

use App\Domain\VasCalculator;
use App\Http\Router;
use App\Ports\PaymentBridgePort;
use App\Ports\VasRepositoryPort;
use PHPUnit\Framework\TestCase;

final class LifestyleVasTest extends TestCase
{
    public function testSocialInsuranceFormulaMatchesMobile(): void
    {
        $bhxh = VasCalculator::calculateSocialInsurance(0, 2500000, 3, 10);
        self::assertSame(1650000, $bhxh['grossVnd']);
        self::assertSame(99000, $bhxh['subsidyVnd']);
        self::assertSame(1551000, $bhxh['netAmountVnd']);

        $bhyt = VasCalculator::calculateSocialInsurance(1, 2500000, 6, 10);
        self::assertSame(486000, $bhyt['netAmountVnd']);
    }

    public function testFlightBookingAndWebhookFailureTriggersAutoRefund(): void
    {
        $orders = [];
        $processedEvents = [];
        $debits = [];
        $refunds = [];

        $repo = new class ($orders, $processedEvents) implements VasRepositoryPort {
            public function __construct(private array &$orders, private array &$events) {}
            public function listProviders(): array { return [['code' => 'IMEDIA_FLIGHT', 'commissionBps' => 250]]; }
            public function listProducts(?string $category = null): array { return []; }
            public function findProviderByCode(string $providerCode): ?array {
                if ($providerCode === 'IMEDIA_FLIGHT') {
                    return ['code' => 'IMEDIA_FLIGHT', 'commissionBps' => 250, 'webhookSecret' => 'test-secret'];
                }
                return null;
            }
            public function findProductBySku(string $sku): ?array {
                if ($sku === 'VN-1823') {
                    return [
                        'providerCode' => 'IMEDIA_FLIGHT',
                        'sku' => 'VN-1823',
                        'category' => 'FLIGHT',
                        'priceVnd' => 890000,
                        'commissionBps' => 250,
                        'metadata' => ['airline' => 'Vietnam Airlines'],
                    ];
                }
                return null;
            }
            public function findOrderByIdempotencyKey(string $idempotencyKey): ?array {
                foreach ($this->orders as $o) {
                    if ($o['idempotencyKey'] === $idempotencyKey) return $o;
                }
                return null;
            }
            public function findOrderById(string $id): ?array {
                return $this->orders[$id] ?? null;
            }
            public function listOrdersByUser(string $userId): array {
                return array_values(array_filter($this->orders, fn($o) => $o['userId'] === $userId));
            }
            public function listAllOrders(?string $status = null, ?string $category = null): array {
                return array_values(array_filter($this->orders, function ($o) use ($status, $category) {
                    if ($status !== null && $status !== '' && strtoupper((string) $o['status']) !== strtoupper($status)) {
                        return false;
                    }
                    if ($category !== null && $category !== '' && strtoupper((string) $o['category']) !== strtoupper($category)) {
                        return false;
                    }
                    return true;
                }));
            }
            public function createOrder(array $orderInput): array {
                $this->orders[$orderInput['orderCode']] = $orderInput;
                return $orderInput;
            }
            public function processWebhookUpdate(string $providerCode, string $eventId, string $orderCode, string $targetStatus, ?string $providerRef, ?string $failureReason, bool $signatureValid, array $rawPayload): array {
                if (isset($this->events[$eventId])) {
                    return ['order' => $this->orders[$orderCode], 'duplicate' => true, 'requiresRefund' => false];
                }
                $this->events[$eventId] = true;
                $order = &$this->orders[$orderCode];
                $requiresRefund = $targetStatus === 'FAILED' && $order['status'] !== 'REFUNDED';
                $order['status'] = $targetStatus;
                $order['failureReason'] = $failureReason;
                return ['order' => $order, 'duplicate' => false, 'requiresRefund' => $requiresRefund];
            }
            public function markOrderRefunded(string $orderCode, string $refundTransactionId): ?array {
                $this->orders[$orderCode]['status'] = 'REFUNDED';
                $this->orders[$orderCode]['refundTransactionId'] = $refundTransactionId;
                return $this->orders[$orderCode];
            }
        };

        $bridge = new class ($debits, $refunds) implements PaymentBridgePort {
            public function __construct(private array &$debits, private array &$refunds) {}
            public function debitVnd(string $referenceCode, string $userId, int $amountVnd, string $txType, string $idempotencyKey, string $note): array {
                $this->debits[] = $amountVnd;
                return ['transactionId' => 'tx-debit-1', 'transactionCode' => 'EXTD_1', 'balanceAfter' => 9000000];
            }
            public function refundVnd(string $referenceCode, string $userId, int $amountVnd, string $txType, string $idempotencyKey, string $note): array {
                $this->refunds[] = $amountVnd;
                return ['transactionId' => 'tx-refund-1', 'transactionCode' => 'EXTC_1', 'balanceAfter' => 10125000];
            }
        };

        $router = new Router($repo, $bridge);

        // Book flight VN-1823 (890k) + insurance (55k) + baggage (180k) = 1,125,000 VND
        $bookRes = $router->handle(
            'POST',
            '/api/v1/lifestyle/flights/book',
            ['x-user-id' => 'user-1', 'x-idempotency-key' => 'idem-flt-1'],
            [],
            json_encode(['sku' => 'VN-1823', 'addInsurance' => true, 'addExtraBaggage' => true])
        );
        self::assertSame(201, $bookRes['status']);
        $orderCode = $bookRes['body']['data']['orderCode'];
        self::assertSame([1125000], $debits);
        self::assertSame(28125, $bookRes['body']['data']['commissionVnd']);

        // Partner webhook fails -> invalid sig rejected (401), valid HMAC triggers auto-refund
        $webhookBody = json_encode(['eventId' => 'evt-fail-1', 'orderCode' => $orderCode, 'status' => 'FAILED', 'reason' => 'Airline inventory sold out']);
        $badHook = $router->handle('POST', '/api/v1/lifestyle/webhooks/IMEDIA_FLIGHT', ['x-partner-signature' => 'sha256=bad'], [], $webhookBody);
        self::assertSame(401, $badHook['status']);

        $sig = 'sha256=' . hash_hmac('sha256', $webhookBody, 'test-secret');
        $goodHook = $router->handle('POST', '/api/v1/lifestyle/webhooks/IMEDIA_FLIGHT', ['x-partner-signature' => $sig], [], $webhookBody);
        self::assertSame(200, $goodHook['status']);
        self::assertSame('REFUNDED', $goodHook['body']['data']['status']);
        self::assertSame([1125000], $refunds);

        // Duplicate webhook event must not refund twice
        $dupHook = $router->handle('POST', '/api/v1/lifestyle/webhooks/IMEDIA_FLIGHT', ['x-partner-signature' => $sig], [], $webhookBody);
        self::assertSame(200, $dupHook['status']);
        self::assertCount(1, $refunds);

        // Customer blocked from ?all=true (403), Manager sees all orders (200)
        $custAll = $router->handle('GET', '/api/v1/lifestyle/orders', ['x-user-id' => 'user-1', 'x-user-role' => 'ROLE_USER'], ['all' => 'true'], '');
        self::assertSame(403, $custAll['status']);
        $mgrAll = $router->handle('GET', '/api/v1/lifestyle/orders', ['x-user-id' => 'mgr-1', 'x-user-role' => 'ROLE_MANAGER'], ['all' => 'true'], '');
        self::assertSame(200, $mgrAll['status']);
        self::assertCount(1, $mgrAll['body']['data']);

        // Dynamic TOPUP & packageCode alias (Mobile DataTopupScreen parity)
        $topupRes = $router->handle(
            'POST',
            '/api/v1/lifestyle/telco/orders',
            ['x-user-id' => 'user-1', 'x-idempotency-key' => 'idem-topup-50k'],
            [],
            json_encode(['orderType' => 'TOPUP', 'telco' => 'Viettel', 'phoneNumber' => '0912345678', 'amountVnd' => 50000])
        );
        self::assertSame(201, $topupRes['status']);
        self::assertSame(50000, $topupRes['body']['data']['amountVnd']);

        // Gamecard order (Mobile GameCardDataScreen parity)
        $gameRes = $router->handle(
            'POST',
            '/api/v1/lifestyle/gamecards/orders',
            ['x-user-id' => 'user-1', 'x-idempotency-key' => 'idem-gc-1'],
            [],
            json_encode(['orderType' => 'GAMECARD', 'publisher' => 'Zing Xu', 'amountVnd' => 50000])
        );
        self::assertSame(201, $gameRes['status']);
        self::assertSame('FULFILLED', $gameRes['body']['data']['status']);
    }
}
