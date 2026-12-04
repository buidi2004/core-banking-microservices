package com.fintech.savings

import com.fintech.savings.domain.SavingsCalculator
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import java.math.BigDecimal
import java.time.LocalDate

class SavingsDomainCalculatorTest {

    @Test
    fun `product catalog returns 3 standard products with expected terms and rates`() {
        val products = SavingsCalculator.products()
        assertEquals(3, products.size)
        assertEquals(
            listOf("TIET_KIEM_PHAT_LOC", "TIET_KIEM_TRA_LAI_THANG", "TICH_LUY_GUI_GOP"),
            products.map { it.productType }
        )
        assertEquals(BigDecimal("1000000"), SavingsCalculator.minDepositFor("TIET_KIEM_PHAT_LOC"))
        assertEquals(BigDecimal("5000000"), SavingsCalculator.minDepositFor("TIET_KIEM_TRA_LAI_THANG"))
        assertEquals(BigDecimal("500000"), SavingsCalculator.minDepositFor("TICH_LUY_GUI_GOP"))
        assertEquals(BigDecimal("7.2"), SavingsCalculator.rateForMonths(12))
        assertEquals(BigDecimal("6.0"), SavingsCalculator.rateForMonths(9))
    }

    @Test
    fun `expected interest uses exact BigDecimal formula matching Java SavingsService`() {
        // 20,000,000 * 7.2 / 100 * 12 / 12 = 1,440,000
        val interest = SavingsCalculator.calculateExpectedInterest(
            principal = BigDecimal("20000000"),
            annualRatePercent = BigDecimal("7.2"),
            termMonths = 12
        )
        assertEquals(BigDecimal("1440000"), interest)
    }

    @Test
    fun `early settlement applies SBV 0_2 percent non-term rate over actual days held`() {
        val start = LocalDate.of(2026, 11, 1)
        val today = LocalDate.of(2026, 12, 1) // 30 days
        val maturity = LocalDate.of(2027, 11, 1)

        val result = SavingsCalculator.calculateSettlement(
            principal = BigDecimal("100000000"),
            expectedInterest = BigDecimal("7200000"),
            startDate = start,
            maturityDate = maturity,
            settlementDate = today
        )

        assertTrue(result.earlySettlement)
        // 100,000,000 * 0.2 / 100 * 30 / 365 = 16,438
        assertEquals(BigDecimal("16438"), result.interestEarned)
        assertEquals(BigDecimal("100016438"), result.totalPayout)
    }

    @Test
    fun `on-maturity settlement returns full expected interest`() {
        val start = LocalDate.of(2025, 12, 4)
        val maturity = LocalDate.of(2026, 12, 4)
        val result = SavingsCalculator.calculateSettlement(
            principal = BigDecimal("20000000"),
            expectedInterest = BigDecimal("1440000"),
            startDate = start,
            maturityDate = maturity,
            settlementDate = maturity
        )

        assertFalse(result.earlySettlement)
        assertEquals(BigDecimal("1440000"), result.interestEarned)
        assertEquals(BigDecimal("21440000"), result.totalPayout)
    }

    @Test
    fun `partial withdrawal enforces 500k remaining principal floor per Circular 04-2022`() {
        val start = LocalDate.of(2026, 11, 4)
        val today = LocalDate.of(2026, 12, 4)

        assertThrows(IllegalArgumentException::class.java) {
            SavingsCalculator.calculatePartialWithdraw(
                currentPrincipal = BigDecimal("1000000"),
                withdrawAmount = BigDecimal("600000"),
                annualRatePercent = BigDecimal("7.2"),
                termMonths = 12,
                startDate = start,
                withdrawDate = today
            )
        }

        val partial = SavingsCalculator.calculatePartialWithdraw(
            currentPrincipal = BigDecimal("10000000"),
            withdrawAmount = BigDecimal("4000000"),
            annualRatePercent = BigDecimal("7.2"),
            termMonths = 12,
            startDate = start,
            withdrawDate = today
        )

        assertEquals(BigDecimal("6000000"), partial.remainingPrincipal)
        assertEquals(BigDecimal("432000"), partial.newExpectedInterest)
        assertEquals(BigDecimal("658"), partial.withdrawnInterest) // 4,000,000 * 0.2% * 30 / 365 = 658
        assertEquals(BigDecimal("4000658"), partial.totalPayout)
    }
}
