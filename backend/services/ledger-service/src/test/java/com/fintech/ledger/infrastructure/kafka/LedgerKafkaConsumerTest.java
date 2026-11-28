package com.fintech.ledger.infrastructure.kafka;

import com.fintech.ledger.application.dto.TransactionEventMessage;
import com.fintech.ledger.application.kafka.KafkaEventEnvelope;
import com.fintech.ledger.application.kafka.KafkaLedgerEventTranslator;
import com.fintech.ledger.application.port.LedgerPersistencePort;
import com.fintech.ledger.application.service.LedgerService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.kafka.support.Acknowledgment;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class LedgerKafkaConsumerTest {

    @Mock private LedgerService ledgerService;
    @Mock private LedgerPersistencePort persistencePort;
    @Mock private KafkaLedgerEventTranslator translator;
    @Mock private Acknowledgment acknowledgment;

    private LedgerKafkaConsumer consumer;
    private KafkaEventEnvelope envelope;
    private TransactionEventMessage event;

    @BeforeEach
    void setUp() {
        consumer = new LedgerKafkaConsumer(ledgerService, persistencePort, translator);
        envelope = new KafkaEventEnvelope();
        envelope.setEventId("event-closure-1");
        event = new TransactionEventMessage();
        event.setEventId("event-closure-1");
        event.setTransactionId("transaction-closure-1");
        when(translator.fromWalletBalanceChanged(envelope)).thenReturn(event);
        when(persistencePort.existsJournalEntryByReference("event-closure-1")).thenReturn(false);
        when(persistencePort.findPostedEntryByTransactionId("transaction-closure-1"))
                .thenReturn(Optional.empty());
    }

    @Test
    void doesNotAcknowledgeAnUnconfirmedConstraintFailure() {
        when(ledgerService.recordTransactionPosting(event))
                .thenThrow(new DataIntegrityViolationException("transaction id too long"));

        assertThrows(DataIntegrityViolationException.class,
                () -> consumer.onWalletBalanceChanged(envelope, "wallet-1", acknowledgment));

        verify(acknowledgment, never()).acknowledge();
    }

    @Test
    void acknowledgesConstraintFailureWhenEventWasAlreadyPosted() {
        when(persistencePort.existsJournalEntryByReference("event-closure-1"))
                .thenReturn(false, true);
        when(ledgerService.recordTransactionPosting(event))
                .thenThrow(new DataIntegrityViolationException("duplicate reference"));

        consumer.onWalletBalanceChanged(envelope, "wallet-1", acknowledgment);

        verify(acknowledgment).acknowledge();
    }
}
