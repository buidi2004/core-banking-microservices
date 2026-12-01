package com.fintech.ledger.infrastructure.kafka;

import com.fintech.ledger.application.dto.JournalPostedEventPayload;
import com.fintech.ledger.application.kafka.KafkaTopicConstants;
import com.fintech.ledger.application.port.JournalPostedPublisherPort;
import com.fintech.ledger.domain.model.JournalEntry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.kafka.core.KafkaOperations;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.UUID;

/**
 * Kafka publisher phát hành sự kiện {@code banking.ledger.journal-posted.v1}
 * theo đúng chuẩn {@code contracts/events/ledger.journal-posted.v1.schema.json}.
 */
@Component
public class KafkaJournalPostedPublisher implements JournalPostedPublisherPort {

    private static final Logger log = LoggerFactory.getLogger(KafkaJournalPostedPublisher.class);
    public static final String PRODUCER_SERVICE = "ledger-service";

    @SuppressWarnings("rawtypes")
    private final ObjectProvider<KafkaOperations> kafkaOperationsProvider;

    @SuppressWarnings("rawtypes")
    public KafkaJournalPostedPublisher(ObjectProvider<KafkaOperations> kafkaOperationsProvider) {
        this.kafkaOperationsProvider = kafkaOperationsProvider;
    }

    public record JournalPostedEnvelope(
            String eventId,
            String traceId,
            String timestamp,
            String producerService,
            String topic,
            JournalPostedEventPayload payload
    ) {
    }

    public JournalPostedEnvelope buildEnvelope(JournalEntry entry, String traceId) {
        String resolvedTraceId = (traceId != null && !traceId.isBlank())
                ? traceId
                : UUID.randomUUID().toString();
        return new JournalPostedEnvelope(
                UUID.randomUUID().toString(),
                resolvedTraceId,
                Instant.now().toString(),
                PRODUCER_SERVICE,
                KafkaTopicConstants.TOPIC_LEDGER_JOURNAL_POSTED,
                JournalPostedEventPayload.from(entry)
        );
    }

    @Override
    @SuppressWarnings({"rawtypes", "unchecked"})
    public void publishJournalPosted(JournalEntry entry, String traceId) {
        if (entry == null) {
            return;
        }
        KafkaOperations kafka = kafkaOperationsProvider.getIfAvailable();
        if (kafka == null) {
            log.debug("KafkaOperations unavailable; skipping journal-posted publish for entryId={}", entry.getId());
            return;
        }
        JournalPostedEnvelope envelope = buildEnvelope(entry, traceId);
        String key = entry.getTransactionId();
        try {
            kafka.send(KafkaTopicConstants.TOPIC_LEDGER_JOURNAL_POSTED, key, envelope);
            log.info("Published {} for entryId={}, txId={}, status={}",
                    KafkaTopicConstants.TOPIC_LEDGER_JOURNAL_POSTED,
                    entry.getId(), entry.getTransactionId(), entry.getStatus());
        } catch (RuntimeException ex) {
            log.error("Failed to publish {} for entryId={}, txId={}: {}",
                    KafkaTopicConstants.TOPIC_LEDGER_JOURNAL_POSTED,
                    entry.getId(), entry.getTransactionId(), ex.getMessage(), ex);
        }
    }
}
