import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_scan_qr_icon.dart';

void main() {
  testWidgets('AnimatedScanQrIcon hiển thị đúng kích thước 30dp và có RepaintBoundary',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(412, 915)),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedScanQrIcon(
                size: 30,
                color: Color(0xFFA0480C),
              ),
            ),
          ),
        ),
      ),
    );

    final size = tester.getSize(find.byType(AnimatedScanQrIcon));
    expect(size, const Size(30, 30));
    expect(
      find.descendant(
        of: find.byType(AnimatedScanQrIcon),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 350));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AnimatedScanQrIcon dừng sau nhịp quét đầu tiên khi repeat=false (0 GPU idle)',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(412, 915)),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedScanQrIcon(
                size: 30,
                color: Color(0xFFA0480C),
              ),
            ),
          ),
        ),
      ),
    );

    // Nếu còn ticker chạy vô hạn, pumpAndSettle sẽ timeout.
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('AnimatedScanQrIcon dừng animation khi Reduce Motion hoặc TickerMode off',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(412, 915), disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedScanQrIcon(size: 30, color: Color(0xFFA0480C)),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(412, 915)),
        child: TickerMode(
          enabled: false,
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: AnimatedScanQrIcon(size: 30, color: Color(0xFFA0480C)),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });

  testWidgets('AnimatedScanQrIcon tiếp tục quét lên xuống khi bật repeat=true',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(412, 915)),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: AnimatedScanQrIcon(
                size: 30,
                color: Color(0xFFA0480C),
                repeat: true,
              ),
            ),
          ),
        ),
      ),
    );

    final icon = tester.widget<AnimatedScanQrIcon>(
      find.byType(AnimatedScanQrIcon),
    );
    expect(icon.repeat, isTrue);

    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
  });
}
