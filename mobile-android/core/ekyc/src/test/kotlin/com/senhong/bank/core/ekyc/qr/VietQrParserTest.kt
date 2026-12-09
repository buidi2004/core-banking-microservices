package com.senhong.bank.core.ekyc.qr

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.math.BigDecimal

class VietQrParserTest {

    @Test
    fun parse_extractsVietQrBankAccountAmountAndNote() {
        // Minimal valid EMVCo VietQR TLV payload:
        // 00=01, 38=(00=A000000727, 01=(00=970436, 01=190368689999)), 54=250000, 62=(08=Tra tien ca phe)
        val benOrg = "0006970436" + "0112190368689999"
        val tag38 = "0010A000000727" + "01${benOrg.length}$benOrg"
        val tag62 = "0815Tra tien ca phe"
        val payload = "000201" + "38${tag38.length}$tag38" + "5406250000" + "62${tag62.length}$tag62" + "6304ABCD"

        val parsed = VietQrParser.parse(payload)
        assertNotNull(parsed)
        assertTrue(parsed!!.isVietQr)
        assertEquals("970436", parsed.bankBin)
        assertEquals("190368689999", parsed.recipientIdentifier)
        assertEquals(BigDecimal("250000"), parsed.amount)
        assertEquals("Tra tien ca phe", parsed.note)
    }

    @Test
    fun parse_handlesSenHongPhoneAndUuidQr() {
        val phoneQr = VietQrParser.parse("0987654321")
        assertNotNull(phoneQr)
        assertFalse(phoneQr!!.isVietQr)
        assertEquals("0987654321", phoneQr.recipientIdentifier)

        val uuidQr = VietQrParser.parse("550e8400-e29b-41d4-a716-446655440000")
        assertNotNull(uuidQr)
        assertEquals("550e8400-e29b-41d4-a716-446655440000", uuidQr!!.recipientIdentifier)

        assertNull(VietQrParser.parse("random-non-payment-text"))
    }
}
