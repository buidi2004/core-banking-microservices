package com.senhong.bank.core.realtime

/**
 * Codec STOMP 1.2 gọn nhẹ chạy trực tiếp trên OkHttp WebSocket.
 * Tương thích 100% Spring WebSocket STOMP (`/ws-native`) của notification-service.
 */
data class StompFrame(
    val command: String,
    val headers: Map<String, String> = emptyMap(),
    val body: String = "",
)

object StompFrameCodec {
    private const val NULL_CHAR = '\u0000'

    fun encodeConnect(
        accessToken: String,
        heartbeatOutgoingMs: Long = 10_000L,
        heartbeatIncomingMs: Long = 10_000L,
    ): String {
        return buildString {
            append("CONNECT\n")
            append("accept-version:1.2,1.1\n")
            append("heart-beat:$heartbeatOutgoingMs,$heartbeatIncomingMs\n")
            append("Authorization:Bearer $accessToken\n")
            append("\n")
            append(NULL_CHAR)
        }
    }

    fun encodeSubscribe(id: String, destination: String): String {
        return buildString {
            append("SUBSCRIBE\n")
            append("id:$id\n")
            append("destination:$destination\n")
            append("ack:auto\n")
            append("\n")
            append(NULL_CHAR)
        }
    }

    fun encodeDisconnect(): String = "DISCONNECT\n\n$NULL_CHAR"

    fun decode(raw: String): StompFrame? {
        val trimmed = raw.trimStart('\r', '\n')
        if (trimmed.isEmpty() || trimmed == "\u0000") return null

        val clean = trimmed.trimEnd(NULL_CHAR)
        val splitIndex = clean.indexOf("\n\n")
        val headerBlock: String
        val body: String
        if (splitIndex >= 0) {
            headerBlock = clean.substring(0, splitIndex)
            body = clean.substring(splitIndex + 2)
        } else {
            headerBlock = clean
            body = ""
        }

        val lines = headerBlock.lines().filter { it.isNotEmpty() }
        if (lines.isEmpty()) return null

        val command = lines.first().trim()
        val headers = LinkedHashMap<String, String>()
        for (i in 1 until lines.size) {
            val colon = lines[i].indexOf(':')
            if (colon > 0) {
                val key = lines[i].substring(0, colon).trim()
                val value = lines[i].substring(colon + 1).trim()
                headers[key] = value
            }
        }
        return StompFrame(command = command, headers = headers, body = body)
    }
}
