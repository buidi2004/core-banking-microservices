package com.fintech.payment.saga;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.payment.domain.entity.OutboxEvent;
import com.fintech.payment.domain.entity.Transaction;
import com.fintech.payment.grpc.RiskCheckPort;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletBalanceResult;
import com.fintech.payment.grpc.dto.WalletInfoResult;
import com.fintech.payment.repository.OutboxEventRepository;
import com.fintech.payment.repository.TransactionRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

import java.time.Duration;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class PaymentSagaRiskCheckTest {

    @Mock private WalletGrpcClient walletGrpcClient;
    @Mock private TransactionRepository transactionRepository;
    @Mock private OutboxEventRepository outboxEventRepository;
    @Mock private ObjectMapper objectMapper;
    @Mock private StringRedisTemplate redisTemplate;
    @Mock private ValueOperations<String, String> valueOperations;
    @Mock private RiskCheckPort riskCheckPort;

    @BeforeEach
    void setUp() {
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.setIfAbsent(anyString(), anyString(), any(Duration.class))).thenReturn(true);
        when(walletGrpcClient.getWalletByUserId("u-src"))
                .thenReturn(WalletInfoResult.builder().found(true).walletId("w-src").build());
        when(walletGrpcClient.getWalletByUserId("u-tgt"))
                .thenReturn(WalletInfoResult.builder().found(true).walletId("w-tgt").build());
    }

    private void stubHappyWalletTransfer() {
        Transaction tx = new Transaction();
        tx.setId("tx-risk-1");
        tx.setTransactionCode("TXN-RISK-1");
        tx.setStatus("INITIATED");
        when(transactionRepository.save(any(Transaction.class))).thenReturn(tx);
        when(outboxEventRepository.save(any(OutboxEvent.class))).thenAnswer(inv -> inv.getArgument(0));
        when(walletGrpcClient.debit(eq("w-src"), anyLong(), anyString(), anyString()))
                .thenReturn(WalletBalanceResult.builder().success(true).balanceAfter(900_000L).build());
        when(walletGrpcClient.credit(eq("w-tgt"), anyLong(), anyString(), anyString()))
                .thenReturn(WalletBalanceResult.builder().success(true).balanceAfter(200_000L).build());
    }

    @Test
    @DisplayName("risk.mode=off skips RiskCheckPort completely")
    void offModeSkipsRiskCheck() {
        stubHappyWalletTransfer();
        PaymentSagaOrchestrator saga = new PaymentSagaOrchestrator(
                walletGrpcClient, transactionRepository, outboxEventRepository,
                objectMapper, redisTemplate, null, riskCheckPort, "off", false);

        SagaContext ctx = saga.transferP2p("u-src", "u-tgt", 100_000L, "VND", null, "idem-off");
        assertThat(ctx.getStatus()).isEqualTo("SUCCESS");
        verifyNoInteractions(riskCheckPort);
    }

    @Test
    @DisplayName("risk.mode=shadow logs BLOCK/RPC errors without blocking transaction")
    void shadowModeAllowsBlockAndRpcFailure() {
        stubHappyWalletTransfer();
        when(riskCheckPort.checkRisk(any())).thenReturn(new RiskCheckPort.RiskCheckResult(
                "BLOCK", 100, "v1", List.of("DAILY_LIMIT_EXCEEDED"), "dec-1", false, "blocked", false));

        PaymentSagaOrchestrator saga = new PaymentSagaOrchestrator(
                walletGrpcClient, transactionRepository, outboxEventRepository,
                objectMapper, redisTemplate, null, riskCheckPort, "shadow", false);

        SagaContext ctx = saga.transferP2p("u-src", "u-tgt", 100_000L, "VND", null, "idem-shadow");
        assertThat(ctx.getStatus()).isEqualTo("SUCCESS");

        ArgumentCaptor<RiskCheckPort.RiskCheckCommand> cap = ArgumentCaptor.forClass(RiskCheckPort.RiskCheckCommand.class);
        verify(riskCheckPort).checkRisk(cap.capture());
        assertThat(cap.getValue().shadowMode()).isTrue();
    }

    @Test
    @DisplayName("risk.mode=enforce rejects BLOCK before debiting wallet")
    void enforceModeBlocksBeforeDebit() {
        when(riskCheckPort.checkRisk(any())).thenReturn(new RiskCheckPort.RiskCheckResult(
                "BLOCK", 100, "v1", List.of("DAILY_LIMIT_EXCEEDED"), "dec-2", false, "blocked", false));

        PaymentSagaOrchestrator saga = new PaymentSagaOrchestrator(
                walletGrpcClient, transactionRepository, outboxEventRepository,
                objectMapper, redisTemplate, null, riskCheckPort, "enforce", false);

        assertThatThrownBy(() -> saga.transferP2p("u-src", "u-tgt", 100_000L, "VND", null, "idem-block"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("DAILY_LIMIT_EXCEEDED");

        verify(walletGrpcClient, never()).debit(anyString(), anyLong(), anyString(), anyString());
        verify(redisTemplate).delete("saga:p2p:idempotency:idem-block");
    }

    @Test
    @DisplayName("risk.mode=enforce fails closed when Risk gRPC times out or is unavailable")
    void enforceModeFailsClosedOnRpcFailure() {
        when(riskCheckPort.checkRisk(any())).thenReturn(RiskCheckPort.RiskCheckResult.rpcFailure("DEADLINE_EXCEEDED"));

        PaymentSagaOrchestrator saga = new PaymentSagaOrchestrator(
                walletGrpcClient, transactionRepository, outboxEventRepository,
                objectMapper, redisTemplate, null, riskCheckPort, "enforce", false);

        assertThatThrownBy(() -> saga.transferP2p("u-src", "u-tgt", 100_000L, "VND", null, "idem-rpc-err"))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("fail-closed");

        verify(walletGrpcClient, never()).debit(anyString(), anyLong(), anyString(), anyString());
    }

    @Test
    @DisplayName("risk.mode=enforce allows APPROVE to complete transfer")
    void enforceModeAllowsApprove() {
        stubHappyWalletTransfer();
        when(riskCheckPort.checkRisk(any())).thenReturn(new RiskCheckPort.RiskCheckResult(
                "APPROVE", 0, "v1", List.of(), "dec-3", false, "APPROVE", false));

        PaymentSagaOrchestrator saga = new PaymentSagaOrchestrator(
                walletGrpcClient, transactionRepository, outboxEventRepository,
                objectMapper, redisTemplate, null, riskCheckPort, "enforce", false);

        SagaContext ctx = saga.transferP2p("u-src", "u-tgt", 100_000L, "VND", null, "idem-ok");
        assertThat(ctx.getStatus()).isEqualTo("SUCCESS");
        verify(walletGrpcClient).debit(eq("w-src"), eq(100_000L), anyString(), eq("idem-ok"));
    }
}
