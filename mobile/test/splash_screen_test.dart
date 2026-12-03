import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/presentation/screens/splash/splash_screen.dart';

void main() {
  testWidgets(
      'SplashScreen 2.8 giây dựng Luminous Pearl Lotus Dewdrop + Liquid Glass tối giản',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );

    // Giai đoạn 1 (0ms): Sapphire Aurora + Soft Lotus Mist + Dewdrop Glass
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(AdaptiveLiquidGlassLayer), findsOneWidget);

    // Giai đoạn 2 (1480ms): Nhãn hiệu SEN HỒNG BANK + Specular Sheen dịu qua hoa sen & chữ
    await tester.pump(const Duration(milliseconds: 1480));
    expect(find.text('SEN HỒNG BANK'), findsOneWidget);
    expect(find.byType(ShaderMask), findsNWidgets(2));

    // Giai đoạn 3 (2850ms): Hoàn tất hơi thở thoát vào Feathered Mist Reveal
    await tester.pump(const Duration(milliseconds: 1370));
    expect(find.byType(RepaintBoundary), findsWidgets);

    // Clean teardown
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('SplashScreen tôn trọng Reduce Motion (disableAnimations)',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: SplashScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('SEN HỒNG BANK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('SplashScreen tap triggers navigation early without exception',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(SplashScreen));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('SplashScreen handles expired JWT gracefully without errors',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJleHAiOjEwMDAwMDAwMDAsInN1YiI6InVzZXIxMjMifQ.mock_sig',
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('SplashScreen handles valid unexpired JWT gracefully',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({
      'access_token':
          'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJleHAiOjQwNzA5MDg4MDAsInN1YiI6InVzZXIxMjMifQ.mock_sig',
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
