package com.fintech.ledger.application.kafka;

import com.fintech.ledger.application.dto.TransactionEventMessage;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;

class KafkaLedgerEventTranslatorTest {

    private final KafkaLedgerEventTranslator translator = new KafkaLedgerEventTranslator();

    @Test
    void translatesAccountClosureAsSourceWalletDebitEvent() {
        KafkaEventEnvelope envelope = new KafkaEventEnvelope();
        envelope.setEventId("closure-event-1");
        envelope.setTimestamp("2026-11-27T10:00:00Z");
        envelope.setPayload(Map.of(
                "walletId", "wallet-1",
                "previousBalance", "37000000.00",
                "changeAmount", "-37000000.00",
                "newBalance", "0.00",
                "currency", "VND",
                "transactionId", "cbb1b83a-e6bb-3d2a-a1c0-2b2720d3d477",
                "changeType", "ACCOUNT_CLOSURE"));

        TransactionEventMessage event = translator.fromWalletBalanceChanged(envelope);

        assertEquals("ACCOUNT_CLOSURE", event.getType());
        assertEquals("wallet-1", event.getSourceWalletId());
        assertEquals("cbb1b83a-e6bb-3d2a-a1c0-2b2720d3d477", event.getTransactionId());
        assertEquals("closure-event-1", event.getEventId());
        assertEquals("37000000.00", event.getAmount().toPlainString());
    }
}
