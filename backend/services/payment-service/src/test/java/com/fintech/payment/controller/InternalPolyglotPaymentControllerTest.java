package com.fintech.payment.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.payment.exception.GlobalExceptionHandler;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletInfoResult;
import com.fintech.payment.saga.PaymentSagaOrchestrator;
import com.fintech.payment.saga.SagaContext;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({InternalPolyglotPaymentController.class, GlobalExceptionHandler.class})
@AutoConfigureMockMvc(addFilters = false)
@TestPropertySource(properties = {
        "internal.api.key=test-internal-key",
        "wallet.service.url=http://127.0.0.1:65534"
})
class InternalPolyglotPaymentControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private PaymentSagaOrchestrator sagaOrchestrator;

    @MockBean
    private WalletGrpcClient walletGrpcClient;

    @Test
    void rejectsUnauthorizedCalls() throws Exception {
        var req = new InternalPolyglotPaymentController.ExternalWalletDebitRequest(
                "SWIFT-1", "u1", null, 25_450_000L, 120_000L, "SWIFT_TRANSFER", "VND", "idem-1", "SWIFT");
        mockMvc.perform(post("/api/v1/internal/payments/polyglot/debit")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void debitAndRefundReturnSuccessPayload() throws Exception {
        SagaContext debitCtx = new SagaContext();
        debitCtx.setTransactionId("tx-d1");
        debitCtx.setTransactionCode("EXTD_1");
        debitCtx.setSourceWalletId("w-1");
        debitCtx.setSourceBalanceAfter("5000000");
        debitCtx.succeeded();

        when(sagaOrchestrator.executeExternalDebit(
                eq("SWIFT-1"), eq("u1"), any(), eq(25_570_000L), eq(120_000L),
                eq("SWIFT_TRANSFER"), eq("VND"), eq("idem-d1"), any()))
                .thenReturn(debitCtx);

        var debitReq = new InternalPolyglotPaymentController.ExternalWalletDebitRequest(
                "SWIFT-1", "u1", null, 25_570_000L, 120_000L, "SWIFT_TRANSFER", "VND", "idem-d1", "SWIFT");
        mockMvc.perform(post("/api/v1/internal/payments/polyglot/debit")
                        .header("X-Internal-Key", "test-internal-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(debitReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.transactionId").value("tx-d1"))
                .andExpect(jsonPath("$.data.balanceAfter").value(5_000_000));

        SagaContext refundCtx = new SagaContext();
        refundCtx.setTransactionId("tx-r1");
        refundCtx.setTransactionCode("EXTC_1");
        refundCtx.setTargetWalletId("w-1");
        refundCtx.setTargetBalanceAfter("30570000");
        refundCtx.succeeded();

        when(sagaOrchestrator.executeExternalCredit(
                eq("VAS-1"), eq("u1"), any(), eq(100_000L),
                eq("VAS_REFUND"), eq("VND"), eq("idem-r1"), any()))
                .thenReturn(refundCtx);

        var refundReq = new InternalPolyglotPaymentController.ExternalWalletCreditRequest(
                "VAS-1", "u1", null, 100_000L, "VAS_REFUND", "VND", "idem-r1", "Auto refund");
        mockMvc.perform(post("/api/v1/internal/payments/polyglot/refund")
                        .header("X-Internal-Key", "test-internal-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(refundReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.transactionId").value("tx-r1"))
                .andExpect(jsonPath("$.data.walletId").value("w-1"));
    }

    @Test
    void freezeAndReleaseResolveWallet() throws Exception {
        when(walletGrpcClient.getWalletByUserId("u1"))
                .thenReturn(WalletInfoResult.builder().found(true).walletId("w-1").userId("u1").build());

        mockMvc.perform(post("/api/v1/internal/payments/polyglot/wallets/u1/freeze")
                        .header("X-Internal-Key", "test-internal-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"caseId\":\"case-1\",\"reason\":\"Suspicious structuring\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.walletId").value("w-1"))
                .andExpect(jsonPath("$.data.status").value("BLOCKED"));
    }
}
