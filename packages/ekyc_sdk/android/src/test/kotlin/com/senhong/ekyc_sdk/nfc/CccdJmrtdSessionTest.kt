package com.senhong.ekyc_sdk.nfc

import net.sf.scuba.smartcards.CardService
import net.sf.scuba.smartcards.CommandAPDU
import net.sf.scuba.smartcards.ResponseAPDU
import org.jmrtd.PassportService
import org.jmrtd.protocol.AESSecureMessagingWrapper
import org.jmrtd.protocol.DESedeSecureMessagingWrapper
import java.nio.ByteBuffer
import javax.crypto.spec.SecretKeySpec
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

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

    @Test
    fun parseBerTlvExpectedLength_handlesShortMultiByteAndInvalidHeaders() {
        val shortDg1 = byteArrayOf(0x61, 0x5A, 0x5F, 0x1F)
        assertEquals(92, CccdJmrtdSession.parseBerTlvExpectedLength(shortDg1))

        val len81 = byteArrayOf(0x6D, 0x81.toByte(), 0x90.toByte(), 0x00)
        assertEquals(147, CccdJmrtdSession.parseBerTlvExpectedLength(len81))

        val len82 = byteArrayOf(0x75, 0x82.toByte(), 0x61, 0xA8.toByte(), 0x7F)
        assertEquals(25004, CccdJmrtdSession.parseBerTlvExpectedLength(len82))

        val twoByteTag = byteArrayOf(0x5F, 0x2E, 0x82.toByte(), 0x10, 0x00, 0xFF.toByte())
        assertEquals(4101, CccdJmrtdSession.parseBerTlvExpectedLength(twoByteTag))

        assertNull(CccdJmrtdSession.parseBerTlvExpectedLength(byteArrayOf(0x77, 0x80.toByte(), 0x01)))
        assertNull(CccdJmrtdSession.parseBerTlvExpectedLength(byteArrayOf(0x77)))
    }

    @Test
    fun isValidSodEnvelope_checksTag77AndPayloadSizeWithoutFullCmsParse() {
        assertTrue(CccdJmrtdSession.isValidSodEnvelope(byteArrayOf(0x77, 0x03, 0x01, 0x02, 0x03)))
        assertFalse(CccdJmrtdSession.isValidSodEnvelope(byteArrayOf(0x77, 0x05, 0x01, 0x02)))
        assertFalse(CccdJmrtdSession.isValidSodEnvelope(byteArrayOf(0x61, 0x03, 0x01, 0x02, 0x03)))
    }

    @Test
    fun optimalBlockSize_picks256Plain231BacDesEdeAnd223PaceAes() {
        val session = CccdJmrtdSession(base64Encoder = { "" })
        assertEquals(256, session.optimalBlockSize(null))

        val desKey = SecretKeySpec(ByteArray(24) { it.toByte() }, "DESede")
        val desWrapper = DESedeSecureMessagingWrapper(desKey, desKey, 0L)
        assertEquals(231, session.optimalBlockSize(desWrapper))

        val aesKey = SecretKeySpec(ByteArray(16) { it.toByte() }, "AES")
        val aesWrapper = AESSecureMessagingWrapper(aesKey, aesKey, 0L)
        assertEquals(223, session.optimalBlockSize(aesWrapper))
    }

    @Test
    fun readRawFile_usesDirectSfiSingleApduAndSkipsSelectFile() {
        val dg1Payload = ByteArray(95) { (it and 0xFF).toByte() }.also {
            it[0] = 0x61
            it[1] = 93
        }
        val dg2Payload = ByteArray(620) { ((it * 7) and 0xFF).toByte() }.also {
            it[0] = 0x75
            it[1] = 0x82.toByte()
            it[2] = ((616 shr 8) and 0xFF).toByte()
            it[3] = (616 and 0xFF).toByte()
        }

        val card = FakeIsoCardService(
            filesByFid = mapOf(
                PassportService.EF_DG1 to dg1Payload,
                PassportService.EF_DG2 to dg2Payload,
            ),
            sfiToFid = mapOf(
                PassportService.SFI_DG1.toInt() to PassportService.EF_DG1,
                PassportService.SFI_DG2.toInt() to PassportService.EF_DG2,
            ),
        )
        val service = PassportService(card, 256, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        service.open()
        val session = CccdJmrtdSession(base64Encoder = { "" })

        val readDg1 = session.readRawFile(service, PassportService.EF_DG1, PassportService.SFI_DG1.toInt())
        assertContentEquals(dg1Payload, readDg1)
        assertEquals(1, card.commands.size, "EF.DG1 (95B) should finish in 1 APDU without SELECT FILE")
        assertEquals(0x81, card.commands[0].p1)

        card.commands.clear()
        val readDg2 = session.readRawFile(service, PassportService.EF_DG2, PassportService.SFI_DG2.toInt())
        assertContentEquals(dg2Payload, readDg2)
        assertEquals(3, card.commands.size, "EF.DG2 (620B) should take 256+256+108 = 3 APDUs without SELECT or 8B probe")
        assertFalse(card.commands.any { it.ins == 0xA4 })
    }

    @Test
    fun readRawFile_fallsBackCleanlyOnSfiRejectAndCurrentEfReset() {
        val dg2Payload = ByteArray(620) { ((it + 11) and 0xFF).toByte() }.also {
            it[0] = 0x75
            it[1] = 0x82.toByte()
            it[2] = ((616 shr 8) and 0xFF).toByte()
            it[3] = (616 and 0xFF).toByte()
        }

        // Case 1: Card rejects SFI completely (SW=6A81) -> falls back to getInputStream (SELECT + READ)
        val rejectSfiCard = FakeIsoCardService(
            filesByFid = mapOf(PassportService.EF_DG2 to dg2Payload),
            sfiToFid = emptyMap(),
            rejectSfi = true,
        )
        val s1 = PassportService(rejectSfiCard, 256, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        s1.open()
        val session = CccdJmrtdSession(base64Encoder = { "" })
        assertContentEquals(dg2Payload, session.readRawFile(s1, PassportService.EF_DG2, PassportService.SFI_DG2.toInt()))
        assertTrue(rejectSfiCard.commands.any { it.ins == 0xA4 })

        // Case 2: Card handles SFI chunk 0 (256B), then forgets current EF on offset 256 (SW=6986)
        val forgetEfCard = FakeIsoCardService(
            filesByFid = mapOf(PassportService.EF_DG2 to dg2Payload),
            sfiToFid = mapOf(PassportService.SFI_DG2.toInt() to PassportService.EF_DG2),
            forgetEfAfterSfi = true,
        )
        val s2 = PassportService(forgetEfCard, 256, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        s2.open()
        assertContentEquals(dg2Payload, session.readRawFile(s2, PassportService.EF_DG2, PassportService.SFI_DG2.toInt()))
        assertEquals(1, forgetEfCard.commands.count { it.ins == 0xA4 })
    }

    @Test
    fun read_bacPrimarySkipsCardAccessUpfrontAndOnlyProbesOnBacFailure() {
        val card = FakeIsoCardService(
            filesByFid = emptyMap(),
            sfiToFid = emptyMap(),
            rejectBacChallengeSw = 0x6982,
        )
        val session = CccdJmrtdSession(base64Encoder = { "" })
        val request = NfcReadRequest(
            authMode = "BAC",
            documentNumber = "079204001234",
            dateOfBirth = "990101",
            dateOfExpiry = "350101",
            can = null,
            fallbackCan = null,
            fallbackExpiryDates = emptyList(),
            includeSod = true,
        )

        val ex = assertFailsWith<NfcChipException> {
            session.read(card, request) { _, _, _ -> }
        }
        assertEquals(NfcChipException.CODE_AUTH_FAILED_BAC, ex.errorCode)

        val challengeIdx = card.commands.indexOfFirst { it.ins == 0x84 }
        val cardAccessSelectIdx = card.commands.indexOfFirst {
            it.ins == 0xA4 && it.data.size == 2 && it.data[0] == 0x01.toByte() && it.data[1] == 0x1C.toByte()
        }
        assertTrue(challengeIdx >= 0, "Expected BAC GET CHALLENGE APDU")
        assertTrue(
            cardAccessSelectIdx > challengeIdx,
            "EF.CardAccess must be skipped before BAC GET CHALLENGE and only probed lazily after BAC failure",
        )
    }

    @Test
    fun readRawFile_extendedApduCuts3000ByteDg2To3ApdusWithMonotonicProgress() {
        val dg2Payload = ByteArray(3000) { ((it * 13) and 0xFF).toByte() }.also {
            it[0] = 0x75
            it[1] = 0x82.toByte()
            it[2] = ((2996 shr 8) and 0xFF).toByte()
            it[3] = (2996 and 0xFF).toByte()
        }
        val card = FakeIsoCardService(
            filesByFid = mapOf(PassportService.EF_DG2 to dg2Payload),
            sfiToFid = mapOf(PassportService.SFI_DG2.toInt() to PassportService.EF_DG2),
            maxSupportedLe = 4096,
        )
        val service = PassportService(card, 256, PassportService.EXTENDED_MAX_TRANCEIVE_LENGTH, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        service.open()

        val session = CccdJmrtdSession(base64Encoder = { "" })
        val caps = CccdJmrtdSession.SessionTransportCaps(CccdJmrtdSession.BLOCKSIZE_EXTENDED_INITIAL)
        val progressSteps = mutableListOf<Pair<Int, Int>>()
        val result = session.readRawFile(
            service = service,
            fid = PassportService.EF_DG2,
            sfi = PassportService.SFI_DG2.toInt(),
            caps = caps,
        ) { read, total -> progressSteps.add(read to total) }

        assertContentEquals(dg2Payload, result)
        assertEquals(3, card.commands.size, "3000B file with 2048B extended APDU should take SFI(256)+2048+696 = 3 APDUs")
        assertEquals(2048, caps.extendedChunkSize)
        assertTrue(progressSteps.size >= 3)
        assertEquals(3000 to 3000, progressSteps.last())
    }

    @Test
    fun readRawFile_extended6700StepsDownGracefullyFrom2048To1024ThenShort() {
        val dg2Payload = ByteArray(3000) { ((it * 5) and 0xFF).toByte() }.also {
            it[0] = 0x75
            it[1] = 0x82.toByte()
            it[2] = ((2996 shr 8) and 0xFF).toByte()
            it[3] = (2996 and 0xFF).toByte()
        }
        val session = CccdJmrtdSession(base64Encoder = { "" })

        // Step-down to 1024
        val card1024 = FakeIsoCardService(
            filesByFid = mapOf(PassportService.EF_DG2 to dg2Payload),
            sfiToFid = mapOf(PassportService.SFI_DG2.toInt() to PassportService.EF_DG2),
            maxSupportedLe = 1024,
        )
        val s1024 = PassportService(card1024, 256, PassportService.EXTENDED_MAX_TRANCEIVE_LENGTH, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        s1024.open()
        val caps1024 = CccdJmrtdSession.SessionTransportCaps(CccdJmrtdSession.BLOCKSIZE_EXTENDED_INITIAL)
        assertContentEquals(
            dg2Payload,
            session.readRawFile(s1024, PassportService.EF_DG2, PassportService.SFI_DG2.toInt(), caps1024),
        )
        assertEquals(1024, caps1024.extendedChunkSize)

        // Full fallback to short 256B when card returns 67 00 for any Le > 256
        val cardShortOnly = FakeIsoCardService(
            filesByFid = mapOf(PassportService.EF_DG2 to dg2Payload),
            sfiToFid = mapOf(PassportService.SFI_DG2.toInt() to PassportService.EF_DG2),
            maxSupportedLe = 256,
        )
        val sShort = PassportService(cardShortOnly, 256, PassportService.EXTENDED_MAX_TRANCEIVE_LENGTH, PassportService.DEFAULT_MAX_BLOCKSIZE, false, true)
        sShort.open()
        val capsShort = CccdJmrtdSession.SessionTransportCaps(CccdJmrtdSession.BLOCKSIZE_EXTENDED_INITIAL)
        assertContentEquals(
            dg2Payload,
            session.readRawFile(sShort, PassportService.EF_DG2, PassportService.SFI_DG2.toInt(), capsShort),
        )
        assertEquals(0, capsShort.extendedChunkSize)
    }

    private class FakeIsoCardService(
        private val filesByFid: Map<Short, ByteArray>,
        private val sfiToFid: Map<Int, Short>,
        private val rejectSfi: Boolean = false,
        private val forgetEfAfterSfi: Boolean = false,
        private val rejectBacChallengeSw: Int? = null,
        private val maxSupportedLe: Int = 256,
    ) : CardService() {
        val commands = mutableListOf<CommandAPDU>()
        private var opened = false
        private var selectedFid: Short? = null

        override fun open() {
            opened = true
        }

        override fun isOpen(): Boolean = opened

        override fun getATR(): ByteArray = byteArrayOf(0x3B, 0x00)

        override fun isConnectionLost(e: Exception?): Boolean = false

        override fun close() {
            opened = false
        }

        override fun transmit(apdu: CommandAPDU): ResponseAPDU {
            commands.add(apdu)
            val ins = apdu.ins and 0xFF
            return when (ins) {
                0xA4 -> { // SELECT
                    val p1 = apdu.p1 and 0xFF
                    if (p1 == 0x04) {
                        selectedFid = null
                        ResponseAPDU(byteArrayOf(0x90.toByte(), 0x00))
                    } else if (p1 == 0x00) {
                        selectedFid = null
                        ResponseAPDU(byteArrayOf(0x90.toByte(), 0x00))
                    } else {
                        val d = apdu.data
                        if (d.size == 2) {
                            val fid = ByteBuffer.wrap(d).short
                            if (filesByFid.containsKey(fid)) {
                                selectedFid = fid
                                ResponseAPDU(byteArrayOf(0x90.toByte(), 0x00))
                            } else {
                                ResponseAPDU(byteArrayOf(0x6A, 0x82.toByte()))
                            }
                        } else {
                            ResponseAPDU(byteArrayOf(0x6A, 0x82.toByte()))
                        }
                    }
                }
                0x84 -> { // GET CHALLENGE
                    val sw = rejectBacChallengeSw ?: 0x9000
                    if (sw != 0x9000) {
                        ResponseAPDU(byteArrayOf(((sw shr 8) and 0xFF).toByte(), (sw and 0xFF).toByte()))
                    } else {
                        ResponseAPDU(ByteArray(8) + byteArrayOf(0x90.toByte(), 0x00))
                    }
                }
                0xB0 -> { // READ BINARY
                    val p1 = apdu.p1 and 0xFF
                    val p2 = apdu.p2 and 0xFF
                    val le = if (apdu.ne == 0) 256 else apdu.ne
                    if (le > maxSupportedLe) {
                        return ResponseAPDU(byteArrayOf(0x67, 0x00))
                    }
                    val fid: Short?
                    val offset: Int
                    if ((p1 and 0x80) != 0) {
                        if (rejectSfi) {
                            return ResponseAPDU(byteArrayOf(0x6A, 0x81.toByte()))
                        }
                        val sfi = p1 and 0x1F
                        fid = sfiToFid[sfi]
                        offset = p2
                        selectedFid = if (forgetEfAfterSfi) null else fid
                    } else {
                        fid = selectedFid
                        if (fid == null) {
                            return ResponseAPDU(byteArrayOf(0x69, 0x86.toByte()))
                        }
                        offset = ((p1 and 0x7F) shl 8) or p2
                    }
                    val file = fid?.let { filesByFid[it] }
                        ?: return ResponseAPDU(byteArrayOf(0x6A, 0x82.toByte()))
                    if (offset >= file.size) {
                        return ResponseAPDU(byteArrayOf(0x62, 0x82.toByte()))
                    }
                    val end = minOf(file.size, offset + le)
                    val slice = file.copyOfRange(offset, end)
                    ResponseAPDU(slice + byteArrayOf(0x90.toByte(), 0x00))
                }
                else -> ResponseAPDU(byteArrayOf(0x6D, 0x00))
            }
        }
    }
}
