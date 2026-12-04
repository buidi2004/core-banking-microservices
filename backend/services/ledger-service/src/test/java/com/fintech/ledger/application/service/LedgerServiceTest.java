package com.fintech.ledger.application.service;

import com.fintech.ledger.application.dto.TransactionEventMessage;
import com.fintech.ledger.application.port.LedgerPersistencePort;
import com.fintech.ledger.domain.exception.LedgerUnbalancedException;
import com.fintech.ledger.domain.model.AccountType;
import com.fintech.ledger.domain.model.JournalEntry;
import com.fintech.ledger.domain.model.JournalEntryStatus;
import com.fintech.ledger.domain.model.LedgerAccount;
import com.fintech.ledger.domain.model.LedgerPosting;
import com.fintech.ledger.domain.model.PostingSide;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.math.BigDecimal;
import java.util.List;
import java.util.NoSuchElementException;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class LedgerServiceTest {

    private LedgerPersistencePort persistencePort;
    private LedgerService ledgerService;

    private LedgerAccount bank;
    private LedgerAccount walletSource;
    private LedgerAccount walletTarget;

    @BeforeEach
    void setUp() {
        persistencePort = mock(LedgerPersistencePort.class);
        ledgerService = new LedgerService(persistencePort);

        bank = LedgerAccount.bankSettlement("VND");
        walletSource = LedgerAccount.create("Waaaaaaaaaaaa", "CUSTOMER_DEPOSITS:source-wallet",
                AccountType.LIABILITY, "VND");
        walletTarget = LedgerAccount.create("Wbbbbbbbbbbbb", "CUSTOMER_DEPOSITS:target-wallet",
                AccountType.LIABILITY, "VND");

        // Seed port trả về các tài khoản đã tồn tại → không phải tạo mới
        when(persistencePort.findAccountByCode("BANK_SETTLEMENT")).thenReturn(Optional.of(bank));
        when(persistencePort.findAccountByName("CUSTOMER_DEPOSITS:source-wallet"))
                .thenReturn(Optional.of(walletSource));
        when(persistencePort.findAccountByName("CUSTOMER_DEPOSITS:target-wallet"))
                .thenReturn(Optional.of(walletTarget));
        when(persistencePort.existsJournalEntryByReference(any())).thenReturn(false);
        when(persistencePort.saveJournalEntry(any())).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void depositPostingIsBalancedDebitEqualsCredit() {
        // Act: nạp tiền 250.000 cho target-wallet
        JournalEntry entry = ledgerService.recordTransactionPosting(event(
                "DEPOSIT", "SUCCESS", null, "target-wallet", "250000.00", "event-1", "tx-1"));

        // Assert: tổng Nợ = tổng Có, đúng 2 dòng bút toán DEBIT + CREDIT
        assertThat(entry).isNotNull();
        BigDecimal debit = total(entry, PostingSide.DEBIT);
        BigDecimal credit = total(entry, PostingSide.CREDIT);
        assertThat(debit).isEqualByComparingTo(credit);
        assertThat(debit).isEqualByComparingTo("250000.00");
        assertThat(entry.getPostings()).extracting(LedgerPosting::getSide)
                .containsExactlyInAnyOrder(PostingSide.DEBIT, PostingSide.CREDIT);
        assertThat(entry.getStatus()).isEqualTo(JournalEntryStatus.POSTED);
    }

    @Test
    void transferPostingIsBalancedAndMatchesAccountSemantics() {
        // Act: chuyển nội bộ source-wallet → target-wallet
        JournalEntry entry = ledgerService.recordTransactionPosting(event(
                "TRANSFER", "SUCCESS", "source-wallet", "target-wallet", "90000.00", "event-2", "tx-2"));

        // Assert: Nợ = Có; Nợ vào tài khoản người gửi, Có vào tài khoản người nhận
        assertThat(total(entry, PostingSide.DEBIT)).isEqualByComparingTo(total(entry, PostingSide.CREDIT));
        assertThat(entry.getPostings().stream()
                .filter(p -> p.getSide() == PostingSide.DEBIT)
                .findFirst().orElseThrow().getAccountId())
                .isEqualTo(walletSource.getId());
        assertThat(entry.getPostings().stream()
                .filter(p -> p.getSide() == PostingSide.CREDIT)
                .findFirst().orElseThrow().getAccountId())
                .isEqualTo(walletTarget.getId());
    }

    @Test
    void reversalPostingIsBalancedAndCompensatesOriginalEntry() {
        // Given: giao dịch source → target đã được ghi chứng từ gốc
        JournalEntry original = ledgerService.recordTransactionPosting(event(
                "TRANSFER", "SUCCESS", "source-wallet", "target-wallet", "70000.00", "event-3", "tx-9"));
        when(persistencePort.findPostedEntryByTransactionId(original.getTransactionId()))
                .thenReturn(Optional.of(original));

        // When: sự kiện REVERSED của cùng giao dịch
        JournalEntry reversal = ledgerService.recordTransactionPosting(event(
                "TRANSFER", "REVERSED", "source-wallet", "target-wallet", "70000.00", "reversal-event-3", "tx-9"));

        // Assert: chứng từ bù REVERSAL, tham chiếu chứng từ gốc, đảo chiều 1:1 và vẫn cân Nợ/Có
        assertThat(reversal.getStatus()).isEqualTo(JournalEntryStatus.REVERSAL);
        assertThat(reversal.getReversalOf()).isEqualTo(original.getId());
        assertThat(total(reversal, PostingSide.DEBIT)).isEqualByComparingTo(total(reversal, PostingSide.CREDIT));

        PostingSide originalDebitSide = original.getPostings().stream()
                .filter(p -> p.getAccountId().equals(walletSource.getId())).findFirst().orElseThrow().getSide();
        PostingSide reversalSourceSide = reversal.getPostings().stream()
                .filter(p -> p.getAccountId().equals(walletSource.getId())).findFirst().orElseThrow().getSide();
        assertThat(reversalSourceSide).isNotEqualTo(originalDebitSide);
    }

    @Test
    void duplicateEventIdIsIgnoredIdempotently() {
        // Given: sự kiện đã được ghi sổ trước đó
        when(persistencePort.existsJournalEntryByReference("event-dup")).thenReturn(true);

        // When
        JournalEntry result = ledgerService.recordTransactionPosting(event(
                "DEPOSIT", "SUCCESS", null, "target-wallet", "111.00", "event-dup", "tx-dup"));

        // Assert: không ghi thêm chứng từ nào
        assertThat(result).isNull();
        verify(persistencePort, never()).saveJournalEntry(any());
    }

    @Test
    void accountClosureDebitsCustomerDepositAndCreditsSuspense() {
        LedgerAccount suspense = LedgerAccount.accountClosureSuspense("VND");
        when(persistencePort.findAccountByName("CUSTOMER_DEPOSITS:source-wallet"))
                .thenReturn(Optional.of(walletSource));
        when(persistencePort.saveAccount(any())).thenReturn(suspense);

        JournalEntry entry = ledgerService.recordTransactionPosting(event(
                "ACCOUNT_CLOSURE", "SUCCESS", "source-wallet", null,
                "37000000.00", "closure-event-1", "CLOSE-source-wallet"));

        assertThat(entry.getStatus()).isEqualTo(JournalEntryStatus.POSTED);
        assertThat(total(entry, PostingSide.DEBIT)).isEqualByComparingTo("37000000.00");
        assertThat(total(entry, PostingSide.CREDIT)).isEqualByComparingTo("37000000.00");
        assertThat(entry.getPostings()).filteredOn(p -> p.getSide() == PostingSide.DEBIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(walletSource.getId());
        assertThat(entry.getPostings()).filteredOn(p -> p.getSide() == PostingSide.CREDIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(suspense.getId());
        verify(persistencePort).saveAccount(any());
    }

    @Test
    void loanDisbursementAndRepaymentPostingsAreBalanced() {
        JournalEntry disb = ledgerService.recordTransactionPosting(event(
                "LOAN_DISBURSEMENT", "SUCCESS", null, "target-wallet",
                "15000000.00", "loan-disb-evt-1", "tx-loan-disb-1"));
        assertThat(disb).isNotNull();
        assertThat(total(disb, PostingSide.DEBIT)).isEqualByComparingTo("15000000.00");
        assertThat(total(disb, PostingSide.CREDIT)).isEqualByComparingTo("15000000.00");
        assertThat(disb.getPostings()).filteredOn(p -> p.getSide() == PostingSide.CREDIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(walletTarget.getId());

        JournalEntry repay = ledgerService.recordTransactionPosting(event(
                "LOAN_REPAYMENT", "SUCCESS", "source-wallet", null,
                "2680000.00", "loan-repay-evt-1", "tx-loan-repay-1"));
        assertThat(repay).isNotNull();
        assertThat(total(repay, PostingSide.DEBIT)).isEqualByComparingTo("2680000.00");
        assertThat(total(repay, PostingSide.CREDIT)).isEqualByComparingTo("2680000.00");
        assertThat(repay.getPostings()).filteredOn(p -> p.getSide() == PostingSide.DEBIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(walletSource.getId());
    }

    @Test
    void polyglotSwiftAndVasPostingsAreBalanced() {
        JournalEntry swiftDebit = ledgerService.recordTransactionPosting(event(
                "SWIFT_TRANSFER", "SUCCESS", "source-wallet", null,
                "2665000.00", "swift-debit-evt-1", "tx-swift-1"));
        assertThat(swiftDebit).isNotNull();
        assertThat(total(swiftDebit, PostingSide.DEBIT)).isEqualByComparingTo("2665000.00");
        assertThat(total(swiftDebit, PostingSide.CREDIT)).isEqualByComparingTo("2665000.00");
        assertThat(swiftDebit.getPostings()).filteredOn(p -> p.getSide() == PostingSide.DEBIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(walletSource.getId());

        JournalEntry vasRefund = ledgerService.recordTransactionPosting(event(
                "VAS_REFUND", "SUCCESS", null, "target-wallet",
                "945000.00", "vas-refund-evt-1", "tx-vas-refund-1"));
        assertThat(vasRefund).isNotNull();
        assertThat(total(vasRefund, PostingSide.DEBIT)).isEqualByComparingTo("945000.00");
        assertThat(total(vasRefund, PostingSide.CREDIT)).isEqualByComparingTo("945000.00");
        assertThat(vasRefund.getPostings()).filteredOn(p -> p.getSide() == PostingSide.CREDIT)
                .extracting(LedgerPosting::getAccountId).containsExactly(walletTarget.getId());
    }

    @Test
    void nonPositiveAmountIsRejected() {
        // Then: amount = 0 → chống ghi bút toán số 0 (hợp đồng sự kiện sai)
        assertThatThrownBy(() -> ledgerService.recordTransactionPosting(event(
                "DEPOSIT", "SUCCESS", null, "target-wallet", "0.00", "event-zero", "tx-zero")))
                .isInstanceOf(LedgerUnbalancedException.class)
                .hasMessageContaining("strictly positive");
    }

    @Test
    void unknownTransactionTypeIsRejected() {
        // Then: loại giao dịch ngoài hợp đồng → consumer phải đẩy xuống DLQ
        assertThatThrownBy(() -> ledgerService.recordTransactionPosting(event(
                "MYSTERY_TYPE", "SUCCESS", "source-wallet", "target-wallet", "100.00", "event-x", "tx-x")))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("Unsupported transaction type");
    }

    @Test
    void currencyMismatchWithExistingAccountIsRejected() {
        // Given: BANK_SETTLEMENT tồn tại nhưng USD trong khi sự kiện VND
        LedgerAccount usdBank = LedgerAccount.of(UUID.randomUUID().toString(), "BANK_SETTLEMENT",
                "Bank Settlement (USD)", AccountType.ASSET, java.math.BigDecimal.ZERO, "USD");
        when(persistencePort.findAccountByCode("BANK_SETTLEMENT")).thenReturn(Optional.of(usdBank));

        // Then: không cho phép trộn tiền tệ trên cùng tài khoản
        assertThatThrownBy(() -> ledgerService.recordTransactionPosting(event(
                "DEPOSIT", "SUCCESS", null, "target-wallet", "500.00", "event-currency", "tx-cur")))
                .isInstanceOf(LedgerUnbalancedException.class)
                .hasMessageContaining("Currency mismatch");
    }

    @Test
    void statementQueryFailsForWalletWithoutLedgerAccount() {
        assertThatThrownBy(() -> ledgerService.getWalletAccount("ghost-wallet"))
                .isInstanceOf(NoSuchElementException.class)
                .hasMessageContaining("ghost-wallet");
    }

    @Test
    void reconciliationComparesDebitAndCreditTotals() {
        when(persistencePort.sumAmount(PostingSide.DEBIT)).thenReturn(new java.math.BigDecimal("1000.00"));
        when(persistencePort.sumAmount(PostingSide.CREDIT)).thenReturn(new java.math.BigDecimal("1000.00"));

        LedgerService.LedgerReconciliationResult result = ledgerService.verifyLedgerBalance();

        assertThat(result.balanced()).isTrue();
        assertThat(result.totalDebit()).isEqualByComparingTo(result.totalCredit());
    }

    @Test
    void verifyAccountChecksums_whenMatches_shouldReturnValid() {
        LedgerAccount acc = LedgerAccount.of(UUID.randomUUID().toString(), "1011001", "CASH", AccountType.ASSET, new BigDecimal("500.00"), "VND");
        when(persistencePort.findAllAccounts()).thenReturn(List.of(acc));
        when(persistencePort.sumAmountByAccountIdAndSide(acc.getId(), PostingSide.DEBIT))
                .thenReturn(new BigDecimal("500.00"));
        when(persistencePort.sumAmountByAccountIdAndSide(acc.getId(), PostingSide.CREDIT))
                .thenReturn(BigDecimal.ZERO);

        LedgerService.AccountChecksumReport report = ledgerService.verifyAccountChecksums();

        assertThat(report.allChecksumsValid()).isTrue();
        assertThat(report.validAccountsCount()).isEqualTo(1);
        assertThat(report.corruptedAccountsCount()).isEqualTo(0);
    }

    @Test
    void verifyAccountChecksums_whenMismatch_shouldFlagCorrupted() {
        LedgerAccount acc = LedgerAccount.of(UUID.randomUUID().toString(), "1011001", "CASH", AccountType.ASSET, new BigDecimal("999.00"), "VND");
        when(persistencePort.findAllAccounts()).thenReturn(List.of(acc));
        when(persistencePort.sumAmountByAccountIdAndSide(acc.getId(), PostingSide.DEBIT))
                .thenReturn(new BigDecimal("500.00"));
        when(persistencePort.sumAmountByAccountIdAndSide(acc.getId(), PostingSide.CREDIT))
                .thenReturn(BigDecimal.ZERO);

        LedgerService.AccountChecksumReport report = ledgerService.verifyAccountChecksums();

        assertThat(report.allChecksumsValid()).isFalse();
        assertThat(report.corruptedAccountsCount()).isEqualTo(1);
        assertThat(report.mismatchedAccountCodes()).isNotEmpty();
    }

    @Test
    void closeEndOfDay_whenBalanced_shouldSucceed() {
        when(persistencePort.sumAmount(PostingSide.DEBIT)).thenReturn(new BigDecimal("1000.00"));
        when(persistencePort.sumAmount(PostingSide.CREDIT)).thenReturn(new BigDecimal("1000.00"));
        when(persistencePort.sumAccountCodePrefix(any(), any())).thenReturn(BigDecimal.ZERO);
        when(persistencePort.findAllAccounts()).thenReturn(List.of());

        LedgerService.EndOfDayResult result = ledgerService.closeEndOfDay("test-manager", false, "Test notes");

        assertThat(result.balanced()).isTrue();
        assertThat(result.status()).isEqualTo("SUCCESS");
        assertThat(result.totalDebit()).isEqualByComparingTo(new BigDecimal("1000.00"));
    }

    @Test
    void closeEndOfDay_whenUnbalanced_shouldThrowException() {
        when(persistencePort.sumAmount(PostingSide.DEBIT)).thenReturn(new BigDecimal("1000.00"));
        when(persistencePort.sumAmount(PostingSide.CREDIT)).thenReturn(new BigDecimal("900.00"));

        assertThatThrownBy(() -> ledgerService.closeEndOfDay("test-manager", false, null))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("Sổ cái không cân bằng");
    }

    @Test
    void exportAccountsCsv_shouldContainHeaderAndAccounts() {
        LedgerAccount acc = LedgerAccount.create("1011", "Quỹ tiền mặt", AccountType.ASSET, "VND");
        when(persistencePort.findAllAccounts()).thenReturn(List.of(acc));

        byte[] csv = ledgerService.exportAccountsCsv();
        String content = new String(csv, java.nio.charset.StandardCharsets.UTF_8);

        assertThat(content).contains("Mã tài khoản (ID)");
        assertThat(content).contains("1011");
        assertThat(content).contains("Quỹ tiền mặt");
    }

    @Test
    void exportJournalEntriesCsv_shouldContainHeaderAndPostings() {
        LedgerAccount acc = LedgerAccount.create("1011", "Quỹ tiền mặt", AccountType.ASSET, "VND");
        when(persistencePort.findAllAccounts()).thenReturn(List.of(acc));

        JournalEntry entry = JournalEntry.createOriginal(
                "tx-1", "Test desc", "ref-1",
                List.of(
                        new LedgerPosting(null, null, acc.getId(), PostingSide.DEBIT, new BigDecimal("1000.00"), "VND"),
                        new LedgerPosting(null, null, acc.getId(), PostingSide.CREDIT, new BigDecimal("1000.00"), "VND")
                )
        );
        when(persistencePort.findAllEntries()).thenReturn(List.of(entry));

        byte[] csv = ledgerService.exportJournalEntriesCsv();
        String content = new String(csv, java.nio.charset.StandardCharsets.UTF_8);

        assertThat(content).contains("Mã chứng từ,Mã giao dịch");
        assertThat(content).contains("tx-1");
        assertThat(content).contains("ref-1");
        assertThat(content).contains("1000.00");
    }

    @Test
    void exportEodBatchesCsv_shouldContainHeader() {
        byte[] csv = ledgerService.exportEodBatchesCsv();
        String content = new String(csv, java.nio.charset.StandardCharsets.UTF_8);

        assertThat(content).contains("Mã lô EOD,Ngày giá trị");
    }

    private TransactionEventMessage event(String type, String status, String source,
                                          String target, String amount, String eventId, String transactionId) {
        TransactionEventMessage event = new TransactionEventMessage();
        event.setEventId(eventId);
        event.setTransactionId(transactionId);
        event.setType(type);
        event.setStatus(status);
        event.setSourceWalletId(source);
        event.setTargetWalletId(target);
        event.setAmount(new java.math.BigDecimal(amount));
        event.setCurrency("VND");
        return event;
    }

    private BigDecimal total(JournalEntry entry, PostingSide side) {
        return entry.getPostings().stream()
                .filter(p -> p.getSide() == side)
                .map(LedgerPosting::getAmount)
                .reduce(java.math.BigDecimal.ZERO, java.math.BigDecimal::add);
    }
}
