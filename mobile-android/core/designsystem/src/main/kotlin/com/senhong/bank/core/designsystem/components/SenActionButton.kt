package com.senhong.bank.core.designsystem.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.unit.dp
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.SenTheme

@Composable
fun SenActionButton(
    text: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    loading: Boolean = false,
    secondary: Boolean = false,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val shape = RoundedCornerShape(16.dp)
    val isInteractive = enabled && !loading
    val primaryGradientBrush = remember(tokens.buttonGradientStart, tokens.buttonGradientEnd) {
        Brush.horizontalGradient(listOf(tokens.buttonGradientStart, tokens.buttonGradientEnd))
    }

    val backgroundModifier = when {
        secondary -> Modifier
            .background(tokens.buttonSecondaryBg, shape)
            .border(0.5.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.25f), shape)

        tokens.buttonFinish == AppButtonFinish.GRADIENT -> Modifier.background(
            brush = primaryGradientBrush,
            shape = shape,
        )

        tokens.buttonFinish == AppButtonFinish.TINTED_GLASS -> Modifier
            .background(tokens.buttonPrimaryBg.copy(alpha = 0.84f), shape)
            .border(0.75.dp, Color.White.copy(alpha = 0.35f), shape)

        else -> Modifier.background(tokens.buttonPrimaryBg, shape)
    }

    val contentColor = if (secondary) tokens.buttonSecondaryFg else tokens.buttonPrimaryFg

    Box(
        modifier = modifier
            .defaultMinSize(minHeight = 50.dp)
            .clip(shape)
            .then(backgroundModifier)
            .clickable(enabled = isInteractive) {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onClick()
            }
            .padding(horizontal = 20.dp, vertical = 13.dp),
        contentAlignment = Alignment.Center,
    ) {
        Row(
            horizontalArrangement = Arrangement.spacedBy(8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            if (loading) {
                CircularProgressIndicator(
                    modifier = Modifier.size(18.dp),
                    strokeWidth = 2.dp,
                    color = contentColor,
                )
            }
            Text(
                text = text,
                style = MaterialTheme.typography.labelLarge,
                color = if (enabled) contentColor else contentColor.copy(alpha = 0.55f),
            )
        }
    }
}
