package com.fintech.wallet.domain.port.out;

import com.fintech.wallet.domain.model.WalletOutboxEvent;

import java.util.List;

/**
 * Cổng ra cho Transactional Outbox của wallet-service.
 * append() phải tham gia transaction DB hiện tại của use-case gọi nó.
 */
public interface WalletOutboxPort {

    WalletOutboxEvent append(WalletOutboxEvent event);

    /** Các sự kiện PENDING, cũ nhất trước. */
    List<WalletOutboxEvent> findPending(int limit);

    WalletOutboxEvent update(WalletOutboxEvent event);
}
