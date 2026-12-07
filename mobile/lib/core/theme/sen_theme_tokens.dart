import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

/// Kiểu hoàn thiện bề mặt của các nút CTA chính và chip chọn theo chủ đề.
enum AppButtonFinish {
  solid(
    id: 'solid',
    label: 'Đơn sắc',
    description: 'Màu trơn chuẩn Fintech, độ tương phản tối đa',
  ),
  gradient(
    id: 'gradient',
    label: 'Gradient',
    description: 'Dải màu chuyển sắc nổi bật theo chủ đề',
  ),
  tintedGlass(
    id: 'tintedGlass',
    label: 'Kính tint',
    description: 'Bề mặt kính mờ pha sắc độ chủ đề hiện đại',
  );

  final String id;
  final String label;
  final String description;

  const AppButtonFinish({
    required this.id,
    required this.label,
    required this.description,
  });

  static AppButtonFinish fromId(String? id) {
    for (final value in AppButtonFinish.values) {
      if (value.id == id) return value;
    }
    return AppButtonFinish.solid;
  }
}

/// Bộ token màu phản ứng toàn app (ThemeExtension) giúp nút bấm, chip chọn,
/// thẻ số dư, bottom bar và nền mesh đồng bộ tức thì theo chủ đề.
@immutable
class SenThemeTokens extends ThemeExtension<SenThemeTokens> {
  final String presetId;
  final AppButtonFinish buttonFinish;
  final bool isDark;

  // Màu thương hiệu & điểm nhấn
  final Color brandPrimary;
  final Color brandPrimaryDark;
  final Color brandPrimaryLight;

  /// Luôn đảm bảo WCAG AA (>= 4.5:1) khi vẽ chữ trên bề mặt sáng / kính mờ.
  final Color brandPrimaryText;
  final Color accentGlow;

  // Token nút bấm chính & phụ
  final Color buttonPrimaryBg;
  final Color buttonPrimaryFg;
  final Color buttonGradientStart;
  final Color buttonGradientEnd;
  final Color buttonShadow;
  final Color buttonSecondaryBg;
  final Color buttonSecondaryFg;
  final Color buttonOutlinedBorder;
  final Color buttonOutlinedFg;

  // Token chip / filter / lựa chọn đang kích hoạt
  final Color chipSelectedBg;
  final Color chipSelectedFg;
  final Color chipSelectedBorder;

  // Thẻ số dư Trang chủ (4 điểm màu) & nền Mesh Gradient (4 màu pastel sáng)
  final List<Color> balanceCardColors;
  final List<Color> meshColors;

  const SenThemeTokens({
    required this.presetId,
    this.buttonFinish = AppButtonFinish.solid,
    this.isDark = false,
    required this.brandPrimary,
    required this.brandPrimaryDark,
    required this.brandPrimaryLight,
    required this.brandPrimaryText,
    required this.accentGlow,
    required this.buttonPrimaryBg,
    required this.buttonPrimaryFg,
    required this.buttonGradientStart,
    required this.buttonGradientEnd,
    required this.buttonShadow,
    required this.buttonSecondaryBg,
    required this.buttonSecondaryFg,
    required this.buttonOutlinedBorder,
    required this.buttonOutlinedFg,
    required this.chipSelectedBg,
    required this.chipSelectedFg,
    required this.chipSelectedBorder,
    required this.balanceCardColors,
    required this.meshColors,
  });

  /// Preset Sapphire mặc định — khớp 100% bảng màu gốc Sen Hồng Bank.
  static const SenThemeTokens classicSapphire = SenThemeTokens(
    presetId: 'sen_sapphire',
    buttonFinish: AppButtonFinish.solid,
    brandPrimary: Color(0xFF0066CC),
    brandPrimaryDark: Color(0xFF0052A3),
    brandPrimaryLight: Color(0xFF1D4ED8),
    brandPrimaryText: Color(0xFF00478F),
    accentGlow: Color(0xFF0EA5E9),
    buttonPrimaryBg: Color(0xFF0052A3),
    buttonPrimaryFg: Colors.white,
    buttonGradientStart: Color(0xFF0052A3),
    buttonGradientEnd: Color(0xFF0369A1),
    buttonShadow: Color(0xFF38BDF8),
    buttonSecondaryBg: Color(0xFFE8F2FF),
    buttonSecondaryFg: Color(0xFF00478F),
    buttonOutlinedBorder: Color(0xFF0066CC),
    buttonOutlinedFg: Color(0xFF00478F),
    chipSelectedBg: Color(0xFF0052A3),
    chipSelectedFg: Colors.white,
    chipSelectedBorder: Color(0xFF0EA5E9),
    balanceCardColors: [
      Color(0xFF0066CC),
      Color(0xFF0052A3),
      Color(0xFF026AA7),
      Color(0xFF0EA5E9),
    ],
    meshColors: [
      Color(0xFFF6FAFF),
      Color(0xFFE7F2FF),
      Color(0xFFDDF1FC),
      Color(0xFFEEF6FF),
    ],
  );

  /// Chế độ Tối Đỏ Huyền Bí (Pitch Black OLED + Hào quang đỏ rực theo mẫu).
  static const SenThemeTokens darkCrimsonAura = SenThemeTokens(
    presetId: 'vietnam_crimson',
    buttonFinish: AppButtonFinish.solid,
    isDark: true,
    brandPrimary: Color(0xFFEF1622),
    brandPrimaryDark: Color(0xFFB3000B),
    brandPrimaryLight: Color(0xFFFF3B47),
    brandPrimaryText: Color(0xFFFF6B73),
    accentGlow: Color(0xFFFF4D58),
    buttonPrimaryBg: Color(0xFFDC1420),
    buttonPrimaryFg: Colors.white,
    buttonGradientStart: Color(0xFFE50914),
    buttonGradientEnd: Color(0xFF9E000A),
    buttonShadow: Color(0xFFEF1622),
    buttonSecondaryBg: Color(0xFF2B0D12),
    buttonSecondaryFg: Color(0xFFFFB3B8),
    buttonOutlinedBorder: Color(0xFFFF4D58),
    buttonOutlinedFg: Color(0xFFFF858C),
    chipSelectedBg: Color(0xFFDC1420),
    chipSelectedFg: Colors.white,
    chipSelectedBorder: Color(0xFFFF4D58),
    balanceCardColors: [
      Color(0xFF0A0304),
      Color(0xFF420409),
      Color(0xFF9E0612),
      Color(0xFFE50914),
    ],
    meshColors: [
      Color(0xFF020203),
      Color(0xFF070203),
      Color(0xFF3A0206),
      Color(0xFF9E040E),
    ],
  );

  /// Token chữ & bề mặt thích ứng sáng/tối thống nhất cho toàn bộ UI.
  Color get pageTextPrimary => isDark ? Colors.white : const Color(0xFF0F172A);
  Color get pageTextSecondary =>
      isDark ? const Color(0xCCFFFFFF) : const Color(0xFF475569);
  Color get pageTextMuted =>
      isDark ? const Color(0x99FFFFFF) : const Color(0xFF55657A);
  Color get cardSurface =>
      isDark ? const Color(0xE6140F12) : const Color(0xDCFBFBFF);
  Color get cardElevatedSurface =>
      isDark ? const Color(0xFF1A1216) : Colors.white;
  Color get cardBorder => isDark
      ? Colors.white.withValues(alpha: 0.14)
      : Colors.black.withValues(alpha: 0.06);
  Color get subtleDivider =>
      isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0);
  Color get sheetSurface => isDark ? const Color(0xFF140C10) : Colors.white;
  Color get tileIconPlate =>
      isDark ? const Color(0xFF211318) : const Color(0xFFF7F9FC);
  Color get tileIconBorder => isDark
      ? Colors.white.withValues(alpha: 0.14)
      : const Color(0xFFE8EDF3);

  /// Chuyển đổi bộ token hiện tại sang phiên bản Chế độ Tối OLED tương ứng.
  SenThemeTokens forDarkMode() {
    if (presetId == 'vietnam_crimson' || presetId == 'sen_sapphire') {
      return darkCrimsonAura.copyWith(
        presetId: presetId,
        buttonFinish: buttonFinish,
      );
    }
    return copyWith(
      isDark: true,
      brandPrimaryText: Color.lerp(accentGlow, Colors.white, 0.42)!,
      buttonSecondaryBg: Color.lerp(const Color(0xFF120C10), brandPrimary, 0.24)!,
      buttonSecondaryFg: Color.lerp(accentGlow, Colors.white, 0.65)!,
      buttonOutlinedBorder: Color.lerp(accentGlow, Colors.white, 0.25)!,
      buttonOutlinedFg: Color.lerp(accentGlow, Colors.white, 0.55)!,
      meshColors: [
        const Color(0xFF020203),
        Color.lerp(const Color(0xFF050406), brandPrimaryDark, 0.18)!,
        Color.lerp(const Color(0xFF0A060A), brandPrimary, 0.36)!,
        Color.lerp(brandPrimaryDark, accentGlow, 0.30)!,
      ],
    );
  }

  /// Truy xuất an toàn từ `BuildContext`; luôn fallback về mặc định nếu
  /// widget test dựng cây rút gọn không qua `AppTheme.buildLightTheme`.
  static SenThemeTokens of(BuildContext context) {
    return Theme.of(context).extension<SenThemeTokens>() ?? classicSapphire;
  }

  LinearGradient get primaryGradient => LinearGradient(
        colors: [buttonGradientStart, buttonGradientEnd],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  LinearGradient get balanceCardGradient => LinearGradient(
        colors: balanceCardColors,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );

  /// Màu nền dùng cho `ElevatedButtonThemeData` khi ở chế độ đơn sắc hoặc kính tint.
  Color get resolvedElevatedBg => switch (buttonFinish) {
        AppButtonFinish.solid => buttonPrimaryBg,
        AppButtonFinish.gradient => buttonGradientStart,
        AppButtonFinish.tintedGlass =>
          Color.lerp(Colors.white, buttonPrimaryBg, 0.16)!,
      };

  /// Màu chữ/icon tương ứng với [resolvedElevatedBg] — luôn đảm bảo >= 4.5:1.
  Color get resolvedElevatedFg => switch (buttonFinish) {
        AppButtonFinish.solid => buttonPrimaryFg,
        AppButtonFinish.gradient => buttonPrimaryFg,
        AppButtonFinish.tintedGlass => brandPrimaryText,
      };

  /// Trang trí đầy đủ cho nút CTA hỗ trợ đủ 3 kiểu (solid / gradient / tintedGlass).
  BoxDecoration primaryButtonDecoration({
    bool enabled = true,
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(16)),
  }) {
    if (!enabled) {
      return BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: borderRadius,
      );
    }
    switch (buttonFinish) {
      case AppButtonFinish.solid:
        return BoxDecoration(
          color: buttonPrimaryBg,
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: buttonShadow.withValues(alpha: 0.28),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        );
      case AppButtonFinish.gradient:
        return BoxDecoration(
          gradient: primaryGradient,
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: buttonShadow.withValues(alpha: 0.32),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        );
      case AppButtonFinish.tintedGlass:
        return BoxDecoration(
          color: Color.lerp(Colors.white, buttonPrimaryBg, 0.14)!
              .withValues(alpha: 0.94),
          borderRadius: borderRadius,
          border: Border.all(
            color: buttonPrimaryBg.withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: buttonShadow.withValues(alpha: 0.14),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        );
    }
  }

  /// Màu chữ/icon cho CTA chính dựng bằng [primaryButtonDecoration].
  Color primaryButtonForeground({bool enabled = true}) {
    if (!enabled) return const Color(0xFF55657A);
    return buttonFinish == AppButtonFinish.tintedGlass
        ? brandPrimaryText
        : buttonPrimaryFg;
  }

  @override
  SenThemeTokens copyWith({
    String? presetId,
    AppButtonFinish? buttonFinish,
    bool? isDark,
    Color? brandPrimary,
    Color? brandPrimaryDark,
    Color? brandPrimaryLight,
    Color? brandPrimaryText,
    Color? accentGlow,
    Color? buttonPrimaryBg,
    Color? buttonPrimaryFg,
    Color? buttonGradientStart,
    Color? buttonGradientEnd,
    Color? buttonShadow,
    Color? buttonSecondaryBg,
    Color? buttonSecondaryFg,
    Color? buttonOutlinedBorder,
    Color? buttonOutlinedFg,
    Color? chipSelectedBg,
    Color? chipSelectedFg,
    Color? chipSelectedBorder,
    List<Color>? balanceCardColors,
    List<Color>? meshColors,
  }) {
    return SenThemeTokens(
      presetId: presetId ?? this.presetId,
      buttonFinish: buttonFinish ?? this.buttonFinish,
      isDark: isDark ?? this.isDark,
      brandPrimary: brandPrimary ?? this.brandPrimary,
      brandPrimaryDark: brandPrimaryDark ?? this.brandPrimaryDark,
      brandPrimaryLight: brandPrimaryLight ?? this.brandPrimaryLight,
      brandPrimaryText: brandPrimaryText ?? this.brandPrimaryText,
      accentGlow: accentGlow ?? this.accentGlow,
      buttonPrimaryBg: buttonPrimaryBg ?? this.buttonPrimaryBg,
      buttonPrimaryFg: buttonPrimaryFg ?? this.buttonPrimaryFg,
      buttonGradientStart: buttonGradientStart ?? this.buttonGradientStart,
      buttonGradientEnd: buttonGradientEnd ?? this.buttonGradientEnd,
      buttonShadow: buttonShadow ?? this.buttonShadow,
      buttonSecondaryBg: buttonSecondaryBg ?? this.buttonSecondaryBg,
      buttonSecondaryFg: buttonSecondaryFg ?? this.buttonSecondaryFg,
      buttonOutlinedBorder: buttonOutlinedBorder ?? this.buttonOutlinedBorder,
      buttonOutlinedFg: buttonOutlinedFg ?? this.buttonOutlinedFg,
      chipSelectedBg: chipSelectedBg ?? this.chipSelectedBg,
      chipSelectedFg: chipSelectedFg ?? this.chipSelectedFg,
      chipSelectedBorder: chipSelectedBorder ?? this.chipSelectedBorder,
      balanceCardColors: balanceCardColors ?? this.balanceCardColors,
      meshColors: meshColors ?? this.meshColors,
    );
  }

  @override
  SenThemeTokens lerp(ThemeExtension<SenThemeTokens>? other, double t) {
    if (other is! SenThemeTokens || t <= 0.0) return this;
    if (t >= 1.0) return other;
    return SenThemeTokens(
      presetId: t < 0.5 ? presetId : other.presetId,
      buttonFinish: t < 0.5 ? buttonFinish : other.buttonFinish,
      isDark: t < 0.5 ? isDark : other.isDark,
      brandPrimary: Color.lerp(brandPrimary, other.brandPrimary, t)!,
      brandPrimaryDark: Color.lerp(brandPrimaryDark, other.brandPrimaryDark, t)!,
      brandPrimaryLight: Color.lerp(brandPrimaryLight, other.brandPrimaryLight, t)!,
      brandPrimaryText: Color.lerp(brandPrimaryText, other.brandPrimaryText, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      buttonPrimaryBg: Color.lerp(buttonPrimaryBg, other.buttonPrimaryBg, t)!,
      buttonPrimaryFg: Color.lerp(buttonPrimaryFg, other.buttonPrimaryFg, t)!,
      buttonGradientStart:
          Color.lerp(buttonGradientStart, other.buttonGradientStart, t)!,
      buttonGradientEnd:
          Color.lerp(buttonGradientEnd, other.buttonGradientEnd, t)!,
      buttonShadow: Color.lerp(buttonShadow, other.buttonShadow, t)!,
      buttonSecondaryBg:
          Color.lerp(buttonSecondaryBg, other.buttonSecondaryBg, t)!,
      buttonSecondaryFg:
          Color.lerp(buttonSecondaryFg, other.buttonSecondaryFg, t)!,
      buttonOutlinedBorder:
          Color.lerp(buttonOutlinedBorder, other.buttonOutlinedBorder, t)!,
      buttonOutlinedFg:
          Color.lerp(buttonOutlinedFg, other.buttonOutlinedFg, t)!,
      chipSelectedBg: Color.lerp(chipSelectedBg, other.chipSelectedBg, t)!,
      chipSelectedFg: Color.lerp(chipSelectedFg, other.chipSelectedFg, t)!,
      chipSelectedBorder:
          Color.lerp(chipSelectedBorder, other.chipSelectedBorder, t)!,
      balanceCardColors: _lerpColorList(
        balanceCardColors,
        other.balanceCardColors,
        t,
      ),
      meshColors: _lerpColorList(meshColors, other.meshColors, t),
    );
  }

  static List<Color> _lerpColorList(List<Color> a, List<Color> b, double t) {
    final len = a.length < b.length ? a.length : b.length;
    return List<Color>.generate(
      len,
      (i) => Color.lerp(a[i], b[i], t)!,
      growable: false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SenThemeTokens &&
        other.presetId == presetId &&
        other.buttonFinish == buttonFinish &&
        other.isDark == isDark &&
        other.brandPrimary == brandPrimary &&
        other.brandPrimaryDark == brandPrimaryDark &&
        other.brandPrimaryLight == brandPrimaryLight &&
        other.brandPrimaryText == brandPrimaryText &&
        other.accentGlow == accentGlow &&
        other.buttonPrimaryBg == buttonPrimaryBg &&
        other.buttonPrimaryFg == buttonPrimaryFg &&
        other.buttonGradientStart == buttonGradientStart &&
        other.buttonGradientEnd == buttonGradientEnd &&
        other.buttonShadow == buttonShadow &&
        other.buttonSecondaryBg == buttonSecondaryBg &&
        other.buttonSecondaryFg == buttonSecondaryFg &&
        other.buttonOutlinedBorder == buttonOutlinedBorder &&
        other.buttonOutlinedFg == buttonOutlinedFg &&
        other.chipSelectedBg == chipSelectedBg &&
        other.chipSelectedFg == chipSelectedFg &&
        other.chipSelectedBorder == chipSelectedBorder &&
        listEquals(other.balanceCardColors, balanceCardColors) &&
        listEquals(other.meshColors, meshColors);
  }

  @override
  int get hashCode => Object.hashAll([
        presetId,
        buttonFinish,
        isDark,
        brandPrimary,
        brandPrimaryDark,
        brandPrimaryLight,
        brandPrimaryText,
        accentGlow,
        buttonPrimaryBg,
        buttonPrimaryFg,
        buttonGradientStart,
        buttonGradientEnd,
        buttonShadow,
        buttonSecondaryBg,
        buttonSecondaryFg,
        buttonOutlinedBorder,
        buttonOutlinedFg,
        chipSelectedBg,
        chipSelectedFg,
        chipSelectedBorder,
        Object.hashAll(balanceCardColors),
        Object.hashAll(meshColors),
      ]);
}
