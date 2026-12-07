package com.fintech.ledger.application.port;

import com.fintech.ledger.domain.model.JournalEntry;
import com.fintech.ledger.domain.model.LedgerAccount;
import com.fintech.ledger.domain.model.LedgerPosting;
import com.fintech.ledger.domain.model.PostingSide;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;

public interface LedgerPersistencePort {

    LedgerAccount saveAccount(LedgerAccount account);

    Optional<LedgerAccount> findAccountByCode(String code);

    Optional<LedgerAccount> findAccountByName(String name);

    List<LedgerAccount> findAllAccounts();

    Optional<LedgerAccount> findAccountById(String accountId);

    JournalEntry saveJournalEntry(JournalEntry entry);

    Optional<JournalEntry> findJournalEntryById(String entryId);

    Optional<JournalEntry> findJournalEntryByReference(String referenceNumber);

    Optional<JournalEntry> findPostedEntryByTransactionId(String transactionId);

    List<JournalEntry> findEntriesByTransactionId(String transactionId);

    List<JournalEntry> findAllEntries();

    List<LedgerPosting> findPostingsByEntryId(String entryId);

    List<LedgerPosting> findPostingsByAccountId(String accountId, Instant from, Instant toExclusive);

    BigDecimal sumAmount(PostingSide side);

    default BigDecimal sumAmountByAccountIdAndSide(String accountId, PostingSide side) {
        return BigDecimal.ZERO;
    }

    boolean existsJournalEntryByReference(String referenceNumber);

    default long countTotalEntries() {
        return findAllEntries().size();
    }

    default long countTotalPostings() {
        return findAllEntries().stream().mapToLong(e -> e.getPostings().size()).sum();
    }

    default BigDecimal sumAccountCodePrefix(String codePrefix, PostingSide side) {
        return BigDecimal.ZERO;
    }

    record TurnoverAggregates(
            BigDecimal totalDebit,
            BigDecimal totalCredit,
            BigDecimal debit1011,
            BigDecimal credit1011,
            BigDecimal debit4211,
            BigDecimal credit4211,
            long totalPostings,
            long totalEntries) {}

    default TurnoverAggregates getTurnoverAggregates() {
        BigDecimal totalDebit = sumAmount(PostingSide.DEBIT);
        BigDecimal totalCredit = sumAmount(PostingSide.CREDIT);
        BigDecimal debit1011 = sumAccountCodePrefix("1011", PostingSide.DEBIT);
        BigDecimal credit1011 = sumAccountCodePrefix("1011", PostingSide.CREDIT);
        BigDecimal debit4211 = sumAccountCodePrefix("4211", PostingSide.DEBIT);
        BigDecimal credit4211 = sumAccountCodePrefix("4211", PostingSide.CREDIT);
        long totalEntries = countTotalEntries();
        long totalPostings = countTotalPostings();
        return new TurnoverAggregates(
                totalDebit, totalCredit, debit1011, credit1011, debit4211, credit4211,
                totalPostings, totalEntries);
    }
}
