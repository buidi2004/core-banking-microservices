package com.senhong.bank.nativeapp.feature.transfer

import com.senhong.bank.core.ekyc.qr.VietQrParser
import java.math.BigDecimal

/**
 * Kết quả phân tích thông minh thông tin chuyển tiền từ Văn bản & Mã QR (port 1-1 `smart_transfer_parser.dart`).
 */
data class ParsedTransferInfo(
    val accountNumber: String? = null,
    val bankName: String? = null,
    val bankBin: String? = null,
    val recipientName: String? = null,
    val amount: BigDecimal? = null,
    val note: String? = null,
    val rawText: String = "",
    val hasTransferInfo: Boolean = false,
)

object SmartTransferParser {
    private val BANKS = linkedMapOf(
        "vietcombank" to ("Vietcombank" to "970436"),
        "vcb" to ("Vietcombank" to "970436"),
        "mbbank" to ("MB Bank" to "970422"),
        "mb bank" to ("MB Bank" to "970422"),
        "mb" to ("MB Bank" to "970422"),
        "techcombank" to ("Techcombank" to "970407"),
        "tcb" to ("Techcombank" to "970407"),
        "bidv" to ("BIDV" to "970418"),
        "vietinbank" to ("VietinBank" to "970415"),
        "ctg" to ("VietinBank" to "970415"),
        "acb" to ("ACB" to "970416"),
        "vpbank" to ("VPBank" to "970432"),
        "vpb" to ("VPBank" to "970432"),
        "tpbank" to ("TPBank" to "970423"),
        "tpb" to ("TPBank" to "970423"),
        "sacombank" to ("Sacombank" to "970403"),
        "stb" to ("Sacombank" to "970403"),
        "hdbank" to ("HDBank" to "970437"),
        "hdb" to ("HDBank" to "970437"),
        "vib" to ("VIB" to "970441"),
        "shb" to ("SHB" to "970443"),
        "msb" to ("MSB" to "970426"),
        "ocb" to ("OCB" to "970448"),
        "agribank" to ("Agribank" to "970405"),
        "senbank" to ("Ví Sen Hồng" to "970499"),
        "sen hong" to ("Ví Sen Hồng" to "970499"),
        "senhong" to ("Ví Sen Hồng" to "970499"),
    )

    private val BANK_MATCHERS = BANKS.entries.map { (k, v) ->
        Triple(Regex("\\b${Regex.escape(k)}\\b", RegexOption.IGNORE_CASE), v.first, v.second)
    }

    private val STK_EXPLICIT_REGEX = Regex(
        """(?:stk|số\s*tk|so\s*tk|số\s*tài\s*khoản|so\s*tai\s*khoan|tài\s*khoản|tai\s*khoan|tk|acc)\s*[:\-]?\s*([0-9]{6,19})""",
        RegexOption.IGNORE_CASE,
    )
    private val PHONE_REGEX = Regex("""\b(0[35789][0-9]{8})\b""")
    private val DIGITS_REGEX = Regex("""\b([0-9]{8,16})\b""")
    private val AMOUNT_EXPLICIT_REGEX = Regex(
        """(?:số\s*tiền|so\s*tien|tiền|tien|ck|chuyển|chuyen|amount|st)\s*[:\-]?\s*([0-9.,]+)\s*(k|vnd|đ|d|triệu|trieu|tr|nghìn|nghin)?""",
        RegexOption.IGNORE_CASE,
    )
    private val UNIT_AMT_REGEX = Regex(
        """\b([0-9]+(?:[.,][0-9]+)?)\s*(k|vnd|đ|d|triệu|trieu|tr|nghìn|nghin)\b""",
        RegexOption.IGNORE_CASE,
    )
    private val NAME_REGEX = Regex(
        """(?:người\s*nhận|nguoi\s*nhan|chủ\s*tk|chu\s*tk|tên|ten|đến|den|tới|toi)\s*[:\-]?\s*([A-ZÀ-Ỹ\s]{3,35})""",
        RegexOption.IGNORE_CASE,
    )
    private val NOTE_REGEX = Regex(
        """(?:nội\s*dung|noi\s*dung|nd|lý\s*do|ly\s*do|lời\s*nhắn|loi\s*nhan|ghi\s*chú|ghi\s*chu|content|memo|msg)\s*[:\-]?\s*([^\n\r,;]+)""",
        RegexOption.IGNORE_CASE,
    )

    fun parse(input: String): ParsedTransferInfo {
        val text = input.trim()
        if (text.isEmpty()) return ParsedTransferInfo(rawText = text)

        // 1. EMVCo VietQR or senhong:// deep link
        val qrParsed = VietQrParser.parse(text)
        if (qrParsed != null) {
            return ParsedTransferInfo(
                accountNumber = qrParsed.recipientIdentifier,
                bankBin = qrParsed.bankBin,
                amount = qrParsed.amount,
                note = qrParsed.note,
                rawText = text,
                hasTransferInfo = true,
            )
        }

        // 2. Natural language text
        var matchedAccount: String? = null
        var matchedBankName: String? = null
        var matchedBankBin: String? = null
        var matchedRecipientName: String? = null
        var matchedAmount: BigDecimal? = null
        var matchedNote: String? = null

        val lower = text.lowercase()
        for ((regex, name, bin) in BANK_MATCHERS) {
            if (regex.containsMatchIn(lower)) {
                matchedBankName = name
                matchedBankBin = bin
                break
            }
        }

        matchedAccount = STK_EXPLICIT_REGEX.find(text)?.groupValues?.getOrNull(1)
            ?: PHONE_REGEX.find(text)?.groupValues?.getOrNull(1)
            ?: DIGITS_REGEX.find(text)?.groupValues?.getOrNull(1)

        val amtMatch = AMOUNT_EXPLICIT_REGEX.find(text)
        if (amtMatch != null) {
            matchedAmount = parseAmountValue(
                amtMatch.groupValues[1],
                amtMatch.groupValues.getOrNull(2)?.lowercase(),
            )
        }
        if (matchedAmount == null) {
            val unitMatch = UNIT_AMT_REGEX.find(text)
            if (unitMatch != null) {
                matchedAmount = parseAmountValue(
                    unitMatch.groupValues[1],
                    unitMatch.groupValues.getOrNull(2)?.lowercase(),
                )
            }
        }

        val nameCandidate = NAME_REGEX.find(text)?.groupValues?.getOrNull(1)?.trim()
        if (!nameCandidate.isNullOrEmpty() &&
            !nameCandidate.lowercase().contains("ngan hang") &&
            !nameCandidate.lowercase().contains("so tien")
        ) {
            matchedRecipientName = nameCandidate
        }

        matchedNote = NOTE_REGEX.find(text)?.groupValues?.getOrNull(1)?.trim()

        val hasInfo = matchedAccount != null ||
            (matchedBankName != null && matchedAmount != null) ||
            (matchedAmount != null && matchedAmount > BigDecimal.ZERO && lower.contains("chuyển"))

        return ParsedTransferInfo(
            accountNumber = matchedAccount,
            bankName = matchedBankName,
            bankBin = matchedBankBin,
            recipientName = matchedRecipientName,
            amount = matchedAmount,
            note = matchedNote,
            rawText = text,
            hasTransferInfo = hasInfo,
        )
    }

    private fun parseAmountValue(numRaw: String, unit: String?): BigDecimal? {
        val cleaned = when {
            unit in listOf("triệu", "trieu", "tr") -> numRaw.replace(",", ".")
            else -> numRaw.replace(".", "").replace(",", "")
        }
        val base = cleaned.toDoubleOrNull() ?: return null
        val multiplier = when (unit) {
            "k", "nghìn", "nghin" -> 1_000.0
            "triệu", "trieu", "tr" -> 1_000_000.0
            else -> 1.0
        }
        val vnd = (base * multiplier).toLong()
        return if (vnd > 0L) BigDecimal.valueOf(vnd) else null
    }
}

/**
 * Đọc số tiền thành chữ tiếng Việt (port 1-1 `CurrencyFormatter.toVietnameseWords`).
 */
fun toVietnameseWords(amount: BigDecimal): String {
    val n = amount.toLong()
    if (n <= 0L) return ""
    val units = arrayOf("", "nghìn", "triệu", "tỷ", "nghìn tỷ")
    val digits = arrayOf("không", "một", "hai", "ba", "bốn", "năm", "sáu", "bảy", "tám", "chín")

    fun readGroup(group: Int, showZeroHundred: Boolean): String {
        val h = group / 100
        val t = (group % 100) / 10
        val u = group % 10
        val sb = StringBuilder()
        if (h > 0 || showZeroHundred) {
            sb.append(digits[h]).append(" trăm ")
        }
        if (t == 0 && u > 0) {
            if (h > 0 || showZeroHundred) sb.append("lẻ ")
            sb.append(digits[u])
        } else if (t == 1) {
            sb.append("mười ")
            when (u) {
                1 -> sb.append("một")
                5 -> sb.append("lăm")
                else -> if (u > 0) sb.append(digits[u])
            }
        } else if (t > 1) {
            sb.append(digits[t]).append(" mươi ")
            when (u) {
                1 -> sb.append("mốt")
                4 -> sb.append("tư")
                5 -> sb.append("lăm")
                else -> if (u > 0) sb.append(digits[u])
            }
        }
        return sb.toString().trim()
    }

    val groups = mutableListOf<Int>()
    var temp = n
    while (temp > 0L) {
        groups.add((temp % 1000L).toInt())
        temp /= 1000L
    }

    val result = StringBuilder()
    for (i in groups.indices.reversed()) {
        val g = groups[i]
        if (g == 0) continue
        val showZeroHundred = i < groups.lastIndex
        val groupStr = readGroup(g, showZeroHundred)
        if (groupStr.isNotEmpty() && i < units.size) {
            result.append(groupStr)
            if (units[i].isNotEmpty()) result.append(' ').append(units[i])
            result.append(' ')
        }
    }
    val raw = result.toString().trim().replace(Regex("\\s+"), " ")
    if (raw.isEmpty()) return ""
    return raw.replaceFirstChar { it.uppercase() } + " đồng"
}
