package com.fintech.ledger.application.dto;

import com.fintech.ledger.domain.model.JournalEntry;
import com.fintech.ledger.domain.model.LedgerPosting;
import com.fintech.ledger.domain.model.PostingSide;

import java.math.BigDecimal;
import java.util.List;

/**
 * Payload sự kiện {@code banking.ledger.journal-posted.v1} khớp schema trong
 * {@code contracts/events/ledger.journal-posted.v1.schema.json}.
 */
public record JournalPostedEventPayload(
        String journalEntryId,
        String transactionId,
        String entryNumber,
        String entryDate,
        String referenceNumber,
        String description,
        String status,
        String reversalOf,
        String currency,
        BigDecimal totalAmount,
        String postedAt,
        List<PostingLine> postings
) {
    public record PostingLine(
            String postingId,
            String accountId,
            String side,
            BigDecimal amount,
            String currency
    ) {
        public static PostingLine from(LedgerPosting posting) {
            return new PostingLine(
                    posting.getId(),
                    posting.getAccountId(),
                    posting.getSide().name(),
                    posting.getAmount(),
                    posting.getCurrency()
            );
        }
    }

    public static JournalPostedEventPayload from(JournalEntry entry) {
        List<PostingLine> lines = entry.getPostings().stream()
                .map(PostingLine::from)
                .toList();
        BigDecimal totalAmount = entry.getPostings().stream()
                .filter(p -> p.getSide() == PostingSide.DEBIT)
                .map(LedgerPosting::getAmount)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        String currency = entry.getPostings().isEmpty()
                ? "VND"
                : entry.getPostings().get(0).getCurrency();
        String ref = (entry.getReferenceNumber() != null && !entry.getReferenceNumber().isBlank())
                ? entry.getReferenceNumber()
                : entry.getId();

        return new JournalPostedEventPayload(
                entry.getId(),
                entry.getTransactionId(),
                entry.getEntryNumber(),
                entry.getEntryDate().toString(),
                ref,
                entry.getDescription(),
                entry.getStatus().name(),
                entry.getReversalOf(),
                currency,
                totalAmount,
                entry.getPostedAt().toString(),
                lines
        );
    }
}
