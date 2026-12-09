package com.senhong.bank.nativeapp.feature.transfer

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.math.BigDecimal

class SmartTransferParserTest {

    @Test
    fun parse_naturalLanguageVnMessage_extractsPhoneAmountBankAndNote() {
        val parsed = SmartTransferParser.parse(
            "Chuyển tiền cho 0912345678 Vietcombank số tiền 1.5 triệu nội dung: Tiền ăn trưa",
        )
        assertTrue(parsed.hasTransferInfo)
        assertEquals("0912345678", parsed.accountNumber)
        assertEquals("Vietcombank", parsed.bankName)
        assertEquals("970436", parsed.bankBin)
        assertEquals(BigDecimal.valueOf(1_500_000L), parsed.amount)
        assertEquals("Tiền ăn trưa", parsed.note)
    }

    @Test
    fun parse_senhongDeepLink_extractsFields() {
        val parsed = SmartTransferParser.parse(
            "senhong://transfer?to=0987654321&amount=250000&note=Cafe",
        )
        assertTrue(parsed.hasTransferInfo)
        assertEquals("0987654321", parsed.accountNumber)
        assertEquals(BigDecimal("250000"), parsed.amount)
        assertEquals("Cafe", parsed.note)
    }

    @Test
    fun parse_emptyInput_returnsHasTransferInfoFalse() {
        val parsed = SmartTransferParser.parse("   ")
        assertFalse(parsed.hasTransferInfo)
    }

    @Test
    fun toVietnameseWords_formatsCommonAmountsCorrectly() {
        assertEquals("", toVietnameseWords(BigDecimal.ZERO))
        assertEquals("Một trăm nghìn đồng", toVietnameseWords(BigDecimal("100000")))
        assertEquals("Một triệu năm trăm nghìn đồng", toVietnameseWords(BigDecimal("1500000")))
        assertEquals("Mười triệu đồng", toVietnameseWords(BigDecimal("10000000")))
    }
}
