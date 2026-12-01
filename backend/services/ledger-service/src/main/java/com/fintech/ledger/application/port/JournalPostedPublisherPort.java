package com.fintech.ledger.application.port;

import com.fintech.ledger.domain.model.JournalEntry;

/**
 * Port phát hành sự kiện bút toán đã ghi sổ ({@code banking.ledger.journal-posted.v1})
 * phục vụ reconciliation-service và các consumer hạ nguồn.
 */
public interface JournalPostedPublisherPort {
    void publishJournalPosted(JournalEntry entry, String traceId);
}
