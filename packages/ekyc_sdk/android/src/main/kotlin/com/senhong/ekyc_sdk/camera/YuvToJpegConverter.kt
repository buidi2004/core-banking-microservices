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
                val nv21 = yuv420ToNv21(image)
                val yuvStream = ByteArrayOutputStream(nv21.size / 2)
                YuvImage(nv21, ImageFormat.NV21, image.width, image.height, null)
                    .compressToJpeg(Rect(0, 0, image.width, image.height), quality.coerceIn(75, 96), yuvStream)
                val rawJpeg = yuvStream.toByteArray()
                transformAndCompressJpeg(rawJpeg, rotationDegrees = rotation, maxWidth = maxWidth, quality = quality)
            }
            else -> throw IllegalArgumentException("Unsupported ImageProxy format: ${image.format}")
        }
    }

    fun normalizeJpegBytes(
        rawJpeg: ByteArray,
        maxWidth: Int,
        fallbackRotation: Int = 0,
        quality: Int = 92,
    ): EncodedJpegResult {
        val exifOrientation = runCatching {
            ExifInterface(ByteArrayInputStream(rawJpeg))
                .getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_UNDEFINED)
        }.getOrDefault(ExifInterface.ORIENTATION_UNDEFINED)

        val rotationDegrees = when (exifOrientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            ExifInterface.ORIENTATION_NORMAL -> 0
            else -> fallbackRotation
        }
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
        val uvSize = width * (height / 2)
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
        val chromaWidth = width / 2
        val chromaHeight = height / 2

        val vBuffer = vPlane.buffer.duplicate().apply { rewind() }
        val uBuffer = uPlane.buffer.duplicate().apply { rewind() }

        if (vPlane.pixelStride == 2 &&
            uPlane.pixelStride == 2 &&
            vPlane.rowStride == uPlane.rowStride &&
            canDirectCopySemiPlanarVu(vBuffer, uBuffer, vPlane.rowStride, chromaWidth, chromaHeight)
        ) {
            var dstPos = ySize
            for (row in 0 until chromaHeight) {
                val srcPos = row * vPlane.rowStride
                val copyLen = (width - 1).coerceAtMost(vBuffer.capacity() - srcPos)
                if (copyLen > 0) {
                    vBuffer.position(srcPos)
                    vBuffer.get(nv21, dstPos, copyLen)
                }
                // Last U sample for the final column
                val lastUOffset = row * uPlane.rowStride + (chromaWidth - 1) * 2
                if (lastUOffset < uBuffer.capacity() && dstPos + width - 1 < nv21.size) {
                    nv21[dstPos + width - 1] = uBuffer.get(lastUOffset)
                }
                dstPos += width
            }
            return nv21
        }

        var dstIndex = ySize
        val uRowStride = uPlane.rowStride
        val vRowStride = vPlane.rowStride
        val uPixelStride = uPlane.pixelStride
        val vPixelStride = vPlane.pixelStride
        val vCap = vBuffer.capacity()
        val uCap = uBuffer.capacity()

        for (row in 0 until chromaHeight) {
            val vRowBase = row * vRowStride
            val uRowBase = row * uRowStride
            for (col in 0 until chromaWidth) {
                val vIdx = vRowBase + col * vPixelStride
                val uIdx = uRowBase + col * uPixelStride
                if (dstIndex < nv21.size) {
                    nv21[dstIndex++] = if (vIdx < vCap) vBuffer.get(vIdx) else 128.toByte()
                }
                if (dstIndex < nv21.size) {
                    nv21[dstIndex++] = if (uIdx < uCap) uBuffer.get(uIdx) else 128.toByte()
                }
            }
        }
        return nv21
    }

    private fun canDirectCopySemiPlanarVu(
        vBuffer: ByteBuffer,
        uBuffer: ByteBuffer,
        rowStride: Int,
        chromaWidth: Int,
        chromaHeight: Int,
    ): Boolean {
        if (chromaWidth <= 0 || chromaHeight <= 0) return false
        val probeV = (chromaWidth - 1) * 2
        return vBuffer.capacity() >= (chromaHeight - 1) * rowStride + probeV + 1 &&
            uBuffer.capacity() >= (chromaHeight - 1) * rowStride + probeV + 1 &&
            vBuffer.get(1) == uBuffer.get(0)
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
        val cap = dup.capacity()
        var outIdx = dstOffset
        if (pixelStride == 1 && dstPixelStride == 1) {
            if (rowStride == width && cap >= width * height) {
                dup.get(dst, dstOffset, width * height)
                return
            }
            for (row in 0 until height) {
                val srcPos = row * rowStride
                val len = width.coerceAtMost(cap - srcPos)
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
                if (srcIdx < cap && outIdx < dst.size) {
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
}
