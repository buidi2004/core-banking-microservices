package com.fintech.payment.outbox;

import com.fintech.payment.domain.entity.OutboxEvent;
import com.fintech.payment.repository.OutboxEventRepository;
import com.fintech.payment.kafka.PaymentKafkaProducer;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Outbox Relay: quét bảng outbox_events status='PENDING' và publish sự kiện
 * (bao gồm TRANSACTION_COMPLETED) lên RabbitMQ exchange wallet.transaction.events và
 * Kafka topic banking.payment.transaction-lifecycle.v1 (AGENT 3).
 *
 * Mẫu Transactional Outbox: sự kiện được lưu cùng DB transaction với business
 * entity, rồi relayador đưa qua message broker đảm bảo không mất sự kiện.
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class OutboxRelay {

    private static final String DEFAULT_ROUTING_KEY = "transaction.completed";

    private final OutboxEventRepository outboxEventRepository;
    private final RabbitTemplate rabbitTemplate;
    private final PaymentKafkaProducer paymentKafkaProducer;
    private final ObjectMapper objectMapper;

    @Value("${rabbitmq.exchange.name:wallet.transaction.events}")
    private String exchangeName;

    @Value("${rabbitmq.routing.key.transaction:transaction.completed}")
    private String routingKeyTransaction;

    @Value("${saga.outbox.poll-interval-ms:2000}")
    private long pollIntervalMs;

    @Value("${saga.outbox.batch-size:50}")
    private int batchSize;

    @Value("${saga.outbox.max-retry:5}")
    private int maxRetry;

    private final AtomicBoolean asyncTriggerPending = new AtomicBoolean(false);
    private final ExecutorService asyncRelayExecutor = new ThreadPoolExecutor(
            1, 1, 30L, TimeUnit.SECONDS,
            new LinkedBlockingQueue<>(4),
            r -> {
                Thread t = new Thread(r, "outbox-relay-wakeup");
                t.setDaemon(true);
                return t;
            },
            new ThreadPoolExecutor.DiscardPolicy());

    /**
     * Đánh thức OutboxRelay chạy bất đồng bộ ngay sau khi giao dịch commit,
     * tránh phải đợi đến chu kỳ poll tiếp theo.
     */
    public void triggerAsync() {
        if (asyncTriggerPending.compareAndSet(false, true)) {
            asyncRelayExecutor.execute(() -> {
                try {
                    relayPendingEvents();
                } finally {
                    asyncTriggerPending.set(false);
                }
            });
        }
    }

    @Scheduled(fixedDelayString = "${saga.outbox.poll-interval-ms:1500}")
    public synchronized void relayPendingEvents() {
        int limit = batchSize > 0 ? batchSize : 50;
        List<OutboxEvent> pending = outboxEventRepository.findPendingRetryable(maxRetry, PageRequest.of(0, limit));
        if (pending.isEmpty()) {
            return;
        }

        List<OutboxEvent> updatedEvents = new ArrayList<>(pending.size());
        for (OutboxEvent event : pending) {
            try {
                // Payload lưu trong outbox là JSON string (jsonb). Phải parse thành object node
                // trước khi publish, nếu không sẽ bị "double-encode" (JSON string lồng trong JSON)
                // và consumer không thể deserialize.
                com.fasterxml.jackson.databind.JsonNode payloadNode =
                        objectMapper.readTree(event.getPayload());

                // 1. Publish RabbitMQ (task queue - Ledger/Notification consumer)
                String routingKey = resolveRoutingKey(event);
                rabbitTemplate.convertAndSend(exchangeName, routingKey, payloadNode,
                        message -> {
                            message.getMessageProperties().setHeader("event_type", event.getEventType());
                            message.getMessageProperties().setHeader("aggregate_type", event.getAggregateType());
                            message.getMessageProperties().setHeader("aggregate_id", event.getAggregateId());
                            // Ledger dùng TYPE_ID + IdClassMapping cho tên class cũ của monolith.
                            message.getMessageProperties().setHeader("__TypeId__",
                                    "com.fintech.wallet.domain.model.TransactionEvent");
                            return message;
                        });

                // 2. Publish Kafka (event stream - Saga Transaction Lifecycle, AGENT 3)
                // Message Key = transaction_id (aggregate_id) -> cùng 1 giao dịch rơi vào cùng Partition
                paymentKafkaProducer.sendLifecycleEvent(
                        event.getAggregateId(),
                        event.getEventType(),
                        payloadNode);

                event.markPublished();
                updatedEvents.add(event);
                log.debug("Outbox published (RabbitMQ + Kafka): id={} eventType={} routingKey={} key={}",
                        event.getId(), event.getEventType(), routingKey, event.getAggregateId());
            } catch (Exception e) {
                event.incrementRetry();
                if (event.getRetryCount() >= maxRetry) {
                    event.markFailed();
                    log.error("Outbox event failed after max retry: id={} eventType={}",
                            event.getId(), event.getEventType(), e);
                } else {
                    log.warn("Outbox publish retry {} for id={}: {}", event.getRetryCount(), event.getId(), e.getMessage());
                }
                updatedEvents.add(event);
            }
        }
        if (!updatedEvents.isEmpty()) {
            outboxEventRepository.saveAll(updatedEvents);
        }
    }

    /**
     * Ghi một sự kiện outbox mới (được gọi từ Saga Orchestrator cùng DB transaction).
     */
    public void saveEvent(String aggregateType, String aggregateId, String eventType, String payload) {
        OutboxEvent event = OutboxEvent.pending(aggregateType, aggregateId, eventType, payload);
        outboxEventRepository.save(event);
        log.debug("Outbox saved PENDING: id={} aggregate={} eventType={}",
                event.getId(), aggregateType, eventType);
    }

    private String resolveRoutingKey(OutboxEvent event) {
        String type = event.getEventType();
        if ("TransactionCompletedEvent".equals(type) || "TRANSACTION_COMPLETED".equals(type)) {
            return routingKeyTransaction;
        }
        if ("TransactionReversedEvent".equals(type)) {
            return "transaction.reversed";
        }
        if ("TransactionFailedEvent".equals(type)) {
            return "transaction.failed";
        }
        return DEFAULT_ROUTING_KEY;
    }
}
