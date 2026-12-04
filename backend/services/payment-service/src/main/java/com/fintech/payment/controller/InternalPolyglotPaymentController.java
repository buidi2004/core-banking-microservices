package com.fintech.payment.controller;

import com.fintech.payment.dto.ApiResponse;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletInfoResult;
import com.fintech.payment.saga.PaymentSagaOrchestrator;
import com.fintech.payment.saga.SagaContext;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestClient;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Internal bridge cho các Polyglot microservices mới (fx-remittance-service TypeScript,
 * aml-compliance-service Ruby, lifestyle-vas-service PHP): trừ/hoàn tiền VND qua
 * PaymentSagaOrchestrator (Wallet gRPC + Outbox + Ledger) và phong tỏa/gỡ phong tỏa ví AML.
 */
@Slf4j
@RestController
@RequestMapping("/api/v1/internal/payments/polyglot")
public class InternalPolyglotPaymentController {

    private final PaymentSagaOrchestrator sagaOrchestrator;
    private final WalletGrpcClient walletGrpcClient;
    private final RestClient walletRestClient;
    private final String expectedInternalKey;

    public InternalPolyglotPaymentController(
            PaymentSagaOrchestrator sagaOrchestrator,
            WalletGrpcClient walletGrpcClient,
            @Value("${wallet.service.url:http://wallet-service:8082}") String walletServiceUrl,
            @Value("${internal.api.key:senhong-internal-chatbot-key-2026}") String expectedInternalKey) {
        this.sagaOrchestrator = sagaOrchestrator;
        this.walletGrpcClient = walletGrpcClient;
        this.walletRestClient = RestClient.builder().baseUrl(walletServiceUrl).build();
        this.expectedInternalKey = expectedInternalKey;
    }

    @PostMapping("/debit")
    public ResponseEntity<ApiResponse<InternalPaymentResultDto>> debit(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @RequestHeader(value = "X-Idempotency-Key", required = false) String headerIdemKey,
            @Valid @RequestBody ExternalWalletDebitRequest request) {
        requireInternalKey(internalKey);
        String idemKey = firstNonBlank(headerIdemKey, request.idempotencyKey());
        SagaContext ctx = sagaOrchestrator.executeExternalDebit(
                request.referenceCode(),
                request.userId(),
                request.walletId(),
                request.amountVnd(),
                request.feeVnd(),
                request.txType(),
                request.currency(),
                idemKey,
                request.note());

        return ResponseEntity.ok(ApiResponse.success("Trừ tiền ví thành công", new InternalPaymentResultDto(
                ctx.getTransactionId(),
                ctx.getTransactionCode(),
                ctx.getSourceWalletId(),
                parseLong(ctx.getSourceBalanceAfter()),
                ctx.getStatus())));
    }

    @PostMapping({"/credit", "/refund"})
    public ResponseEntity<ApiResponse<InternalPaymentResultDto>> creditOrRefund(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @RequestHeader(value = "X-Idempotency-Key", required = false) String headerIdemKey,
            @Valid @RequestBody ExternalWalletCreditRequest request) {
        requireInternalKey(internalKey);
        String idemKey = firstNonBlank(headerIdemKey, request.idempotencyKey());
        SagaContext ctx = sagaOrchestrator.executeExternalCredit(
                request.referenceCode(),
                request.userId(),
                request.walletId(),
                request.amountVnd(),
                request.txType(),
                request.currency(),
                idemKey,
                request.note());

        return ResponseEntity.ok(ApiResponse.success("Ghi có / hoàn tiền ví thành công", new InternalPaymentResultDto(
                ctx.getTransactionId(),
                ctx.getTransactionCode(),
                ctx.getTargetWalletId(),
                parseLong(ctx.getTargetBalanceAfter()),
                ctx.getStatus())));
    }

    @PostMapping("/wallets/{userId}/freeze")
    public ResponseEntity<ApiResponse<Map<String, Object>>> freezeWallet(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String userId,
            @RequestBody(required = false) WalletStatusActionRequest request) {
        requireInternalKey(internalKey);
        return updateWalletStatusForAml(userId, "BLOCKED", request);
    }

    @PostMapping("/wallets/{userId}/release")
    public ResponseEntity<ApiResponse<Map<String, Object>>> releaseWallet(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String userId,
            @RequestBody(required = false) WalletStatusActionRequest request) {
        requireInternalKey(internalKey);
        return updateWalletStatusForAml(userId, "ACTIVE", request);
    }

    private ResponseEntity<ApiResponse<Map<String, Object>>> updateWalletStatusForAml(
            String userId, String targetStatus, WalletStatusActionRequest request) {
        WalletInfoResult wallet = walletGrpcClient.getWalletByUserId(userId);
        if (wallet == null || !wallet.isFound() || wallet.getWalletId() == null) {
            return ResponseEntity.status(HttpStatus.NOT_FOUND)
                    .body(ApiResponse.error("WALLET_NOT_FOUND", "Không tìm thấy ví cho userId=" + userId));
        }

        boolean remoteUpdated = false;
        try {
            walletRestClient.post()
                    .uri(uriBuilder -> uriBuilder
                            .path("/api/v1/wallets/admin/accounts/{walletId}/status")
                            .queryParam("status", targetStatus)
                            .build(wallet.getWalletId()))
                    .retrieve()
                    .toBodilessEntity();
            remoteUpdated = true;
        } catch (Exception e) {
            log.warn("Could not update wallet {} status to {} via wallet-service REST: {}",
                    wallet.getWalletId(), targetStatus, e.getMessage());
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("userId", userId);
        payload.put("walletId", wallet.getWalletId());
        payload.put("status", targetStatus);
        payload.put("remoteUpdated", remoteUpdated);
        payload.put("caseId", request != null ? request.caseId() : null);
        payload.put("reason", request != null ? request.reason() : null);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật trạng thái ví AML thành công", payload));
    }

    private void requireInternalKey(String providedKey) {
        if (expectedInternalKey == null || expectedInternalKey.isBlank() || providedKey == null
                || !MessageDigest.isEqual(
                        expectedInternalKey.getBytes(StandardCharsets.UTF_8),
                        providedKey.getBytes(StandardCharsets.UTF_8))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid X-Internal-Key");
        }
    }

    private static String firstNonBlank(String a, String b) {
        if (a != null && !a.isBlank()) return a.trim();
        if (b != null && !b.isBlank()) return b.trim();
        return null;
    }

    private static Long parseLong(String value) {
        if (value == null || value.isBlank()) return null;
        try {
            return Long.parseLong(value.trim());
        } catch (NumberFormatException e) {
            return null;
        }
    }

    public record ExternalWalletDebitRequest(
            @NotBlank String referenceCode,
            @NotBlank String userId,
            String walletId,
            @NotNull @Positive Long amountVnd,
            Long feeVnd,
            String txType,
            String currency,
            String idempotencyKey,
            String note) {
    }

    public record ExternalWalletCreditRequest(
            @NotBlank String referenceCode,
            @NotBlank String userId,
            String walletId,
            @NotNull @Positive Long amountVnd,
            String txType,
            String currency,
            String idempotencyKey,
            String note) {
    }

    public record WalletStatusActionRequest(String caseId, String reason) {
    }

    public record InternalPaymentResultDto(
            String transactionId,
            String transactionCode,
            String walletId,
            Long balanceAfter,
            String status) {
    }
}
