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

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({InternalLendingPaymentController.class, GlobalExceptionHandler.class})
@AutoConfigureMockMvc(addFilters = false)
@TestPropertySource(properties = "internal.api.key=test-internal-key")
class InternalLendingPaymentControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private PaymentSagaOrchestrator sagaOrchestrator;

    @MockBean
    private WalletGrpcClient walletGrpcClient;

    @Test
    void rejectsMissingInternalKey() throws Exception {
        mockMvc.perform(get("/api/v1/internal/payments/wallets/by-user/u1"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void disburseAndRepayReturnSuccessWithValidInternalKey() throws Exception {
        SagaContext disbCtx = new SagaContext();
        disbCtx.setTransactionId("tx-1");
        disbCtx.setTransactionCode("LND_1");
        disbCtx.setTargetWalletId("w-1");
        disbCtx.setTargetBalanceAfter("25000000");
        disbCtx.succeeded();

        when(sagaOrchestrator.disburseLoan(eq("LN-1"), eq("u1"), eq("w-1"), eq(15_000_000L), any(), eq("idem-1"), any()))
                .thenReturn(disbCtx);

        var disbBody = new InternalLendingPaymentController.InternalDisburseRequest(
                "LN-1", "u1", "w-1", 15_000_000L, "VND", "idem-1", "Disburse");

        mockMvc.perform(post("/api/v1/internal/payments/lending/disburse")
                        .header("X-Internal-Key", "test-internal-key")
                        .header("X-Idempotency-Key", "idem-1")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(disbBody)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.transactionId").value("tx-1"))
                .andExpect(jsonPath("$.data.balanceAfter").value(25_000_000));

        when(walletGrpcClient.getWalletByUserId("u1"))
                .thenReturn(WalletInfoResult.builder().found(true).walletId("w-1").userId("u1").currency("VND").status("ACTIVE").build());

        mockMvc.perform(get("/api/v1/internal/payments/wallets/by-user/u1")
                        .header("X-Internal-Key", "test-internal-key"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.walletId").value("w-1"));
    }

    @Test
    void shadowScheduleMatchesJavaAmortizationAndRequiresInternalKey() throws Exception {
        var req = new InternalLendingPaymentController.ShadowScheduleRequest("VAY_TIEU_DUNG_NHANH", 15_000_000L, 6);

        mockMvc.perform(post("/api/v1/internal/payments/lending/shadow-schedule")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/v1/internal/payments/lending/shadow-schedule")
                        .header("X-Internal-Key", "test-internal-key")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.engine").value("java-payment-service"))
                .andExpect(jsonPath("$.data.totalInterestVnd").value(630_000))
                .andExpect(jsonPath("$.data.totalRepaymentVnd").value(15_630_000))
                .andExpect(jsonPath("$.data.firstMonthlyPaymentVnd").value(2_680_000))
                .andExpect(jsonPath("$.data.items.length()").value(6));
    }
}
