package com.senhong.ekyc_sdk.card

import com.senhong.bank.core.ekyc.nfc.CccdChipResult
import java.time.LocalDate
import java.util.Locale

data class FrontCccdResult(
    val cccdNumber: String? = null,
    val documentNumber: String? = null,
    val birthDateYYMMDD: String? = null,
    val expiryDateYYMMDD: String? = null,
    val fullName: String? = null,
    val gender: String? = null,
    val nationality: String? = null,
    val placeOfOrigin: String? = null,
    val placeOfResidence: String? = null,
    val rawText: String? = null,
) {
    val hasBacKeys: Boolean
        get() = documentNumber?.length == 9 &&
            birthDateYYMMDD?.length == 6 &&
            expiryDateYYMMDD?.length == 6

    val birthDateDDMMYYYY: String?
        get() = CardOcrAndMrzParser.yymmddToDdMmYyyy(birthDateYYMMDD, isBirth = true)

    val expiryDateDDMMYYYY: String?
        get() = CardOcrAndMrzParser.yymmddToDdMmYyyy(expiryDateYYMMDD, isBirth = false)
}

data class CardQrResult(
    val cccdNumber: String,
    val documentNumber: String,
    val oldDocumentNumber: String? = null,
    val fullName: String? = null,
    val birthDateDDMMYYYY: String? = null,
    val birthDateYYMMDD: String? = null,
    val gender: String? = null,
    val placeOfResidence: String? = null,
    val issueDateDDMMYYYY: String? = null,
    val rawPayload: String = "",
)

data class MrzResult(
    val documentNumber: String,
    val birthDateYYMMDD: String,
    val expiryDateYYMMDD: String,
    val fullName: String,
    val isValidChecksum: Boolean,
    val wasAutoCorrected: Boolean,
    val fullCccdNumber: String? = null,
    val issueDate: String? = null,
    val gender: String? = null,
    val nationality: String? = null,
    val rawLines: List<String> = emptyList(),
)

data class BackCccdResult(
    val issueDate: String? = null,
    val expiryDate: String? = null,
    val personalIdentification: String? = null,
    val issuingAuthority: String? = null,
    val canNumber: String? = null,
    val placeOfResidence: String? = null,
    val placeOfBirth: String? = null,
    val mrzRawLines: List<String> = emptyList(),
    val mrzResult: MrzResult? = null,
    val rawText: String? = null,
) {
    val cccdNumber: String?
        get() = mrzResult?.fullCccdNumber
}

/**
 * Pure Kotlin QR / OCR / ICAO 9303 TD1 MRZ parser for Vietnamese CCCD / Can cuoc cards.
 * Ported 1-1 from Flutter `packages/ekyc_sdk/lib/src/ocr/mrz_parser.dart`.
 */
object CardOcrAndMrzParser {
    private val weights = intArrayOf(7, 3, 1)

    private val glareMap: Map<Char, List<Char>> = mapOf(
        '0' to listOf('O', 'D', 'Q', 'U'),
        'O' to listOf('0', 'Q', 'D'),
        '1' to listOf('I', 'l', '|', 'T'),
        'I' to listOf('1', 'l', '|'),
        '2' to listOf('Z'),
        'Z' to listOf('2'),
        '5' to listOf('S', 's'),
        'S' to listOf('5'),
        '8' to listOf('B'),
        'B' to listOf('8'),
    )

    private val frontStopLabels = listOf(
        Regex("^(?:Số|No\\.?)[\\s:/]", RegexOption.IGNORE_CASE),
        Regex("^(?:Họ|Full\\s*na[mnr]e)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:Ngày\\s*sinh|Ngày,\\s*tháng|Date\\s*of\\s*bi[r]?th)|Ng[àaăâl]{1,2}y\\s*sinh\\w*|Date\\s*of\\s*bi[r]?th)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:Giới\\s*tính|Sex)\\b|Giới\\s*tính)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:Quốc\\s*tịch|Nationality)\\b|Quốc\\s*tịch)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:Quê\\s*quán|Place\\s*of\\s*origin)|Quê\\s*quán)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:Nơi\\s*thường\\s*trú|Nơi\\s*cư\\s*trú|Place\\s*of\\s*residence)|Nơi\\s*thường\\s*trú|Nơi\\s*cư\\s*trú)", RegexOption.IGNORE_CASE),
        Regex("(?:^(?:C[óoôơ]\\s*g[iíì]?[áa]?\\s*t[rnh]{1,3}|Date\\s*of\\s*[a-z]{0,4}p[a-z]{1,4}y?)|C[óoôơ]\\s*g[iíì]?[áa]?\\s*t[rnh]{1,3})", RegexOption.IGNORE_CASE),
    )

    private val backStopLabels = listOf(
        Regex("^(?:Đặc điểm|Personal identification)", RegexOption.IGNORE_CASE),
        Regex("^(?:Ngày,\\s*tháng,\\s*năm|Ngày cấp|Date of issue)", RegexOption.IGNORE_CASE),
        Regex("^(?:Có giá trị|Ngày hết hạn|Date of expiry)", RegexOption.IGNORE_CASE),
        Regex("^(?:Nơi cư trú|Place of residence)", RegexOption.IGNORE_CASE),
        Regex("^(?:Nơi đăng ký khai sinh|Place of birth)", RegexOption.IGNORE_CASE),
        Regex("^(?:Nơi cấp|Place of issue|CỤC TRƯỞNG|CỤC CẢNH SÁT|BỘ CÔNG AN)", RegexOption.IGNORE_CASE),
        Regex("^(?:I<VNM|IDVNM)", RegexOption.IGNORE_CASE),
    )

    private val englishTailStrip = Regex(
        "^(?:[/,;:\\-]\\s*)?(?:Full\\s*na[mnr]e|Date\\s*of\\s*bi[r]?th|Sex|Nationality|Place\\s*of\\s*origin|Place\\s*of\\s*residence|Place\\s*of\\s*birth|Personal\\s*identification|Date\\s*of\\s*issue|Date\\s*of\\s*expiry|Place\\s*of\\s*issue)\\b[\\s,:/\\-]*",
        RegexOption.IGNORE_CASE,
    )

    fun calculateCheckDigit(input: String): Int {
        var sum = 0
        for (i in input.indices) {
            val code = input[i].code
            val value = when (code) {
                in 48..57 -> code - 48
                in 65..90 -> code - 55
                in 97..122 -> code - 87
                else -> 0
            }
            sum += value * weights[i % 3]
        }
        return sum % 10
    }

    fun normalizeMrzLine(raw: String): String {
        var line = raw.trim()
        for (ch in listOf('«', '‹', '(', ')', '[', ']', '{', '}', '_', '-', '\\', '/', '|', '~', '^', '>', ' ')) {
            line = line.replace(ch, '<')
        }
        return line.replace(Regex("[^A-Za-z0-9<]"), "").uppercase(Locale.US)
    }

    fun autoCorrectField(rawField: String, expectedCheckDigit: Int): String? {
        if (calculateCheckDigit(rawField) == expectedCheckDigit) return rawField
        val chars = rawField.toCharArray()

        for (i in chars.indices) {
            val cands = glareMap[chars[i]] ?: continue
            for (cand in cands) {
                val copy = chars.copyOf()
                copy[i] = cand
                val candidateStr = String(copy)
                if (calculateCheckDigit(candidateStr) == expectedCheckDigit) return candidateStr
            }
        }

        for (i in chars.indices) {
            for (j in (i + 1) until chars.size) {
                val candsI = glareMap[chars[i]] ?: continue
                val candsJ = glareMap[chars[j]] ?: continue
                for (cI in candsI) {
                    for (cJ in candsJ) {
                        val copy = chars.copyOf()
                        copy[i] = cI
                        copy[j] = cJ
                        val candidateStr = String(copy)
                        if (calculateCheckDigit(candidateStr) == expectedCheckDigit) return candidateStr
                    }
                }
            }
        }
        return null
    }

    fun forceDigits(input: String): String =
        input
            .replace('O', '0')
            .replace('o', '0')
            .replace('D', '0')
            .replace('Q', '0')
            .replace('I', '1')
            .replace('l', '1')
            .replace('|', '1')
            .replace('Z', '2')
            .replace('S', '5')
            .replace('s', '5')
            .replace('B', '8')

    fun candidateVietnameseCccdExpiryYYMMDDs(
        birthDateYYMMDD: String?,
        referenceDate: LocalDate = LocalDate.now(),
    ): List<String> {
        val clean = birthDateYYMMDD?.trim().orEmpty()
        if (!Regex("^\\d{6}$").matches(clean)) return emptyList()
        val yy = clean.substring(0, 2).toIntOrNull() ?: return emptyList()
        val mm = clean.substring(2, 4).toIntOrNull() ?: return emptyList()
        val dd = clean.substring(4, 6).toIntOrNull() ?: return emptyList()
        if (mm !in 1..12 || dd !in 1..31) return emptyList()

        val nowYy = referenceDate.year % 100
        val birthYear = if (yy > nowYy) 1900 + yy else 2000 + yy
        val milestones = intArrayOf(25, 40, 60)
        val futureCandidates = mutableListOf<String>()
        val pastCandidates = mutableListOf<String>()

        for (age in milestones) {
            val expYear = birthYear + age
            if (expYear < 2023) continue
            val expDate = runCatching { LocalDate.of(expYear, mm, dd) }.getOrNull() ?: continue
            val expYy = "%02d".format(expYear % 100)
            val yymmdd = "$expYy%02d%02d".format(mm, dd)
            if (!expDate.isBefore(referenceDate)) {
                futureCandidates.add(yymmdd)
            } else {
                pastCandidates.add(yymmdd)
            }
        }
        return futureCandidates + pastCandidates
    }

    fun inferVietnameseCccdExpiryYYMMDD(
        birthDateYYMMDD: String?,
        referenceDate: LocalDate = LocalDate.now(),
    ): String? = candidateVietnameseCccdExpiryYYMMDDs(birthDateYYMMDD, referenceDate).firstOrNull()

    private fun looksLikeTd1Line1(line: String): Boolean {
        if (line.length < 18) return false
        if (line.startsWith("I<") || line.startsWith("ID") || line.startsWith("1<")) return true
        if (line.length >= 6 && line.substring(0, 6).contains("VNM") && line.contains('<')) return true
        if (line.startsWith('1') && (line.contains("VNM") || line.contains("<<"))) return true
        return false
    }

    fun parseTd1Lines(
        rawLines: List<String>,
        knownCccd12: String? = null,
        knownDob: String? = null,
        knownExpiry: String? = null,
    ): MrzResult? {
        val cleaned = rawLines
            .map(::normalizeMrzLine)
            .filter { it.length >= 18 }
        if (cleaned.size < 2) return null

        var line1: String? = null
        var line2: String? = null
        var line3: String? = null

        for (line in cleaned) {
            val padded = line.padEnd(30, '<').substring(0, 30)
            if (line1 == null && looksLikeTd1Line1(padded)) {
                line1 = padded
                continue
            }
            if (line1 != null && line2 == null && line.length >= 20) {
                val maybeDigits = forceDigits(padded.substring(0, 6))
                if (Regex("^\\d{6}").matches(maybeDigits)) {
                    line2 = padded
                    continue
                }
            }
            if (line1 != null && line2 != null && line3 == null) {
                line3 = padded
                break
            }
        }

        if (line1 == null || line2 == null) {
            for (l in cleaned) {
                val padded = l.padEnd(30, '<').substring(0, 30)
                if (line1 == null && looksLikeTd1Line1(padded)) {
                    line1 = padded
                } else if (line2 == null && Regex("^\\d{6}").matches(forceDigits(padded.substring(0, 6)))) {
                    line2 = padded
                } else if (line3 == null && padded.contains("<<")) {
                    line3 = padded
                }
            }
        }

        if (line1 == null || line2 == null) return null
        val resolvedLine3 = line3 ?: "<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<"

        var wasAutoCorrected = false
        val rawDocNum = line1.substring(5, 14)
        val rawDocCheck = line1.substring(14, 15).toIntOrNull() ?: -1

        val rawDob = line2.substring(0, 6)
        val rawDobCheck = line2.substring(6, 7).toIntOrNull() ?: -1

        val genderCode = line2.substring(7, 8)
        val parsedGender = when (genderCode) {
            "M" -> "Nam"
            "F" -> "Nữ"
            else -> null
        }

        val rawExp = line2.substring(8, 14)
        val rawExpCheck = line2.substring(14, 15).toIntOrNull() ?: -1

        val rawNat = line2.substring(15, 18).replace("<", "").trim()
        val parsedNationality = when {
            rawNat == "VNM" -> "Việt Nam"
            rawNat.isNotEmpty() -> rawNat
            else -> null
        }

        val fullName = resolvedLine3.replace('<', ' ').replace(Regex("\\s+"), " ").trim()

        var finalDocNum = forceDigits(rawDocNum)
        if (!knownCccd12.isNullOrBlank() && knownCccd12.length >= 9) {
            val expectedDocNum = knownCccd12.takeLast(9)
            if (finalDocNum != expectedDocNum || (rawDocCheck != -1 && calculateCheckDigit(expectedDocNum) == rawDocCheck)) {
                if (finalDocNum != expectedDocNum) wasAutoCorrected = true
                finalDocNum = expectedDocNum
            }
        } else {
            if (finalDocNum != rawDocNum) wasAutoCorrected = true
            if (rawDocCheck != -1 && calculateCheckDigit(finalDocNum) != rawDocCheck) {
                autoCorrectField(rawDocNum, rawDocCheck)?.let { corrected ->
                    finalDocNum = forceDigits(corrected)
                    wasAutoCorrected = true
                }
            }
        }

        var finalDob = forceDigits(rawDob)
        if (!knownDob.isNullOrBlank() && knownDob.length == 6) {
            if (finalDob != knownDob) wasAutoCorrected = true
            finalDob = knownDob
        } else {
            if (finalDob != rawDob) wasAutoCorrected = true
            if (rawDobCheck != -1 && calculateCheckDigit(finalDob) != rawDobCheck) {
                autoCorrectField(rawDob, rawDobCheck)?.let { corrected ->
                    finalDob = forceDigits(corrected)
                    wasAutoCorrected = true
                }
            }
        }

        var finalExp = forceDigits(rawExp)
        if (!knownExpiry.isNullOrBlank() && knownExpiry.length == 6) {
            if (finalExp != knownExpiry) wasAutoCorrected = true
            finalExp = knownExpiry
        } else {
            if (finalExp != rawExp) wasAutoCorrected = true
            if (rawExpCheck != -1 && calculateCheckDigit(finalExp) != rawExpCheck) {
                autoCorrectField(rawExp, rawExpCheck)?.let { corrected ->
                    finalExp = forceDigits(corrected)
                    wasAutoCorrected = true
                }
            }
        }

        val optRaw = forceDigits(line1.substring(15, 30))
        val extractedCccd12 = extractCccd12FromOptionalData(optRaw)
        val resolvedCccd12 = if (knownCccd12?.length == 12) knownCccd12 else extractedCccd12

        val isValidChecksum =
            (calculateCheckDigit(finalDocNum) == rawDocCheck || rawDocCheck == -1) &&
                (calculateCheckDigit(finalDob) == rawDobCheck || rawDobCheck == -1) &&
                (calculateCheckDigit(finalExp) == rawExpCheck || rawExpCheck == -1)

        return MrzResult(
            documentNumber = finalDocNum,
            birthDateYYMMDD = finalDob,
            expiryDateYYMMDD = finalExp,
            fullName = fullName,
            isValidChecksum = isValidChecksum,
            wasAutoCorrected = wasAutoCorrected,
            fullCccdNumber = resolvedCccd12,
            gender = parsedGender,
            nationality = parsedNationality,
            rawLines = listOf(line1, line2, resolvedLine3),
        )
    }

    fun extractCccd12FromOptionalData(optionalData: String?): String? {
        if (optionalData.isNullOrBlank()) return null
        val clean = optionalData.replace(Regex("[^0-9A-Za-z<]"), "")
        return (Regex("(0\\d{11})").find(clean) ?: Regex("(\\d{12})").find(clean))?.groupValues?.get(1)
    }

    fun parseFrontQrCode(raw: String): CardQrResult? {
        val cleaned = raw.trim()
        if (cleaned.isEmpty() || !cleaned.contains('|')) return null
        val parts = cleaned.split('|').map { it.trim() }
        if (parts.size < 6) return null

        val cccdDigits = parts[0].filter { it.isDigit() }
        if (cccdDigits.length != 12) return null

        val oldDoc = parts.getOrNull(1)?.takeIf { it.isNotEmpty() }
        val name = parts.getOrNull(2)?.takeIf { it.isNotEmpty() }
        val rawDob = parts.getOrNull(3)?.filter { it.isDigit() }.orEmpty()

        var dobDdMmYyyy: String? = null
        var dobYyMmDd: String? = null
        if (rawDob.length == 8) {
            val dd = rawDob.substring(0, 2).toIntOrNull() ?: 0
            val mm = rawDob.substring(2, 4).toIntOrNull() ?: 0
            val yyyy = rawDob.substring(4, 8).toIntOrNull() ?: 0
            if (dd in 1..31 && mm in 1..12 && yyyy in 1900..2100) {
                dobDdMmYyyy = "%02d/%02d/%04d".format(dd, mm, yyyy)
                dobYyMmDd = "%02d%02d%02d".format(yyyy % 100, mm, dd)
            }
        }

        val gender = parts.getOrNull(4)?.lowercase(Locale.ROOT)?.let { g ->
            when {
                g.contains("nam") || g == "m" -> "Nam"
                g.contains("nữ") || g.contains("nu") || g == "f" -> "Nữ"
                else -> null
            }
        }

        val residence = parts.getOrNull(5)?.takeIf { it.isNotEmpty() }

        var issueDateDdMmYyyy: String? = null
        val rawIssue = parts.getOrNull(6)?.filter { it.isDigit() }.orEmpty()
        if (rawIssue.length == 8) {
            val dd = rawIssue.substring(0, 2).toIntOrNull() ?: 0
            val mm = rawIssue.substring(2, 4).toIntOrNull() ?: 0
            val yyyy = rawIssue.substring(4, 8).toIntOrNull() ?: 0
            if (dd in 1..31 && mm in 1..12 && yyyy in 1990..2100) {
                issueDateDdMmYyyy = "%02d/%02d/%04d".format(dd, mm, yyyy)
            }
        }

        return CardQrResult(
            cccdNumber = cccdDigits,
            documentNumber = cccdDigits.substring(3),
            oldDocumentNumber = oldDoc,
            fullName = name,
            birthDateDDMMYYYY = dobDdMmYyyy,
            birthDateYYMMDD = dobYyMmDd,
            gender = gender,
            placeOfResidence = residence,
            issueDateDDMMYYYY = issueDateDdMmYyyy,
            rawPayload = cleaned,
        )
    }

    fun mergeFrontQrAndOcr(qr: CardQrResult?, ocr: FrontCccdResult?): FrontCccdResult {
        if (qr == null && ocr == null) return FrontCccdResult()
        if (qr == null) return ocr ?: FrontCccdResult()

        val dobYyMmDd = qr.birthDateYYMMDD ?: ocr?.birthDateYYMMDD
        val expYyMmDd = ocr?.expiryDateYYMMDD ?: inferVietnameseCccdExpiryYYMMDD(dobYyMmDd)

        return FrontCccdResult(
            cccdNumber = qr.cccdNumber,
            documentNumber = qr.documentNumber,
            birthDateYYMMDD = dobYyMmDd,
            expiryDateYYMMDD = expYyMmDd,
            fullName = qr.fullName?.takeIf { it.isNotEmpty() } ?: ocr?.fullName,
            gender = qr.gender ?: ocr?.gender,
            nationality = ocr?.nationality ?: "Việt Nam",
            placeOfOrigin = ocr?.placeOfOrigin,
            placeOfResidence = qr.placeOfResidence?.takeIf { it.isNotEmpty() } ?: ocr?.placeOfResidence,
            rawText = ocr?.rawText ?: qr.rawPayload,
        )
    }

    fun parseFrontText(fullText: String, orderedLines: List<String>? = null): FrontCccdResult {
        val lines = (orderedLines ?: fullText.split(Regex("\\r?\\n")))
            .map { it.trim() }
            .filter { it.isNotEmpty() }

        var cccdNumber = extract12DigitCccdFromText(fullText)
        if (cccdNumber == null) {
            for (line in lines) {
                val cleaned = line.replace(Regex("\\s+"), "")
                val match = Regex("\\b0\\d{11}\\b").find(cleaned)
                if (match != null) {
                    cccdNumber = match.value
                    break
                }
            }
        }
        val documentNumber = if (cccdNumber?.length == 12) cccdNumber.substring(3) else null

        var birthDateYYMMDD: String? = null
        val dobMatch = Regex(
            "(?:sinh\\w*|date\\s*of\\s*bi[r]?th)[\\s\\S]{0,40}?(\\d{1,2})[/\\-.\\s](\\d{1,2})[/\\-.\\s]?(19\\d{2}|20\\d{2})",
            RegexOption.IGNORE_CASE,
        ).find(fullText) ?: Regex(
            "(?:sinh\\w*|date\\s*of\\s*bi[r]?th)[\\s\\S]{0,40}?(\\d{2})[/\\-.\\s]?(\\d{2})[/\\-.\\s](19\\d{2}|20\\d{2})",
            RegexOption.IGNORE_CASE,
        ).find(fullText)
        if (dobMatch != null) {
            val d = dobMatch.groupValues[1].toIntOrNull() ?: 0
            val m = dobMatch.groupValues[2].toIntOrNull() ?: 0
            val y = dobMatch.groupValues[3]
            if (d in 1..31 && m in 1..12) {
                birthDateYYMMDD = "${y.substring(2, 4)}%02d%02d".format(m, d)
            }
        }

        var expiryDateYYMMDD: String? = null
        val lowerAll = fullText.lowercase(Locale.ROOT)
        if (lowerAll.contains("không thời hạn") || lowerAll.contains("vô thời hạn")) {
            expiryDateYYMMDD = "991231"
        } else {
            val expMatch = Regex(
                "(?:giá\\s*trị|hết\\s*hạn|expiry|valid\\s*until)[\\s\\S]{0,40}?(\\d{1,2})[/\\-.\\s](\\d{1,2})[/\\-.\\s]?(19\\d{2}|20\\d{2})",
                RegexOption.IGNORE_CASE,
            ).find(fullText) ?: Regex(
                "(?:giá\\s*trị|hết\\s*hạn|expiry|valid\\s*until)[\\s\\S]{0,40}?(\\d{2})[/\\-.\\s]?(\\d{2})[/\\-.\\s](19\\d{2}|20\\d{2})",
                RegexOption.IGNORE_CASE,
            ).find(fullText)
            if (expMatch != null) {
                val d = expMatch.groupValues[1].toIntOrNull() ?: 0
                val m = expMatch.groupValues[2].toIntOrNull() ?: 0
                val y = expMatch.groupValues[3]
                if (d in 1..31 && m in 1..12) {
                    expiryDateYYMMDD = "${y.substring(2, 4)}%02d%02d".format(m, d)
                }
            }
        }
        expiryDateYYMMDD = expiryDateYYMMDD ?: inferVietnameseCccdExpiryYYMMDD(birthDateYYMMDD)

        val rawFullName = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Họ,\\s*chữ đệm và tên(?:\\s*khai sinh)?|Họ và tên|Full\\s*na[mnr]e)", RegexOption.IGNORE_CASE)),
            stopPatterns = frontStopLabels,
            maxContinuationLines = 1,
        )
        val fullName = sanitizeOcrFullName(rawFullName)

        val rawGender = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Giới tính|Sex)", RegexOption.IGNORE_CASE)),
            stopPatterns = frontStopLabels,
            maxContinuationLines = 0,
        )
        val gender = rawGender?.lowercase(Locale.ROOT)?.let { low ->
            when {
                low.contains("nam") || low == "m" -> "Nam"
                low.contains("nữ") || low.contains("nu") || low == "f" -> "Nữ"
                else -> null
            }
        }

        val nationality = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Quốc tịch|Nationality)", RegexOption.IGNORE_CASE)),
            stopPatterns = frontStopLabels,
            maxContinuationLines = 0,
        )?.takeIf { it.isNotEmpty() }

        val placeOfOrigin = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Quê quán|Place of origin)", RegexOption.IGNORE_CASE)),
            stopPatterns = frontStopLabels,
            maxContinuationLines = 2,
        )

        val placeOfResidence = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Nơi thường trú|Nơi cư trú|Place of residence)", RegexOption.IGNORE_CASE)),
            stopPatterns = frontStopLabels,
            maxContinuationLines = 2,
        )

        return FrontCccdResult(
            cccdNumber = cccdNumber,
            documentNumber = documentNumber,
            birthDateYYMMDD = birthDateYYMMDD,
            expiryDateYYMMDD = expiryDateYYMMDD,
            fullName = fullName,
            gender = gender,
            nationality = nationality,
            placeOfOrigin = placeOfOrigin,
            placeOfResidence = placeOfResidence,
            rawText = fullText,
        )
    }

    fun parseBackTextLines(
        rawLines: List<String>,
        frontData: FrontCccdResult? = null,
        knownCccd12: String? = null,
    ): BackCccdResult {
        val lines = rawLines.map { it.trim() }.filter { it.isNotEmpty() }
        val fullText = lines.joinToString("\n")
        val effectiveCccd12 = knownCccd12 ?: frontData?.cccdNumber
        val effectiveDob = frontData?.birthDateYYMMDD
        val effectiveExpiry = frontData?.expiryDateYYMMDD

        val parsedMrz = parseTd1Lines(
            rawLines = lines,
            knownCccd12 = effectiveCccd12,
            knownDob = effectiveDob,
            knownExpiry = effectiveExpiry,
        )
        val mrzDob = parsedMrz?.birthDateYYMMDD ?: effectiveDob
        val mrzExp = parsedMrz?.expiryDateYYMMDD ?: effectiveExpiry

        val personalIdentification = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Đặc điểm nhận dạng|Personal identification)", RegexOption.IGNORE_CASE)),
            stopPatterns = backStopLabels,
            maxContinuationLines = 2,
        )
        val placeOfResidence = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Nơi cư trú|Place of residence)", RegexOption.IGNORE_CASE)),
            stopPatterns = backStopLabels,
            maxContinuationLines = 2,
        )
        val placeOfBirth = extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Nơi đăng ký khai sinh|Place of birth)", RegexOption.IGNORE_CASE)),
            stopPatterns = backStopLabels,
            maxContinuationLines = 2,
        )

        var issueDate: String? = null
        var expiryDate: String? = null
        for (i in lines.indices) {
            val line = lines[i]
            val lower = line.lowercase(Locale.ROOT)
            if (lower.contains("giá trị") || lower.contains("hết hạn") || lower.contains("date of expiry")) {
                val d = extractDateDdMmYyyy(line) ?: lines.getOrNull(i + 1)?.let(::extractDateDdMmYyyy)
                if (d != null && expiryDate == null) expiryDate = d
                continue
            }
            if (lower.contains("ngày, tháng, năm") || lower.contains("ngày cấp") ||
                lower.contains("date of issue") || lower.contains("cấp ngày")
            ) {
                val d = extractDateDdMmYyyy(line) ?: lines.getOrNull(i + 1)?.let(::extractDateDdMmYyyy)
                if (d != null && issueDate == null) issueDate = d
            }
        }

        if (issueDate == null) {
            for (line in lines) {
                val d = extractDateDdMmYyyy(line) ?: continue
                val parts = d.split('/')
                if (parts.size == 3 && parts[2].length == 4) {
                    val yymmdd = "${parts[2].substring(2, 4)}${parts[1]}${parts[0]}"
                    if (yymmdd != mrzDob && yymmdd != mrzExp && d != expiryDate) {
                        issueDate = d
                        break
                    }
                }
            }
        }

        if (expiryDate == null && mrzExp?.length == 6) {
            expiryDate = yymmddToDdMmYyyy(mrzExp, isBirth = false)
        }

        var issuingAuthority: String? = null
        for (line in lines) {
            val upper = line.uppercase(Locale.ROOT)
            if (upper.contains("CỤC CẢNH SÁT") || upper.contains("QLHC") || upper.contains("BỘ CÔNG AN")) {
                issuingAuthority = if (upper.contains("CỤC")) "Cục Cảnh sát QLHC về TTXH" else "Bộ Công an"
                break
            }
        }
        issuingAuthority = issuingAuthority ?: extractLabeledValue(
            lines = lines,
            labelPatterns = listOf(Regex("(?:Nơi cấp|Place of issue)", RegexOption.IGNORE_CASE)),
            stopPatterns = backStopLabels,
            maxContinuationLines = 1,
        )

        val canNumber = Regex("(?:CAN|\\bSố\\s*CAN)[\\s:]*(\\d{6})\\b", RegexOption.IGNORE_CASE)
            .find(fullText)
            ?.groupValues
            ?.get(1)

        val enrichedMrz = parsedMrz?.copy(
            fullCccdNumber = parsedMrz.fullCccdNumber ?: effectiveCccd12,
            issueDate = issueDate ?: parsedMrz.issueDate,
            gender = parsedMrz.gender ?: frontData?.gender,
            nationality = parsedMrz.nationality ?: frontData?.nationality,
        )

        return BackCccdResult(
            issueDate = issueDate,
            expiryDate = expiryDate,
            personalIdentification = personalIdentification,
            issuingAuthority = issuingAuthority,
            canNumber = canNumber,
            placeOfResidence = placeOfResidence,
            placeOfBirth = placeOfBirth,
            mrzRawLines = enrichedMrz?.rawLines ?: emptyList(),
            mrzResult = enrichedMrz,
            rawText = fullText,
        )
    }

    fun extract12DigitCccdFromText(rawText: String): String? {
        Regex("(?:Số|No\\.?|SỐ|NO|Định danh)[\\s:/]*([0-9\\s]{12,16})", RegexOption.IGNORE_CASE)
            .find(rawText)
            ?.groupValues
            ?.get(1)
            ?.replace(Regex("\\s+"), "")
            ?.takeIf { it.length == 12 }
            ?.let { return it }

        return Regex("\\b0\\d{11}\\b").find(rawText)?.value
    }

    fun mergeChipWithOcr(
        chip: CccdChipResult,
        front: FrontCccdResult?,
        back: BackCccdResult?,
        mrz: MrzResult? = null,
    ): CccdChipResult {
        val effMrz = mrz ?: back?.mrzResult
        val mergedRaw = LinkedHashMap<String, Any?>(chip.rawFields)

        val resolvedCitizenId = firstNonEmpty(
            chip.citizenId.takeIf { Regex("^\\d{12}$").matches(it) },
            front?.cccdNumber,
            effMrz?.fullCccdNumber,
            chip.citizenId,
            front?.documentNumber,
            effMrz?.documentNumber,
        ).orEmpty()

        val frontCleanName = sanitizeOcrFullName(front?.fullName)
        val hasDiacritics = { s: String -> Regex("[À-ỹĐđ]").containsMatchIn(s) }
        var resolvedFullName = chip.fullName.trim()
        if (!frontCleanName.isNullOrEmpty()) {
            if (resolvedFullName.isEmpty() || (!hasDiacritics(resolvedFullName) && hasDiacritics(frontCleanName))) {
                resolvedFullName = frontCleanName
            }
        } else {
            val mrzName = effMrz?.fullName
            if (resolvedFullName.isEmpty() && !mrzName.isNullOrBlank()) {
                resolvedFullName = mrzName
            }
        }

        val resolvedDob = firstNonEmpty(
            chip.dateOfBirth,
            front?.birthDateDDMMYYYY,
            yymmddToDdMmYyyy(effMrz?.birthDateYYMMDD, isBirth = true),
        ).orEmpty()

        val resolvedExpiry = firstNonEmpty(
            chip.expiryDate,
            back?.expiryDate,
            front?.expiryDateDDMMYYYY,
            yymmddToDdMmYyyy(effMrz?.expiryDateYYMMDD, isBirth = false),
        ).orEmpty()

        val resolvedGender = firstNonEmpty(chip.gender, front?.gender, effMrz?.gender).orEmpty()
        val resolvedNationality = firstNonEmpty(chip.nationality, front?.nationality, effMrz?.nationality).orEmpty()
        val resolvedOrigin = firstNonEmpty(chip.placeOfOrigin, front?.placeOfOrigin, back?.placeOfBirth).orEmpty()
        val resolvedResidence = firstNonEmpty(chip.placeOfResidence, front?.placeOfResidence, back?.placeOfResidence).orEmpty()

        fun fillRaw(key: String, vararg candidates: String?) {
            val existing = mergedRaw[key]?.toString()?.trim()?.takeIf { it.isNotEmpty() && it != "null" }
            val chosen = existing ?: firstNonEmpty(*candidates) ?: return
            mergedRaw[key] = chosen
        }
        fillRaw("issueDate", back?.issueDate, effMrz?.issueDate)
        fillRaw("issuingAuthority", back?.issuingAuthority)
        fillRaw("personalIdentification", back?.personalIdentification)
        fillRaw("placeOfOrigin", resolvedOrigin)
        fillRaw("placeOfResidence", resolvedResidence)
        val currentMrz = mergedRaw["mrzRawLines"] as? List<*>
        if (currentMrz.isNullOrEmpty()) {
            val mrzLines = back?.mrzRawLines?.takeIf { it.isNotEmpty() } ?: effMrz?.rawLines.orEmpty()
            if (mrzLines.isNotEmpty()) mergedRaw["mrzRawLines"] = mrzLines
        }

        return chip.copy(
            citizenId = resolvedCitizenId,
            fullName = resolvedFullName,
            dateOfBirth = resolvedDob,
            gender = resolvedGender,
            nationality = resolvedNationality,
            placeOfOrigin = resolvedOrigin,
            placeOfResidence = resolvedResidence,
            expiryDate = resolvedExpiry,
            rawFields = mergedRaw,
        )
    }

    fun yymmddToDdMmYyyy(yymmdd: String?, isBirth: Boolean): String? {
        val clean = yymmdd?.trim().orEmpty()
        if (!Regex("^\\d{6}$").matches(clean)) return null
        val yy = clean.substring(0, 2).toIntOrNull() ?: return null
        val nowYy = LocalDate.now().year % 100
        val year = if (isBirth && yy > nowYy) 1900 + yy else 2000 + yy
        return "${clean.substring(4, 6)}/${clean.substring(2, 4)}/$year"
    }

    private fun extractLabeledValue(
        lines: List<String>,
        labelPatterns: List<Regex>,
        stopPatterns: List<Regex>,
        maxContinuationLines: Int,
    ): String? {
        for (i in lines.indices) {
            val line = lines[i]
            val match = labelPatterns.firstNotNullOfOrNull { it.find(line) } ?: continue
            val parts = mutableListOf<String>()

            var inlineRest = line.substring(match.range.last + 1).trim()
            inlineRest = inlineRest.replaceFirst(englishTailStrip, "").trim()
            inlineRest = inlineRest.replaceFirst(Regex("^[,;:/\\-]+\\s*"), "").trim()
            inlineRest = truncateAtStopPattern(inlineRest, stopPatterns)
            if (inlineRest.isNotEmpty() && !isEnglishHeaderOnly(inlineRest)) {
                parts.add(inlineRest)
            }

            var k = 1
            while (k <= maxContinuationLines + 1 && (i + k) < lines.size) {
                if (maxContinuationLines <= 1 && parts.isNotEmpty()) break
                val nextLine = lines[i + k].trim()
                if (nextLine.isEmpty()) break
                if (isEnglishHeaderOnly(nextLine)) {
                    k++
                    continue
                }
                if (stopPatterns.any { it.containsMatchIn(nextLine) } || looksLikeMrzLine(nextLine)) break

                var stripped = nextLine
                    .replaceFirst(englishTailStrip, "")
                    .replaceFirst(Regex("^[,;:/\\-]+\\s*"), "")
                    .trim()
                stripped = truncateAtStopPattern(stripped, stopPatterns)
                if (stripped.isNotEmpty() && !isEnglishHeaderOnly(stripped)) {
                    parts.add(stripped)
                    if (parts.size >= maxContinuationLines &&
                        (maxContinuationLines <= 1 || parts.joinToString(", ").length > 24)
                    ) {
                        break
                    }
                }
                k++
            }
            if (parts.isNotEmpty()) {
                return parts.joinToString(", ").replace(Regex("\\s*,\\s*,\\s*"), ", ").trim()
            }
        }
        return null
    }

    private fun truncateAtStopPattern(text: String, stopPatterns: List<Regex>): String {
        if (text.isEmpty()) return text
        var earliest = text.length
        for (sp in stopPatterns) {
            val m = sp.find(text)
            if (m != null && m.range.first > 0 && m.range.first < earliest) {
                earliest = m.range.first
            }
        }
        return if (earliest < text.length) {
            text.substring(0, earliest).replace(Regex("[,;:/\\-\\s]+$"), "").trim()
        } else {
            text
        }
    }

    private fun sanitizeOcrFullName(raw: String?): String? {
        if (raw.isNullOrBlank()) return null
        val kept = mutableListOf<String>()
        for (segRaw in raw.split(Regex("[,;|\\n]+"))) {
            val seg = segRaw
                .replaceFirst(englishTailStrip, "")
                .replace(Regex("^[,;:/\\-\\s]+|[,;:/\\-\\s]+$"), "")
                .trim()
            if (seg.isEmpty() || isEnglishHeaderOnly(seg)) continue
            if (frontStopLabels.any { it.containsMatchIn(seg) }) continue
            kept.add(seg)
        }
        return kept.takeIf { it.isNotEmpty() }?.joinToString(" ")?.replace(Regex("\\s+"), " ")?.trim()
    }

    private fun isEnglishHeaderOnly(text: String): Boolean {
        val clean = text
            .replace(Regex("[/,:;.\\-()]"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
            .lowercase(Locale.US)
        return clean in setOf(
            "full name", "full nane", "full nare",
            "date of birth", "date of bith",
            "sex", "nationality",
            "place of origin", "place of residence",
            "place of birth", "personal identification",
            "date of issue", "date of expiry", "place of issue",
        )
    }

    private fun looksLikeMrzLine(line: String): Boolean {
        val compact = line.replace(" ", "")
        return compact.length >= 20 &&
            (compact.contains("<<") || compact.startsWith("I<VNM") || compact.startsWith("IDVNM"))
    }

    private fun extractDateDdMmYyyy(text: String): String? {
        val numeric = Regex("\\b(\\d{1,2})[/\\-.](\\d{1,2})[/\\-.](19\\d{2}|20\\d{2})\\b").find(text)
            ?: Regex("\\b(\\d{1,2})[/\\-.](\\d{2})[/\\-.]?(19\\d{2}|20\\d{2})\\b").find(text)
            ?: Regex("\\b(\\d{2})[/\\-.]?(\\d{1,2})[/\\-.](19\\d{2}|20\\d{2})\\b").find(text)
        if (numeric != null) {
            val d = numeric.groupValues[1].toIntOrNull() ?: 0
            val m = numeric.groupValues[2].toIntOrNull() ?: 0
            val y = numeric.groupValues[3]
            if (d in 1..31 && m in 1..12) {
                return "%02d/%02d/%s".format(d, m, y)
            }
        }
        val vn = Regex("(\\d{1,2})\\s+tháng\\s+(\\d{1,2})\\s+năm\\s+(\\d{4})", RegexOption.IGNORE_CASE).find(text)
        if (vn != null) {
            val d = vn.groupValues[1].padStart(2, '0')
            val m = vn.groupValues[2].padStart(2, '0')
            val y = vn.groupValues[3]
            return "$d/$m/$y"
        }
        return null
    }

    private fun firstNonEmpty(vararg candidates: String?): String? =
        candidates.firstOrNull { !it.isNullOrBlank() }?.trim()
}
