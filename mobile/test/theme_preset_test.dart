import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/core/theme/app_theme_presets.dart';
import 'package:sen_hong_bank/core/theme/hero_banner_notifier.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_mesh_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await HeroBannerNotifier.init();
    await LoginBackgroundNotifier.init();
    await AppThemeNotifier.init();
  });

  test('AppThemePresets cung cấp đủ 6 chủ đề hợp lệ và liên kết Hero Banner',
      () {
    expect(AppThemePresets.presets, hasLength(6));
    final ids = AppThemePresets.presets.map((p) => p.id).toSet();
    expect(ids, hasLength(6));

    final heroIds = HeroBannerNotifier.presets.map((h) => h.id).toSet();
    final loginBgIds =
        LoginBackgroundNotifier.presets.map((b) => b.id).toSet();
    for (final preset in AppThemePresets.presets) {
      expect(preset.title.trim(), isNotEmpty);
      expect(preset.subtitle.trim(), isNotEmpty);
      expect(preset.tokens.balanceCardColors, hasLength(4));
      expect(preset.tokens.meshColors, hasLength(4));
      expect(heroIds, contains(preset.linkedHeroBannerId),
          reason: '${preset.id} tham chiếu Hero ID không tồn tại');
      expect(loginBgIds, contains(preset.linkedLoginBackgroundId),
          reason: '${preset.id} tham chiếu Login BG ID không tồn tại');
    }
  });

  test('Mọi chủ đề & kiểu nút đều đạt chuẩn tương phản WCAG AA (>= 4.5:1)', () {
    const appGlassBase = Color(0xFFE0E2E1);

    for (final preset in AppThemePresets.presets) {
      final base = preset.tokens;

      expect(
        _contrastRatio(base.buttonPrimaryFg, base.buttonPrimaryBg),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: buttonPrimaryFg trên buttonPrimaryBg < 4.5',
      );
      expect(
        _contrastRatio(base.buttonPrimaryFg, base.buttonGradientStart),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: buttonPrimaryFg trên buttonGradientStart < 4.5',
      );
      expect(
        _contrastRatio(base.buttonPrimaryFg, base.buttonGradientEnd),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: buttonPrimaryFg trên buttonGradientEnd < 4.5',
      );
      expect(
        _contrastRatio(base.brandPrimaryText, Colors.white),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: brandPrimaryText trên nền trắng < 4.5',
      );
      expect(
        _contrastRatio(base.brandPrimaryText, appGlassBase),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: brandPrimaryText trên nền kính < 4.5',
      );
      expect(
        _contrastRatio(base.buttonSecondaryFg, base.buttonSecondaryBg),
        greaterThanOrEqualTo(4.5),
        reason: '${preset.id}: buttonSecondaryFg trên buttonSecondaryBg < 4.5',
      );

      for (final finish in AppButtonFinish.values) {
        final withFinish = base.copyWith(buttonFinish: finish);
        expect(
          _contrastRatio(
            withFinish.resolvedElevatedFg,
            withFinish.resolvedElevatedBg,
          ),
          greaterThanOrEqualTo(4.5),
          reason: '${preset.id} ($finish): elevatedFg trên elevatedBg < 4.5',
        );
      }

      for (final meshColor in base.meshColors) {
        expect(
          meshColor.computeLuminance(),
          greaterThanOrEqualTo(0.80),
          reason: '${preset.id}: meshColor phải sáng dịu (>= 0.80 luminance)',
        );
        expect(
          _contrastRatio(AppColors.textPrimaryLight, meshColor),
          greaterThanOrEqualTo(10.0),
          reason: '${preset.id}: chữ tối trên nền mesh phải rất rõ',
        );
      }
    }
  });

  test(
      'AppThemeNotifier lưu bền vững preset, kiểu nút, mesh background và tự động đồng bộ Hero Banner mặc định',
      () async {
    expect(AppThemeNotifier.themeNotifier.value.isDefault, isTrue);
    expect(AppThemeNotifier.themeNotifier.value.syncHeroWithTheme, isTrue);

    final emerald = AppThemePresets.byId('halong_emerald');
    await AppThemeNotifier.selectPreset(emerald);
    expect(
      HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
      'emerald_forest',
    );
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.activePreset?.id,
      'emerald_forest',
    );
    await AppThemeNotifier.setButtonFinish(AppButtonFinish.gradient);
    await AppThemeNotifier.setUseMeshBackground(true);

    expect(AppThemeNotifier.themeNotifier.value.presetId, 'halong_emerald');
    expect(
      AppThemeNotifier.themeNotifier.value.buttonFinish,
      AppButtonFinish.gradient,
    );
    expect(AppThemeNotifier.themeNotifier.value.useMeshBackground, isTrue);
    expect(AppThemeNotifier.themeNotifier.value.syncHeroWithTheme, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppConstants.keyAppThemePreset), 'halong_emerald');
    expect(prefs.getString(AppConstants.keyThemeButtonFinish), 'gradient');
    expect(prefs.getBool(AppConstants.keyUseMeshBackground), isTrue);

    // Tắt tự đồng bộ Hero -> đổi sang chủ đề khác giữ nguyên Hero đang chọn
    await AppThemeNotifier.setSyncHeroWithTheme(false);
    await AppThemeNotifier.selectPreset(AppThemePresets.byId('lotus_amber'));
    expect(
      HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
      'emerald_forest',
    );

    // Bật lại đồng bộ Hero -> tự động cập nhật Hero & Login đúng theo chủ đề hiện tại
    await AppThemeNotifier.setSyncHeroWithTheme(true);
    expect(
      HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
      'amber_sunset',
    );
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.activePreset?.id,
      'amber_sunset',
    );

    // Khởi tạo lại từ SharedPreferences phải khôi phục nguyên trạng
    AppThemeNotifier.themeNotifier.value = const AppThemeState();
    await AppThemeNotifier.init();
    expect(AppThemeNotifier.themeNotifier.value.presetId, 'lotus_amber');
    expect(
      AppThemeNotifier.themeNotifier.value.buttonFinish,
      AppButtonFinish.gradient,
    );
    expect(AppThemeNotifier.themeNotifier.value.useMeshBackground, isTrue);
    expect(AppThemeNotifier.themeNotifier.value.syncHeroWithTheme, isTrue);

    await AppThemeNotifier.resetToDefault();
    expect(AppThemeNotifier.themeNotifier.value.isDefault, isTrue);
    expect(
      HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
      'tropical_beach',
    );
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.activePreset?.id,
      'tropical_beach',
    );
  });

  test(
      '6 chủ đề màu đồng bộ 2 chiều chặt chẽ giữa Chủ đề, Hero Trang chủ, Nền Đăng nhập và Scrim',
      () async {
    for (final preset in AppThemePresets.presets) {
      expect(preset.linkedHeroBannerId, preset.linkedLoginBackgroundId,
          reason: '${preset.id} phải liên kết cùng phong cảnh Hero & Login');
      final hero = HeroBannerNotifier.byId(preset.linkedHeroBannerId);
      final login = LoginBackgroundNotifier.byId(preset.linkedLoginBackgroundId);
      expect(hero.title, login.title,
          reason: '${preset.id} phải khớp tên Hero & Login');

      // Chọn từ Hero -> kéo theo Theme + Login
      await AppThemeNotifier.syncFromHeroSelection(hero);
      expect(AppThemeNotifier.themeNotifier.value.presetId, preset.id);
      expect(HeroBannerNotifier.bannerNotifier.value.activePreset?.id, hero.id);
      expect(LoginBackgroundNotifier.backgroundNotifier.value.activePreset?.id,
          login.id);

      // Scrim Login phải hòa sắc theo brandPrimaryDark của chủ đề đang bật
      final scrim = LoginBackgroundNotifier.scrimGradientFor(preset.tokens);
      expect(
        scrim.colors.first,
        Color.lerp(const Color(0xFF060C18), preset.tokens.brandPrimaryDark, 0.26)!
            .withValues(alpha: 0.56),
      );
    }

    // Chọn từ Login (Tràng An Hoàng Hôn) -> kéo theo Theme + Hero
    await AppThemeNotifier.syncFromLoginSelection(
      LoginBackgroundNotifier.byId('violet_sakura'),
    );
    expect(
        AppThemeNotifier.themeNotifier.value.presetId, 'trang_an_violet');
    expect(HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
        'violet_sakura');

    await AppThemeNotifier.resetToDefault();
  });

  test('SenThemeTokens.lerp nội suy mượt mà giữa hai chủ đề', () {
    final a = AppThemePresets.byId('sen_sapphire').tokens;
    final b = AppThemePresets.byId('vietnam_crimson')
        .tokens
        .copyWith(buttonFinish: AppButtonFinish.gradient);

    final mid = a.lerp(b, 0.5);
    expect(mid.buttonPrimaryBg, isNot(equals(a.buttonPrimaryBg)));
    expect(mid.buttonPrimaryBg, isNot(equals(b.buttonPrimaryBg)));
    expect(mid.balanceCardColors, hasLength(4));
    expect(mid.meshColors, hasLength(4));
    expect(a.lerp(b, 0.0), equals(a));
    expect(a.lerp(b, 1.0).presetId, 'vietnam_crimson');
    expect(a.lerp(b, 1.0).buttonFinish, AppButtonFinish.gradient);
  });

  test('AppTheme.buildLightTheme memoize ThemeData và đồng bộ sub-themes', () {
    const stateA = AppThemeState(
      presetId: 'halong_emerald',
      buttonFinish: AppButtonFinish.gradient,
    );
    const stateB = AppThemeState(
      presetId: 'halong_emerald',
      buttonFinish: AppButtonFinish.gradient,
      useMeshBackground: true,
    );
    final tokens = stateA.tokens;
    final themeA = AppTheme.buildLightTheme(tokens);
    final themeB = AppTheme.buildLightTheme(stateB.tokens);
    expect(identical(themeA, themeB), isTrue);

    expect(themeA.progressIndicatorTheme.color, tokens.brandPrimary);
    expect(
      themeA.floatingActionButtonTheme.backgroundColor,
      tokens.buttonPrimaryBg,
    );
    expect(themeA.sliderTheme.activeTrackColor, tokens.brandPrimary);
    expect(themeA.sliderTheme.thumbColor, tokens.brandPrimary);
    expect(
      themeA.switchTheme.trackColor?.resolve(<WidgetState>{WidgetState.selected}),
      tokens.brandPrimary,
    );
    expect(
      themeA.checkboxTheme.fillColor
          ?.resolve(<WidgetState>{WidgetState.selected}),
      tokens.buttonPrimaryBg,
    );
    expect(
      themeA.radioTheme.fillColor?.resolve(<WidgetState>{WidgetState.selected}),
      tokens.brandPrimary,
    );
  });

  testWidgets(
      'ThemeMeshBackground giữ nền hài hòa chủ đề kể cả khi tắt Mesh động và tối ưu preview tĩnh',
      (tester) async {
    // 1. Mọi màu mesh trong 6 chủ đề phải đạt tương phản >= 10:1 với chữ tối #1E293B
    const bodyDark = Color(0xFF1E293B);
    for (final preset in AppThemePresets.presets) {
      for (final meshColor in preset.tokens.meshColors) {
        expect(
          _contrastRatio(meshColor, bodyDark),
          greaterThanOrEqualTo(10.0),
          reason: '${preset.id} meshColor $meshColor quá tối so với chữ tối',
        );
      }
    }

    // 2. Mặc định Sen Hồng Classic (useMesh = false) -> chưa phủ wash màu khác
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ThemeMeshBackground())),
    );
    expect(find.byKey(const ValueKey('theme_glass_tint_wash')), findsNothing);

    // 3. Đổi sang Hào khí Việt Nam (dù useMesh vẫn tắt) -> hiện lớp phủ sắc độ chủ đề
    await AppThemeNotifier.selectPreset(AppThemePresets.byId('vietnam_crimson'));
    await tester.pump();
    expect(find.byKey(const ValueKey('theme_glass_tint_wash')), findsOneWidget);

    // 4. Preview tĩnh (forceMesh: true, animate: false) không khởi tạo shader Ticker
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ThemeMeshBackground(forceMesh: true, animate: false),
        ),
      ),
    );
    expect(
        find.byKey(const ValueKey('theme_mesh_static_preview')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ThemeMeshBackground),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
    );

    await AppThemeNotifier.resetToDefault();
  });

  testWidgets(
      'Chế độ Tối · Đỏ Huyền Bí đồng bộ token tối, Hero/Login Crimson Aura, lưu bền vững và đạt WCAG AA',
      (tester) async {
    expect(AppThemeNotifier.themeNotifier.value.isDarkMode, isFalse);

    await AppThemeNotifier.setDarkMode(true);
    final state = AppThemeNotifier.themeNotifier.value;
    expect(state.isDarkMode, isTrue);
    expect(state.tokens.isDark, isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(AppConstants.keyAppDarkMode), isTrue);
    expect(
      HeroBannerNotifier.bannerNotifier.value.source,
      'senbank://bg/crimson_aura',
    );
    expect(
      LoginBackgroundNotifier.backgroundNotifier.value.source,
      'senbank://bg/crimson_aura',
    );

    final darkTheme = AppTheme.buildDarkTheme(state.tokens);
    expect(darkTheme.brightness, Brightness.dark);

    // Kiểm tra dãy màu nền Dark Crimson Aura khớp ảnh mẫu (#000000 -> #FB0208)
    expect(state.tokens.meshColors.first, const Color(0xFF000000));
    expect(state.tokens.meshColors.last, const Color(0xFFFB0208));

    // Kiểm tra độ tương phản chữ và nút trên nền OLED tối #000000 & cardSurface
    const oledBlack = Color(0xFF000000);
    expect(
      _contrastRatio(state.tokens.pageTextPrimary, oledBlack),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(state.tokens.pageTextSecondary, oledBlack),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(state.tokens.brandPrimaryText, oledBlack),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(
        state.tokens.buttonPrimaryFg,
        state.tokens.buttonPrimaryBg,
      ),
      greaterThanOrEqualTo(4.5),
    );

    // Kiểm tra pixel render thực tế của ThemeMeshBackground (CrimsonAuraBackground)
    // phải khớp ảnh mẫu: góc trên đen tuyền #000000, góc dưới-trái đỏ sẫm (#140000),
    // góc dưới-phải tỏa rực đỏ thuần (~#FB0208, không ám trắng/xanh).
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: const SizedBox(
              width: 240,
              height: 500,
              child: ThemeMeshBackground(animate: false),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const ValueKey('theme_dark_crimson_aura')), findsOneWidget);

    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      final data = bytes!.buffer.asUint8List();

      List<int> px(int x, int y) {
        final i = (y * 240 + x) * 4;
        return [data[i], data[i + 1], data[i + 2]];
      }

      final topLeft = px(20, 40);
      final bottomLeft = px(18, 410);
      final midCenter = px(120, 275);
      final bottomRight = px(234, 420);

      // Góc trên trái: đen OLED #000000
      expect(topLeft[0], lessThanOrEqualTo(4));
      expect(topLeft[1], lessThanOrEqualTo(4));
      expect(topLeft[2], lessThanOrEqualTo(4));

      // Góc dưới trái: đỏ sẫm (~#140000, không sáng quá)
      expect(bottomLeft[0], inInclusiveRange(12, 34));
      expect(bottomLeft[1], lessThanOrEqualTo(4));

      // Vùng chuyển tiếp trung tâm: đỏ thẫm (~#20..#50)
      expect(midCenter[0], inInclusiveRange(16, 65));
      expect(midCenter[1], lessThanOrEqualTo(4));

      // Góc dưới phải: đỏ thuần rực khớp #FB0208 (R cao >= 235, G/B cực thấp)
      expect(bottomRight[0], greaterThanOrEqualTo(235));
      expect(bottomRight[1], lessThanOrEqualTo(12));
      expect(bottomRight[2], lessThanOrEqualTo(18));
    });

    await AppThemeNotifier.setDarkMode(false);
    expect(AppThemeNotifier.themeNotifier.value.isDarkMode, isFalse);
  });
}
