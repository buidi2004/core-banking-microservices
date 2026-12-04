package com.fintech.ledger.infrastructure.kafka;

import com.fintech.ledger.application.dto.TransactionEventMessage;
import com.fintech.ledger.application.kafka.KafkaEventEnvelope;
import com.fintech.ledger.application.kafka.KafkaLedgerEventTranslator;
import com.fintech.ledger.application.port.LedgerPersistencePort;
import com.fintech.ledger.application.service.LedgerService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.kafka.support.Acknowledgment;

import java.math.BigDecimal;
import java.util.Map;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class LedgerCardKafkaTest {

    @Mock private LedgerService ledgerService;
    @Mock private LedgerPersistencePort persistencePort;
    @Mock private Acknowledgment acknowledgment;

    @Test
    void translatesApprovedCardAuthorizationAndPostsToLedger() {
        KafkaLedgerEventTranslator translator = new KafkaLedgerEventTranslator();
        LedgerKafkaConsumer consumer = new LedgerKafkaConsumer(ledgerService, persistencePort, translator);

        KafkaEventEnvelope envelope = new KafkaEventEnvelope();
        envelope.setEventId("evt-card-1");
        envelope.setPayload(Map.of(
                "authorizationId", "auth-card-1",
                "cardId", "card-99",
                "userId", "u-1",
                "amountVnd", "250000",
                "currency", "VND",
                "approved", true
        ));

        when(persistencePort.findPostedEntryByTransactionId("auth-card-1")).thenReturn(Optional.empty());
        when(persistencePort.existsJournalEntryByReference("evt-card-1")).thenReturn(false);

        consumer.onCardAuthorized(envelope, "card-99", acknowledgment);

        verify(ledgerService).recordTransactionPosting(argThat((TransactionEventMessage msg) ->
                "auth-card-1".equals(msg.getTransactionId())
                        && "CARD_PAYMENT".equals(msg.getType())
                        && "CARD-card-99".equals(msg.getSourceWalletId())
                        && msg.getAmount().compareTo(BigDecimal.valueOf(250000)) == 0));
        verify(acknowledgment).acknowledge();
    }

    @Test
    void skipsDeclinedCardAuthorization() {
        KafkaLedgerEventTranslator translator = new KafkaLedgerEventTranslator();
        KafkaEventEnvelope envelope = new KafkaEventEnvelope();
        envelope.setEventId("evt-card-dec");
        envelope.setPayload(Map.of(
                "authorizationId", "auth-dec-1",
                "cardId", "card-99",
                "amountVnd", "250000",
                "approved", false
        ));

        assertNull(translator.fromCardAuthorized(envelope, "card-99"));
        assertEquals("evt-card-dec", envelope.getEventId());
    }
}
