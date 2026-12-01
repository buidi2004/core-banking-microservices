package com.fintech.ekyc.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.domain.entity.EkycOutboxEventEntity;
import com.fintech.ekyc.domain.repository.EkycOutboxEventRepository;
import com.fintech.wallet.kafka.KafkaEventEnvelope;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.PageRequest;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;

/**
 * Transactional Outbox Relay — đọc ekyc_outbox_events và đẩy lên Kafka
 * theo chuẩn KafkaEventEnvelope (tránh 2PC / mất event).
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OutboxRelay {

    private final EkycOutboxEventRepository outboxRepository;
    private final KafkaTemplate<String, Object> kafkaTemplate;
    private final ObjectMapper objectMapper;
    private final EkycProperties properties;

    @Scheduled(fixedDelayString = "${ekyc.outbox.poll-interval-ms:500}")
    @Transactional
    public void pollAndPublish() {
        List<EkycOutboxEventEntity> pending = outboxRepository.findByStatusOrderByCreatedAtAsc(
                "PENDING", PageRequest.of(0, properties.getOutbox().getBatchSize()));
        for (EkycOutboxEventEntity event : pending) {
            try {
                Map<String, Object> payload = objectMapper.readValue(
                        event.getPayloadJson(), new TypeReference<>() {});
                KafkaEventEnvelope<Map<String, Object>> envelope = KafkaEventEnvelope.of(
                        event.getId(), "ekyc-service", event.getTopic(), payload);
                kafkaTemplate.send(event.getTopic(), event.getAggregateId(), envelope)
                        .get(5, TimeUnit.SECONDS);
                event.setStatus("SENT");
                event.setSentAt(Instant.now());
            } catch (Exception e) {
                int retries = event.getRetryCount() + 1;
                event.setRetryCount(retries);
                event.setLastError(e.getMessage());
                if (retries >= properties.getOutbox().getMaxRetry()) {
                    event.setStatus("FAILED");
                    log.error("Outbox event {} vượt quá số lần thử tối đa: {}", event.getId(), e.getMessage());
                }
            }
            try {
                outboxRepository.save(event);
            } catch (org.springframework.orm.ObjectOptimisticLockingFailureException staleEx) {
                log.debug("Bỏ qua outbox event {} do đã bị cập nhật/xóa đồng thời", event.getId());
            }
        }
    }
}
