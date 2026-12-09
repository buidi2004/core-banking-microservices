package com.senhong.bank.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.math.BigDecimal

class MoneyFormatterAndErrorMapperTest {

    @Test
    fun formatVnd_usesVietnameseGroupingAndBigDecimal() {
        assertEquals("1.250.000 đ", MoneyFormatter.formatVnd(BigDecimal("1250000")))
        assertEquals("+500.000 đ", MoneyFormatter.formatSignedVnd(BigDecimal("500000"), isCredit = true))
        assertEquals("-25.000 đ", MoneyFormatter.formatSignedVnd(BigDecimal("25000"), isCredit = false))
    }

    @Test
    fun errorMapper_mapsBankingErrorCodesToVietnamese() {
        assertTrue(
            BackendErrorMapper.toUserMessage(rawMessage = null, errorCode = "INVALID_PIN")
                .contains("Mã PIN"),
        )
        assertTrue(
            BackendErrorMapper.toUserMessage(rawMessage = "ACCOUNT_LOCKED")
                .contains("tạm khóa"),
        )
        assertTrue(
            BackendErrorMapper.toUserMessage(rawMessage = null, isNetworkError = true)
                .contains("Không thể kết nối"),
        )
    }
}
