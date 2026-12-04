<?php

declare(strict_types=1);

namespace App\Ports;

interface VasRepositoryPort
{
    /** @return array<int, array<string, mixed>> */
    public function listProviders(): array;

    /** @return array<int, array<string, mixed>> */
    public function listProducts(?string $category = null): array;

    /** @return array<string, mixed>|null */
    public function findProviderByCode(string $providerCode): ?array;

    /** @return array<string, mixed>|null */
    public function findProductBySku(string $sku): ?array;

    /** @return array<string, mixed>|null */
    public function findOrderByIdempotencyKey(string $idempotencyKey): ?array;

    /** @return array<string, mixed>|null */
    public function findOrderById(string $id): ?array;

    /** @return array<int, array<string, mixed>> */
    public function listOrdersByUser(string $userId): array;

    /** @return array<int, array<string, mixed>> */
    public function listAllOrders(?string $status = null, ?string $category = null): array;

    /**
     * @param array<string, mixed> $orderInput
     * @return array<string, mixed>
     */
    public function createOrder(array $orderInput): array;

    /**
     * Processes a partner webhook atomically using InnoDB locking.
     *
     * @param array<string, mixed> $rawPayload
     * @return array{order:array<string,mixed>, duplicate:bool, requiresRefund:bool}
     */
    public function processWebhookUpdate(
        string $providerCode,
        string $eventId,
        string $orderCode,
        string $targetStatus,
        ?string $providerRef,
        ?string $failureReason,
        bool $signatureValid,
        array $rawPayload
    ): array;

    /** @return array<string, mixed>|null */
    public function markOrderRefunded(string $orderCode, string $refundTransactionId): ?array;
}
