package com.senhong.ekyc_sdk.card

import androidx.camera.core.ImageProxy
import java.nio.ByteBuffer
import kotlin.math.abs

internal data class CardQualityMetrics(
    val sharpnessScore: Double,
    val glareRatio: Double,
)

internal data class OcrTextLine(
    val text: String,
    val top: Int,
    val left: Int,
)

/**
 * Pure Kotlin quality evaluator for CCCD Auto-Scan Y-plane frames & OCR line ordering.
 */
internal object CardFrameQualityAnalyzer {

    fun analyzeImageProxy(image: ImageProxy): CardQualityMetrics {
        if (image.planes.isEmpty()) return CardQualityMetrics(0.0, 0.0)
        val yPlane = image.planes[0]
        return analyzeLumaBuffer(
            buffer = yPlane.buffer,
            rowStride = yPlane.rowStride,
            pixelStride = yPlane.pixelStride,
            width = image.width,
            height = image.height,
        )
    }

    fun analyzeLumaBuffer(
        buffer: ByteBuffer,
        rowStride: Int,
        pixelStride: Int,
        width: Int,
        height: Int,
    ): CardQualityMetrics {
        if (width < 16 || height < 16) return CardQualityMetrics(0.0, 0.0)
        val dup = buffer.duplicate().apply { rewind() }
        val limit = dup.limit()
        if (limit <= 0) return CardQualityMetrics(0.0, 0.0)

        val startX = (width * 0.12).toInt().coerceIn(2, width - 4)
        val endX = (width * 0.88).toInt().coerceIn(startX + 2, width - 2)
        val startY = (height * 0.20).toInt().coerceIn(2, height - 4)
        val endY = (height * 0.80).toInt().coerceIn(startY + 2, height - 2)

        val step = maxOf(2, minOf(width, height) / 240)

        var gradSum = 0.0
        var glareCount = 0
        var sampleCount = 0

        fun lumaAt(x: Int, y: Int): Int {
            val idx = y * rowStride + x * pixelStride
            if (idx !in 0 until limit) return 0
            return dup.get(idx).toInt() and 0xFF
        }

        var y = startY
        while (y < endY) {
            var x = startX
            while (x < endX) {
                val c = lumaAt(x, y)
                val right = lumaAt(x + 1, y)
                val down = lumaAt(x, y + 1)
                val left = lumaAt(x - 1, y)
                val up = lumaAt(x, y - 1)
                val lap = abs(4 * c - left - right - up - down)
                val edge = abs(c - right) + abs(c - down)
                gradSum += (lap + edge).toDouble()
                if (c >= 250) {
                    glareCount++
                }
                sampleCount++
                x += step
            }
            y += step
        }

        if (sampleCount == 0) return CardQualityMetrics(0.0, 0.0)
        val avgEnergy = gradSum / sampleCount.toDouble()
        val glareRatio = glareCount.toDouble() / sampleCount.toDouble()
        // Normalize average gradient energy into an intuitive 0..500+ sharpness score.
        val sharpness = (avgEnergy * 6.0).coerceIn(0.0, 1000.0)
        return CardQualityMetrics(sharpnessScore = sharpness, glareRatio = glareRatio)
    }

    fun sortOcrLines(lines: List<OcrTextLine>): List<String> {
        return lines
            .asSequence()
            .map { it.copy(text = it.text.trim()) }
            .filter { it.text.isNotEmpty() }
            .sortedWith(compareBy<OcrTextLine> { it.top }.thenBy { it.left })
            .map { it.text }
            .toList()
    }
}
