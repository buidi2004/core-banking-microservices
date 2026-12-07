import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'app_colors.dart';
import 'sen_theme_tokens.dart';
import '../../presentation/routes/smooth_page_transitions_builder.dart';

class AppTheme {
  AppTheme._();

  static final Map<String, ThemeData> _lightThemeCache =
      <String, ThemeData>{};
  static final Map<String, ThemeData> _darkThemeCache =
      <String, ThemeData>{};

  /// Font bundle cục bộ (assets/fonts + đăng ký trong pubspec.yaml).
  /// Dùng font bundle thay vì google_fonts runtime: offline 100%, không nháy
  /// chữ (FOUT) lần đầu mở app — chuẩn cho app ngân hàng.
  static const String fontFamily = 'Be Vietnam Pro';

  /// TextStyle tiện ích với font bundle — giữ tham số giống GoogleFonts.*
  static TextStyle font({
    double? fontSize,
    FontWeight? fontWeight,
    Color? color,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
    List<FontFeature>? fontFeatures,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      fontFeatures: fontFeatures,
      shadows: shadows,
    );
  }

  /// Typography chuẩn theo design system (Be Vietnam Pro / Plus Jakarta Sans)
  /// - Header nhóm: fontSize: 16, fontWeight: w700, màu #1A1A1A
  /// - Tiêu đề dòng: fontSize: 14.5, fontWeight: w600, màu #222222
  /// - Phụ đề: fontSize: 12.5, fontWeight: w400, màu #757575
  static TextTheme get _lightTextTheme {
    return ThemeData.light().textTheme.apply(fontFamily: fontFamily).copyWith(
          // AppBar title
          titleLarge: font(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimaryLight,
            letterSpacing: -0.2,
          ),
          // Header nhóm (section header)
          titleMedium: font(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A1A1A),
            letterSpacing: -0.1,
          ),
          // Tiêu đề từng dòng
          titleSmall: font(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF222222),
            letterSpacing: -0.1,
          ),
          // Body text
          bodyLarge: font(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimaryLight,
            letterSpacing: -0.05,
          ),
          bodyMedium: font(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimaryLight,
          ),
          bodySmall: font(
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
            color: const Color(0xFF757575),
          ),
          // Label text
          labelLarge: font(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryLight,
          ),
          labelMedium: font(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondaryLight,
          ),
          labelSmall: font(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.textMutedLight,
            letterSpacing: 0.5,
          ),
        );
  }

  static ThemeData get lightTheme =>
      buildLightTheme(SenThemeTokens.classicSapphire);

  /// Dựng [ThemeData] sáng với bộ token màu chủ đề & nút bấm phản ứng tức thì
  /// (memoized theo presetId + buttonFinish để tránh re-diff cây widget).
  static ThemeData buildLightTheme(SenThemeTokens tokens) {
    final cacheKey = '${tokens.presetId}:${tokens.buttonFinish.id}';
    final cached = _lightThemeCache[cacheKey];
    if (cached != null && cached.extension<SenThemeTokens>() == tokens) {
      return cached;
    }
    final outlinedSide = BorderSide(
      color: tokens.buttonOutlinedBorder.withValues(alpha: 0.45),
    );
    final built = ThemeData(
      useMaterial3: true,
      splashFactory: InkRipple.splashFactory,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.bgLight,
      primaryColor: tokens.brandPrimary,
      colorScheme: ColorScheme.light(
        primary: tokens.brandPrimary,
        onPrimary: tokens.buttonPrimaryFg,
        primaryContainer: tokens.buttonSecondaryBg,
        onPrimaryContainer: tokens.buttonSecondaryFg,
        secondary: tokens.brandPrimaryLight,
        secondaryContainer: tokens.buttonSecondaryBg,
        onSecondaryContainer: tokens.buttonSecondaryFg,
        surface: AppColors.bgSurfaceLight,
        onSurface: AppColors.textPrimaryLight,
        error: AppColors.error,
        surfaceTint: Colors.transparent,
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: _lightTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimaryLight),
        titleTextStyle: font(
          color: AppColors.textPrimaryLight,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      // Apple HIG minimum hit area for icon-only controls.
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      snackBarTheme: _buildSnackBarTheme(const Color(0xFF0F172A)),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.brandPrimary,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.buttonPrimaryBg,
        foregroundColor: tokens.buttonPrimaryFg,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: tokens.brandPrimary,
        selectionColor: tokens.brandPrimary.withValues(alpha: 0.22),
        selectionHandleColor: tokens.brandPrimary,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: tokens.brandPrimary,
        thumbColor: tokens.brandPrimary,
        overlayColor: tokens.brandPrimary.withValues(alpha: 0.14),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: tokens.brandPrimaryText,
        indicatorColor: tokens.brandPrimary,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.brandPrimary;
          return null;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.brandPrimary;
          return null;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.buttonPrimaryBg;
          return null;
        }),
      ),
      chipTheme: ChipThemeData(
        selectedColor: tokens.buttonSecondaryBg,
        checkmarkColor: tokens.brandPrimaryText,
        side: BorderSide(
          color: tokens.buttonOutlinedBorder.withValues(alpha: 0.25),
        ),
        labelStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimaryLight,
        ),
        secondaryLabelStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: tokens.brandPrimaryText,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.cardLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.cardBorderLight, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.resolvedElevatedBg,
          foregroundColor: tokens.resolvedElevatedFg,
          disabledBackgroundColor: const Color(0xFFE2E8F0),
          disabledForegroundColor: const Color(0xFF55657A),
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: tokens.buttonFinish == AppButtonFinish.tintedGlass
                ? BorderSide(
                    color: tokens.buttonPrimaryBg.withValues(alpha: 0.45),
                    width: 1.1,
                  )
                : BorderSide.none,
          ),
          elevation: tokens.buttonFinish == AppButtonFinish.tintedGlass ? 0 : 3,
          shadowColor: tokens.buttonShadow.withValues(alpha: 0.40),
          textStyle: font(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.buttonPrimaryBg,
          foregroundColor: tokens.buttonPrimaryFg,
          disabledBackgroundColor: const Color(0xFFE2E8F0),
          disabledForegroundColor: const Color(0xFF55657A),
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: font(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.buttonOutlinedFg,
          side: outlinedSide,
          minimumSize: const Size(double.infinity, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: font(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.brandPrimaryText,
          textStyle: font(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: font(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF222222),
        ),
        subtitleTextStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: const Color(0xFF757575),
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SmoothFintechPageTransitionsBuilder(),
          // iOS dùng transition gốc của Cupertino để giữ thao tác vuốt mép trái
          // (interactive pop gesture) — yêu cầu bắt buộc của Apple HIG.
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: SmoothFintechPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: SmoothFintechPageTransitionsBuilder(),
          TargetPlatform.fuchsia: SmoothFintechPageTransitionsBuilder(),
        },
      ),
    );
    _lightThemeCache[cacheKey] = built;
    return built;
  }

  static TextTheme get _darkTextTheme {
    return ThemeData.light().textTheme.apply(fontFamily: fontFamily).copyWith(
          titleLarge: font(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimaryDark,
          ),
          titleMedium: font(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimaryDark,
          ),
          titleSmall: font(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryDark,
          ),
          bodyLarge: font(
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimaryDark,
          ),
          bodyMedium: font(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textPrimaryDark,
          ),
          bodySmall: font(
            fontSize: 12.5,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondaryDark,
          ),
        );
  }

  static ThemeData get darkTheme => buildDarkTheme(SenThemeTokens.darkCrimsonAura);

  /// Dựng [ThemeData] tối OLED (Đỏ Huyền Bí) đồng bộ token toàn app.
  static ThemeData buildDarkTheme(SenThemeTokens rawTokens) {
    final tokens = rawTokens.isDark ? rawTokens : rawTokens.forDarkMode();
    final cacheKey = 'dark:${tokens.presetId}:${tokens.buttonFinish.id}';
    final cached = _darkThemeCache[cacheKey];
    if (cached != null && cached.extension<SenThemeTokens>() == tokens) {
      return cached;
    }

    final outlinedSide = BorderSide(
      color: tokens.buttonOutlinedBorder.withValues(alpha: 0.55),
    );
    const cardBg = Color(0xE6100304);
    const surfaceBg = Color(0xFF100304);
    const inputFill = Color(0xFF190507);

    final built = ThemeData(
      useMaterial3: true,
      splashFactory: InkRipple.splashFactory,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      primaryColor: tokens.brandPrimary,
      colorScheme: ColorScheme.dark(
        primary: tokens.brandPrimary,
        onPrimary: Colors.white,
        primaryContainer: tokens.buttonSecondaryBg,
        onPrimaryContainer: tokens.buttonSecondaryFg,
        secondary: tokens.accentGlow,
        secondaryContainer: tokens.buttonSecondaryBg,
        onSecondaryContainer: tokens.buttonSecondaryFg,
        surface: surfaceBg,
        onSurface: Colors.white,
        error: AppColors.error,
        surfaceTint: Colors.transparent,
      ),
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: _darkTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: font(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      snackBarTheme: _buildSnackBarTheme(const Color(0xFF1E1114)),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: tokens.accentGlow,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: tokens.buttonPrimaryBg,
        foregroundColor: Colors.white,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: tokens.accentGlow,
        selectionColor: tokens.brandPrimary.withValues(alpha: 0.30),
        selectionHandleColor: tokens.accentGlow,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: tokens.accentGlow,
        thumbColor: tokens.accentGlow,
        overlayColor: tokens.brandPrimary.withValues(alpha: 0.20),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white70,
        indicatorColor: tokens.accentGlow,
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.accentGlow;
          return Colors.white54;
        }),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return Colors.white70;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.brandPrimary;
          return Colors.white24;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return tokens.buttonPrimaryBg;
          return null;
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF1A0507),
        selectedColor: tokens.buttonSecondaryBg,
        checkmarkColor: Colors.white,
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.14),
        ),
        labelStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        secondaryLabelStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 0.8,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF140406),
        titleTextStyle: font(
          color: Colors.white,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: font(
          color: Colors.white70,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF110305),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: Colors.white.withValues(alpha: 0.12),
        thickness: 0.8,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        hintStyle: font(color: Colors.white54, fontSize: 14),
        labelStyle: font(color: Colors.white70, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: tokens.accentGlow, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: tokens.buttonFinish == AppButtonFinish.tintedGlass
              ? tokens.buttonSecondaryBg
              : tokens.buttonPrimaryBg,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF281D22),
          disabledForegroundColor: Colors.white38,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: tokens.accentGlow.withValues(alpha: 0.45),
              width: 0.9,
            ),
          ),
          elevation: 4,
          shadowColor: tokens.brandPrimary.withValues(alpha: 0.45),
          textStyle: font(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.buttonPrimaryBg,
          foregroundColor: Colors.white,
          disabledBackgroundColor: const Color(0xFF281D22),
          disabledForegroundColor: Colors.white38,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: font(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: tokens.buttonOutlinedFg,
          side: outlinedSide,
          minimumSize: const Size(double.infinity, 48),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: font(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.accentGlow,
          textStyle: font(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: Colors.white70,
        titleTextStyle: font(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        subtitleTextStyle: font(
          fontSize: 12.5,
          fontWeight: FontWeight.w400,
          color: Colors.white70,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SmoothFintechPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: SmoothFintechPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: SmoothFintechPageTransitionsBuilder(),
          TargetPlatform.fuchsia: SmoothFintechPageTransitionsBuilder(),
        },
      ),
    );
    _darkThemeCache[cacheKey] = built;
    return built;
  }

  static SnackBarThemeData _buildSnackBarTheme(Color backgroundColor) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      showCloseIcon: true,
      closeIconColor: Colors.white,
      elevation: 0,
      backgroundColor: backgroundColor,
      insetPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      contentTextStyle: font(
        fontSize: 12.5,
        fontWeight: FontWeight.w500,
        color: Colors.white,
        height: 1.35,
      ),
    );
  }

  static GlassThemeData get glassTheme {
    // Preset quang học iOS 26.0 `glassEffect(.regular)` chuẩn của repo
    // sdegenaar/liquid_glass_widgets. Preset đặt quality = null để từng
    // widget dùng default riêng: GlassTabBar/GlassAppBar chạy
    // GlassQuality.premium (khúc xạ paraxial + tán sắc viền trên Impeller)
    // — trước đây GlassThemeData.simple(quality: standard) ép toàn app về
    // nhánh standard khiến thanh bar không còn khúc xạ thật.
    return const GlassThemeData.ios26();
  }

  /// Tối ưu scroll behavior cho trải nghiệm trượt mượt mà
  /// Hỗ trợ cả Android và iOS với physics phù hợp
  static ScrollBehavior get scrollBehavior {
    return const ScrollBehavior().copyWith(
      scrollbars: true,
      overscroll: true,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
    );
  }
}
