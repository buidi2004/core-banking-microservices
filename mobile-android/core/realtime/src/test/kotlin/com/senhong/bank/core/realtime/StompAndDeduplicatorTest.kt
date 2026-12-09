package com.senhong.bank.core.realtime

import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class StompAndDeduplicatorTest {

    @Test
    fun stompCodec_encodesConnectAndDecodesMessageFrame() {
        val connect = StompFrameCodec.encodeConnect(accessToken = "tok-123")
        assertTrue(connect.startsWith("CONNECT\n"))
        assertTrue(connect.contains("Authorization:Bearer tok-123\n"))
        assertTrue(connect.endsWith("\u0000"))

        val rawMessage = "MESSAGE\ndestination:/topic/wallets/w1/notifications\n\n{\"transactionId\":\"tx1\",\"status\":\"COMPLETED\"}\u0000"
        val frame = StompFrameCodec.decode(rawMessage)
        assertNotNull(frame)
        assertEquals("MESSAGE", frame!!.command)
        assertEquals("/topic/wallets/w1/notifications", frame.headers["destination"])
        assertEquals("{\"transactionId\":\"tx1\",\"status\":\"COMPLETED\"}", frame.body)
    }

    @Test
    fun deduplicator_dropsDuplicatesWithin30SecondsAndAllowsAfterWindow() {
        var nowMs = 1_000L
        val deduplicator = NotificationDeduplicator(windowMs = 30_000L, clockMs = { nowMs })

        val payload = buildJsonObject {
            put("transactionId", "tx-999")
            put("status", "COMPLETED")
            put("walletId", "w-1")
        }

        assertTrue(deduplicator.shouldEmit(payload))
        nowMs += 5_000L
        assertFalse(deduplicator.shouldEmit(payload))

        // Khác status (vd PENDING -> COMPLETED) vẫn được phép emit
        val nextStatusPayload = buildJsonObject {
            put("transactionId", "tx-999")
            put("status", "REVERSED")
            put("walletId", "w-1")
        }
        assertTrue(deduplicator.shouldEmit(nextStatusPayload))

        // Sau 30s cửa sổ dedupe hết hạn
        nowMs += 31_000L
        assertTrue(deduplicator.shouldEmit(payload))
    }
}
