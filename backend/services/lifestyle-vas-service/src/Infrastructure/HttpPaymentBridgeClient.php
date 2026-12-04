<?php

declare(strict_types=1);

namespace App\Infrastructure;

use App\Ports\PaymentBridgePort;

final class HttpPaymentBridgeClient implements PaymentBridgePort
{
    public function __construct(
        private readonly string $baseUrl,
        private readonly string $internalKey
    ) {
    }

    public function debitVnd(
        string $referenceCode,
        string $userId,
        int $amountVnd,
        string $txType,
        string $idempotencyKey,
        string $note
    ): array {
        return $this->call('/api/v1/internal/payments/polyglot/debit', [
            'referenceCode' => $referenceCode,
            'userId' => $userId,
            'amountVnd' => $amountVnd,
            'feeVnd' => 0,
            'txType' => $txType,
            'currency' => 'VND',
            'idempotencyKey' => $idempotencyKey,
            'note' => $note,
        ], $idempotencyKey);
    }

    public function refundVnd(
        string $referenceCode,
        string $userId,
        int $amountVnd,
        string $txType,
        string $idempotencyKey,
        string $note
    ): array {
        return $this->call('/api/v1/internal/payments/polyglot/refund', [
            'referenceCode' => $referenceCode,
            'userId' => $userId,
            'amountVnd' => $amountVnd,
            'txType' => $txType,
            'currency' => 'VND',
            'idempotencyKey' => $idempotencyKey,
            'note' => $note,
        ], $idempotencyKey);
    }

    /**
     * @param array<string, mixed> $payload
     * @return array{transactionId:string, transactionCode:string, balanceAfter:?int}
     */
    private function call(string $path, array $payload, string $idempotencyKey): array
    {
        $bodyJson = json_encode($payload, JSON_UNESCAPED_UNICODE);
        $ch = curl_init(rtrim($this->baseUrl, '/') . $path);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_POST => true,
            CURLOPT_POSTFIELDS => $bodyJson,
            CURLOPT_TIMEOUT => 5,
            CURLOPT_HTTPHEADER => [
                'Content-Type: application/json',
                'X-Internal-Key: ' . $this->internalKey,
                'X-Idempotency-Key: ' . $idempotencyKey,
            ],
        ]);
        $raw = curl_exec($ch);
        $statusCode = (int) curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err = curl_error($ch);
        curl_close($ch);

        if ($raw === false) {
            throw new \RuntimeException('Payment bridge connection failed: ' . $err);
        }
        $decoded = json_decode((string) $raw, true);
        if ($statusCode >= 400 || !is_array($decoded) || ($decoded['success'] ?? false) !== true || !is_array($decoded['data'] ?? null)) {
            $msg = is_array($decoded) ? (string) ($decoded['message'] ?? "Payment error $statusCode") : "Payment error $statusCode";
            throw new \RuntimeException($msg);
        }
        return [
            'transactionId' => (string) $decoded['data']['transactionId'],
            'transactionCode' => (string) $decoded['data']['transactionCode'],
            'balanceAfter' => isset($decoded['data']['balanceAfter']) ? (int) $decoded['data']['balanceAfter'] : null,
        ];
    }
}
