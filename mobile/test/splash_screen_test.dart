import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/presentation/screens/splash/splash_screen.dart';

void main() {
  testWidgets(
      'SplashScreen 5 giây dựng Liquid Glass 3D + Hoa Sen parallax + 2 nhịp Specular Sheen 45°',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: SplashScreen(),
      ),
    );

    // Giai đoạn 1 (0–900ms): khởi sinh không gian + huy hiệu Liquid Glass
    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.byType(AdaptiveLiquidGlassLayer), findsOneWidget);
    expect(find.text('Đang thiết lập phiên bảo mật...'), findsOneWidget);

    // Giai đoạn 2 (1200ms): đóa sen 3D + wordmark định hình
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('SEN HỒNG BANK'), findsOneWidget);
    expect(find.text('NGÂN HÀNG SỐ THẾ HỆ MỚI'), findsOneWidget);

    // Giai đoạn 3 (2400ms — trong khoảng 1800–3100ms): Specular Sheen nhịp 1 đang quét
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(find.text('Kiểm chứng chứng chỉ PCI-DSS...'), findsOneWidget);

    // Giai đoạn 4 (3800ms — trong khoảng 3400–4300ms): Specular Sheen nhịp 2 + trạng thái sẵn sàng
    await tester.pump(const Duration(milliseconds: 1400));
    expect(find.byType(ShaderMask), findsNWidgets(2));
    expect(find.text('Sẵn sàng • PCI-DSS Level 1 • NAPAS 24/7'), findsOneWidget);

    // Giai đoạn 5 (5000ms): hoàn tất chu trình 5 giây
    await tester.pump(const Duration(milliseconds: 1250));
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
    expect(find.text('Sẵn sàng • PCI-DSS Level 1 • NAPAS 24/7'), findsOneWidget);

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
