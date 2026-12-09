package com.senhong.bank.core.designsystem.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import io.github.itshedimisawi.vitro.LocalGlassDarkTheme

val LocalSenThemeTokens = staticCompositionLocalOf { SenThemeTokens.ClassicSapphire }

object SenTheme {
    val tokens: SenThemeTokens
        @Composable
        @ReadOnlyComposable
        get() = LocalSenThemeTokens.current
}

@Composable
fun SenHongTheme(
    presetId: String = SenThemePresets.DEFAULT_PRESET_ID,
    isDarkMode: Boolean = false,
    buttonFinish: AppButtonFinish = AppButtonFinish.SOLID,
    content: @Composable () -> Unit,
) {
    val tokens = remember(presetId, isDarkMode, buttonFinish) {
        SenThemePresets.resolveTokens(
            presetId = presetId,
            isDarkMode = isDarkMode,
            buttonFinish = buttonFinish,
        )
    }

    val colorScheme = remember(tokens) {
        if (tokens.isDark) {
            darkColorScheme(
                primary = tokens.brandPrimary,
                onPrimary = Color.White,
                secondary = tokens.accentGlow,
                background = Color(0xFF050101),
                surface = Color(0xFF140507),
                onBackground = tokens.textPrimary,
                onSurface = tokens.textPrimary,
            )
        } else {
            lightColorScheme(
                primary = tokens.brandPrimary,
                onPrimary = Color.White,
                secondary = tokens.accentGlow,
                background = tokens.meshColors.first(),
                surface = Color.White,
                onBackground = tokens.textPrimary,
                onSurface = tokens.textPrimary,
            )
        }
    }

    CompositionLocalProvider(
        LocalSenThemeTokens provides tokens,
        LocalGlassDarkTheme provides tokens.isDark,
    ) {
        MaterialTheme(
            colorScheme = colorScheme,
            typography = SenTypography,
            content = content,
        )
    }
}
