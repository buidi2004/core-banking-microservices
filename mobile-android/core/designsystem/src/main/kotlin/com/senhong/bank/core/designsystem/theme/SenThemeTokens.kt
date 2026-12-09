package com.senhong.bank.core.designsystem.theme

import androidx.compose.runtime.Immutable
import androidx.compose.ui.graphics.Color

enum class AppButtonFinish(
    val id: String,
    val label: String,
    val description: String,
) {
    SOLID("solid", "Đơn sắc", "Màu trơn chuẩn Fintech, độ tương phản tối đa"),
    GRADIENT("gradient", "Gradient", "Dải màu chuyển sắc nổi bật theo chủ đề"),
    TINTED_GLASS("tintedGlass", "Kính tint", "Bề mặt kính mờ pha sắc độ chủ đề hiện đại");

    companion object {
        fun fromId(id: String?): AppButtonFinish =
            entries.firstOrNull { it.id == id } ?: SOLID
    }
}

/**
 * Bộ token màu phản ứng toàn app khớp 100% SenThemeTokens của bản Flutter.
 */
@Immutable
data class SenThemeTokens(
    val presetId: String,
    val buttonFinish: AppButtonFinish = AppButtonFinish.SOLID,
    val isDark: Boolean = false,
    val brandPrimary: Color,
    val brandPrimaryDark: Color,
    val brandPrimaryLight: Color,
    val brandPrimaryText: Color,
    val accentGlow: Color,
    val buttonPrimaryBg: Color,
    val buttonPrimaryFg: Color,
    val buttonGradientStart: Color,
    val buttonGradientEnd: Color,
    val buttonShadow: Color,
    val buttonSecondaryBg: Color,
    val buttonSecondaryFg: Color,
    val buttonOutlinedBorder: Color,
    val buttonOutlinedFg: Color,
    val chipSelectedBg: Color,
    val chipSelectedFg: Color,
    val chipSelectedBorder: Color,
    val balanceCardColors: List<Color>,
    val meshColors: List<Color>,
) {
    val surfaceGlass: Color
        get() = if (isDark) Color(0xCC18080A) else Color(0xCCFFFFFF)

    val surfaceHairlineBorder: Color
        get() = if (isDark) Color(0x2EFFFFFF) else Color(0x14000000)

    val tileIconPlate: Color
        get() = if (isDark) Color(0xFF200609) else Color(0xFFF7F9FC)

    val tileIconBorder: Color
        get() = if (isDark) Color(0x24FFFFFF) else Color(0xFFE8EDF3)

    val textPrimary: Color
        get() = if (isDark) Color(0xFFF8FAFC) else Color(0xFF0F172A)

    val textSecondary: Color
        get() = if (isDark) Color(0xB8FFFFFF) else Color(0xFF475569)

    val financialCredit: Color
        get() = if (isDark) Color(0xFF34D399) else Color(0xFF059669)

    val financialDebit: Color
        get() = if (isDark) Color(0xFFFB7185) else Color(0xFFDC2626)

    val financialPending: Color
        get() = if (isDark) Color(0xFFFBBF24) else Color(0xFFD97706)

    companion object {
        val ClassicSapphire = SenThemeTokens(
            presetId = "sen_sapphire",
            brandPrimary = Color(0xFF0066CC),
            brandPrimaryDark = Color(0xFF0052A3),
            brandPrimaryLight = Color(0xFF1D4ED8),
            brandPrimaryText = Color(0xFF00478F),
            accentGlow = Color(0xFF0EA5E9),
            buttonPrimaryBg = Color(0xFF0052A3),
            buttonPrimaryFg = Color.White,
            buttonGradientStart = Color(0xFF0052A3),
            buttonGradientEnd = Color(0xFF0369A1),
            buttonShadow = Color(0xFF38BDF8),
            buttonSecondaryBg = Color(0xFFE8F2FF),
            buttonSecondaryFg = Color(0xFF00478F),
            buttonOutlinedBorder = Color(0xFF0066CC),
            buttonOutlinedFg = Color(0xFF00478F),
            chipSelectedBg = Color(0xFF0052A3),
            chipSelectedFg = Color.White,
            chipSelectedBorder = Color(0xFF0EA5E9),
            balanceCardColors = listOf(
                Color(0xFF0066CC),
                Color(0xFF0052A3),
                Color(0xFF026AA7),
                Color(0xFF0EA5E9),
            ),
            meshColors = listOf(
                Color(0xFFF6FAFF),
                Color(0xFFE7F2FF),
                Color(0xFFDDF1FC),
                Color(0xFFEEF6FF),
            ),
        )

        val DarkCrimsonAura = SenThemeTokens(
            presetId = "vietnam_crimson",
            isDark = true,
            brandPrimary = Color(0xFFFB0208),
            brandPrimaryDark = Color(0xFF800002),
            brandPrimaryLight = Color(0xFFFB0208),
            brandPrimaryText = Color(0xFFFF6B73),
            accentGlow = Color(0xFFFB0208),
            buttonPrimaryBg = Color(0xFFCC0005),
            buttonPrimaryFg = Color.White,
            buttonGradientStart = Color(0xFFD40005),
            buttonGradientEnd = Color(0xFF800002),
            buttonShadow = Color(0xFFFB0208),
            buttonSecondaryBg = Color(0xFF260508),
            buttonSecondaryFg = Color(0xFFFFB3B8),
            buttonOutlinedBorder = Color(0xFFFB0208),
            buttonOutlinedFg = Color(0xFFFF858C),
            chipSelectedBg = Color(0xFFCC0005),
            chipSelectedFg = Color.White,
            chipSelectedBorder = Color(0xFFFB0208),
            balanceCardColors = listOf(
                Color(0xFF000000),
                Color(0xFF2E0001),
                Color(0xFF800002),
                Color(0xFFEB0106),
            ),
            meshColors = listOf(
                Color(0xFF000000),
                Color(0xFF140000),
                Color(0xFF800002),
                Color(0xFFFB0208),
            ),
        )
    }
}

@Immutable
data class SenThemePreset(
    val id: String,
    val title: String,
    val subtitle: String,
    val linkedHeroBannerId: String,
    val linkedLoginBackgroundId: String,
    val tokens: SenThemeTokens,
)

/**
 * 6 chủ đề chính thức của Sen Hồng Bank đạt chuẩn tương phản WCAG AA (>= 4.5:1).
 */
object SenThemePresets {
    const val DEFAULT_PRESET_ID = "sen_sapphire"

    val all: List<SenThemePreset> = listOf(
        SenThemePreset(
            id = "sen_sapphire",
            title = "Sen Hồng Classic",
            subtitle = "Xanh Sapphire chuẩn mực · mặc định",
            linkedHeroBannerId = "tropical_beach",
            linkedLoginBackgroundId = "tropical_beach",
            tokens = SenThemeTokens.ClassicSapphire,
        ),
        SenThemePreset(
            id = "vietnam_crimson",
            title = "Hào khí Việt Nam",
            subtitle = "Đỏ son rực rỡ & hổ phách ấm áp",
            linkedHeroBannerId = "crimson_forest",
            linkedLoginBackgroundId = "crimson_forest",
            tokens = SenThemeTokens(
                presetId = "vietnam_crimson",
                brandPrimary = Color(0xFFB91C1C),
                brandPrimaryDark = Color(0xFF991B1B),
                brandPrimaryLight = Color(0xFFDC2626),
                brandPrimaryText = Color(0xFF881322),
                accentGlow = Color(0xFFEA580C),
                buttonPrimaryBg = Color(0xFFB91C1C),
                buttonPrimaryFg = Color.White,
                buttonGradientStart = Color(0xFF991B1B),
                buttonGradientEnd = Color(0xFFC2410C),
                buttonShadow = Color(0xFFEF4444),
                buttonSecondaryBg = Color(0xFFFEF0EE),
                buttonSecondaryFg = Color(0xFF881322),
                buttonOutlinedBorder = Color(0xFFB91C1C),
                buttonOutlinedFg = Color(0xFF881322),
                chipSelectedBg = Color(0xFFB91C1C),
                chipSelectedFg = Color.White,
                chipSelectedBorder = Color(0xFFEA580C),
                balanceCardColors = listOf(
                    Color(0xFF881322),
                    Color(0xFFB91C1C),
                    Color(0xFFC2410C),
                    Color(0xFFD97706),
                ),
                meshColors = listOf(
                    Color(0xFFFFF8F7),
                    Color(0xFFFEEEEB),
                    Color(0xFFFDE8DE),
                    Color(0xFFFFF4EE),
                ),
            ),
        ),
        SenThemePreset(
            id = "halong_emerald",
            title = "Ngọc bích Hạ Long",
            subtitle = "Xanh ngọc lục bảo · di sản biển đảo",
            linkedHeroBannerId = "emerald_forest",
            linkedLoginBackgroundId = "emerald_forest",
            tokens = SenThemeTokens(
                presetId = "halong_emerald",
                brandPrimary = Color(0xFF047857),
                brandPrimaryDark = Color(0xFF065F46),
                brandPrimaryLight = Color(0xFF059669),
                brandPrimaryText = Color(0xFF064E3B),
                accentGlow = Color(0xFF0D9488),
                buttonPrimaryBg = Color(0xFF047857),
                buttonPrimaryFg = Color.White,
                buttonGradientStart = Color(0xFF065F46),
                buttonGradientEnd = Color(0xFF0F766E),
                buttonShadow = Color(0xFF10B981),
                buttonSecondaryBg = Color(0xFFEAFBF4),
                buttonSecondaryFg = Color(0xFF064E3B),
                buttonOutlinedBorder = Color(0xFF047857),
                buttonOutlinedFg = Color(0xFF064E3B),
                chipSelectedBg = Color(0xFF047857),
                chipSelectedFg = Color.White,
                chipSelectedBorder = Color(0xFF0D9488),
                balanceCardColors = listOf(
                    Color(0xFF064E3B),
                    Color(0xFF047857),
                    Color(0xFF0F766E),
                    Color(0xFF0D9488),
                ),
                meshColors = listOf(
                    Color(0xFFF4FCF9),
                    Color(0xFFE3F7F0),
                    Color(0xFFDDF3F2),
                    Color(0xFFEEFAF6),
                ),
            ),
        ),
        SenThemePreset(
            id = "lotus_amber",
            title = "Hoàng Kim Sen Vàng",
            subtitle = "Vàng đồng sang trọng · tài lộc",
            linkedHeroBannerId = "amber_sunset",
            linkedLoginBackgroundId = "amber_sunset",
            tokens = SenThemeTokens(
                presetId = "lotus_amber",
                brandPrimary = Color(0xFFB45309),
                brandPrimaryDark = Color(0xFF92400E),
                brandPrimaryLight = Color(0xFFC2410C),
                brandPrimaryText = Color(0xFF78350F),
                accentGlow = Color(0xFFD97706),
                buttonPrimaryBg = Color(0xFFB45309),
                buttonPrimaryFg = Color.White,
                buttonGradientStart = Color(0xFF92400E),
                buttonGradientEnd = Color(0xFFB45309),
                buttonShadow = Color(0xFFF59E0B),
                buttonSecondaryBg = Color(0xFFFFF5E6),
                buttonSecondaryFg = Color(0xFF78350F),
                buttonOutlinedBorder = Color(0xFFB45309),
                buttonOutlinedFg = Color(0xFF78350F),
                chipSelectedBg = Color(0xFFB45309),
                chipSelectedFg = Color.White,
                chipSelectedBorder = Color(0xFFD97706),
                balanceCardColors = listOf(
                    Color(0xFF78350F),
                    Color(0xFF92400E),
                    Color(0xFFB45309),
                    Color(0xFFD97706),
                ),
                meshColors = listOf(
                    Color(0xFFFFFCF5),
                    Color(0xFFFEF4E2),
                    Color(0xFFFDEED6),
                    Color(0xFFFFF8EC),
                ),
            ),
        ),
        SenThemePreset(
            id = "trang_an_violet",
            title = "Tím Tràng An",
            subtitle = "Tím chàm hiện đại · thanh lịch",
            linkedHeroBannerId = "violet_sakura",
            linkedLoginBackgroundId = "violet_sakura",
            tokens = SenThemeTokens(
                presetId = "trang_an_violet",
                brandPrimary = Color(0xFF6D28D9),
                brandPrimaryDark = Color(0xFF5B21B6),
                brandPrimaryLight = Color(0xFF7C3AED),
                brandPrimaryText = Color(0xFF4C1D95),
                accentGlow = Color(0xFF8B5CF6),
                buttonPrimaryBg = Color(0xFF6D28D9),
                buttonPrimaryFg = Color.White,
                buttonGradientStart = Color(0xFF5B21B6),
                buttonGradientEnd = Color(0xFF4F46E5),
                buttonShadow = Color(0xFF8B5CF6),
                buttonSecondaryBg = Color(0xFFF3EEFF),
                buttonSecondaryFg = Color(0xFF4C1D95),
                buttonOutlinedBorder = Color(0xFF6D28D9),
                buttonOutlinedFg = Color(0xFF4C1D95),
                chipSelectedBg = Color(0xFF6D28D9),
                chipSelectedFg = Color.White,
                chipSelectedBorder = Color(0xFF8B5CF6),
                balanceCardColors = listOf(
                    Color(0xFF4C1D95),
                    Color(0xFF5B21B6),
                    Color(0xFF6D28D9),
                    Color(0xFF4F46E5),
                ),
                meshColors = listOf(
                    Color(0xFFF9F7FF),
                    Color(0xFFEEEAFE),
                    Color(0xFFE8EDFF),
                    Color(0xFFF4F1FE),
                ),
            ),
        ),
        SenThemePreset(
            id = "obsidian_slate",
            title = "Obsidian Thanh Lịch",
            subtitle = "Than chì tối giản · chuẩn Apple Card",
            linkedHeroBannerId = "obsidian_peak",
            linkedLoginBackgroundId = "obsidian_peak",
            tokens = SenThemeTokens(
                presetId = "obsidian_slate",
                brandPrimary = Color(0xFF1E293B),
                brandPrimaryDark = Color(0xFF0F172A),
                brandPrimaryLight = Color(0xFF334155),
                brandPrimaryText = Color(0xFF0F172A),
                accentGlow = Color(0xFF0284C7),
                buttonPrimaryBg = Color(0xFF0F172A),
                buttonPrimaryFg = Color.White,
                buttonGradientStart = Color(0xFF0F172A),
                buttonGradientEnd = Color(0xFF1E3A5F),
                buttonShadow = Color(0xFF334155),
                buttonSecondaryBg = Color(0xFFEDF1F7),
                buttonSecondaryFg = Color(0xFF0F172A),
                buttonOutlinedBorder = Color(0xFF334155),
                buttonOutlinedFg = Color(0xFF0F172A),
                chipSelectedBg = Color(0xFF0F172A),
                chipSelectedFg = Color.White,
                chipSelectedBorder = Color(0xFF0284C7),
                balanceCardColors = listOf(
                    Color(0xFF090D16),
                    Color(0xFF0F172A),
                    Color(0xFF1E293B),
                    Color(0xFF1E3A5F),
                ),
                meshColors = listOf(
                    Color(0xFFF6F8FB),
                    Color(0xFFE9EEF5),
                    Color(0xFFE3EAF4),
                    Color(0xFFF0F4F8),
                ),
            ),
        ),
    )

    val defaultPreset: SenThemePreset get() = all.first()

    fun byId(id: String?): SenThemePreset =
        all.firstOrNull { it.id == id } ?: defaultPreset

    fun resolveTokens(
        presetId: String,
        isDarkMode: Boolean,
        buttonFinish: AppButtonFinish = AppButtonFinish.SOLID,
    ): SenThemeTokens {
        val base = if (isDarkMode) SenThemeTokens.DarkCrimsonAura else byId(presetId).tokens
        return base.copy(buttonFinish = buttonFinish)
    }
}
