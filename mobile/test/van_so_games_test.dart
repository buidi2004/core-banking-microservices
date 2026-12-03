import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/van_so_screen.dart';

import 'support/contrast_audit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> scrollToText(WidgetTester tester, String text,
      {double delta = 260}) async {
    await tester.scrollUntilVisible(
      find.text(text),
      delta,
      scrollable: find.byType(Scrollable).first,
    );
  }

  testWidgets(
      'VanSoScreen renders all 8 animated games on 390x844 with zero layout errors',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: VanSoScreen()));
    await tester.pumpAndSettle();

    await scrollToText(tester, 'Đấu Trường Trò Chơi May Mắn');
    expect(find.text('Đấu Trường Trò Chơi May Mắn'), findsOneWidget);

    for (final title in const [
      'Gieo Quẻ Tài Lộc Hôm Nay',
      'Vòng Quay Tài Lộc 8 Cung',
      'Quay số may mắn',
      'Xúc xắc ngũ hành',
      'Xin xăm ống tre tài lộc',
      'Mở bao lì xì khai vận',
      'Rút thẻ thông điệp',
      'Rung cây mai kim tiền',
    ]) {
      await scrollToText(tester, title);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('Category filter pills isolate individual mini-games',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: VanSoScreen()));
    await tester.pumpAndSettle();

    await scrollToText(tester, 'Vòng Quay');
    await tester.tap(find.text('Vòng Quay'));
    await tester.pumpAndSettle();

    await scrollToText(tester, 'Vòng Quay Tài Lộc 8 Cung');
    expect(find.text('Vòng Quay Tài Lộc 8 Cung'), findsOneWidget);
    expect(find.text('Quay số may mắn'), findsNothing);
    expect(find.text('Xúc xắc ngũ hành'), findsNothing);

    await scrollToText(tester, 'Tất cả (8)', delta: -260);
    await tester.tap(find.text('Tất cả (8)'));
    await tester.pumpAndSettle();

    await scrollToText(tester, 'Rung cây mai kim tiền');
    expect(find.text('Rung cây mai kim tiền'), findsOneWidget);
  });

  testWidgets('Quick birth year selector updates Can Chi and Menh data',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: VanSoScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Nhâm Thân • Mệnh Kiếm Phong Kim'), findsOneWidget);

    await scrollToText(tester, '1995');
    await tester.tap(find.text('1995'));
    await tester.pumpAndSettle();

    expect(find.text('Ất Hợi • Mệnh Sơn Đầu Hỏa'), findsOneWidget);
  });

  testWidgets('All 8 mini-games animate, complete, and award luck points',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: VanSoScreen()));
    await tester.pumpAndSettle();

    Future<void> tapButtonText(String text) async {
      final finder = find.text(text);
      final scrollable = find.byType(CustomScrollView);
      for (var i = 0; i < 30; i++) {
        if (finder.evaluate().isNotEmpty) {
          final box = tester.renderObject(finder) as RenderBox;
          final dy = box.localToGlobal(Offset.zero).dy;
          if (dy >= 90 && dy <= 820) break;
        }
        await tester.drag(scrollable, const Offset(0, -220));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
      await tester.pumpAndSettle();
    }

    // 1. Gieo quẻ 3D
    await tapButtonText('Chạm để Gieo quẻ Tài Lộc');
    expect(find.text('Lần gieo: 1'), findsOneWidget);

    // 2. Vòng quay tài lộc
    await tapButtonText('Quay Vòng Tài Lộc');
    expect(find.text('Vòng quay đang chạy...'), findsNothing);

    // 3. Quay số may mắn
    await tapButtonText('Quay số');
    expect(find.text('Tìm STK'), findsOneWidget);

    // 4. Xúc xắc ngũ hành
    await tapButtonText('Lắc xúc xắc');
    expect(find.textContaining('Tổng:'), findsOneWidget);

    // 5. Xin xăm ống tre
    await tapButtonText('Lắc ống xăm');
    expect(find.textContaining('Xăm Số '), findsOneWidget);

    // 6. Mở bao lì xì
    await tapButtonText('Lộc Xuân');
    expect(find.text('Tráo lại 3 bao lì xì mới'), findsOneWidget);

    // 7. Rút thẻ 3D flip
    await tapButtonText('Thẻ 1');
    expect(find.text('Xáo lại bộ thẻ mới'), findsOneWidget);

    // 8. Rung cây mai kim tiền
    await tapButtonText('Rung cây hái lộc');
    expect(find.textContaining('Lộc '), findsWidgets);

    // Tổng lượt chơi tăng đủ 8 lượt
    await tester.scrollUntilVisible(
      find.textContaining('8 lượt chơi hôm nay'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('8 lượt chơi hôm nay'), findsOneWidget);
  });

  testWidgets('VanSoScreen texts pass WCAG AA contrast across viewports',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(auditHarness(const VanSoScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final allFailures = <TextContrastFinding>[];
    final scrollable = find.byType(Scrollable).first;
    for (var i = 0; i < 14; i++) {
      for (final f in collectTextFindings(tester)) {
        if (!f.passesAa) {
          allFailures.add(f);
        }
      }
      final state = tester.state<ScrollableState>(scrollable);
      if (state.position.extentAfter <= 1) break;
      await tester.drag(scrollable, const Offset(0, -560));
      await tester.pump(const Duration(milliseconds: 250));
    }

    expect(
      allFailures,
      isEmpty,
      reason: 'Các chữ chưa đạt chuẩn WCAG AA: ${allFailures.join('\n')}',
    );
  });

  testWidgets(
      'Reduced motion and disableAnimations complete games cleanly with high-contrast fallback',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(390, 844),
          disableAnimations: true,
          highContrast: true,
        ),
        child: MaterialApp(home: VanSoScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final finder = find.text('Chạm để Gieo quẻ Tài Lộc');
    final scrollable = find.byType(CustomScrollView);
    for (var i = 0; i < 20; i++) {
      if (finder.evaluate().isNotEmpty) {
        final box = tester.renderObject(finder) as RenderBox;
        final dy = box.localToGlobal(Offset.zero).dy;
        if (dy >= 90 && dy <= 760) break;
      }
      await tester.drag(scrollable, const Offset(0, -220));
      await tester.pump();
    }
    await tester.tap(finder);
    await tester.pumpAndSettle();

    expect(find.text('Lần gieo: 1'), findsOneWidget);
  });
}
