// TEMP: chụp bố cục Màn hình Đăng nhập — xoá sau khi xem.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loadFonts() async {
  final loader = FontLoader('Be Vietnam Pro');
  for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(rootBundle.load('assets/fonts/BeVietnamPro-$f.ttf'));
  }
  await loader.load();
}

const _cases = <(String, String?)>[
  ('0_default', null),
  ('1_halong', 'halong_bay'),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await LoginBackgroundNotifier.init();
  });

  for (final (name, presetId) in _cases) {
    testWidgets('shot $name', (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      tester.view.padding = const FakeViewPadding(
        top: 24, bottom: 12, left: 0, right: 0,
      );
      addTearDown(tester.view.reset);
      await tester.runAsync(() => _loadFonts());
      if (presetId != null) {
        await LoginBackgroundNotifier.selectPreset(
          LoginBackgroundNotifier.presets.firstWhere((p) => p.id == presetId),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: const LoginScreen(),
        ),
      );
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 900)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('/tmp/shot/$name.png'),
      );
    });
  }
}
