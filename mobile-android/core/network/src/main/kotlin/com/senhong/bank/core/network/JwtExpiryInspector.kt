package com.senhong.bank.core.network

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.longOrNull
import java.util.Base64

/**
 * Đọc trường `exp` (epoch seconds) của JWT mà không phụ thuộc thư viện bên ngoài hay Android Base64.
 */
object JwtExpiryInspector {
    private val json = Json { ignoreUnknownKeys = true }

    fun extractExpSeconds(jwt: String): Long? {
        val parts = jwt.split('.')
        if (parts.size < 2) return null
        return runCatching {
            val payloadBytes = Base64.getUrlDecoder().decode(parts[1])
            val payloadJson = json.parseToJsonElement(String(payloadBytes, Charsets.UTF_8)) as? JsonObject
            (payloadJson?.get("exp") as? JsonPrimitive)?.longOrNull
        }.getOrNull()
    }

    fun isExpiringSoon(
        jwt: String,
        nowEpochSeconds: Long = System.currentTimeMillis() / 1000L,
        leewaySeconds: Long = 30L,
    ): Boolean {
        val exp = extractExpSeconds(jwt) ?: return false
        return exp - nowEpochSeconds <= leewaySeconds
    }
}
