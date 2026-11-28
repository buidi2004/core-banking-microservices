package com.fintech.wallet.domain.model;

import java.time.Instant;
import java.util.UUID;

/**
 * Domain Model: WalletOutboxEvent (Transactional Outbox).
 * Pure Java - No Spring / JPA annotations.
 *
 * Sự kiện cần phát lên broker, được ghi trong CÙNG transaction DB với thay đổi nghiệp vụ
 * của ví để không bao giờ mất sự kiện khi broker lỗi. WalletOutboxRelay quét PENDING và publish.
 * Id của outbox đồng thời là eventId của KafkaEventEnvelope → Ledger dedup theo eventId.
 */
public record WalletOutboxEvent(
        String id,
        String aggregateType,
        String aggregateId,
        String eventType,
        String payloadJson,
        OutboxStatus status,
        int retryCount,
        Instant createdAt,
        Instant publishedAt
) {

    public enum OutboxStatus {
        PENDING,
        PUBLISHED
    }

    public static WalletOutboxEvent pending(String aggregateType, String aggregateId,
                                            String eventType, String payloadJson) {
        return new WalletOutboxEvent(UUID.randomUUID().toString(), aggregateType, aggregateId, eventType,
                payloadJson, OutboxStatus.PENDING, 0, Instant.now(), null);
    }

    public WalletOutboxEvent markPublished() {
        return new WalletOutboxEvent(id, aggregateType, aggregateId, eventType, payloadJson,
                OutboxStatus.PUBLISHED, retryCount, createdAt, Instant.now());
    }

    /**
     * Publish lỗi: vẫn giữ PENDING để relay thử lại.
     * Đây là vết tiền (bút toán sổ cái), không được đánh FAILED rồi bỏ qua.
     */
    public WalletOutboxEvent markRetryAttempt() {
        return new WalletOutboxEvent(id, aggregateType, aggregateId, eventType, payloadJson,
                status, retryCount + 1, createdAt, publishedAt);
    }
}
