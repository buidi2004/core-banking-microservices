package com.senhong.ekyc_sdk.card

import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import java.nio.ByteBuffer
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class CardAutoScannerUnitTest {

    @Test
    fun `SafeTaskExecutor absorbs post-shutdown tasks without RejectedExecutionException`() {
        val exec = SafeTaskExecutor.newDaemonSingleThreadExecutor("test-safe")
        exec.shutdownNow()
        val rejected = AtomicBoolean(false)
        val wrapped = SafeTaskExecutor.wrap(exec) { rejected.set(true) }

        // Must never throw RejectedExecutionException even after executor termination
        wrapped.execute { }
        assertTrue(rejected.get())
    }

    @Test
    fun `CardFrameQualityAnalyzer distinguishes blurry flat frames from sharp high-contrast frames`() {
        val width = 120
        val height = 80

        val blurryBytes = ByteArray(width * height) { 128.toByte() }
        val blurry = CardFrameQualityAnalyzer.analyzeLumaBuffer(
            buffer = ByteBuffer.wrap(blurryBytes),
            rowStride = width,
            pixelStride = 1,
            width = width,
            height = height,
        )
        assertTrue(blurry.sharpnessScore < 10.0)
        assertEquals(0.0, blurry.glareRatio)

        // Checkerboard high-contrast text-like texture inside ROI
        val sharpBytes = ByteArray(width * height) { idx ->
            val x = idx % width
            val y = idx / width
            if (((x + y) % 2) == 0) 210.toByte() else 30.toByte()
        }
        val sharp = CardFrameQualityAnalyzer.analyzeLumaBuffer(
            buffer = ByteBuffer.wrap(sharpBytes),
            rowStride = width,
            pixelStride = 1,
            width = width,
            height = height,
        )
        assertTrue(sharp.sharpnessScore > 100.0)
        assertEquals(0.0, sharp.glareRatio)
    }

    @Test
    fun `CardFrameQualityAnalyzer detects excessive glare and sorts OCR lines top-to-bottom`() {
        val width = 120
        val height = 80
        // Bright matte white CCCD card background (~246) must not trigger false glare warning
        val matteWhiteBytes = ByteArray(width * height) { 246.toByte() }
        val matteWhiteMetrics = CardFrameQualityAnalyzer.analyzeLumaBuffer(
            buffer = ByteBuffer.wrap(matteWhiteBytes),
            rowStride = width,
            pixelStride = 1,
            width = width,
            height = height,
        )
        assertEquals(0.0, matteWhiteMetrics.glareRatio)

        val glareBytes = ByteArray(width * height) { 252.toByte() }
        val glareMetrics = CardFrameQualityAnalyzer.analyzeLumaBuffer(
            buffer = ByteBuffer.wrap(glareBytes),
            rowStride = width,
            pixelStride = 1,
            width = width,
            height = height,
        )
        assertTrue(glareMetrics.glareRatio > 0.9)

        val sorted = CardFrameQualityAnalyzer.sortOcrLines(
            listOf(
                OcrTextLine("NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<", top = 280, left = 40),
                OcrTextLine("IDVNM0990001232079099000123<<<", top = 210, left = 40),
                OcrTextLine("9901015M3901012VNM<<<<<<<<<<<8", top = 245, left = 40),
                OcrTextLine("   ", top = 10, left = 10),
            ),
        )
        assertEquals(
            listOf(
                "IDVNM0990001232079099000123<<<",
                "9901015M3901012VNM<<<<<<<<<<<8",
                "NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<",
            ),
            sorted,
        )
    }
}
