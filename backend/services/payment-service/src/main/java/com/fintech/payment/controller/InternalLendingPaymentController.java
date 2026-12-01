package com.fintech.payment.controller;

import com.fintech.payment.dto.ApiResponse;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletInfoResult;
import com.fintech.payment.saga.PaymentSagaOrchestrator;
import com.fintech.payment.saga.SagaContext;
import com.fintech.payment.service.LoanService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Map;

/**
 * Internal service-to-service API cho lending-service (C#):
 * giải ngân & thu nợ qua PaymentSagaOrchestrator (Wallet gRPC + Outbox + Ledger).
 */
@RestController
@RequestMapping("/api/v1/internal/payments")
@RequiredArgsConstructor
public class InternalLendingPaymentController {

    private final PaymentSagaOrchestrator sagaOrchestrator;
    private final WalletGrpcClient walletGrpcClient;

    @Value("${internal.api.key:senhong-internal-chatbot-key-2026}")
    private String expectedInternalKey;

    @GetMapping("/wallets/by-user/{userId}")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getWalletByUserId(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String userId) {
        requireInternalKey(internalKey);
        WalletInfoResult wallet = walletGrpcClient.getWalletByUserId(userId);
        Map<String, Object> payload = new java.util.HashMap<>();
        payload.put("found", wallet != null && wallet.isFound());
        payload.put("walletId", wallet != null ? wallet.getWalletId() : null);
        payload.put("userId", userId);
        payload.put("currency", wallet != null && wallet.getCurrency() != null ? wallet.getCurrency() : "VND");
        payload.put("status", wallet != null ? wallet.getStatus() : null);
        return ResponseEntity.ok(ApiResponse.success("OK", payload));
    }

    @PostMapping("/lending/disburse")
    public ResponseEntity<ApiResponse<InternalPaymentResultDto>> disburseLoan(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @RequestHeader(value = "X-Idempotency-Key", required = false) String headerIdemKey,
            @Valid @RequestBody InternalDisburseRequest request) {
        requireInternalKey(internalKey);
        String idemKey = firstNonBlank(headerIdemKey, request.idempotencyKey());
        SagaContext ctx = sagaOrchestrator.disburseLoan(
                request.contractNumber(),
                request.userId(),
                request.walletId(),
                request.amountVnd(),
                request.currency(),
                idemKey,
                request.note());

        return ResponseEntity.ok(ApiResponse.success("Giải ngân khoản vay thành công", new InternalPaymentResultDto(
                ctx.getTransactionId(),
                ctx.getTransactionCode(),
                ctx.getTargetWalletId(),
                parseLong(ctx.getTargetBalanceAfter()),
                ctx.getStatus())));
    }

    @PostMapping("/lending/repay")
    public ResponseEntity<ApiResponse<InternalPaymentResultDto>> repayLoan(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @RequestHeader(value = "X-Idempotency-Key", required = false) String headerIdemKey,
            @Valid @RequestBody InternalRepayRequest request) {
        requireInternalKey(internalKey);
        String idemKey = firstNonBlank(headerIdemKey, request.idempotencyKey());
        SagaContext ctx = sagaOrchestrator.repayLoan(
                request.contractNumber(),
                request.userId(),
                request.walletId(),
                request.amountVnd(),
                request.feeVnd(),
                request.repaymentType(),
                request.currency(),
                idemKey,
                request.note());

        return ResponseEntity.ok(ApiResponse.success("Thu nợ khoản vay thành công", new InternalPaymentResultDto(
                ctx.getTransactionId(),
                ctx.getTransactionCode(),
                ctx.getSourceWalletId(),
                parseLong(ctx.getSourceBalanceAfter()),
                ctx.getStatus())));
    }

    @PostMapping("/lending/shadow-schedule")
    public ResponseEntity<ApiResponse<LoanService.ShadowScheduleResult>> simulateShadowSchedule(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @Valid @RequestBody ShadowScheduleRequest request) {
        requireInternalKey(internalKey);
        LoanService.ShadowScheduleResult schedule = LoanService.simulateReducingBalanceSchedule(
                java.math.BigDecimal.valueOf(request.amountVnd()),
                request.termMonths());
        return ResponseEntity.ok(ApiResponse.success("OK", schedule));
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

    public record InternalDisburseRequest(
            @NotBlank String contractNumber,
            @NotBlank String userId,
            String walletId,
            @NotNull @Positive Long amountVnd,
            String currency,
            String idempotencyKey,
            String note) {
    }

    public record InternalRepayRequest(
            @NotBlank String contractNumber,
            @NotBlank String userId,
            String walletId,
            @NotNull @Positive Long amountVnd,
            Long feeVnd,
            String repaymentType,
            String currency,
            String idempotencyKey,
            String note) {
    }

    public record ShadowScheduleRequest(
            String productType,
            @NotNull @Positive Long amountVnd,
            @NotNull @Positive Integer termMonths) {
    }

    public record InternalPaymentResultDto(
            String transactionId,
            String transactionCode,
            String walletId,
            Long balanceAfter,
            String status) {
    }
}
