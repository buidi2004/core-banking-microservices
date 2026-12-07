package com.fintech.ledger.infrastructure.persistence.repository;

import com.fintech.ledger.infrastructure.persistence.entity.LedgerPostingJpaEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

@Repository
public interface SpringLedgerPostingRepository extends JpaRepository<LedgerPostingJpaEntity, UUID> {

    List<LedgerPostingJpaEntity> findByJournalEntryIdOrderByCreatedAtAsc(UUID journalEntryId);

    List<LedgerPostingJpaEntity> findByJournalEntryIdInOrderByCreatedAtAsc(Collection<UUID> journalEntryIds);

    List<LedgerPostingJpaEntity> findByAccountIdOrderByCreatedAtAsc(UUID accountId);

    List<LedgerPostingJpaEntity> findByAccountIdOrderByCreatedAtDesc(UUID accountId);

    @Query("""
            SELECT p FROM LedgerPostingJpaEntity p
            WHERE p.accountId = :accountId
              AND p.createdAt >= :from AND p.createdAt < :toExclusive
            ORDER BY p.createdAt ASC
            """)
    List<LedgerPostingJpaEntity> findByAccountIdBetween(@Param("accountId") UUID accountId,
                                                        @Param("from") java.time.LocalDateTime from,
                                                        @Param("toExclusive") java.time.LocalDateTime toExclusive);

    @Query("SELECT COALESCE(SUM(p.amount), 0) FROM LedgerPostingJpaEntity p WHERE p.side = :side")
    BigDecimal sumAmountBySide(@Param("side") String side);

    @Query("""
            SELECT COALESCE(SUM(p.amount), 0) FROM LedgerPostingJpaEntity p
            WHERE p.accountId = :accountId AND p.side = :side
            """)
    BigDecimal sumAmountByAccountIdAndSide(@Param("accountId") UUID accountId, @Param("side") String side);

    @Query("""
            SELECT COALESCE(SUM(p.amount), 0) FROM LedgerPostingJpaEntity p, LedgerAccountJpaEntity a
            WHERE p.accountId = a.id AND a.code LIKE CONCAT(:codePrefix, '%') AND p.side = :side
            """)
    BigDecimal sumAmountByAccountCodePrefixAndSide(@Param("codePrefix") String codePrefix, @Param("side") String side);

    @Query(value = """
            SELECT
                COALESCE(SUM(CASE WHEN p.side = 'DEBIT' THEN p.amount ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN p.side = 'CREDIT' THEN p.amount ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN a.code LIKE '1011%' AND p.side = 'DEBIT' THEN p.amount ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN a.code LIKE '1011%' AND p.side = 'CREDIT' THEN p.amount ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN a.code LIKE '4211%' AND p.side = 'DEBIT' THEN p.amount ELSE 0 END), 0),
                COALESCE(SUM(CASE WHEN a.code LIKE '4211%' AND p.side = 'CREDIT' THEN p.amount ELSE 0 END), 0),
                COUNT(p.id),
                (SELECT COUNT(*) FROM journal_entries)
            FROM ledger_postings p
            JOIN ledger_accounts a ON a.id = p.account_id
            """, nativeQuery = true)
    List<Object[]> fetchTurnoverAggregatesRaw();
}
