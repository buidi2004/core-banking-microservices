import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/core/theme/app_theme_presets.dart';
import 'package:sen_hong_bank/core/theme/hero_banner_notifier.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/screens/settings/config_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/device_management_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/notification_settings_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/security_settings_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/balance_card.dart';
import 'package:sen_hong_bank/presentation/widgets/crimson_aura_background.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';
import 'package:sen_hong_bank/presentation/widgets/hero_banner_settings_card.dart';
import 'package:sen_hong_bank/presentation/widgets/login_background_settings_card.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_mesh_background.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_preset_settings_card.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/contrast_audit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await HeroBannerNotifier.init();
    await AppThemeNotifier.init();
  });

  testWidgets(
      'SettingsScreen đổi chủ đề, kiểu nút & mesh background cập nhật live cho nút CTA, BalanceCard và ThemeExtension',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    late BuildContext probeContext;

    await tester.pumpWidget(
      ValueListenableBuilder<AppThemeState>(
        valueListenable: AppThemeNotifier.themeNotifier,
        builder: (context, themeState, _) {
          return MaterialApp(
            theme: AppTheme.buildLightTheme(themeState.tokens),
            home: Stack(
              fit: StackFit.expand,
              children: [
                const ThemeMeshBackground(),
                DefaultTabController(
                  length: 2,
                  child: Scaffold(
                    backgroundColor: Colors.transparent,
                    appBar: AppBar(
                      toolbarHeight: 0,
                      bottom: const TabBar(
                        tabs: [
                          Tab(
                            key: ValueKey('tab_settings'),
                            text: 'Cài đặt',
                          ),
                          Tab(
                            key: ValueKey('tab_preview'),
                            text: 'Xem trước',
                          ),
                        ],
                      ),
                    ),
                    body: TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        const SettingsScreen(),
                        Builder(
                          builder: (ctx) {
                            probeContext = ctx;
                            return SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  VietnamHeroHeader(
                                    balance: 12580000,
                                    isHidden: false,
                                    displayName: 'BUI GIA BAO',
                                    accountNumber: '0987654321',
                                    onToggleVisibility: () {},
                                  ),
                                  const SizedBox(height: 16),
                                  BalanceCard(
                                    balance: 12580000,
                                    isHidden: false,
                                    onToggleVisibility: () {},
                                    onDeposit: () {},
                                    onWithdraw: () {},
                                    onTransfer: () {},
                                    onQr: () {},
                                  ),
                                  const SizedBox(height: 16),
                                  SenPrimaryButton(
                                    key: const ValueKey('probe_sen_primary'),
                                    label: 'Nút chủ đề Sen',
                                    onPressed: () {},
                                  ),
                                  const SizedBox(height: 12),
                                  ElevatedButton(
                                    key: const ValueKey('probe_elevated'),
                                    onPressed: () {},
                                    child: const Text('Nút Elevated mặc định'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final settingsScrollable = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.text('GIAO DIỆN, CHỦ ĐỀ & HÌNH NỀN'),
      300,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();

    expect(find.byType(ThemePresetSettingsCard), findsOneWidget);
    expect(find.text('Chủ đề: Sen Hồng Classic'), findsOneWidget);

    // Chọn chủ đề "Hào khí Việt Nam"
    final crimsonFinder = find.descendant(
      of: find.byType(ThemePresetSettingsCard),
      matching: find.text('Hào khí Việt Nam'),
    );
    await tester.scrollUntilVisible(
      crimsonFinder,
      200,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(crimsonFinder);
    await tester.pumpAndSettle();

    expect(find.text('Chủ đề: Hào khí Việt Nam'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ThemePresetSettingsCard),
        matching: find.widgetWithText(TextButton, 'Mặc định'),
      ),
      findsOneWidget,
    );

    // Cuộn ngược lên nhẹ để tap bộ chọn kiểu nút "Gradient"
    final gradientFinish = find.descendant(
      of: find.byType(ThemePresetSettingsCard),
      matching: find.text('Gradient'),
    );
    await tester.scrollUntilVisible(
      gradientFinish,
      -180,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(gradientFinish);
    await tester.pumpAndSettle();

    // Bật nền Mesh Gradient động qua CupertinoSwitch tương ứng
    final meshTitle = find.text('Nền Mesh Gradient động theo chủ đề');
    await tester.scrollUntilVisible(
      meshTitle,
      180,
      scrollable: settingsScrollable,
    );
    await tester.pumpAndSettle();
    final meshRow = find.ancestor(of: meshTitle, matching: find.byType(Row)).first;
    final meshSwitch = find.descendant(
      of: meshRow,
      matching: find.byType(CupertinoSwitch),
    );
    expect(meshSwitch, findsOneWidget);
    await tester.tap(meshSwitch);
    await tester.pump(const Duration(milliseconds: 250));

    // Chuyển qua tab Xem trước (dùng step pump vì mesh Ticker đang chạy liên tục)
    await tester.tap(find.byKey(const ValueKey('tab_preview')));
    await tester.pump();
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final tokens = SenThemeTokens.of(probeContext);
    expect(tokens.presetId, 'vietnam_crimson');
    expect(tokens.buttonFinish, AppButtonFinish.gradient);
    expect(AppThemeNotifier.themeNotifier.value.useMeshBackground, isTrue);
    expect(
      HeroBannerNotifier.bannerNotifier.value.activePreset?.id,
      'crimson_forest',
    );
    expect(
      find.byKey(const ValueKey('assets/images/hero_crimson_forest.webp')),
      findsWidgets,
    );
    expect(find.byType(CustomPaint), findsWidgets);

    final elevatedBg = Theme.of(probeContext)
        .elevatedButtonTheme
        .style!
        .backgroundColor!
        .resolve(<WidgetState>{});
    expect(
      elevatedBg,
      AppThemePresets.byId('vietnam_crimson')
          .tokens
          .copyWith(buttonFinish: AppButtonFinish.gradient)
          .resolvedElevatedBg,
    );

    // Kiểm tra SenPrimaryButton đang dùng gradient đỏ cam của Hào khí Việt Nam
    final primaryContainer = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const ValueKey('probe_sen_primary')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final primaryDecor = primaryContainer.decoration! as BoxDecoration;
    expect(primaryDecor.gradient, isA<LinearGradient>());
    expect(
      (primaryDecor.gradient! as LinearGradient).colors,
      [
        AppThemePresets.byId('vietnam_crimson').tokens.buttonGradientStart,
        AppThemePresets.byId('vietnam_crimson').tokens.buttonGradientEnd,
      ],
    );

    // Kiểm tra BalanceCard nhận gradient đỏ của Hào khí Việt Nam
    final balanceDecorated = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(BalanceCard),
            matching: find.byType(Container),
          ),
        )
        .firstWhere((c) =>
            c.decoration is BoxDecoration &&
            (c.decoration as BoxDecoration).gradient is LinearGradient);
    final balanceGradient =
        (balanceDecorated.decoration as BoxDecoration).gradient!
            as LinearGradient;
    expect(
      balanceGradient.colors,
      AppThemePresets.byId('vietnam_crimson').tokens.balanceCardColors,
    );

    // Kiểm tra VietnamHeroHeader dùng lớp tối trung tính pha nhẹ chủ đề (không ám màu nặng) & hòa đáy êm
    final crimsonTokens = AppThemePresets.byId('vietnam_crimson').tokens;
    final classicTokens = AppThemePresets.defaultPreset.tokens;
    final expectedTopScrim = Color.lerp(
      const Color(0xFF060C18),
      crimsonTokens.brandPrimaryDark,
      0.18,
    )!
        .withValues(alpha: 0.54);
    final heroDecorations = tester
        .widgetList<DecoratedBox>(
          find.descendant(
            of: find.byType(VietnamHeroHeader),
            matching: find.byType(DecoratedBox),
          ),
        )
        .map((d) => d.decoration)
        .whereType<BoxDecoration>()
        .toList();
    expect(
      heroDecorations.any((d) {
        final g = d.gradient;
        return g is LinearGradient && g.colors.contains(expectedTopScrim);
      }),
      isTrue,
    );
    expect(
      heroDecorations.any((d) {
        final g = d.gradient;
        return g is LinearGradient &&
            g.colors.contains(crimsonTokens.meshColors[1].withValues(alpha: 0.24));
      }),
      isTrue,
    );
    expect(
      heroDecorations.any((d) {
        final g = d.gradient;
        return g is LinearGradient &&
            g.colors.contains(classicTokens.meshColors[1].withValues(alpha: 0.24));
      }),
      isFalse,
    );

    // Quay lại tab Cài đặt và reset về mặc định (tắt luôn mesh Ticker)
    await tester.tap(find.byKey(const ValueKey('tab_settings')));
    await tester.pump();
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(SettingsScreen), findsOneWidget);
    final resetBtn = find.descendant(
      of: find.byType(ThemePresetSettingsCard),
      matching: find.widgetWithText(TextButton, 'Mặc định'),
    );
    await tester.scrollUntilVisible(
      resetBtn,
      200,
      scrollable: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(resetBtn);
    await tester.pumpAndSettle();
    expect(AppThemeNotifier.themeNotifier.value.isDefault, isTrue);
  });

  testWidgets(
      'ThemePresetSettingsCard & BalanceCard không bị tràn layout trên màn hẹp 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const ThemePresetSettingsCard(),
                const SizedBox(height: 16),
                VietnamHeroHeader(
                  balance: 12580000,
                  isHidden: false,
                  displayName: 'BUI GIA BAO',
                  accountNumber: '0987654321',
                  onToggleVisibility: () {},
                ),
                const SizedBox(height: 16),
                BalanceCard(
                  balance: 12580000,
                  isHidden: false,
                  onToggleVisibility: () {},
                  onDeposit: () {},
                  onWithdraw: () {},
                  onTransfer: () {},
                  onQr: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'AppearanceSettingsStudio chuyển 3 tab mượt mà trên màn hẹp 360px không tràn layout',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const SettingsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ThemePresetSettingsCard), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('appearance_studio_tab_1')));
    await tester.pumpAndSettle();
    expect(find.text('13 MẪU HERO SENBANK & VIỆT NAM'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('appearance_studio_tab_2')));
    await tester.pumpAndSettle();
    expect(find.text('13 MẪU NỀN ĐĂNG NHẬP SENBANK'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('appearance_studio_tab_0')));
    await tester.pumpAndSettle();
    expect(find.byType(ThemePresetSettingsCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Toàn bộ cụm màn hình Cài đặt (Settings, Security, Notification, Device, Config) đạt WCAG AA & không tràn 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final screens = <String, Widget>{
      'SettingsScreen': const SettingsScreen(),
      'SecuritySettingsScreen': const SecuritySettingsScreen(),
      'NotificationSettingsScreen': const NotificationSettingsScreen(),
      'DeviceManagementScreen': const DeviceManagementScreen(),
      'ConfigScreen': const ConfigScreen(),
    };

    for (final entry in screens.entries) {
      await tester.pumpWidget(auditHarness(entry.value));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '${entry.key} không được tràn 360px');

      final textFindings = collectTextFindings(tester);
      final iconFindings = collectIconFindings(tester);
      expect(countReversed(textFindings), 0,
          reason: '${entry.key} không được có chữ phản quan');
      expect(countAaFailures(textFindings), 0,
          reason: '${entry.key} mọi chữ phải đạt chuẩn tương phản WCAG AA');
      expect(countIconProblems(iconFindings), 0,
          reason: '${entry.key} mọi icon phải đạt WCAG 1.4.11');
    }

    // Kiểm tra thêm 2 thẻ media khi gắn độc lập (non-embedded)
    await tester.pumpWidget(
      auditHarness(
        const Scaffold(
          backgroundColor: Colors.transparent,
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                HeroBannerSettingsCard(),
                SizedBox(height: 12),
                LoginBackgroundSettingsCard(),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Bật Chế độ Tối · Đỏ Huyền Bí cập nhật toàn bộ cụm Cài đặt, GlassBackButton & ThemeMeshBackground không tràn 360px',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await LoginBackgroundNotifier.init();

    await tester.pumpWidget(
      ValueListenableBuilder<AppThemeState>(
        valueListenable: AppThemeNotifier.themeNotifier,
        builder: (context, themeState, _) {
          return MaterialApp(
            theme: AppTheme.buildLightTheme(themeState.tokens),
            darkTheme: AppTheme.buildDarkTheme(themeState.tokens.forDarkMode()),
            themeMode:
                themeState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
            home: const Stack(
              fit: StackFit.expand,
              children: [
                ThemeMeshBackground(animate: false),
                SettingsScreen(),
              ],
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    final darkSwitchFinder = find.byKey(const ValueKey('dark_mode_theme_switch'));
    await tester.scrollUntilVisible(
      darkSwitchFinder,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(darkSwitchFinder).value, isFalse);

    await tester.tap(darkSwitchFinder);
    await tester.pumpAndSettle();

    expect(AppThemeNotifier.themeNotifier.value.isDarkMode, isTrue);
    expect(find.byKey(const ValueKey('theme_dark_crimson_aura')), findsWidgets);
    expect(find.byType(CrimsonAuraBackground), findsWidgets);
    expect(tester.takeException(), isNull);

    // Kiểm tra các màn hình con Cài đặt ở chế độ Tối trên màn hẹp 360px
    final darkTokens = AppThemeNotifier.themeNotifier.value.tokens;
    final subScreens = <Widget>[
      const SecuritySettingsScreen(),
      const NotificationSettingsScreen(),
      const DeviceManagementScreen(),
      const ConfigScreen(),
    ];
    for (final screen in subScreens) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.buildDarkTheme(darkTokens),
          themeMode: ThemeMode.dark,
          home: Stack(
            fit: StackFit.expand,
            children: [
              const ThemeMeshBackground(animate: false),
              screen,
            ],
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(GlassBackButton), findsOneWidget);
    }

    await AppThemeNotifier.setDarkMode(false);
  });
}
