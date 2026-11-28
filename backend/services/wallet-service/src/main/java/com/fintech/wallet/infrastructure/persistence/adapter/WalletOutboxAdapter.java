package com.fintech.wallet.infrastructure.persistence.adapter;

import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.domain.port.out.WalletOutboxPort;
import com.fintech.wallet.infrastructure.persistence.entity.OutboxEventJpaEntity;
import com.fintech.wallet.infrastructure.persistence.mapper.OutboxEventMapper;
import com.fintech.wallet.infrastructure.persistence.repository.SpringDataOutboxEventRepository;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.util.List;

@Component
public class WalletOutboxAdapter implements WalletOutboxPort {

    private final SpringDataOutboxEventRepository repository;
    private final OutboxEventMapper mapper;

    public WalletOutboxAdapter(SpringDataOutboxEventRepository repository, OutboxEventMapper mapper) {
        this.repository = repository;
        this.mapper = mapper;
    }

    @Override
    public WalletOutboxEvent append(WalletOutboxEvent event) {
        // saveAndFlush: ép INSERT chạy ngay trong transaction hiện tại, để lỗi ràng buộc
        // (nếu có) nổ ra trước khi use-case tiếp tục xoá ví.
        OutboxEventJpaEntity saved = repository.saveAndFlush(mapper.toJpaEntity(event));
        return mapper.toDomain(saved);
    }

    @Override
    public List<WalletOutboxEvent> findPending(int limit) {
        int size = limit > 0 ? limit : 50;
        return repository.findPendingOldestFirst(PageRequest.of(0, size)).stream().map(mapper::toDomain).toList();
    }

    @Override
    public WalletOutboxEvent update(WalletOutboxEvent event) {
        OutboxEventJpaEntity saved = repository.save(mapper.toJpaEntity(event));
        return mapper.toDomain(saved);
    }
}
