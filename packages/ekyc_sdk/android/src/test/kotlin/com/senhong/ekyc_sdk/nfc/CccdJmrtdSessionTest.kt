package com.senhong.ekyc_sdk.nfc

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull

class CccdJmrtdSessionTest {

    @Test
    fun normalizeBacDocumentNumber_usesLast9DigitsFor12DigitCccd() {
        assertEquals("204001234", CccdJmrtdSession.normalizeBacDocumentNumber("079204001234"))
        assertEquals("099000123", CccdJmrtdSession.normalizeBacDocumentNumber("099000123"))
        assertNull(CccdJmrtdSession.normalizeBacDocumentNumber("   "))
    }

    @Test
    fun extractCccd12FromOptionalData_finds12Digits() {
        assertEquals(
            "079099000123",
            CccdJmrtdSession.extractCccd12FromOptionalData("079099000123<<<"),
        )
        assertNull(CccdJmrtdSession.extractCccd12FromOptionalData("<<<"))
    }

    @Test
    fun detectPortraitMime_distinguishesJpegAndJp2() {
        val jpeg = byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte())
        val jp2 = byteArrayOf(0x00, 0x00, 0x00, 0x0C, 0x6A, 0x50, 0x20, 0x20)
        val j2k = byteArrayOf(0xFF.toByte(), 0x4F, 0xFF.toByte(), 0x51)

        assertEquals("image/jpeg", CccdJmrtdSession.detectPortraitMime(jpeg))
        assertEquals("image/jp2", CccdJmrtdSession.detectPortraitMime(jp2))
        assertEquals("image/jp2", CccdJmrtdSession.detectPortraitMime(j2k))
    }

    @Test
    fun extractDg2Portrait_fallbackHandlesEmbeddedJpegAndJp2() {
        val fakeDg2Jpeg = byteArrayOf(0x75, 0x10, 0x5F, 0x2E, 0x06) +
            byteArrayOf(0xFF.toByte(), 0xD8.toByte(), 0xFF.toByte(), 0xE0.toByte(), 0x11, 0xFF.toByte(), 0xD9.toByte())
        val extractedJpeg = CccdJmrtdSession.extractDg2Portrait(fakeDg2Jpeg)
        assertNotNull(extractedJpeg)
        assertEquals("image/jpeg", extractedJpeg.second)

        val fakeDg2Jp2 = byteArrayOf(0x75, 0x10) +
            byteArrayOf(0x00, 0x00, 0x00, 0x0C, 0x6A, 0x50, 0x20, 0x20, 0x0D, 0x0A)
        val extractedJp2 = CccdJmrtdSession.extractDg2Portrait(fakeDg2Jp2)
        assertNotNull(extractedJp2)
        assertEquals("image/jp2", extractedJp2.second)
    }

    @Test
    fun formatMrzLines_splits90CharTd1IntoThreeLines() {
        val raw = "IDVNM0990001232079099000123<<<" +
            "9901015M3901012VNM<<<<<<<<<<<8" +
            "NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<"
        val lines = CccdJmrtdSession.formatMrzLines(raw)
        assertEquals(3, lines.size)
        assertEquals(30, lines[0].length)
    }
}
