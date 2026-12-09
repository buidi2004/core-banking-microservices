package com.senhong.bank.core.ekyc.nfc

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class NativeNfcCccdReaderTest {

    @Test
    fun normalizeToYYMMDD_handlesSlashIsoCompactAndInvalidDates() {
        assertEquals("980515", NativeNfcCccdReader.normalizeToYYMMDD("15/05/1998"))
        assertEquals("350515", NativeNfcCccdReader.normalizeToYYMMDD("2035-05-15"))
        assertEquals("980515", NativeNfcCccdReader.normalizeToYYMMDD("15051998"))
        assertEquals("350515", NativeNfcCccdReader.normalizeToYYMMDD("20350515"))
        assertEquals("980515", NativeNfcCccdReader.normalizeToYYMMDD("980515"))
        assertEquals("", NativeNfcCccdReader.normalizeToYYMMDD("123"))
        assertEquals("", NativeNfcCccdReader.normalizeToYYMMDD(""))
    }

    @Test
    fun buildAutoRequest_prefersBacWithFallbackCanAndMilestoneExpiries() {
        val bacReq = NativeNfcCccdReader.buildAutoRequest(
            documentNumber = "079198001234",
            birthDate = "15/05/1998",
            expiryDate = "",
            canSixDigits = null,
        )
        assertNotNull(bacReq)
        assertEquals("bac", bacReq!!.authMode)
        assertEquals("079198001234", bacReq.documentNumber)
        assertEquals("980515", bacReq.dateOfBirth)
        assertEquals("001234", bacReq.fallbackCan)
        assertEquals("380515", bacReq.dateOfExpiry)
        assertTrue(bacReq.fallbackExpiryDates.contains("580515"))

        val paceOnlyReq = NativeNfcCccdReader.buildAutoRequest(
            documentNumber = null,
            birthDate = null,
            expiryDate = null,
            canSixDigits = "001234",
        )
        assertNotNull(paceOnlyReq)
        assertEquals("pace", paceOnlyReq!!.authMode)
        assertEquals("001234", paceOnlyReq.can)

        assertNull(NativeNfcCccdReader.buildAutoRequest("", "", "", "123"))
    }
}
