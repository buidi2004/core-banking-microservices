package com.fintech.wallet.application.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.wallet.domain.exception.AccountClosureBlockedException;
import com.fintech.wallet.domain.exception.WalletNotFoundException;
import com.fintech.wallet.domain.model.Money;
import com.fintech.wallet.domain.model.Wallet;
import com.fintech.wallet.domain.model.WalletOutboxEvent;
import com.fintech.wallet.domain.model.WalletStatus;
import com.fintech.wallet.domain.port.out.WalletOutboxPort;
import com.fintech.wallet.domain.port.out.WalletPersistencePort;
import com.fintech.wallet.kafka.WalletBalanceChangedPayload;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class WalletAccountClosureServiceTest {

    @Mock
    private WalletPersistencePort walletPersistencePort;
    @Mock
    private WalletOutboxPort walletOutboxPort;

    private WalletAccountClosureService service;

    @BeforeEach
    void setUp() {
        service = new WalletAccountClosureService(walletPersistencePort, walletOutboxPort, new ObjectMapper());
    }

    @Test
    void closesZeroBalanceWalletWithoutOutboxEvent() {
        Wallet wallet = wallet("w-zero", "0.00", "0.00", WalletStatus.ACTIVE);
        when(walletPersistencePort.findWalletByIdForUpdate("w-zero")).thenReturn(Optional.of(wallet));

        WalletAccountClosureService.ClosureResult result = service.close("w-zero");

        assertEquals(BigDecimal.ZERO.setScale(2), result.sweptToSuspenseAmount());
        assertEquals("owner-w-zero", result.ownerId());
        assertEquals(null, result.ledgerTransactionId());
        verify(walletOutboxPort, never()).append(any());
        verify(walletPersistencePort).deleteWalletById("w-zero");
    }

    @Test
    void writesBalancedClosurePayloadToOutboxBeforeDeletingWallet() throws Exception {
        Wallet wallet = wallet("w-positive", "37000000.00", "0.00", WalletStatus.ACTIVE);
        when(walletPersistencePort.findWalletByIdForUpdate("w-positive")).thenReturn(Optional.of(wallet));
        ArgumentCaptor<WalletOutboxEvent> eventCaptor = ArgumentCaptor.forClass(WalletOutboxEvent.class);

        WalletAccountClosureService.ClosureResult result = service.close("w-positive");

        verify(walletOutboxPort).append(eventCaptor.capture());
        WalletOutboxEvent event = eventCaptor.getValue();
        WalletBalanceChangedPayload payload = new ObjectMapper().readValue(
                event.payloadJson(), WalletBalanceChangedPayload.class);
        assertEquals("ACCOUNT_CLOSURE", event.eventType());
        assertEquals("w-positive", event.aggregateId());
        assertEquals("w-positive", payload.walletId());
        assertEquals(new BigDecimal("37000000.00"), payload.previousBalance());
        assertEquals(new BigDecimal("-37000000.00"), payload.changeAmount());
        assertEquals(0, payload.newBalance().compareTo(BigDecimal.ZERO));
        String expectedTransactionId = UUID.nameUUIDFromBytes(
                "ACCOUNT_CLOSURE:w-positive".getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();
        assertEquals(36, payload.transactionId().length());
        assertEquals(expectedTransactionId, payload.transactionId());
        assertEquals("ACCOUNT_CLOSURE", payload.changeType());
        assertEquals(expectedTransactionId, result.ledgerTransactionId());
        assertEquals(new BigDecimal("37000000.00"), result.sweptToSuspenseAmount());
        verify(walletPersistencePort).deleteWalletById("w-positive");
    }

    @Test
    void refusesToCloseWalletWithReservedBalance() {
        when(walletPersistencePort.findWalletByIdForUpdate("w-reserved"))
                .thenReturn(Optional.of(wallet("w-reserved", "100.00", "10.00", WalletStatus.ACTIVE)));

        assertThrows(AccountClosureBlockedException.class, () -> service.close("w-reserved"));

        verify(walletOutboxPort, never()).append(any());
        verify(walletPersistencePort, never()).deleteWalletById("w-reserved");
    }

    @Test
    void refusesToCloseWalletWithOverdraftDebt() {
        when(walletPersistencePort.findWalletByIdForUpdate("w-debt"))
                .thenReturn(Optional.of(wallet("w-debt", "-1.00", "0.00", WalletStatus.ACTIVE)));

        assertThrows(AccountClosureBlockedException.class, () -> service.close("w-debt"));

        verify(walletOutboxPort, never()).append(any());
        verify(walletPersistencePort, never()).deleteWalletById("w-debt");
    }

    @Test
    void refusesToCloseAmlBlockedWallet() {
        when(walletPersistencePort.findWalletByIdForUpdate("w-blocked"))
                .thenReturn(Optional.of(wallet("w-blocked", "100.00", "0.00", WalletStatus.BLOCKED)));

        assertThrows(AccountClosureBlockedException.class, () -> service.close("w-blocked"));

        verify(walletOutboxPort, never()).append(any());
        verify(walletPersistencePort, never()).deleteWalletById("w-blocked");
    }

    @Test
    void missingWalletIsReportedWithoutWrites() {
        when(walletPersistencePort.findWalletByIdForUpdate("missing")).thenReturn(Optional.empty());

        assertThrows(WalletNotFoundException.class, () -> service.close("missing"));

        verify(walletOutboxPort, never()).append(any());
        verify(walletPersistencePort, never()).deleteWalletById("missing");
    }

    private Wallet wallet(String id, String balance, String reserved, WalletStatus status) {
        return new Wallet(id, "owner-" + id, Money.of(balance, "VND"), new BigDecimal(reserved),
                Instant.now(), Instant.now(), 0L, status, 50_000_000L, 0L, 0L);
    }
}
