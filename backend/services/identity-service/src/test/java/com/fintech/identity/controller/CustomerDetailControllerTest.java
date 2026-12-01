package com.fintech.identity.controller;

import com.fintech.identity.dto.CustomerDetailResponse;
import com.fintech.identity.service.CustomerDetailService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;

import static org.hamcrest.Matchers.is;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(CustomerDetailController.class)
@AutoConfigureMockMvc(addFilters = false)
class CustomerDetailControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @MockBean
    private CustomerDetailService customerDetailService;

    private CustomerDetailResponse mockDetail() {
        return CustomerDetailResponse.builder()
                .userId("user-001")
                .phoneNumber("0901234567")
                .fullName("Nguyen Van A")
                .email("nguyenvana@example.com")
                .role("ROLE_USER")
                .status("ACTIVE")
                .kycTier("VERIFIED_BIOMETRIC")
                .identityCardNumber("079099000123")
                .dateOfBirth(LocalDate.of(1985, 5, 20))
                .address("123 Nguyen Hue, Q1, TP.HCM")
                .gender("Nam")
                .walletId("wallet-001")
                .accountNumber("1234567890")
                .balance(new BigDecimal("10000000"))
                .overdraftLimit(new BigDecimal("5000000"))
                .branchName("Chi nhánh Quận 1")
                .createdAt(Instant.parse("2026-01-15T08:00:00Z"))
                .updatedAt(Instant.parse("2026-11-27T14:30:00Z"))
                .build();
    }

    @Test
    void shouldReturnCustomerDetail_whenManagerAccessesAnyCustomer() throws Exception {
        CustomerDetailResponse detail = mockDetail();
        when(customerDetailService.getCustomerDetail("staff-mgr-1", "ROLE_MANAGER", "user-001"))
                .thenReturn(detail);

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-001")
                        .header("X-User-Id", "staff-mgr-1")
                        .header("X-User-Role", "ROLE_MANAGER"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success", is(true)))
                .andExpect(jsonPath("$.data.userId", is("user-001")))
                .andExpect(jsonPath("$.data.fullName", is("Nguyen Van A")))
                .andExpect(jsonPath("$.data.phoneNumber", is("0901234567")))
                .andExpect(jsonPath("$.data.email", is("nguyenvana@example.com")))
                .andExpect(jsonPath("$.data.identityCardNumber", is("079099000123")))
                .andExpect(jsonPath("$.data.balance", is(10000000)));

        verify(customerDetailService).getCustomerDetail("staff-mgr-1", "ROLE_MANAGER", "user-001");
    }

    @Test
    void shouldReturnCustomerDetail_whenTellerAccessesSameBranchCustomer() throws Exception {
        CustomerDetailResponse detail = mockDetail();
        when(customerDetailService.getCustomerDetail("staff-teller-1", "ROLE_TELLER", "user-001"))
                .thenReturn(detail);

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-001")
                        .header("X-User-Id", "staff-teller-1")
                        .header("X-User-Role", "ROLE_TELLER"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success", is(true)))
                .andExpect(jsonPath("$.data.fullName", is("Nguyen Van A")));

        verify(customerDetailService).getCustomerDetail("staff-teller-1", "ROLE_TELLER", "user-001");
    }

    @Test
    void shouldReturn403_whenTellerAccessesDifferentBranchCustomer() throws Exception {
        when(customerDetailService.getCustomerDetail("staff-teller-1", "ROLE_TELLER", "user-999"))
                .thenThrow(new SecurityException("Nhân viên Teller chỉ được xem chi tiết khách hàng cùng chi nhánh (BR_Q1)"));

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-999")
                        .header("X-User-Id", "staff-teller-1")
                        .header("X-User-Role", "ROLE_TELLER"))
                .andExpect(status().isForbidden());
    }

    @Test
    void shouldReturn401_whenMissingXUserIdHeader() throws Exception {
        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-001")
                        .header("X-User-Role", "ROLE_MANAGER"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void shouldReturn404_whenCustomerNotFound() throws Exception {
        when(customerDetailService.getCustomerDetail(anyString(), anyString(), anyString()))
                .thenThrow(new IllegalArgumentException("Không tìm thấy khách hàng với ID: user-unknown"));

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-unknown")
                        .header("X-User-Id", "staff-mgr-1")
                        .header("X-User-Role", "ROLE_MANAGER"))
                .andExpect(status().isNotFound());
    }

    @Test
    void shouldMaskIdentityCard_whenTellerViewsCustomer() throws Exception {
        CustomerDetailResponse detail = CustomerDetailResponse.builder()
                .userId("user-001")
                .fullName("Nguyen Van A")
                .identityCardNumber("****0123")
                .balance(new BigDecimal("10000000"))
                .build();
        when(customerDetailService.getCustomerDetail("staff-teller-1", "ROLE_TELLER", "user-001"))
                .thenReturn(detail);

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-001")
                        .header("X-User-Id", "staff-teller-1")
                        .header("X-User-Role", "ROLE_TELLER"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.identityCardNumber", is("****0123")));
    }

    @Test
    void shouldReturn403_whenUnauthorizedRoleAccesses() throws Exception {
        when(customerDetailService.getCustomerDetail("staff-user-1", "ROLE_USER", "user-001"))
                .thenThrow(new SecurityException("Vai trò ROLE_USER không được phép xem chi tiết khách hàng"));

        mockMvc.perform(get("/api/v1/customers/{userId}/detail", "user-001")
                        .header("X-User-Id", "staff-user-1")
                        .header("X-User-Role", "ROLE_USER"))
                .andExpect(status().isForbidden());
    }

    @Test
    void shouldCreateCustomer_whenStaffSubmitsValidPayload() throws Exception {
        CustomerDetailResponse created = mockDetail();
        when(customerDetailService.createCustomer(eq("staff-teller-1"), eq("ROLE_TELLER"), eq("BR_Q1"), any()))
                .thenReturn(created);

        String body = """
                {
                  "fullName": "Nguyen Van A",
                  "phoneNumber": "0901234567",
                  "email": "nguyenvana@example.com",
                  "password": "Password123!"
                }
                """;

        mockMvc.perform(post("/api/v1/customers")
                        .header("X-User-Id", "staff-teller-1")
                        .header("X-User-Role", "ROLE_TELLER")
                        .header("X-Branch-Id", "BR_Q1")
                        .contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.success", is(true)))
                .andExpect(jsonPath("$.data.userId", is("user-001")));
    }

    @Test
    void shouldReturn403_whenNonStaffCreatesCustomer() throws Exception {
        when(customerDetailService.createCustomer(anyString(), eq("ROLE_USER"), any(), any()))
                .thenThrow(new SecurityException("Không được phép"));

        String body = """
                {
                  "fullName": "Nguyen Van A",
                  "phoneNumber": "0901234567",
                  "email": "nguyenvana@example.com"
                }
                """;

        mockMvc.perform(post("/api/v1/customers")
                        .header("X-User-Id", "user-001")
                        .header("X-User-Role", "ROLE_USER")
                        .contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isForbidden());
    }
}
