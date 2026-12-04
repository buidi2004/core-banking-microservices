package com.fintech.payment.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.payment.dto.TransferRequest;
import com.fintech.payment.repository.TransactionRepository;
import com.fintech.payment.saga.PaymentSagaOrchestrator;
import com.fintech.payment.saga.SagaContext;
import com.fintech.payment.security.CryptoVerificationClient;
import com.fintech.payment.security.PinTokenValidator;
import com.fintech.payment.service.BatchTransferService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(TransferController.class)
@AutoConfigureMockMvc(addFilters = false)
class TransferControllerCryptoTest {

    @Autowired private MockMvc mockMvc;
    @Autowired private ObjectMapper objectMapper;

    @MockBean private PaymentSagaOrchestrator sagaOrchestrator;
    @MockBean private PinTokenValidator pinTokenValidator;
    @MockBean private TransactionRepository transactionRepository;
    @MockBean private BatchTransferService batchTransferService;
    @MockBean private CryptoVerificationClient cryptoVerificationClient;

    @Test
    @DisplayName("P2P Transfer xác thực Smart OTP thành công qua crypto-signing-otp-service -> chạy Saga")
    void p2pTransfer_ValidSmartOtp_ShouldSucceed() throws Exception {
        TransferRequest request = TransferRequest.builder()
                .sourceUserId("user-source")
                .targetUserId("user-target")
                .amount(250_000L)
                .currency("VND")
                .idempotencyKey("idem-smart-otp-1")
                .smartOtpCode("123456")
                .build();

        when(cryptoVerificationClient.verifySmartOtp("user-source", "123456", "user-target:250000"))
                .thenReturn(new CryptoVerificationClient.SmartOtpVerifyResult(
                        true, null, "Internal Smart OTP verified", "sotp_tok_1"));

        SagaContext ctx = new SagaContext();
        ctx.setTransactionId("tx-crypto-1");
        ctx.setTransactionCode("TXN_CRYPTO_1");
        ctx.setStatus("SUCCESS");
        when(sagaOrchestrator.transferP2p(
                eq("user-source"), eq("user-target"), eq(250_000L), eq("VND"), any(), eq("idem-smart-otp-1")))
                .thenReturn(ctx);

        mockMvc.perform(post("/api/v1/payments/transfer")
                        .header("X-User-Id", "user-source")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.transactionId").value("tx-crypto-1"));
    }

    @Test
    @DisplayName("P2P Transfer với Smart OTP sai/replay -> từ chối 400 và không chạy Saga")
    void p2pTransfer_InvalidSmartOtp_ShouldReject() throws Exception {
        TransferRequest request = TransferRequest.builder()
                .sourceUserId("user-source")
                .targetUserId("user-target")
                .amount(250_000L)
                .currency("VND")
                .idempotencyKey("idem-smart-otp-bad")
                .smartOtpCode("000000")
                .build();

        when(cryptoVerificationClient.verifySmartOtp("user-source", "000000", "user-target:250000"))
                .thenReturn(new CryptoVerificationClient.SmartOtpVerifyResult(
                        false, "OTP_ALREADY_USED", "Mã Smart OTP đã được sử dụng", null));

        mockMvc.perform(post("/api/v1/payments/transfer")
                        .header("X-User-Id", "user-source")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.errorCode").value("OTP_ALREADY_USED"));

        verify(sagaOrchestrator, never()).transferP2p(any(), any(), any(), any(), any(), any());
    }
}
