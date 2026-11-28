package com.fintech.wallet.infrastructure.persistence.mapper;

import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.infrastructure.persistence.entity.OutboxEventJpaEntity;
import org.springframework.stereotype.Component;

@Component
public class OutboxEventMapper {

    public WalletOutboxEvent toDomain(OutboxEventJpaEntity entity) {
        if (entity == null) return null;
        return new WalletOutboxEvent(
                entity.getId(),
                entity.getAggregateType(),
                entity.getAggregateId(),
                entity.getEventType(),
                entity.getPayload(),
                WalletOutboxEvent.OutboxStatus.valueOf(entity.getStatus()),
                entity.getRetryCount(),
                entity.getCreatedAt(),
                entity.getPublishedAt()
        );
    }

    public OutboxEventJpaEntity toJpaEntity(WalletOutboxEvent domain) {
        if (domain == null) return null;
        OutboxEventJpaEntity entity = new OutboxEventJpaEntity();
        entity.setId(domain.id());
        entity.setAggregateType(domain.aggregateType());
        entity.setAggregateId(domain.aggregateId());
        entity.setEventType(domain.eventType());
        entity.setPayload(domain.payloadJson());
        entity.setStatus(domain.status().name());
        entity.setRetryCount(domain.retryCount());
        entity.setCreatedAt(domain.createdAt());
        entity.setPublishedAt(domain.publishedAt());
        return entity;
    }
}
