package com.fintech.payment.contract;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.payment.controller.CardController;
import com.fintech.payment.domain.entity.Card;
import com.fintech.payment.exception.GlobalExceptionHandler;
import com.fintech.payment.repository.CardRepository;
import com.fintech.payment.service.CardService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class CardControllerGoldenContractTest {

    private final ObjectMapper objectMapper = new ObjectMapper();
    private MockMvc mockMvc;
    private Map<String, Card> cardStore;

    @BeforeEach
    void setUp() {
        cardStore = new ConcurrentHashMap<>();
        CardRepository repo = mock(CardRepository.class);

        when(repo.findByUserId(anyString())).thenAnswer(inv -> {
            String uid = inv.getArgument(0);
            return cardStore.values().stream()
                    .filter(c -> uid.equals(c.getUserId()))
                    .toList();
        });
        when(repo.findByIdAndUserId(anyString(), anyString())).thenAnswer(inv -> {
            String id = inv.getArgument(0);
            String uid = inv.getArgument(1);
            Card c = cardStore.get(id);
            return (c != null && uid.equals(c.getUserId())) ? Optional.of(c) : Optional.empty();
        });
        when(repo.save(any(Card.class))).thenAnswer(inv -> {
            Card c = inv.getArgument(0);
            if (c.getId() == null) {
                c.setId(UUID.randomUUID().toString());
            }
            cardStore.put(c.getId(), c);
            return c;
        });
        when(repo.saveAll(anyList())).thenAnswer(inv -> {
            @SuppressWarnings("unchecked")
            List<Card> list = (List<Card>) inv.getArgument(0);
            for (Card c : list) {
                if (c.getId() == null) {
                    c.setId(UUID.randomUUID().toString());
                }
                cardStore.put(c.getId(), c);
            }
            return list;
        });

        CardService cardService = new CardService(repo);
        mockMvc = MockMvcBuilders.standaloneSetup(new CardController(cardService))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("Characterization: CardController & CardService match golden JSON contract")
    void matchesCardGoldenContract() throws Exception {
        JsonNode golden = readContractsJson("golden/cards/cards_api_golden.v1.json");
        JsonNode endpoints = golden.get("endpoints");

        // 1. GET /api/v1/cards starter pack
        JsonNode getSpec = endpoints.get(0);
        MvcResult getRes = mockMvc.perform(get(getSpec.get("path").asText())
                        .header("X-User-Id", getSpec.at("/headers/X-User-Id").asText())
                        .header("X-User-Name", getSpec.at("/headers/X-User-Name").asText()))
                .andExpect(status().is(getSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode getJson = objectMapper.readTree(getRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertEnvelopeMatches(getJson, getSpec.get("expectedEnvelope"));
        assertThat(getJson.get("data")).hasSize(3);
        List<String> actualTypes = new ArrayList<>();
        for (JsonNode cardNode : getJson.get("data")) {
            actualTypes.add(cardNode.get("type").asText());
            for (JsonNode field : getSpec.get("requiredCardFields")) {
                assertThat(cardNode.has(field.asText()))
                        .as("Missing field %s on CardDto", field.asText())
                        .isTrue();
            }
        }
        assertThat(actualTypes).containsExactlyInAnyOrder("credit", "debit", "virtual");

        // 2. POST /api/v1/cards/issue
        JsonNode issueSpec = endpoints.get(1);
        MvcResult issueRes = mockMvc.perform(post(issueSpec.get("path").asText())
                        .header("X-User-Id", issueSpec.at("/headers/X-User-Id").asText())
                        .header("X-User-Name", issueSpec.at("/headers/X-User-Name").asText())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(issueSpec.get("requestBody"))))
                .andExpect(status().is(issueSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode issueJson = objectMapper.readTree(issueRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertEnvelopeMatches(issueJson, issueSpec.get("expectedEnvelope"));
        assertSubsetMatches(issueJson.get("data"), issueSpec.get("expectedDataSubset"));
        String issuedId = issueJson.at("/data/id").asText();
        assertThat(CardService.isValidLuhn(issueJson.at("/data/number").asText())).isTrue();

        // 3. PATCH /api/v1/cards/{id}/status
        JsonNode statusSpec = endpoints.get(2);
        String statusPath = statusSpec.get("path").asText().replace("{id}", issuedId);
        MvcResult statusRes = mockMvc.perform(patch(statusPath)
                        .header("X-User-Id", statusSpec.at("/headers/X-User-Id").asText())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(statusSpec.get("requestBody"))))
                .andExpect(status().is(statusSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode statusJson = objectMapper.readTree(statusRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertEnvelopeMatches(statusJson, statusSpec.get("expectedEnvelope"));
        assertSubsetMatches(statusJson.get("data"), statusSpec.get("expectedDataSubset"));

        // 4. PUT /api/v1/cards/{id}/settings
        JsonNode settingsSpec = endpoints.get(3);
        String settingsPath = settingsSpec.get("path").asText().replace("{id}", issuedId);
        MvcResult settingsRes = mockMvc.perform(put(settingsPath)
                        .header("X-User-Id", settingsSpec.at("/headers/X-User-Id").asText())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(settingsSpec.get("requestBody"))))
                .andExpect(status().is(settingsSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode settingsJson = objectMapper.readTree(settingsRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertEnvelopeMatches(settingsJson, settingsSpec.get("expectedEnvelope"));
        assertSubsetMatches(settingsJson.get("data"), settingsSpec.get("expectedDataSubset"));
    }

    @Test
    @DisplayName("Shared Vectors: Luhn and masking match contracts/testdata/card")
    void matchesSharedCardLuhnVectors() throws Exception {
        JsonNode vectors = readContractsJson("testdata/card/iso8583_and_luhn_vectors.v1.json");
        for (JsonNode v : vectors.get("luhnVectors")) {
            String pan = v.get("pan").asText();
            boolean expectedValid = v.get("valid").asBoolean();
            assertThat(CardService.isValidLuhn(pan))
                    .as("Luhn check for %s", pan)
                    .isEqualTo(expectedValid);
            if (expectedValid && v.has("masked")) {
                assertThat(CardService.maskCardNumber(pan)).isEqualTo(v.get("masked").asText());
            }
        }
    }

    private static void assertEnvelopeMatches(JsonNode actual, JsonNode expected) {
        expected.fields().forEachRemaining(e -> {
            if (e.getValue().isNull()) {
                assertThat(actual.get(e.getKey()).isNull()).isTrue();
            } else if (e.getValue().isBoolean()) {
                assertThat(actual.get(e.getKey()).asBoolean()).isEqualTo(e.getValue().asBoolean());
            } else {
                assertThat(actual.get(e.getKey()).asText()).isEqualTo(e.getValue().asText());
            }
        });
    }

    private static void assertSubsetMatches(JsonNode actual, JsonNode expected) {
        expected.fields().forEachRemaining(e -> {
            JsonNode val = e.getValue();
            JsonNode act = actual.get(e.getKey());
            if (val.isNumber()) {
                assertThat(act.decimalValue()).isEqualByComparingTo(val.decimalValue());
            } else if (val.isBoolean()) {
                assertThat(act.asBoolean()).isEqualTo(val.asBoolean());
            } else {
                assertThat(act.asText()).isEqualTo(val.asText());
            }
        });
    }

    private JsonNode readContractsJson(String relativePath) throws Exception {
        Path cur = Path.of("").toAbsolutePath();
        while (cur != null && !Files.isDirectory(cur.resolve("contracts"))) {
            cur = cur.getParent();
        }
        assertThat(cur).as("Could not locate contracts/ directory").isNotNull();
        return objectMapper.readTree(Files.readString(cur.resolve("contracts").resolve(relativePath)));
    }
}
