package com.senhong.bank.core.designsystem.components

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.senhong.bank.core.designsystem.theme.SenTheme

/**
 * Hiệu ứng Shimmer Skeleton (tương đương SenSkeleton của Flutter) dùng khi tải số dư / giao dịch.
 */
@Composable
fun SenSkeletonBox(
    height: Dp,
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(18.dp),
) {
    val tokens = SenTheme.tokens
    val transition = rememberInfiniteTransition(label = "sen_skeleton")
    val translateState = transition.animateFloat(
        initialValue = -300f,
        targetValue = 900f,
        animationSpec = infiniteRepeatable(
            animation = tween(durationMillis = 1200, easing = LinearEasing),
            repeatMode = RepeatMode.Restart,
        ),
        label = "shimmer_x",
    )

    val currentDark by rememberUpdatedState(tokens.isDark)
    val matrix = remember { android.graphics.Matrix() }
    val paint = remember { android.graphics.Paint() }

    Spacer(
        modifier = modifier
            .fillMaxWidth()
            .height(height)
            .clip(shape)
            .drawWithCache {
                val isDark = currentDark
                val baseArgb = (if (isDark) Color(0xFF2B1216) else Color(0xFFE6ECF5)).toArgb()
                val highlightArgb = (if (isDark) Color(0xFF471C22) else Color(0xFFF7FAFF)).toArgb()
                val shader = android.graphics.LinearGradient(
                    0f,
                    0f,
                    280f,
                    120f,
                    intArrayOf(baseArgb, highlightArgb, baseArgb),
                    null,
                    android.graphics.Shader.TileMode.CLAMP,
                )
                paint.shader = shader
                onDrawBehind {
                    matrix.setTranslate(translateState.value, 0f)
                    shader.setLocalMatrix(matrix)
                    drawIntoCanvas { canvas ->
                        canvas.nativeCanvas.drawRect(0f, 0f, size.width, size.height, paint)
                    }
                }
            },
    )
}
