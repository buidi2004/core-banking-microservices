<?php

declare(strict_types=1);

namespace App\Ports;

interface PaymentBridgePort
{
    /** @return array{transactionId:string, transactionCode:string, balanceAfter:?int} */
    public function debitVnd(
        string $referenceCode,
        string $userId,
        int $amountVnd,
        string $txType,
        string $idempotencyKey,
        string $note
    ): array;

    /** @return array{transactionId:string, transactionCode:string, balanceAfter:?int} */
    public function refundVnd(
        string $referenceCode,
        string $userId,
        int $amountVnd,
        string $txType,
        string $idempotencyKey,
        string $note
    ): array;
}
