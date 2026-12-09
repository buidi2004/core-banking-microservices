package com.senhong.bank.core.designsystem.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.senhong.bank.core.designsystem.theme.SenTheme

/**
 * Bề mặt kính lỏng (Liquid Glass) chuẩn Fintech Tier-1:
 * thay đổ bóng đục bằng viền specular hairline 0.5dp + nền kính mờ theo chủ đề.
 */
@Composable
fun LiquidGlassSurface(
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(22.dp),
    borderWidth: Dp = 0.5.dp,
    tintAlpha: Float? = null,
    content: @Composable BoxScope.() -> Unit,
) {
    val tokens = SenTheme.tokens
    val fillColor = remember(tokens.isDark, tintAlpha) {
        if (tokens.isDark) {
            Color(0xFF19080B).copy(alpha = tintAlpha ?: 0.78f)
        } else {
            Color.White.copy(alpha = tintAlpha ?: 0.80f)
        }
    }

    val specularBorder = remember(tokens.isDark, tokens.accentGlow) {
        if (tokens.isDark) {
            Brush.linearGradient(
                colors = listOf(
                    Color.White.copy(alpha = 0.28f),
                    Color.White.copy(alpha = 0.08f),
                    tokens.accentGlow.copy(alpha = 0.25f),
                ),
            )
        } else {
            Brush.linearGradient(
                colors = listOf(
                    Color.White.copy(alpha = 0.92f),
                    Color.Black.copy(alpha = 0.06f),
                    Color.White.copy(alpha = 0.55f),
                ),
            )
        }
    }

    Box(
        modifier = modifier
            .clip(shape)
            .background(fillColor)
            .border(width = borderWidth, brush = specularBorder, shape = shape),
        content = content,
    )
}
