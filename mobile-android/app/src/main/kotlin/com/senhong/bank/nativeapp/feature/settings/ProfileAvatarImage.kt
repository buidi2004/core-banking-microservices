package com.senhong.bank.nativeapp.feature.settings

import android.graphics.BitmapFactory
import android.util.Base64
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap

internal fun decodeAvatarDataUri(
    value: String?,
    maxDimensionPx: Int = 256,
): ImageBitmap? {
    if (value.isNullOrBlank() || !value.startsWith("data:image/", ignoreCase = true)) return null
    return runCatching {
        val encoded = value.substringAfter("base64,", missingDelimiterValue = "")
        if (encoded.isBlank()) return@runCatching null
        val bytes = Base64.decode(encoded, Base64.DEFAULT)
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val longestSide = maxOf(bounds.outWidth, bounds.outHeight)
        var sampleSize = 1
        while (longestSide > 0 && longestSide / sampleSize > maxDimensionPx) {
            sampleSize *= 2
        }
        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = sampleSize
        }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOpts)?.asImageBitmap()
    }.getOrNull()
}
