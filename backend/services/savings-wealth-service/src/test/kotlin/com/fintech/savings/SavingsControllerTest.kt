package com.fintech.savings

import com.fintech.savings.application.SavingsApplicationService
import com.fintech.savings.domain.SavingsAccountResponse
import com.fintech.savings.domain.SettleSavingsResponse
import com.fintech.savings.presentation.GlobalExceptionHandler
import com.fintech.savings.presentation.SavingsController
import org.junit.jupiter.api.Test
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.whenever
import org.springframework.http.MediaType
import org.springframework.test.web.servlet.MockMvc
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get
import org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post
import org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath
import org.springframework.test.web.servlet.result.MockMvcResultMatchers.status
import org.springframework.test.web.servlet.setup.MockMvcBuilders
import java.math.BigDecimal

class SavingsControllerTest {

    private val service: SavingsApplicationService = mock()
    private val mockMvc: MockMvc = MockMvcBuilders
        .standaloneSetup(SavingsController(service))
        .setControllerAdvice(GlobalExceptionHandler())
        .build()

    @Test
    fun `admin accounts returns 403 for ROLE_USER and 200 for ROLE_TELLER`() {
        whenever(service.getAllSavingsAccounts()).thenReturn(emptyList())

        mockMvc.perform(
            get("/api/v1/savings/admin/accounts")
                .header("X-User-Role", "ROLE_USER")
        ).andExpect(status().isForbidden)

        mockMvc.perform(
            get("/api/v1/savings/admin/accounts")
                .header("X-User-Role", "ROLE_TELLER")
        )
            .andExpect(status().isOk)
            .andExpect(jsonPath("$.success").value(true))
    }

    @Test
    fun `withdraw-partial accepts both mobile amount field and web withdrawAmount field`() {
        whenever(service.withdrawPartial(any())).thenReturn(
            SettleSavingsResponse(
                accountNumber = "TKPL-1",
                earlySettlement = true,
                principalReturned = BigDecimal("1000000"),
                interestEarned = BigDecimal("164"),
                totalPayout = BigDecimal("1000164"),
                creditedToWallet = "w-1",
                message = "OK"
            )
        )

        mockMvc.perform(
            post("/api/v1/savings/accounts/acc-1/withdraw-partial")
                .header("X-User-Id", "u-1")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""{"amount": 1000000}""")
        )
            .andExpect(status().isOk)
            .andExpect(jsonPath("$.data.principalReturned").value(1000000))

        mockMvc.perform(
            post("/api/v1/savings/accounts/acc-1/withdraw-partial")
                .header("X-User-Id", "u-1")
                .contentType(MediaType.APPLICATION_JSON)
                .content("""{"withdrawAmount": 1000000}""")
        )
            .andExpect(status().isOk)
            .andExpect(jsonPath("$.data.principalReturned").value(1000000))
    }
}
