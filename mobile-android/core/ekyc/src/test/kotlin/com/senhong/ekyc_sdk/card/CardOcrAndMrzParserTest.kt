package com.senhong.ekyc_sdk.card

import com.senhong.bank.core.ekyc.nfc.CccdChipResult
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDate

class CardOcrAndMrzParserTest {

    @Test
    fun parseFrontQrCode_extractsAllVietnamCccdFields() {
        val qr = "079200012345|024567891|NGUYỄN VĂN AN|15052000|Nam|Quận 1, TP. Hồ Chí Minh|10062021"
        val parsed = CardOcrAndMrzParser.parseFrontQrCode(qr)
        assertNotNull(parsed)
        assertEquals("079200012345", parsed!!.cccdNumber)
        assertEquals("00012345" + "".take(0), parsed.documentNumber.takeLast(8))
        assertEquals("200012345", parsed.documentNumber)
        assertEquals("15/05/2000", parsed.birthDateDDMMYYYY)
        assertEquals("000515", parsed.birthDateYYMMDD)
        assertEquals("Nam", parsed.gender)
        assertEquals("Quận 1, TP. Hồ Chí Minh", parsed.placeOfResidence)
        assertEquals("10/06/2021", parsed.issueDateDDMMYYYY)
    }

    @Test
    fun parseTd1Lines_autoCorrectsGlareCharsAndExtractsCccd12() {
        val doc9 = "200012345"
        val docChk = CardOcrAndMrzParser.calculateCheckDigit(doc9)
        val dob = "000515"
        val dobChk = CardOcrAndMrzParser.calculateCheckDigit(dob)
        val exp = "250515"
        val expChk = CardOcrAndMrzParser.calculateCheckDigit(exp)

        // Inject glare noise ('O' for '0', 'S' for '5', 'I' for '1')
        val noisyLine1 = "I<VNM2OOO1234S${docChk}079200012345<<<"
        val noisyLine2 = "OO0515${dobChk}M25O5I5${expChk}VNM<<<<<<<<<<<0"
        val line3 = "NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<"

        val mrz = CardOcrAndMrzParser.parseTd1Lines(listOf(noisyLine1, noisyLine2, line3))
        assertNotNull(mrz)
        assertTrue(mrz!!.isValidChecksum)
        assertTrue(mrz.wasAutoCorrected)
        assertEquals(doc9, mrz.documentNumber)
        assertEquals(dob, mrz.birthDateYYMMDD)
        assertEquals(exp, mrz.expiryDateYYMMDD)
        assertEquals("079200012345", mrz.fullCccdNumber)
        assertEquals("Nam", mrz.gender)
        assertEquals("Việt Nam", mrz.nationality)
        assertEquals("NGUYEN VAN AN", mrz.fullName)
    }

    @Test
    fun inferVietnameseCccdExpiry_follows254060AgeRule() {
        val ref = LocalDate.of(2026, 12, 9)
        // Born 15/05/2000 -> age 25 expired in 2025, next valid milestone is age 40 (2040)
        val expiry = CardOcrAndMrzParser.inferVietnameseCccdExpiryYYMMDD("000515", referenceDate = ref)
        assertEquals("400515", expiry)
    }

    @Test
    fun parseFrontTextAndMergeChipWithOcr_preservesDiacriticsAndBackFields() {
        val frontLines = listOf(
            "Số / No.: 079200012345",
            "Họ và tên / Full name:",
            "NGUYỄN THÀNH NAM",
            "Ngày sinh / Date of birth: 15/05/2000",
            "Giới tính / Sex: Nam",
            "Quê quán / Place of origin: Xã Hòa Phú, Củ Chi, TP. Hồ Chí Minh",
        )
        val front = CardOcrAndMrzParser.parseFrontText(frontLines.joinToString("\n"), frontLines)
        assertEquals("079200012345", front.cccdNumber)
        assertEquals("NGUYỄN THÀNH NAM", front.fullName)
        assertEquals("000515", front.birthDateYYMMDD)
        assertEquals("Nam", front.gender)
        assertEquals("Xã Hòa Phú, Củ Chi, TP. Hồ Chí Minh", front.placeOfOrigin)

        val chip = CccdChipResult(
            citizenId = "079200012345",
            fullName = "NGUYEN THANH NAM",
            dateOfBirth = "15/05/2000",
            gender = "Nam",
            nationality = "Việt Nam",
            placeOfOrigin = "",
            placeOfResidence = "",
            expiryDate = "",
            authMethod = "PACE (CAN)",
            rawFields = emptyMap(),
        )
        val back = CardOcrAndMrzParser.parseBackTextLines(
            listOf(
                "Đặc điểm nhận dạng: Sẹo chấm C2cm dưới mép phải",
                "Ngày, tháng, năm: 12/06/2021",
                "CỤC CẢNH SÁT QLHC VỀ TTXH",
            ),
            frontData = front,
        )
        val merged = CardOcrAndMrzParser.mergeChipWithOcr(chip, front, back)
        assertEquals("NGUYỄN THÀNH NAM", merged.fullName)
        assertEquals("Xã Hòa Phú, Củ Chi, TP. Hồ Chí Minh", merged.placeOfOrigin)
        assertEquals("12/06/2021", merged.rawFields["issueDate"])
        assertEquals("Cục Cảnh sát QLHC về TTXH", merged.rawFields["issuingAuthority"])
        assertEquals("Sẹo chấm C2cm dưới mép phải", merged.rawFields["personalIdentification"])
    }
}
