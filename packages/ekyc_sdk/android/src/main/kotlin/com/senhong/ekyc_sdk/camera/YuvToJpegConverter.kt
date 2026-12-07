package com.senhong.ekyc_sdk.camera

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import android.media.ExifInterface
import androidx.camera.core.ImageProxy
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import kotlin.math.roundToInt

internal data class FaceCropBounds(
    val left: Int,
    val top: Int,
    val right: Int,
    val bottom: Int,
)

internal data class EncodedJpegResult(
    val jpegBytes: ByteArray,
    val width: Int,
    val height: Int,
)

/**
 * Native YUV_420_888 / JPEG -> upright downscaled JPEG encoder.
 * Replaces pixel-by-pixel Dart conversions in `EkycCameraView` and `EkycImageUtils`.
 */
internal object YuvToJpegConverter {

    fun imageProxyToJpeg(
        image: ImageProxy,
        maxWidth: Int,
        quality: Int = 90,
    ): EncodedJpegResult {
        val rotation = image.imageInfo.rotationDegrees
        return when (image.format) {
            ImageFormat.JPEG -> {
                val buf = image.planes[0].buffer
                val raw = ByteArray(buf.remaining())
                buf.get(raw)
                normalizeJpegBytes(raw, maxWidth = maxWidth, fallbackRotation = rotation, quality = quality)
            }
            ImageFormat.YUV_420_888 -> {
                val normalizedRot = ((rotation % 360) + 360) % 360
                val orientedW = if (normalizedRot == 90 || normalizedRot == 270) image.height else image.width
                if (normalizedRot == 0 && orientedW <= maxWidth) {
                    val nv21 = yuv420ToNv21(image)
                    val yuvStream = ByteArrayOutputStream(nv21.size / 2)
                    YuvImage(nv21, ImageFormat.NV21, image.width, image.height, null)
                        .compressToJpeg(Rect(0, 0, image.width, image.height), quality.coerceIn(75, 96), yuvStream)
                    return EncodedJpegResult(
                        jpegBytes = yuvStream.toByteArray(),
                        width = image.width,
                        height = image.height,
                    )
                }
                // Single-pass YUV -> ARGB Bitmap -> rotate/scale -> single JPEG encode (avoids double JPEG loss)
                yuv420ToOrientedJpegSinglePass(image, normalizedRot, maxWidth, quality)
            }
            else -> throw IllegalArgumentException("Unsupported ImageProxy format: ${image.format}")
        }
    }

    fun readExifRotationDegrees(rawBytes: ByteArray, fallbackRotation: Int = 0): Int {
        val exifOrientation = runCatching {
            ExifInterface(ByteArrayInputStream(rawBytes))
                .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_UNDEFINED)
        }.getOrDefault(ExifInterface.ORIENTATION_UNDEFINED)

        return when (exifOrientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            ExifInterface.ORIENTATION_NORMAL -> 0
            else -> fallbackRotation
        }
    }

    fun normalizeJpegBytes(
        rawJpeg: ByteArray,
        maxWidth: Int,
        fallbackRotation: Int = 0,
        quality: Int = 92,
    ): EncodedJpegResult {
        val rotationDegrees = readExifRotationDegrees(rawJpeg, fallbackRotation = fallbackRotation)
        return transformAndCompressJpeg(
            rawJpeg = rawJpeg,
            rotationDegrees = rotationDegrees,
            maxWidth = maxWidth,
            quality = quality,
        )
    }

    private fun transformAndCompressJpeg(
        rawJpeg: ByteArray,
        rotationDegrees: Int,
        maxWidth: Int,
        quality: Int,
    ): EncodedJpegResult {
        val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(rawJpeg, 0, rawJpeg.size, boundsOpts)
        val rawW = boundsOpts.outWidth.coerceAtLeast(1)
        val rawH = boundsOpts.outHeight.coerceAtLeast(1)
        val normalizedRot = ((rotationDegrees % 360) + 360) % 360
        val orientedW = if (normalizedRot == 90 || normalizedRot == 270) rawH else rawW

        if (normalizedRot == 0 && orientedW <= maxWidth) {
            return EncodedJpegResult(jpegBytes = rawJpeg, width = rawW, height = rawH)
        }

        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = computeInSampleSize(orientedW, maxWidth)
        }
        val decoded = BitmapFactory.decodeByteArray(rawJpeg, 0, rawJpeg.size, decodeOpts)
            ?: throw IllegalStateException("Failed to decode intermediate JPEG frame")

        var transformed: Bitmap? = null
        return try {
            val matrix = Matrix()
            if (normalizedRot != 0) {
                matrix.postRotate(normalizedRot.toFloat())
            }
            val postRotW = if (normalizedRot == 90 || normalizedRot == 270) decoded.height else decoded.width
            if (maxWidth > 0 && postRotW > maxWidth) {
                val scale = maxWidth.toFloat() / postRotW.toFloat()
                matrix.postScale(scale, scale)
            }
            transformed = if (matrix.isIdentity) {
                decoded
            } else {
                Bitmap.createBitmap(decoded, 0, 0, decoded.width, decoded.height, matrix, true)
            }
            val out = ByteArrayOutputStream(32 * 1024)
            transformed.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(75, 95), out)
            EncodedJpegResult(
                jpegBytes = out.toByteArray(),
                width = transformed.width,
                height = transformed.height,
            )
        } finally {
            if (transformed != null && transformed !== decoded) {
                transformed.recycle()
            }
            decoded.recycle()
        }
    }

    internal fun computeInSampleSize(orientedWidth: Int, targetMaxWidth: Int): Int {
        if (targetMaxWidth <= 0 || orientedWidth <= targetMaxWidth) return 1
        var sample = 1
        while (orientedWidth / (sample * 2) >= targetMaxWidth) {
            sample *= 2
        }
        return sample
    }

    /**
     * Converts Android YUV_420_888 planes into contiguous NV21 byte array.
     * Supports both semi-planar VU interleaved (pixelStride == 2) and fully planar layouts.
     */
    internal fun yuv420ToNv21(image: ImageProxy): ByteArray {
        val width = image.width
        val height = image.height
        val ySize = width * height
        val chromaWidth = (width + 1) / 2
        val chromaHeight = (height + 1) / 2
        val uvSize = chromaWidth * chromaHeight * 2
        val nv21 = ByteArray(ySize + uvSize)

        val yPlane = image.planes[0]
        copyPlane(
            buffer = yPlane.buffer,
            rowStride = yPlane.rowStride,
            pixelStride = yPlane.pixelStride,
            width = width,
            height = height,
            dst = nv21,
            dstOffset = 0,
            dstPixelStride = 1,
        )

        val uPlane = image.planes[1]
        val vPlane = image.planes[2]

        val vBuffer = vPlane.buffer.duplicate().apply { rewind() }
        val uBuffer = uPlane.buffer.duplicate().apply { rewind() }

        var dstIndex = ySize
        val uRowStride = uPlane.rowStride
        val vRowStride = vPlane.rowStride
        val uPixelStride = uPlane.pixelStride
        val vPixelStride = vPlane.pixelStride
        val vLimit = vBuffer.limit()
        val uLimit = uBuffer.limit()

        for (row in 0 until chromaHeight) {
            val vRowBase = row * vRowStride
            val uRowBase = row * uRowStride
            for (col in 0 until chromaWidth) {
                val vIdx = vRowBase + col * vPixelStride
                val uIdx = uRowBase + col * uPixelStride
                if (dstIndex < nv21.size) {
                    nv21[dstIndex++] = if (vIdx in 0 until vLimit) vBuffer.get(vIdx) else 128.toByte()
                }
                if (dstIndex < nv21.size) {
                    nv21[dstIndex++] = if (uIdx in 0 until uLimit) uBuffer.get(uIdx) else 128.toByte()
                }
            }
        }
        return nv21
    }

    private fun copyPlane(
        buffer: ByteBuffer,
        rowStride: Int,
        pixelStride: Int,
        width: Int,
        height: Int,
        dst: ByteArray,
        dstOffset: Int,
        dstPixelStride: Int,
    ) {
        val dup = buffer.duplicate().apply { rewind() }
        val limit = dup.limit()
        var outIdx = dstOffset
        if (pixelStride == 1 && dstPixelStride == 1) {
            if (rowStride == width && limit >= width * height) {
                dup.get(dst, dstOffset, width * height)
                return
            }
            for (row in 0 until height) {
                val srcPos = row * rowStride
                val len = width.coerceAtMost((limit - srcPos).coerceAtLeast(0))
                if (len > 0) {
                    dup.position(srcPos)
                    dup.get(dst, outIdx, len)
                }
                outIdx += width
            }
            return
        }

        for (row in 0 until height) {
            val rowBase = row * rowStride
            for (col in 0 until width) {
                val srcIdx = rowBase + col * pixelStride
                if (srcIdx in 0 until limit && outIdx < dst.size) {
                    dst[outIdx] = dup.get(srcIdx)
                }
                outIdx += dstPixelStride
            }
        }
    }

    internal fun computeTargetDimensions(srcWidth: Int, srcHeight: Int, maxWidth: Int): Pair<Int, Int> {
        if (maxWidth <= 0 || srcWidth <= maxWidth) return srcWidth to srcHeight
        val ratio = maxWidth.toDouble() / srcWidth.toDouble()
        return maxWidth to (srcHeight * ratio).roundToInt().coerceAtLeast(1)
    }

    internal fun computeFaceCropRect(
        imageWidth: Int,
        imageHeight: Int,
        faceLeft: Float,
        faceTop: Float,
        faceRight: Float,
        faceBottom: Float,
        marginRatio: Float = 0.40f,
    ): FaceCropBounds {
        val fw = (faceRight - faceLeft).coerceAtLeast(1f)
        val fh = (faceBottom - faceTop).coerceAtLeast(1f)
        val padX = fw * marginRatio
        val padY = fh * marginRatio
        return FaceCropBounds(
            left = (faceLeft - padX).roundToInt().coerceIn(0, (imageWidth - 1).coerceAtLeast(0)),
            top = (faceTop - padY).roundToInt().coerceIn(0, (imageHeight - 1).coerceAtLeast(0)),
            right = (faceRight + padX).roundToInt().coerceIn(1, imageWidth.coerceAtLeast(1)),
            bottom = (faceBottom + padY).roundToInt().coerceIn(1, imageHeight.coerceAtLeast(1)),
        )
    }

    private fun yuv420ToOrientedJpegSinglePass(
        image: ImageProxy,
        rotationDegrees: Int,
        maxWidth: Int,
        quality: Int,
    ): EncodedJpegResult {
        val width = image.width
        val height = image.height
        val yPlane = image.planes[0]
        val uPlane = image.planes[1]
        val vPlane = image.planes[2]

        val yBuf = yPlane.buffer.duplicate().apply { rewind() }
        val uBuf = uPlane.buffer.duplicate().apply { rewind() }
        val vBuf = vPlane.buffer.duplicate().apply { rewind() }

        val yRowStride = yPlane.rowStride
        val yPixelStride = yPlane.pixelStride
        val uRowStride = uPlane.rowStride
        val uPixelStride = uPlane.pixelStride
        val vRowStride = vPlane.rowStride
        val vPixelStride = vPlane.pixelStride

        val yLimit = yBuf.limit()
        val uLimit = uBuf.limit()
        val vLimit = vBuf.limit()

        val argb = IntArray(width * height)
        for (row in 0 until height) {
            val yRowBase = row * yRowStride
            val uvRow = row shr 1
            val uRowBase = uvRow * uRowStride
            val vRowBase = uvRow * vRowStride
            val rowOutBase = row * width
            for (col in 0 until width) {
                val yIdx = yRowBase + col * yPixelStride
                val uvCol = col shr 1
                val uIdx = uRowBase + uvCol * uPixelStride
                val vIdx = vRowBase + uvCol * vPixelStride

                val yVal = ((if (yIdx in 0 until yLimit) yBuf.get(yIdx).toInt() and 0xFF else 0) - 16).coerceAtLeast(0)
                val uVal = (if (uIdx in 0 until uLimit) uBuf.get(uIdx).toInt() and 0xFF else 128) - 128
                val vVal = (if (vIdx in 0 until vLimit) vBuf.get(vIdx).toInt() and 0xFF else 128) - 128

                val y1192 = 1192 * yVal
                val r = ((y1192 + 1634 * vVal) shr 10).coerceIn(0, 255)
                val g = ((y1192 - 833 * vVal - 400 * uVal) shr 10).coerceIn(0, 255)
                val b = ((y1192 + 2066 * uVal) shr 10).coerceIn(0, 255)
                argb[rowOutBase + col] = (0xFF shl 24) or (r shl 16) or (g shl 8) or b
            }
        }

        val rawBitmap = Bitmap.createBitmap(argb, width, height, Bitmap.Config.ARGB_8888)
        var transformed: Bitmap? = null
        return try {
            val matrix = Matrix()
            if (rotationDegrees != 0) {
                matrix.postRotate(rotationDegrees.toFloat())
            }
            val postRotW = if (rotationDegrees == 90 || rotationDegrees == 270) height else width
            if (maxWidth > 0 && postRotW > maxWidth) {
                val scale = maxWidth.toFloat() / postRotW.toFloat()
                matrix.postScale(scale, scale)
            }
            transformed = if (matrix.isIdentity) {
                rawBitmap
            } else {
                Bitmap.createBitmap(rawBitmap, 0, 0, width, height, matrix, true)
            }
            val out = ByteArrayOutputStream(48 * 1024)
            transformed.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(75, 96), out)
            EncodedJpegResult(
                jpegBytes = out.toByteArray(),
                width = transformed.width,
                height = transformed.height,
            )
        } finally {
            if (transformed != null && transformed !== rawBitmap) {
                transformed.recycle()
            }
            rawBitmap.recycle()
        }
    }
}
