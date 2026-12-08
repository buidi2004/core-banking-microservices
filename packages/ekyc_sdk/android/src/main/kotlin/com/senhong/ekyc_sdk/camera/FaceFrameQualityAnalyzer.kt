package com.senhong.ekyc_sdk.camera

import android.graphics.Rect
import androidx.camera.core.ImageProxy
import java.nio.ByteBuffer
import kotlin.math.abs

internal data class FaceQualityConfig(
    val minSharpnessScore: Double = 14.0,
    val minBrightness: Double = 40.0,
    val maxBrightness: Double = 228.0,
    val maxHighlightRatio: Double = 0.30,
    val maxShadowRatio: Double = 0.42,
    val maxSymmetryDiff: Double = 0.48,
    val requiredStableFrames: Int = 3,
    val minChallengeStableFrames: Int = 2,
) {
    companion object {
        fun fromMap(raw: Map<*, *>?): FaceQualityConfig {
            if (raw == null) return FaceQualityConfig()
            return FaceQualityConfig(
                minSharpnessScore = (raw["minSharpnessScore"] as? Number)?.toDouble() ?: 14.0,
                minBrightness = (raw["minBrightness"] as? Number)?.toDouble() ?: 40.0,
                maxBrightness = (raw["maxBrightness"] as? Number)?.toDouble() ?: 228.0,
                maxHighlightRatio = (raw["maxHighlightRatio"] as? Number)?.toDouble() ?: 0.30,
                maxShadowRatio = (raw["maxShadowRatio"] as? Number)?.toDouble() ?: 0.42,
                maxSymmetryDiff = (raw["maxSymmetryDiff"] as? Number)?.toDouble() ?: 0.48,
                requiredStableFrames = ((raw["requiredStableFrames"] as? Number)?.toInt() ?: 3).coerceIn(1, 15),
                minChallengeStableFrames = ((raw["minChallengeStableFrames"] as? Number)?.toInt() ?: 2).coerceIn(1, 5),
            )
        }
    }
}

internal data class FaceQualityResult(
    val passed: Boolean,
    val hintCode: String,
    val hintMessage: String,
    val sharpnessScore: Double,
    val meanBrightness: Double,
    val highlightRatio: Double,
    val shadowRatio: Double,
    val symmetryDiff: Double,
    val compositeScore: Double,
)

/**
 * Pure Kotlin Y-plane IQA for Android CameraX face frames.
 * Thresholds mirror backend `image_quality.py` so bad frames are rejected on-device before upload.
 */
internal object FaceFrameQualityAnalyzer {

    /**
     * Do nhanh do sang trung binh vung trung tam Y-plane (ngay ca khi chua phat hien khuon mat)
     * de tu dong bat den bu sang man hinh trong phong toi.
     */
    fun measureCenterFrameBrightness(image: ImageProxy): Double? {
        if (image.planes.isEmpty() || image.width < 16 || image.height < 16) return null
        val yPlane = image.planes[0]
        return measureCenterLumaBrightness(
            buffer = yPlane.buffer,
            rowStride = yPlane.rowStride,
            pixelStride = yPlane.pixelStride,
            imageWidth = image.width,
            imageHeight = image.height,
        )
    }

    internal fun measureCenterLumaBrightness(
        buffer: ByteBuffer,
        rowStride: Int,
        pixelStride: Int,
        imageWidth: Int,
        imageHeight: Int,
    ): Double? {
        if (imageWidth < 16 || imageHeight < 16) return null
        val dup = buffer.duplicate().apply { rewind() }
        val limit = dup.limit()
        if (limit <= 0) return null

        val xStart = imageWidth / 4
        val xEnd = (imageWidth * 3) / 4
        val yStart = imageHeight / 4
        val yEnd = (imageHeight * 3) / 4
        val stepX = maxOf(1, (xEnd - xStart) / 24)
        val stepY = maxOf(1, (yEnd - yStart) / 24)

        var sum = 0L
        var count = 0
        var y = yStart
        while (y < yEnd) {
            var x = xStart
            while (x < xEnd) {
                val idx = y * rowStride + x * pixelStride
                if (idx in 0 until limit) {
                    sum += (dup.get(idx).toInt() and 0xFF).toLong()
                    count++
                }
                x += stepX
            }
            y += stepY
        }
        return if (count > 0) sum.toDouble() / count.toDouble() else null
    }

    fun analyzeImageProxy(
        image: ImageProxy,
        faceBox: Rect,
        yaw: Float,
        pitch: Float,
        roll: Float,
        eyeOpenAvg: Float,
        config: FaceQualityConfig = FaceQualityConfig(),
    ): FaceQualityResult {
        if (image.planes.isEmpty()) {
            return FaceQualityResult(
                passed = false,
                hintCode = "TOO_BLURRY",
                hintMessage = "Không đọc được khung hình camera, vui lòng thử lại",
                sharpnessScore = 0.0,
                meanBrightness = 0.0,
                highlightRatio = 0.0,
                shadowRatio = 1.0,
                symmetryDiff = 0.0,
                compositeScore = 0.0,
            )
        }
        val yPlane = image.planes[0]
        return analyzeLumaRegion(
            buffer = yPlane.buffer,
            rowStride = yPlane.rowStride,
            pixelStride = yPlane.pixelStride,
            imageWidth = image.width,
            imageHeight = image.height,
            rotationDegrees = image.imageInfo.rotationDegrees,
            faceLeft = faceBox.left.toFloat(),
            faceTop = faceBox.top.toFloat(),
            faceRight = faceBox.right.toFloat(),
            faceBottom = faceBox.bottom.toFloat(),
            yaw = yaw,
            pitch = pitch,
            roll = roll,
            eyeOpenAvg = eyeOpenAvg,
            config = config,
        )
    }

    fun analyzeLumaRegion(
        buffer: ByteBuffer,
        rowStride: Int,
        pixelStride: Int,
        imageWidth: Int,
        imageHeight: Int,
        rotationDegrees: Int,
        faceLeft: Float,
        faceTop: Float,
        faceRight: Float,
        faceBottom: Float,
        yaw: Float = 0f,
        pitch: Float = 0f,
        roll: Float = 0f,
        eyeOpenAvg: Float = 1f,
        config: FaceQualityConfig = FaceQualityConfig(),
    ): FaceQualityResult {
        if (imageWidth < 16 || imageHeight < 16) {
            return FaceQualityResult(false, "TOO_BLURRY", "Khung hình quá nhỏ", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        }
        val dup = buffer.duplicate().apply { rewind() }
        val limit = dup.limit()
        if (limit <= 0) {
            return FaceQualityResult(false, "TOO_BLURRY", "Dữ liệu camera trống", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        }

        val rot = ((rotationDegrees % 360) + 360) % 360
        val rotated = rot == 90 || rot == 270
        val uprightW = if (rotated) imageHeight else imageWidth
        val uprightH = if (rotated) imageWidth else imageHeight

        val ux1 = faceLeft.toInt().coerceIn(2, uprightW - 4)
        val ux2 = faceRight.toInt().coerceIn(ux1 + 2, uprightW - 2)
        val uy1 = faceTop.toInt().coerceIn(2, uprightH - 4)
        val uy2 = faceBottom.toInt().coerceIn(uy1 + 2, uprightH - 2)

        val faceW = (ux2 - ux1).coerceAtLeast(1)
        val faceH = (uy2 - uy1).coerceAtLeast(1)
        val step = maxOf(1, minOf(faceW, faceH) / 48)
        // Chuan hoa buoc lay mau Laplacian ve ty le tuong duong anh mat 224x224 nhu backend image_quality.py
        val lapDelta = maxOf(1, (minOf(faceW, faceH) + 112) / 224)
        val midX = (ux1 + ux2) / 2

        fun lumaUpright(ux: Int, uy: Int): Int {
            val sx: Int
            val sy: Int
            when (rot) {
                90 -> {
                    sx = uy
                    sy = imageHeight - 1 - ux
                }
                180 -> {
                    sx = imageWidth - 1 - ux
                    sy = imageHeight - 1 - uy
                }
                270 -> {
                    sx = imageWidth - 1 - uy
                    sy = ux
                }
                else -> {
                    sx = ux
                    sy = uy
                }
            }
            if (sx !in 0 until imageWidth || sy !in 0 until imageHeight) return 0
            val idx = sy * rowStride + sx * pixelStride
            if (idx !in 0 until limit) return 0
            return dup.get(idx).toInt() and 0xFF
        }

        var lumaSum = 0L
        var leftSum = 0L
        var leftCount = 0
        var rightSum = 0L
        var rightCount = 0
        var highlightCount = 0
        var shadowCount = 0
        var lapSum = 0.0
        var lapSqSum = 0.0
        var sampleCount = 0

        var uy = uy1
        while (uy < uy2) {
            var ux = ux1
            while (ux < ux2) {
                val c = lumaUpright(ux, uy)
                val l = lumaUpright((ux - lapDelta).coerceAtLeast(0), uy)
                val r = lumaUpright((ux + lapDelta).coerceAtMost(uprightW - 1), uy)
                val u = lumaUpright(ux, (uy - lapDelta).coerceAtLeast(0))
                val d = lumaUpright(ux, (uy + lapDelta).coerceAtMost(uprightH - 1))

                val lap = (4 * c - l - r - u - d).toDouble()
                lapSum += lap
                lapSqSum += lap * lap

                lumaSum += c.toLong()
                if (ux < midX) {
                    leftSum += c.toLong()
                    leftCount++
                } else {
                    rightSum += c.toLong()
                    rightCount++
                }
                if (c >= 248) highlightCount++
                if (c <= 18) shadowCount++
                sampleCount++
                ux += step
            }
            uy += step
        }

        if (sampleCount == 0) {
            return FaceQualityResult(false, "TOO_BLURRY", "Không đo được chất lượng vùng mặt", 0.0, 0.0, 0.0, 1.0, 0.0, 0.0)
        }

        val meanBrightness = lumaSum.toDouble() / sampleCount.toDouble()
        val highlightRatio = highlightCount.toDouble() / sampleCount.toDouble()
        val shadowRatio = shadowCount.toDouble() / sampleCount.toDouble()
        val leftMean = if (leftCount > 0) leftSum.toDouble() / leftCount.toDouble() else meanBrightness
        val rightMean = if (rightCount > 0) rightSum.toDouble() / rightCount.toDouble() else meanBrightness
        val symmetryDiff = abs(leftMean - rightMean) / maxOf(leftMean, rightMean, 1.0)
        // Phuong sai Laplacian (dong nhat don vi voi cv2.Laplacian(gray_224).var() cua backend)
        val lapMean = lapSum / sampleCount.toDouble()
        val sharpnessScore = (lapSqSum / sampleCount.toDouble() - lapMean * lapMean).coerceAtLeast(0.0)

        val sharpNorm = (sharpnessScore / (config.minSharpnessScore * 5.0)).coerceIn(0.0, 1.0)
        val brightIdeal = (config.minBrightness + config.maxBrightness) / 2.0
        val brightSpan = ((config.maxBrightness - config.minBrightness) / 2.0).coerceAtLeast(1.0)
        val brightNorm = (1.0 - abs(meanBrightness - brightIdeal) / brightSpan).coerceIn(0.0, 1.0)
        val symNorm = (1.0 - symmetryDiff / config.maxSymmetryDiff.coerceAtLeast(0.01)).coerceIn(0.0, 1.0)
        val posePenalty = (abs(yaw) / 25.0 + abs(pitch) / 20.0 + abs(roll) / 20.0) / 3.0
        val frontalNorm = (1.0 - posePenalty).coerceIn(0.0, 1.0)
        val eyeNorm = eyeOpenAvg.toDouble().coerceIn(0.0, 1.0)
        val composite = (0.40 * sharpNorm + 0.20 * brightNorm + 0.15 * symNorm + 0.15 * frontalNorm + 0.10 * eyeNorm)
            .coerceIn(0.0, 1.0)

        if (meanBrightness < config.minBrightness || shadowRatio > config.maxShadowRatio) {
            return FaceQualityResult(
                passed = false,
                hintCode = "TOO_DARK",
                hintMessage = "Ánh sáng quá yếu, vui lòng di chuyển tới nơi đủ sáng",
                sharpnessScore = sharpnessScore,
                meanBrightness = meanBrightness,
                highlightRatio = highlightRatio,
                shadowRatio = shadowRatio,
                symmetryDiff = symmetryDiff,
                compositeScore = composite * 0.4,
            )
        }
        if (meanBrightness > config.maxBrightness || highlightRatio > config.maxHighlightRatio) {
            return FaceQualityResult(
                passed = false,
                hintCode = "OVEREXPOSED",
                hintMessage = "Khuôn mặt bị chói sáng, vui lòng tránh ánh đèn chiếu thẳng",
                sharpnessScore = sharpnessScore,
                meanBrightness = meanBrightness,
                highlightRatio = highlightRatio,
                shadowRatio = shadowRatio,
                symmetryDiff = symmetryDiff,
                compositeScore = composite * 0.4,
            )
        }
        if (symmetryDiff > config.maxSymmetryDiff) {
            return FaceQualityResult(
                passed = false,
                hintCode = "BACKLIGHT_UNEVEN",
                hintMessage = "Ánh sáng hai bên mặt không đều, vui lòng xoay mặt về phía nguồn sáng",
                sharpnessScore = sharpnessScore,
                meanBrightness = meanBrightness,
                highlightRatio = highlightRatio,
                shadowRatio = shadowRatio,
                symmetryDiff = symmetryDiff,
                compositeScore = composite * 0.5,
            )
        }
        if (sharpnessScore < config.minSharpnessScore) {
            return FaceQualityResult(
                passed = false,
                hintCode = "TOO_BLURRY",
                hintMessage = "Ảnh hơi mờ, vui lòng giữ yên điện thoại",
                sharpnessScore = sharpnessScore,
                meanBrightness = meanBrightness,
                highlightRatio = highlightRatio,
                shadowRatio = shadowRatio,
                symmetryDiff = symmetryDiff,
                compositeScore = composite * 0.5,
            )
        }

        return FaceQualityResult(
            passed = true,
            hintCode = "OK",
            hintMessage = "OK",
            sharpnessScore = sharpnessScore,
            meanBrightness = meanBrightness,
            highlightRatio = highlightRatio,
            shadowRatio = shadowRatio,
            symmetryDiff = symmetryDiff,
            compositeScore = composite,
        )
    }
}
