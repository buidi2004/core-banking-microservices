package com.fintech.payment.contract;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.payment.controller.LoanController;
import com.fintech.payment.domain.entity.LoanContract;
import com.fintech.payment.domain.entity.LoanScheduleItem;
import com.fintech.payment.dto.CicDebtReportResponse;
import com.fintech.payment.dto.LoanApplicationRequest;
import com.fintech.payment.dto.LoanApplicationResponse;
import com.fintech.payment.dto.LoanRepaymentResponse;
import com.fintech.payment.dto.LoanScheduleResponse;
import com.fintech.payment.exception.GlobalExceptionHandler;
import com.fintech.payment.grpc.WalletGrpcClient;
import com.fintech.payment.grpc.dto.WalletBalanceResult;
import com.fintech.payment.repository.LoanContractRepository;
import com.fintech.payment.repository.LoanScheduleItemRepository;
import com.fintech.payment.security.PinTokenValidator;
import com.fintech.payment.service.LoanService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.LocalDate;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.doNothing;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class LoanControllerGoldenContractTest {

    private final ObjectMapper objectMapper = new ObjectMapper();
    private MockMvc mockMvc;
    private LoanService loanService;
    private Map<UUID, LoanContract> loanStore;
    private Map<UUID, List<LoanScheduleItem>> scheduleStore;

    @BeforeEach
    void setUp() {
        loanStore = new ConcurrentHashMap<>();
        scheduleStore = new ConcurrentHashMap<>();

        LoanContractRepository loanRepo = mock(LoanContractRepository.class);
        LoanScheduleItemRepository scheduleRepo = mock(LoanScheduleItemRepository.class);
        WalletGrpcClient walletClient = mock(WalletGrpcClient.class);
        PinTokenValidator pinValidator = mock(PinTokenValidator.class);

        doNothing().when(pinValidator).validate(anyString(), anyString());
        doNothing().when(pinValidator).validateOtp(anyString(), anyString());

        when(walletClient.credit(anyString(), anyLong(), anyString(), anyString()))
                .thenReturn(WalletBalanceResult.builder().success(true).balanceAfter(50_000_000L).build());
        when(walletClient.debit(anyString(), anyLong(), anyString(), anyString()))
                .thenReturn(WalletBalanceResult.builder().success(true).balanceAfter(10_000_000L).build());

        when(loanRepo.save(any(LoanContract.class))).thenAnswer(inv -> {
            LoanContract lc = inv.getArgument(0);
            if (lc.getId() == null) lc.setId(UUID.randomUUID());
            loanStore.put(lc.getId(), lc);
            return lc;
        });
        when(loanRepo.findById(any(UUID.class))).thenAnswer(inv ->
                Optional.ofNullable(loanStore.get((UUID) inv.getArgument(0))));
        when(loanRepo.findByIdAndUserId(any(UUID.class), anyString())).thenAnswer(inv -> {
            UUID id = inv.getArgument(0);
            String uid = inv.getArgument(1);
            LoanContract lc = loanStore.get(id);
            return (lc != null && uid.equals(lc.getUserId())) ? Optional.of(lc) : Optional.empty();
        });
        when(loanRepo.findAll()).thenAnswer(inv -> new ArrayList<>(loanStore.values()));

        when(scheduleRepo.saveAll(anyList())).thenAnswer(inv -> {
            @SuppressWarnings("unchecked")
            List<LoanScheduleItem> items = (List<LoanScheduleItem>) inv.getArgument(0);
            if (!items.isEmpty()) {
                UUID contractId = items.get(0).getLoanContractId();
                List<LoanScheduleItem> existing = scheduleStore.computeIfAbsent(contractId, k -> new ArrayList<>());
                for (LoanScheduleItem item : items) {
                    if (item.getId() == null) item.setId(UUID.randomUUID());
                    existing.removeIf(e -> Objects.equals(e.getTermNumber(), item.getTermNumber()));
                    existing.add(item);
                }
                existing.sort(Comparator.comparingInt(LoanScheduleItem::getTermNumber));
            }
            return items;
        });
        when(scheduleRepo.findByLoanContractIdOrderByTermNumberAsc(any(UUID.class))).thenAnswer(inv ->
                new ArrayList<>(scheduleStore.getOrDefault((UUID) inv.getArgument(0), List.of())));
        when(scheduleRepo.findByLoanContractIdAndTermNumber(any(UUID.class), anyInt())).thenAnswer(inv -> {
            UUID contractId = inv.getArgument(0);
            int term = inv.getArgument(1);
            return scheduleStore.getOrDefault(contractId, List.of()).stream()
                    .filter(i -> i.getTermNumber() == term)
                    .findFirst();
        });
        when(scheduleRepo.save(any(LoanScheduleItem.class))).thenAnswer(inv -> inv.getArgument(0));

        loanService = new LoanService(loanRepo, scheduleRepo, walletClient, pinValidator);
        mockMvc = MockMvcBuilders.standaloneSetup(new LoanController(loanService))
                .setControllerAdvice(new GlobalExceptionHandler())
                .build();
    }

    @Test
    @DisplayName("Characterization: LoanController & LoanService match golden JSON contract")
    void matchesLoanGoldenContract() throws Exception {
        JsonNode golden = readContractsJson("golden/loans/loans_api_golden.v1.json");
        JsonNode endpoints = golden.get("endpoints");

        // 1. GET /api/v1/loans/products
        JsonNode prodSpec = endpoints.get(0);
        MvcResult prodRes = mockMvc.perform(get(prodSpec.get("path").asText()))
                .andExpect(status().is(prodSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode prodJson = objectMapper.readTree(prodRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(prodJson.at("/success").asBoolean()).isTrue();
        assertThat(prodJson.at("/message").asText()).isEqualTo(prodSpec.at("/expectedEnvelope/message").asText());
        assertThat(prodJson.get("data")).hasSize(prodSpec.get("expectedProducts").size());
        for (int i = 0; i < prodSpec.get("expectedProducts").size(); i++) {
            assertSubsetMatches(prodJson.get("data").get(i), prodSpec.get("expectedProducts").get(i));
        }

        // 2. POST /api/v1/loans/apply
        JsonNode applySpec = endpoints.get(1);
        MvcResult applyRes = mockMvc.perform(post(applySpec.get("path").asText())
                        .header("X-User-Id", applySpec.at("/headers/X-User-Id").asText())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(applySpec.get("requestBody"))))
                .andExpect(status().is(applySpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode applyJson = objectMapper.readTree(applyRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(applyJson.at("/success").asBoolean()).isTrue();
        assertSubsetMatches(applyJson.get("data"), applySpec.get("expectedDataSubset"));
        String loanId = applyJson.at("/data/id").asText();

        // 3. POST /api/v1/loans/{id}/approve with unauthorized role -> 403 FORBIDDEN
        JsonNode unauthSpec = endpoints.get(2);
        String approvePath = unauthSpec.get("path").asText().replace("{id}", loanId);
        MvcResult unauthRes = mockMvc.perform(post(approvePath)
                        .header("X-User-Id", unauthSpec.at("/headers/X-User-Id").asText())
                        .header("X-User-Roles", unauthSpec.at("/headers/X-User-Roles").asText()))
                .andExpect(status().is(unauthSpec.get("expectedStatus").asInt()))
                .andReturn();
        JsonNode unauthJson = objectMapper.readTree(unauthRes.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(unauthJson.at("/success").asBoolean()).isFalse();
        assertThat(unauthJson.at("/errorCode").asText()).isEqualTo(unauthSpec.at("/expectedEnvelope/errorCode").asText());
    }

    @Test
    @DisplayName("Shared Vectors: Amortization, early settlement, and CIC 5-group boundaries")
    void matchesSharedLendingVectors() throws Exception {
        JsonNode vectors = readContractsJson("testdata/lending/amortization_and_cic_vectors.v1.json");

        // Amortization vectors matching LoanService reducing-balance schedule
        for (JsonNode c : vectors.get("amortizationCases")) {
            if (!"14.4".equals(c.get("annualInterestRatePercent").asText())) {
                // Note: current Java LoanService.applyLoan uses fixed 14.4% rate; rate-aware products are tested in C#
                continue;
            }
            LoanApplicationRequest req = LoanApplicationRequest.builder()
                    .walletId("w-vec")
                    .productType("VAY_TIEU_DUNG_NHANH")
                    .amount(c.get("principalVnd").decimalValue())
                    .termMonths(c.get("termMonths").asInt())
                    .pinToken("pin-ok")
                    .build();
            LoanApplicationResponse applied = loanService.applyLoan("u-vec", req);
            assertThat(applied.getTotalInterest()).isEqualByComparingTo(c.get("expectedTotalInterestVnd").decimalValue());
            assertThat(applied.getTotalRepayment()).isEqualByComparingTo(c.get("expectedTotalRepaymentVnd").decimalValue());
            assertThat(applied.getMonthlyPayment()).isEqualByComparingTo(c.get("expectedFirstMonthlyPaymentVnd").decimalValue());

            loanService.approveLoan(applied.getId(), "teller1", "ROLE_TELLER");
            LoanScheduleResponse schedule = loanService.getLoanSchedule(applied.getId(), "u-vec");
            assertThat(schedule.getSchedule()).hasSize(c.get("schedule").size());
            for (int i = 0; i < c.get("schedule").size(); i++) {
                JsonNode exp = c.get("schedule").get(i);
                LoanScheduleResponse.ScheduleItemDto act = schedule.getSchedule().get(i);
                assertThat(act.getTermNumber()).isEqualTo(exp.get("termNumber").asInt());
                assertThat(act.getPrincipalAmount()).isEqualByComparingTo(exp.get("principalVnd").decimalValue());
                assertThat(act.getInterestAmount()).isEqualByComparingTo(exp.get("interestVnd").decimalValue());
                assertThat(act.getTotalAmount()).isEqualByComparingTo(exp.get("totalVnd").decimalValue());
                assertThat(act.getRemainingBalance()).isEqualByComparingTo(exp.get("remainingBalanceVnd").decimalValue());
            }

            if ("LOAN-AMORT-15M-6M".equals(c.get("id").asText())) {
                // Verify early settlement after paying term 1 (remaining = 12,500,000 -> penalty 125,000 -> total 12,625,000)
                var repayReq = com.fintech.payment.dto.LoanRepaymentRequest.builder()
                        .termNumber(1).pinToken("pin-ok").build();
                loanService.repayTerm(applied.getId(), "u-vec", repayReq);
                LoanRepaymentResponse settled = loanService.settleLoanEarly(applied.getId(), "u-vec", "pin-ok");
                JsonNode settleVec = vectors.get("earlySettlementCases").get(0);
                assertThat(settled.getPaidAmount()).isEqualByComparingTo(settleVec.get("expectedTotalSettleVnd").decimalValue());
                assertThat(settled.getStatus()).isEqualTo("SETTLED");
            }
        }

        // CIC classification boundary vectors
        loanStore.clear();
        scheduleStore.clear();
        LocalDate today = LocalDate.now();
        List<UUID> orderedIds = new ArrayList<>();
        for (JsonNode cic : vectors.get("cicClassificationCases")) {
            UUID id = UUID.randomUUID();
            orderedIds.add(id);
            BigDecimal rem = cic.get("remainingPrincipalVnd").decimalValue();
            LoanContract lc = LoanContract.builder()
                    .id(id)
                    .userId("u-cic")
                    .walletId("w-cic")
                    .contractNumber("LN-CIC-" + cic.get("overdueDays").asInt())
                    .productType("VAY_TIEU_DUNG_NHANH")
                    .productName("Vay Tiêu Dùng Sen Hồng")
                    .principalAmount(rem)
                    .annualInterestRate(new BigDecimal("14.4"))
                    .termMonths(6)
                    .totalInterest(BigDecimal.ZERO)
                    .totalRepayment(rem)
                    .remainingPrincipal(rem)
                    .monthlyPayment(rem)
                    .status("DISBURSED")
                    .build();
            loanStore.put(id, lc);
            int overdueDays = cic.get("overdueDays").asInt();
            LoanScheduleItem due = LoanScheduleItem.builder()
                    .id(UUID.randomUUID())
                    .loanContractId(id)
                    .termNumber(1)
                    .dueDate(today.minusDays(overdueDays))
                    .principalAmount(rem)
                    .interestAmount(BigDecimal.ZERO)
                    .totalAmount(rem)
                    .remainingBalance(BigDecimal.ZERO)
                    .status("DUE")
                    .build();
            scheduleStore.put(id, List.of(due));
        }

        CicDebtReportResponse report = loanService.classifyCicDebtGroups();
        assertThat(report.getTotalLoans()).isEqualTo(vectors.get("cicClassificationCases").size());
        for (int i = 0; i < vectors.get("cicClassificationCases").size(); i++) {
            JsonNode expected = vectors.get("cicClassificationCases").get(i);
            LoanContract updated = loanStore.get(orderedIds.get(i));
            assertThat(updated.getCicGroup())
                    .as("CIC group for overdueDays=%d", expected.get("overdueDays").asInt())
                    .isEqualTo(expected.get("expectedGroup").asInt());
            assertThat(updated.getRiskProvisionAmount())
                    .isEqualByComparingTo(expected.get("expectedProvisionVnd").asText());
        }
    }

    private static void assertSubsetMatches(JsonNode actual, JsonNode expected) {
        expected.fields().forEachRemaining(e -> {
            JsonNode val = e.getValue();
            JsonNode act = actual.get(e.getKey());
            if (val.isArray()) {
                assertThat(act).isEqualTo(val);
            } else if (val.isNumber()) {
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
