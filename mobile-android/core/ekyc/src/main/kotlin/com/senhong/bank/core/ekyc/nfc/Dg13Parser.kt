package com.senhong.bank.core.ekyc.nfc

import java.time.LocalDate

/**
 * Dữ liệu bóc tách từ EF.DG13 (nhóm dữ liệu mở rộng) trên CCCD gắn chip Việt Nam.
 * Port 1-1 từ `packages/ekyc_sdk/lib/src/nfc/dg13_parser.dart` để Android Native
 * hiển thị đầy đủ thông tin định danh như bản Flutter.
 */
data class Dg13Data(
    val cccdNumber: String? = null,
    val fullName: String? = null,
    val dateOfBirth: String? = null,
    val gender: String? = null,
    val nationality: String? = null,
    val ethnicity: String? = null,
    val religion: String? = null,
    val placeOfOrigin: String? = null,
    val placeOfResidence: String? = null,
    val personalIdentification: String? = null,
    val issueDate: String? = null,
    val expiryDate: String? = null,
    val fatherName: String? = null,
    val motherName: String? = null,
    val spouseName: String? = null,
    val oldDocumentNumber: String? = null,
    val extractedTexts: List<String> = emptyList(),
) {
    fun asMap(): Map<String, Any?> = buildMap {
        cccdNumber?.let { put("cccdNumber", it) }
        fullName?.let { put("fullName", it) }
        dateOfBirth?.let { put("dateOfBirth", it) }
        gender?.let { put("gender", it) }
        nationality?.let { put("nationality", it) }
        ethnicity?.let { put("ethnicity", it) }
        religion?.let { put("religion", it) }
        placeOfOrigin?.let { put("placeOfOrigin", it) }
        placeOfResidence?.let { put("placeOfResidence", it) }
        personalIdentification?.let { put("personalIdentification", it) }
        issueDate?.let { put("issueDate", it) }
        expiryDate?.let { put("expiryDate", it) }
        fatherName?.let { put("fatherName", it) }
        motherName?.let { put("motherName", it) }
        spouseName?.let { put("spouseName", it) }
        oldDocumentNumber?.let { put("oldDocumentNumber", it) }
        if (extractedTexts.isNotEmpty()) put("extractedTexts", extractedTexts)
    }
}

/** Bộ giải mã BER-TLV / ASN.1 cho EF.DG13 của CCCD gắn chip Việt Nam. */
object Dg13Parser {
    private val cccd12Pattern = Regex("^\\d{12}$")
    private val oldCmndPattern = Regex("^\\d{9}$")
    private val ddmmyyyyPattern = Regex("^\\d{2}/\\d{2}/\\d{4}$")
    private val validCharPattern = Regex("[0-9A-Za-zÀ-ỹĐđ/,.,\\-\\s()]")
    private val visibleTextPattern = Regex("[0-9A-Za-zÀ-ỹĐđ][0-9A-Za-zÀ-ỹĐđ\\s,./\\-()]{1,}")

    private class BerNode(
        val tag: Int,
        val value: ByteArray,
        val isConstructed: Boolean,
        val children: List<BerNode>,
    )

    fun parse(raw: ByteArray): Dg13Data {
        if (raw.isEmpty()) return Dg13Data()

        val nodes = parseBerTlvList(raw)
        val tagged = LinkedHashMap<Int, MutableList<String>>()
        val orderedTexts = ArrayList<String>()
        val seenOrdered = HashSet<String>()

        fun collectLeafTexts(node: BerNode, out: MutableList<String>) {
            if (node.isConstructed && node.children.isNotEmpty()) {
                node.children.forEach { collectLeafTexts(it, out) }
                return
            }
            if (node.tag == 0x02 || node.tag == 0x06 || node.tag == 0x01) return
            cleanDecodedString(decodeBytes(node.value))?.let { out.add(it) }
        }

        fun walkNode(node: BerNode) {
            if ((node.tag == 0x30 || node.tag == 0x31) && node.children.size >= 2) {
                val first = node.children.first()
                if (first.tag == 0x02 && first.value.isNotEmpty() && first.value.size <= 2) {
                    val fieldId = decodePositiveInt(first.value)
                    if (fieldId != null && fieldId in 1..30) {
                        val values = ArrayList<String>()
                        for (i in 1 until node.children.size) {
                            collectLeafTexts(node.children[i], values)
                        }
                        if (values.isNotEmpty()) {
                            tagged.getOrPut(fieldId) { ArrayList() }.addAll(values)
                        }
                        values.forEach { if (seenOrdered.add(it)) orderedTexts.add(it) }
                        return
                    }
                }
            }

            if (node.isConstructed && node.children.isNotEmpty()) {
                node.children.forEach { walkNode(it) }
                return
            }

            if (node.tag == 0x02 || node.tag == 0x06 || node.tag == 0x01) return
            cleanDecodedString(decodeBytes(node.value))?.let {
                if (seenOrdered.add(it)) orderedTexts.add(it)
            }
        }

        nodes.forEach { walkNode(it) }

        if (tagged.isEmpty() && orderedTexts.isEmpty()) {
            return mapPositionalFields(fallbackVisibleStrings(raw), tagged)
        }

        return if (hasCanonicalC06TagMap(tagged)) {
            mapKeyedC06Fields(tagged, orderedTexts)
        } else {
            mapPositionalFields(orderedTexts, tagged)
        }
    }

    private fun hasCanonicalC06TagMap(tagged: Map<Int, List<String>>): Boolean {
        if (tagged.isEmpty()) return false
        val tag1 = tagged[1]?.firstOrNull()?.trim()
        if (tag1 != null && cccd12Pattern.matches(tag1)) return true
        val tag3 = tagged[3]?.firstOrNull()?.trim()
        return tagged.size >= 5 && tag3 != null && ddmmyyyyPattern.matches(tag3)
    }

    private fun mapKeyedC06Fields(
        tagged: Map<Int, List<String>>,
        orderedTexts: List<String>,
    ): Dg13Data {
        fun firstVal(id: Int): String? {
            val list = tagged[id] ?: return null
            if (list.isEmpty()) return null
            val joined = list.map { it.trim() }.filter { it.isNotEmpty() }.joinToString(", ")
            return joined.ifEmpty { null }
        }

        var cccdNumber = firstVal(1)
        if (cccdNumber != null && !cccd12Pattern.matches(cccdNumber)) {
            cccdNumber = findFirstMatch(orderedTexts, cccd12Pattern)
        }

        val dob = normalizeDateString(firstVal(3))
        val gender = normalizeGender(firstVal(4))

        var personalId = firstVal(10)
        var issueDate = normalizeDateString(firstVal(11))
        var expiryDate = normalizeDateString(firstVal(12))

        val trio = listOf(firstVal(10), firstVal(11), firstVal(12))
        val trioDates = ArrayList<String>()
        val trioNonDates = ArrayList<String>()
        trio.forEach { v ->
            if (v.isNullOrEmpty()) return@forEach
            if (ddmmyyyyPattern.matches(v)) trioDates.add(v) else trioNonDates.add(v)
        }
        if (trioDates.size >= 2) {
            trioDates.sortWith(::compareDdMmYyyy)
            issueDate = trioDates.first()
            expiryDate = trioDates.last()
            if (trioNonDates.isNotEmpty()) personalId = trioNonDates.first()
        } else if (trioDates.size == 1 && issueDate == null && expiryDate == null) {
            expiryDate = trioDates.first()
            if (trioNonDates.isNotEmpty() && personalId == null) personalId = trioNonDates.first()
        }

        var fatherName: String? = null
        var motherName: String? = null
        var spouseName: String? = null
        var oldCmnd: String? = null

        val tailEntries = ArrayList<Pair<Int, String>>()
        for (id in 13..16) {
            val list = tagged[id] ?: continue
            for (item in list) {
                val v = item.trim()
                if (v.isEmpty()) continue
                if ((oldCmndPattern.matches(v) || cccd12Pattern.matches(v)) &&
                    v != cccdNumber && oldCmnd == null
                ) {
                    oldCmnd = v
                } else {
                    tailEntries.add(id to v)
                }
            }
        }

        tailEntries.forEach { (id, value) ->
            when {
                id == 13 && fatherName == null -> fatherName = value
                id == 14 && motherName == null -> motherName = value
                spouseName == null -> spouseName = value
                fatherName == null -> fatherName = value
                motherName == null -> motherName = value
            }
        }

        return Dg13Data(
            cccdNumber = cccdNumber,
            fullName = firstVal(2),
            dateOfBirth = dob,
            gender = gender,
            nationality = firstVal(5),
            ethnicity = firstVal(6),
            religion = firstVal(7),
            placeOfOrigin = firstVal(8),
            placeOfResidence = firstVal(9),
            personalIdentification = personalId,
            issueDate = issueDate,
            expiryDate = expiryDate,
            fatherName = fatherName,
            motherName = motherName,
            spouseName = spouseName,
            oldDocumentNumber = oldCmnd,
            extractedTexts = orderedTexts,
        )
    }

    private fun mapPositionalFields(
        texts: List<String>,
        tagged: Map<Int, List<String>>,
    ): Dg13Data {
        if (texts.isEmpty()) return Dg13Data()

        val items = ArrayList(texts)
        var cccdNumber: String?
        if (items.isNotEmpty() && cccd12Pattern.matches(items.first())) {
            cccdNumber = items.removeAt(0)
        } else {
            cccdNumber = findFirstMatch(items, cccd12Pattern)
        }

        if (items.isEmpty()) {
            return Dg13Data(cccdNumber = cccdNumber, extractedTexts = texts)
        }

        val isCompactNewCard = items.size <= 6 ||
            (items.size <= 8 && items.size > 5 &&
                ddmmyyyyPattern.matches(items[5]) && !looksLikeReligion(items[5]))

        if (isCompactNewCard) {
            val fullName = items.getOrNull(0)
            val dob = normalizeDateString(items.getOrNull(1))
            val gender = normalizeGender(items.getOrNull(2))
            val nationality = items.getOrNull(3)
            val placeOfOrigin = items.getOrNull(4)
            var expiryDate = normalizeDateString(items.getOrNull(5))
            var placeOfResidence: String? = null
            var issueDate: String? = null

            for (i in 5 until items.size) {
                val v = items[i]
                if (ddmmyyyyPattern.matches(v)) {
                    if (expiryDate == null) {
                        expiryDate = v
                    } else if (compareDdMmYyyy(v, expiryDate) < 0) {
                        issueDate = v
                    } else {
                        if (issueDate == null) issueDate = expiryDate
                        expiryDate = v
                    }
                } else if (placeOfResidence == null && i > 4) {
                    placeOfResidence = v
                }
            }

            return Dg13Data(
                cccdNumber = cccdNumber,
                fullName = fullName,
                dateOfBirth = dob,
                gender = gender,
                nationality = nationality,
                placeOfOrigin = placeOfOrigin,
                placeOfResidence = placeOfResidence,
                issueDate = issueDate,
                expiryDate = expiryDate,
                extractedTexts = texts,
            )
        }

        val fullName = items.getOrNull(0)
        val dob = normalizeDateString(items.getOrNull(1))
        val gender = normalizeGender(items.getOrNull(2))
        val nationality = items.getOrNull(3)
        val ethnicity = items.getOrNull(4)
        val religion = items.getOrNull(5)
        val placeOfOrigin = items.getOrNull(6)
        val placeOfResidence = items.getOrNull(7)

        var personalIdentification: String? = null
        var issueDate: String? = null
        var expiryDate: String? = null
        var oldCmnd: String? = null
        val trailingDates = ArrayList<String>()
        val trailingNonDates = ArrayList<String>()

        for (i in 8 until items.size) {
            val value = items[i]
            if (ddmmyyyyPattern.matches(value)) {
                trailingDates.add(value)
            } else if ((oldCmndPattern.matches(value) || cccd12Pattern.matches(value)) &&
                value != cccdNumber && oldCmnd == null
            ) {
                oldCmnd = value
            } else {
                trailingNonDates.add(value)
            }
        }

        if (trailingDates.size >= 2) {
            trailingDates.sortWith(::compareDdMmYyyy)
            issueDate = trailingDates.first()
            expiryDate = trailingDates.last()
        } else if (trailingDates.size == 1) {
            expiryDate = trailingDates.first()
        }

        if (trailingNonDates.isNotEmpty()) personalIdentification = trailingNonDates.first()
        val fatherName = trailingNonDates.getOrNull(1)
        val motherName = trailingNonDates.getOrNull(2)
        val spouseName = trailingNonDates.getOrNull(3)

        return Dg13Data(
            cccdNumber = cccdNumber,
            fullName = fullName,
            dateOfBirth = dob,
            gender = gender,
            nationality = nationality,
            ethnicity = ethnicity,
            religion = religion,
            placeOfOrigin = placeOfOrigin,
            placeOfResidence = placeOfResidence,
            personalIdentification = personalIdentification,
            issueDate = issueDate,
            expiryDate = expiryDate,
            fatherName = fatherName,
            motherName = motherName,
            spouseName = spouseName,
            oldDocumentNumber = oldCmnd,
            extractedTexts = texts,
        )
    }

    private fun parseBerTlvList(bytes: ByteArray): List<BerNode> {
        val result = ArrayList<BerNode>()
        var offset = 0

        while (offset < bytes.size) {
            val b = bytes[offset].toInt() and 0xFF
            if (b == 0x00 || b == 0xFF) {
                offset++
                continue
            }

            val firstByte = bytes[offset++].toInt() and 0xFF
            val isConstructed = (firstByte and 0x20) != 0
            var tag = firstByte

            if ((firstByte and 0x1F) == 0x1F) {
                while (offset < bytes.size) {
                    val next = bytes[offset++].toInt() and 0xFF
                    tag = (tag shl 8) or next
                    if ((next and 0x80) == 0) break
                }
            }

            if (offset >= bytes.size) break
            val lenByte = bytes[offset++].toInt() and 0xFF
            var length: Int
            if ((lenByte and 0x80) == 0) {
                length = lenByte
            } else {
                val count = lenByte and 0x7F
                if (count == 0 || count > 4 || offset + count > bytes.size) break
                length = 0
                repeat(count) {
                    length = (length shl 8) or (bytes[offset++].toInt() and 0xFF)
                }
            }

            if (length < 0 || offset + length > bytes.size) break

            val value = bytes.copyOfRange(offset, offset + length)
            offset += length
            val children = if (isConstructed) parseBerTlvList(value) else emptyList()
            result.add(BerNode(tag, value, isConstructed, children))
        }

        return result
    }

    private fun decodePositiveInt(bytes: ByteArray): Int? {
        if (bytes.isEmpty() || bytes.size > 3) return null
        var value = 0
        bytes.forEach { value = (value shl 8) or (it.toInt() and 0xFF) }
        return value
    }

    private fun decodeBytes(bytes: ByteArray): String = String(bytes, Charsets.UTF_8)

    private fun cleanDecodedString(raw: String): String? {
        val cleaned = raw
            .replace('\u0000', ' ')
            .replace(Regex("[\\x00-\\x1F\\x7F]+"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
        if (cleaned.isEmpty()) return null
        val validChars = validCharPattern.findAll(cleaned).count()
        if (validChars.toDouble() / cleaned.length < 0.7) return null
        return cleaned
    }

    private fun fallbackVisibleStrings(rawBytes: ByteArray): List<String> {
        val decoded = decodeBytes(rawBytes)
        val out = ArrayList<String>()
        visibleTextPattern.findAll(decoded).forEach { match ->
            val s = match.value.replace(Regex("\\s+"), " ").trim()
            if (s.length >= 2) out.add(s)
        }
        return out
    }

    private fun normalizeDateString(raw: String?): String? {
        val clean = raw?.trim().orEmpty()
        if (clean.isEmpty()) return null
        Regex("^(\\d{1,2})[/.\\-](\\d{1,2})[/.\\-](\\d{4})$").matchEntire(clean)?.let { m ->
            return formatDateIfValid(
                m.groupValues[3].toInt(),
                m.groupValues[2].toInt(),
                m.groupValues[1].toInt(),
            )
        }
        val ymd = Regex("^(\\d{4})[-/.](\\d{1,2})[-/.](\\d{1,2})$").matchEntire(clean)
            ?: Regex("^(\\d{4})(\\d{2})(\\d{2})$").matchEntire(clean)
        if (ymd != null) {
            return formatDateIfValid(
                ymd.groupValues[1].toInt(),
                ymd.groupValues[2].toInt(),
                ymd.groupValues[3].toInt(),
            )
        }
        return null
    }

    private fun formatDateIfValid(year: Int, month: Int, day: Int): String? {
        val date = runCatching { LocalDate.of(year, month, day) }.getOrNull() ?: return null
        return "%02d/%02d/%04d".format(date.dayOfMonth, date.monthValue, date.year)
    }

    private fun normalizeGender(raw: String?): String? {
        val value = raw?.trim().orEmpty()
        if (value.isEmpty()) return null
        return when (value.lowercase()) {
            "m", "male", "nam" -> "Nam"
            "f", "female", "nữ", "nu" -> "Nữ"
            else -> value
        }
    }

    private fun looksLikeReligion(value: String): Boolean {
        val lower = value.trim().lowercase()
        return lower == "không" || lower == "khong" ||
            lower.contains("phật") || lower.contains("công giáo") ||
            lower.contains("thiên chúa") || lower.contains("tin lành") ||
            lower.contains("cao đài") || lower.contains("hòa hảo")
    }

    private fun findFirstMatch(items: List<String>, pattern: Regex): String? =
        items.asSequence().map { it.trim() }.firstOrNull { pattern.matches(it) }

    private fun compareDdMmYyyy(a: String, b: String): Int {
        val pa = a.split('/')
        val pb = b.split('/')
        if (pa.size != 3 || pb.size != 3) return a.compareTo(b)
        return "${pa[2]}${pa[1]}${pa[0]}".compareTo("${pb[2]}${pb[1]}${pb[0]}")
    }
}
