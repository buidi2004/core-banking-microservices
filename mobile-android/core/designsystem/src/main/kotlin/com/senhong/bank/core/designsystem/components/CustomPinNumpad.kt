package com.senhong.bank.core.designsystem.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Backspace
import androidx.compose.material.icons.rounded.CenterFocusStrong
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures

/**
 * Hàng chấm hiển thị tiến độ nhập PIN (khớp 1-1 `PinDotsIndicator` trong `custom_pin_numpad.dart`).
 */
private val PIN_DOT_EMPTY_BORDER = Color(0xFFD6CEC2)

private val PIN_ROWS = listOf(
    listOf('1', '2', '3'),
    listOf('4', '5', '6'),
    listOf('7', '8', '9'),
)

@Composable
fun PinDotsIndicator(
    length: Int,
    maxDigits: Int = 6,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val activeFill = tokens.brandPrimaryDark
    val glowColor = remember(activeFill) { activeFill.copy(alpha = 0.5f) }
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        repeat(maxDigits) { index ->
            val isFilled = index < length
            // Chạy toàn bộ chuyển động size/color/shadow trong GraphicsLayer & Draw để không relayout mỗi phím bấm.
            val progressState = animateFloatAsState(
                targetValue = if (isFilled) 1f else 0f,
                animationSpec = tween(180),
                label = "pin_dot_progress_$index",
            )

            Box(
                modifier = Modifier.size(18.dp),
                contentAlignment = Alignment.Center,
            ) {
                Spacer(
                    modifier = Modifier
                        .fillMaxSize()
                        .graphicsLayer {
                            val p = progressState.value
                            val s = (14f + 4f * p) / 18f
                            scaleX = s
                            scaleY = s
                            if (p > 0.01f) {
                                shadowElevation = 6.dp.toPx() * p
                                shape = CircleShape
                                clip = true
                                ambientShadowColor = glowColor
                                spotShadowColor = glowColor
                            }
                        }
                        .drawBehind {
                            val p = progressState.value
                            val strokePx = 2.dp.toPx()
                            val fill = lerp(Color.Transparent, activeFill, p)
                            val border = lerp(PIN_DOT_EMPTY_BORDER, activeFill, p)
                            val outerRadius = size.minDimension / 2f
                            if (fill.alpha > 0f) {
                                drawCircle(color = fill, radius = outerRadius)
                            }
                            drawCircle(
                                color = border,
                                radius = (outerRadius - strokePx / 2f).coerceAtLeast(0f),
                                style = Stroke(width = strokePx),
                            )
                        },
                )
            }
        }
    }
}

@Composable
fun CustomPinNumpad(
    pinLength: Int,
    maxLength: Int = 6,
    onDigit: (Char) -> Unit,
    onBackspace: () -> Unit,
    modifier: Modifier = Modifier,
    showDots: Boolean = true,
    showBiometricKey: Boolean = false,
    onBiometricClick: (() -> Unit)? = null,
    keySize: Dp = 64.dp,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    Column(
        modifier = modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (showDots) {
            PinDotsIndicator(length = pinLength, maxDigits = maxLength)
            Spacer(modifier = Modifier.height(20.dp))
        }

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 20.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            PIN_ROWS.forEach { rowDigits ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    rowDigits.forEach { digit ->
                        PinNumberKey(
                            digit = digit,
                            keySize = keySize,
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onDigit(digit)
                            },
                        )
                    }
                }
            }

            // Hàng cuối: Sinh trắc học · 0 · Xóa
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceEvenly,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (showBiometricKey && onBiometricClick != null) {
                    PinSpecialKey(
                        keySize = keySize,
                        isBiometric = true,
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onBiometricClick()
                        },
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.CenterFocusStrong,
                            contentDescription = "Xác thực sinh trắc học",
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(24.dp),
                        )
                    }
                } else {
                    Spacer(modifier = Modifier.size(keySize))
                }

                PinNumberKey(
                    digit = '0',
                    keySize = keySize,
                    onClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onDigit('0')
                    },
                )

                PinSpecialKey(
                    keySize = keySize,
                    isBiometric = false,
                    onClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onBackspace()
                    },
                ) {
                    Icon(
                        imageVector = Icons.AutoMirrored.Rounded.Backspace,
                        contentDescription = "Xóa số",
                        tint = if (tokens.isDark) Color.White else Color(0xFF475569),
                        modifier = Modifier.size(22.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun PinNumberKey(
    digit: Char,
    keySize: Dp,
    onClick: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val keyBg = if (tokens.isDark) {
        tokens.surfaceGlass
    } else {
        lerp(Color(0xFFF6EFE6), tokens.buttonSecondaryBg, 0.28f)
    }
    val keyBorder = tokens.brandPrimary.copy(alpha = 0.28f)

    Box(
        modifier = Modifier
            .size(keySize)
            .softPressScale(pressedScale = 0.92f, springSpec = AppMotionTokens.SnappySpring)
            .clip(CircleShape)
            .background(keyBg)
            .border(1.1.dp, keyBorder, CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = digit.toString(),
            style = MaterialTheme.typography.headlineSmall
                .withTabularFigures()
                .copy(
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 22.sp,
                    fontWeight = FontWeight.Bold,
                ),
            color = tokens.brandPrimaryText,
        )
    }
}

@Composable
private fun PinSpecialKey(
    keySize: Dp,
    isBiometric: Boolean,
    onClick: () -> Unit,
    content: @Composable () -> Unit,
) {
    val tokens = SenTheme.tokens
    val bg = when {
        isBiometric -> tokens.buttonSecondaryBg.copy(alpha = 0.72f)
        tokens.isDark -> Color(0xFF1F0A0D)
        else -> Color(0xFFF1F5F9).copy(alpha = 0.75f)
    }
    val border = if (isBiometric) {
        tokens.brandPrimary.copy(alpha = 0.25f)
    } else {
        tokens.surfaceHairlineBorder
    }

    Box(
        modifier = Modifier
            .size(keySize)
            .softPressScale(pressedScale = 0.92f, springSpec = AppMotionTokens.SnappySpring)
            .clip(CircleShape)
            .background(bg)
            .border(1.dp, border, CircleShape)
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        content()
    }
}
