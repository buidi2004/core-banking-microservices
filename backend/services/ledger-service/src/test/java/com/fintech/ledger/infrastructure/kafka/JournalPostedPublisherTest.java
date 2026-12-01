package com.fintech.ledger.infrastructure.kafka;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ledger.application.dto.TransactionEventMessage;
import com.fintech.ledger.application.kafka.KafkaTopicConstants;
import com.fintech.ledger.application.port.JournalPostedPublisherPort;
import com.fintech.ledger.application.port.LedgerPersistencePort;
import com.fintech.ledger.application.service.LedgerService;
import com.fintech.ledger.domain.model.AccountType;
import com.fintech.ledger.domain.model.JournalEntry;
import com.fintech.ledger.domain.model.JournalEntryStatus;
import com.fintech.ledger.domain.model.LedgerAccount;
import com.fintech.ledger.domain.model.LedgerPosting;
import com.fintech.ledger.domain.model.PostingSide;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.kafka.core.KafkaOperations;

import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class JournalPostedPublisherTest {

    private final ObjectMapper objectMapper = new ObjectMapper();

    @Test
    @SuppressWarnings({"rawtypes", "unchecked"})
    void publisherBuildsEnvelopeMatchingContractSchema() throws Exception {
        KafkaOperations kafkaOperations = mock(KafkaOperations.class);
        ObjectProvider<KafkaOperations> provider = mock(ObjectProvider.class);
        when(provider.getIfAvailable()).thenReturn(kafkaOperations);

        KafkaJournalPostedPublisher publisher = new KafkaJournalPostedPublisher(provider);

        JournalEntry entry = JournalEntry.createOriginal(
                "tx-contract-1",
                "Automatic DEPOSIT posting",
                "evt-ref-1",
                List.of(
                        new LedgerPosting(null, null, "acc-bank", PostingSide.DEBIT, new BigDecimal("250000"), "VND"),
                        new LedgerPosting(null, null, "acc-wallet", PostingSide.CREDIT, new BigDecimal("250000"), "VND")
                )
        );

        publisher.publishJournalPosted(entry, "trace-123");

        ArgumentCaptor<Object> envelopeCaptor = ArgumentCaptor.forClass(Object.class);
        verify(kafkaOperations).send(
                eq(KafkaTopicConstants.TOPIC_LEDGER_JOURNAL_POSTED),
                eq("tx-contract-1"),
                envelopeCaptor.capture()
        );

        JsonNode json = objectMapper.readTree(objectMapper.writeValueAsString(envelopeCaptor.getValue()));
        assertThat(UUID.fromString(json.get("eventId").asText())).isNotNull();
        assertThat(json.get("traceId").asText()).isEqualTo("trace-123");
        assertThat(json.get("producerService").asText()).isEqualTo("ledger-service");
        assertThat(json.get("topic").asText()).isEqualTo("banking.ledger.journal-posted.v1");
        assertThat(json.get("timestamp").asText()).contains("T");

        JsonNode schema = readEventSchema();
        JsonNode requiredPayloadFields = schema.at("/allOf/1/properties/payload/required");
        JsonNode payload = json.get("payload");
        for (JsonNode req : requiredPayloadFields) {
            assertThat(payload.has(req.asText()))
                    .as("Payload missing contract-required field %s", req.asText())
                    .isTrue();
            assertThat(payload.get(req.asText()).isNull()).isFalse();
        }
        assertThat(payload.get("status").asText()).isEqualTo("POSTED");
        assertThat(payload.get("totalAmount").decimalValue()).isEqualByComparingTo("250000");
        assertThat(payload.get("postings")).hasSize(2);
    }

    @Test
    void ledgerServicePublishesOnNewPostingAndSkipsOnDuplicate() {
        LedgerPersistencePort persistencePort = mock(LedgerPersistencePort.class);
        JournalPostedPublisherPort publisher = mock(JournalPostedPublisherPort.class);
        LedgerService service = new LedgerService(persistencePort, null, null, publisher);

        LedgerAccount bank = LedgerAccount.bankSettlement("VND");
        LedgerAccount wallet = LedgerAccount.create("W1", "CUSTOMER_DEPOSITS:w1", AccountType.LIABILITY, "VND");
        when(persistencePort.findAccountByCode("BANK_SETTLEMENT")).thenReturn(Optional.of(bank));
        when(persistencePort.findAccountByName("CUSTOMER_DEPOSITS:w1")).thenReturn(Optional.of(wallet));
        when(persistencePort.saveJournalEntry(any())).thenAnswer(inv -> inv.getArgument(0));

        TransactionEventMessage evt = new TransactionEventMessage();
        evt.setEventId("evt-pub-1");
        evt.setTransactionId("tx-pub-1");
        evt.setType("DEPOSIT");
        evt.setStatus("COMPLETED");
        evt.setTargetWalletId("w1");
        evt.setAmount(new BigDecimal("100000"));
        evt.setCurrency("VND");

        when(persistencePort.existsJournalEntryByReference("evt-pub-1")).thenReturn(false);
        JournalEntry saved = service.recordTransactionPosting(evt);
        assertThat(saved).isNotNull();
        assertThat(saved.getStatus()).isEqualTo(JournalEntryStatus.POSTED);
        verify(publisher).publishJournalPosted(eq(saved), eq("evt-pub-1"));

        // Duplicate event must not publish again
        when(persistencePort.existsJournalEntryByReference("evt-pub-1")).thenReturn(true);
        JournalEntry dup = service.recordTransactionPosting(evt);
        assertThat(dup).isNull();
        verify(publisher, never()).publishJournalPosted(eq(null), any());
    }

    private JsonNode readEventSchema() throws Exception {
        Path cur = Path.of("").toAbsolutePath();
        while (cur != null && !Files.isDirectory(cur.resolve("contracts"))) {
            cur = cur.getParent();
        }
        assertThat(cur).isNotNull();
        return objectMapper.readTree(Files.readString(
                cur.resolve("contracts/events/ledger.journal-posted.v1.schema.json")));
    }
}
