package com.fintech.wallet.application.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.domain.port.out.WalletOutboxPort;
import com.fintech.wallet.infrastructure.kafka.WalletBalanceChangedKafkaProducer;
import com.fintech.wallet.infrastructure.kafka.WalletOutboxRelay;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class WalletOutboxRelayTest {

    @Mock
    private WalletOutboxPort outboxPort;
    @Mock
    private WalletBalanceChangedKafkaProducer producer;

    private WalletOutboxRelay relay;

    @BeforeEach
    void setUp() {
        relay = new WalletOutboxRelay(outboxPort, producer, new ObjectMapper());
    }

    @Test
    void publishesUsingStoredEventIdAndMarksOutboxPublished() throws Exception {
        UUID eventId = UUID.randomUUID();
        WalletOutboxEvent event = pending(eventId);
        when(outboxPort.findPending(50)).thenReturn(List.of(event));
        when(producer.publishBalanceChanged(any(WalletBalanceChangedPayload.class), eq(eventId)))
                .thenReturn(CompletableFuture.completedFuture(null));

        relay.publishPending();

        ArgumentCaptor<WalletOutboxEvent> captor = ArgumentCaptor.forClass(WalletOutboxEvent.class);
        verify(outboxPort).update(captor.capture());
        assertEquals(WalletOutboxEvent.OutboxStatus.PUBLISHED, captor.getValue().status());
        verify(producer).publishBalanceChanged(any(WalletBalanceChangedPayload.class), eq(eventId));
    }

    @Test
    void publishFailureKeepsEventPendingAndIncrementsRetryCount() throws Exception {
        UUID eventId = UUID.randomUUID();
        WalletOutboxEvent event = pending(eventId);
        when(outboxPort.findPending(50)).thenReturn(List.of(event));
        when(producer.publishBalanceChanged(any(WalletBalanceChangedPayload.class), eq(eventId)))
                .thenReturn(CompletableFuture.failedFuture(new IllegalStateException("broker down")));

        relay.publishPending();

        ArgumentCaptor<WalletOutboxEvent> captor = ArgumentCaptor.forClass(WalletOutboxEvent.class);
        verify(outboxPort).update(captor.capture());
        assertEquals(WalletOutboxEvent.OutboxStatus.PENDING, captor.getValue().status());
        assertEquals(1, captor.getValue().retryCount());
        verify(outboxPort, never()).update(event.markPublished());
    }

    private WalletOutboxEvent pending(UUID id) throws Exception {
        WalletBalanceChangedPayload payload = new WalletBalanceChangedPayload(
                "w-close", new BigDecimal("10.00"), new BigDecimal("-10.00"), BigDecimal.ZERO,
                "VND", "CLOSE-w-close", "ACCOUNT_CLOSURE");
        return new WalletOutboxEvent(id.toString(), "WALLET", "w-close", "ACCOUNT_CLOSURE",
                new ObjectMapper().writeValueAsString(payload), WalletOutboxEvent.OutboxStatus.PENDING,
                0, java.time.Instant.now(), null);
    }
}
