package com.fintech.wallet.infrastructure.kafka;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.domain.port.out.WalletOutboxPort;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Component
public class WalletOutboxRelay {

    private static final Logger log = LoggerFactory.getLogger(WalletOutboxRelay.class);

    private final WalletOutboxPort outboxPort;
    private final WalletBalanceChangedKafkaProducer producer;
    private final ObjectMapper objectMapper;

    public WalletOutboxRelay(WalletOutboxPort outboxPort,
                             WalletBalanceChangedKafkaProducer producer,
                             ObjectMapper objectMapper) {
        this.outboxPort = outboxPort;
        this.producer = producer;
        this.objectMapper = objectMapper;
    }

    @Scheduled(fixedDelayString = "${wallet.outbox.poll-interval-ms:1000}")
    public void publishPending() {
        for (WalletOutboxEvent event : outboxPort.findPending(50)) {
            try {
                WalletBalanceChangedPayload payload = objectMapper.readValue(
                        event.payloadJson(), WalletBalanceChangedPayload.class);
                producer.publishBalanceChanged(payload, UUID.fromString(event.id()))
                        .get(15, TimeUnit.SECONDS);
                outboxPort.update(event.markPublished());
                log.info("Wallet outbox published: eventId={} eventType={} aggregateId={}",
                        event.id(), event.eventType(), event.aggregateId());
            } catch (Exception e) {
                try {
                    outboxPort.update(event.markRetryAttempt());
                } catch (Exception updateError) {
                    e.addSuppressed(updateError);
                }
                log.error("Wallet outbox publish failed; keeping event PENDING for retry: eventId={} error={}",
                        event.id(), e.getMessage(), e);
            }
        }
    }
}
