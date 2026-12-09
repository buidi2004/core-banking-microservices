package com.senhong.bank.core.ekyc.qr

import java.math.BigDecimal

/**
 * Kết quả phân tích mã QR thanh toán (chuẩn EMVCo VietQR NAPAS hoặc mã ví Sen Hồng).
 */
data class ParsedQrPayment(
    val rawPayload: String,
    val recipientIdentifier: String,
    val bankBin: String? = null,
    val amount: BigDecimal? = null,
    val note: String? = null,
    val isVietQr: Boolean = false,
)

object VietQrParser {
    private val UUID_REGEX = Regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$")
    private val PHONE_REGEX = Regex("^(\\+?84|0)[35789]\\d{8}$")

    fun parse(raw: String): ParsedQrPayment? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null

        // 1. EMVCo VietQR (luôn bắt đầu bằng Payload Format Indicator "000201")
        if (trimmed.startsWith("000201")) {
            val rootTlvs = parseTlv(trimmed)
            val merchantAccount = rootTlvs["38"] ?: rootTlvs["26"]
            var bankBin: String? = null
            var accountNumber: String? = null

            if (!merchantAccount.isNullOrEmpty()) {
                val sub38 = parseTlv(merchantAccount)
                val beneficiaryOrg = sub38["01"]
                if (!beneficiaryOrg.isNullOrEmpty()) {
                    val benTlv = parseTlv(beneficiaryOrg)
                    bankBin = benTlv["00"]
                    accountNumber = benTlv["01"]
                } else {
                    accountNumber = sub38["01"] ?: sub38["02"]
                }
            }

            val amount = rootTlvs["54"]?.toBigDecimalOrNull()
            val note = rootTlvs["62"]?.let { parseTlv(it)["08"] }

            if (!accountNumber.isNullOrBlank()) {
                return ParsedQrPayment(
                    rawPayload = trimmed,
                    recipientIdentifier = accountNumber,
                    bankBin = bankBin,
                    amount = amount,
                    note = note,
                    isVietQr = true,
                )
            }
        }

        // 2. Deep link senhong://transfer?to=...&amount=...&note=...
        if (trimmed.startsWith("senhong://", ignoreCase = true)) {
            val query = trimmed.substringAfter('?', "")
            val params = query.split('&')
                .mapNotNull { part ->
                    val idx = part.indexOf('=')
                    if (idx > 0) part.substring(0, idx) to part.substring(idx + 1) else null
                }.toMap()
            val to = params["to"] ?: params["walletId"] ?: params["phone"] ?: params["account"]
            if (!to.isNullOrBlank()) {
                return ParsedQrPayment(
                    rawPayload = trimmed,
                    recipientIdentifier = to,
                    amount = params["amount"]?.toBigDecimalOrNull(),
                    note = params["note"],
                    isVietQr = false,
                )
            }
        }

        // 3. Plain Wallet UUID hoặc SĐT Việt Nam
        val cleanPhone = trimmed.replace(Regex("[\\s.-]"), "")
        if (UUID_REGEX.matches(trimmed) || PHONE_REGEX.matches(cleanPhone)) {
            return ParsedQrPayment(
                rawPayload = trimmed,
                recipientIdentifier = if (UUID_REGEX.matches(trimmed)) trimmed else cleanPhone,
                isVietQr = false,
            )
        }

        return null
    }

    internal fun parseTlv(input: String): Map<String, String> {
        val result = LinkedHashMap<String, String>()
        var idx = 0
        while (idx + 4 <= input.length) {
            val tag = input.substring(idx, idx + 2)
            val len = input.substring(idx + 2, idx + 4).toIntOrNull() ?: break
            idx += 4
            if (len < 0 || idx + len > input.length) break
            result[tag] = input.substring(idx, idx + len)
            idx += len
        }
        return result
    }
}
