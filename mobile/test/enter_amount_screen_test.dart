import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/enter_amount_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'EnterAmountScreen dùng icon ngân hàng Lucide chuẩn và nền kính sáng tiết chế màu sắc',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: EnterAmountScreen(
          recipient: 'BOB TRAN',
          phoneNumber: '0909876543',
          walletId: 'wallet-bob',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    // Các icon chuẩn ngân hàng Lucide xuất hiện đầy đủ
    expect(find.byIcon(LucideIcons.userCheck), findsOneWidget);
    expect(find.byIcon(LucideIcons.badgeCheck), findsOneWidget);
    expect(find.byIcon(LucideIcons.mail), findsOneWidget);
    expect(find.byIcon(LucideIcons.banknote), findsOneWidget);
    expect(find.byIcon(LucideIcons.gift), findsOneWidget);
    expect(find.byIcon(LucideIcons.heart), findsOneWidget);
    expect(find.byIcon(LucideIcons.gauge), findsOneWidget);
    expect(find.byIcon(LucideIcons.fileText), findsOneWidget);
    expect(find.byIcon(LucideIcons.bookmark), findsOneWidget);
    expect(find.byIcon(LucideIcons.shieldCheck), findsOneWidget);

    // Chạm chip +50.000 cập nhật số tiền
    await tester.tap(find.text('+50.000'));
    await tester.pump();
    expect(find.text(CurrencyFormatter.formatVND(50000)), findsOneWidget);

    // Chọn thiệp Sinh Nhật tự động cập nhật lời nhắn mặc định
    await tester.tap(find.text('Sinh Nhật'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.text('Chuc mung sinh nhat! Tuoi moi van su nhu y'),
      findsOneWidget,
    );

    // Chờ hết timer Dio (nếu có) trước khi teardown
    await tester.pump(const Duration(seconds: 2));
  });
}
