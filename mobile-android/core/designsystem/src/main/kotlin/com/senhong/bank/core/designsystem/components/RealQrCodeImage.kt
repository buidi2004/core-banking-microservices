package com.senhong.bank.core.designsystem.components

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.produceState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.dp
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Sinh mã QR chuẩn quét được thực tế (ZXing QRCodeWriter, mức sửa lỗi M)
 * cho màn hình Mã QR Của Tôi (VietQR / Sen Hồng DeepLink).
 */
@Composable
fun RealQrCodeImage(
    payload: String,
    modifier: Modifier = Modifier,
    foregroundColor: Color = Color(0xFF0F172A),
    backgroundColor: Color = Color.White,
) {
    // Sinh bitmap 512x512 trên Dispatchers.Default để không block UI thread khi mở màn hình QR.
    val bitmap by produceState<Bitmap?>(
        initialValue = null,
        payload,
        foregroundColor,
        backgroundColor,
    ) {
        val fgArgb = foregroundColor.toArgb()
        val bgArgb = backgroundColor.toArgb()
        value = withContext(Dispatchers.Default) {
            generateQrBitmap(
                content = payload,
                sizePx = 512,
                fgArgb = fgArgb,
                bgArgb = bgArgb,
            )
        }
    }
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(16.dp))
            .background(backgroundColor)
            .padding(10.dp),
        contentAlignment = Alignment.Center,
    ) {
        val bmp = bitmap
        if (bmp != null) {
            Image(
                bitmap = bmp.asImageBitmap(),
                contentDescription = "Mã QR nhận tiền",
                contentScale = ContentScale.Fit,
                modifier = Modifier.fillMaxSize(),
            )
        }
    }
}

fun generateQrBitmap(
    content: String,
    sizePx: Int = 512,
    fgArgb: Int = 0xFF0F172A.toInt(),
    bgArgb: Int = 0xFFFFFFFF.toInt(),
): Bitmap? = runCatching {
    val hints = mapOf(
        EncodeHintType.CHARACTER_SET to "UTF-8",
        EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.M,
        EncodeHintType.MARGIN to 1,
    )
    val matrix = QRCodeWriter().encode(content, BarcodeFormat.QR_CODE, sizePx, sizePx, hints)
    val pixels = IntArray(sizePx * sizePx)
    for (y in 0 until sizePx) {
        val offset = y * sizePx
        for (x in 0 until sizePx) {
            pixels[offset + x] = if (matrix.get(x, y)) fgArgb else bgArgb
        }
    }
    Bitmap.createBitmap(sizePx, sizePx, Bitmap.Config.ARGB_8888).apply {
        setPixels(pixels, 0, sizePx, 0, 0, sizePx, sizePx)
    }
}.getOrNull()
