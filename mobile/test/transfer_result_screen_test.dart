import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/transfer_result_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'TransferResultScreen dùng bố cục dark emerald, icon Lucide chuẩn và toggle lưu mẫu',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: TransferResultScreen(
          recipient: 'BOB TRAN',
          phoneNumber: '0909876543',
          amount: 500000,
          note: 'Chuyen tien',
          transactionId: '7a07d380-a27f-4613-9001',
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Giao dịch thành công!'), findsOneWidget);
    expect(find.text('VND'), findsOneWidget);
    expect(find.text('Lưu mẫu chuyển tiền'), findsOneWidget);
    expect(find.text('Thực hiện giao dịch mới'), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsOneWidget);

    expect(find.byIcon(LucideIcons.house), findsOneWidget);
    expect(find.byIcon(LucideIcons.landmark), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(find.byIcon(LucideIcons.copy), findsNWidgets(2));
    expect(find.byIcon(LucideIcons.eye), findsOneWidget);
    expect(find.byIcon(LucideIcons.calendarPlus), findsOneWidget);
    expect(find.byIcon(LucideIcons.download), findsOneWidget);
    expect(find.byIcon(LucideIcons.share2), findsOneWidget);
    expect(find.byIcon(LucideIcons.clock), findsOneWidget);

    await tester.ensureVisible(find.byIcon(LucideIcons.eye));
    await tester.pump();
    await tester.tap(find.byIcon(LucideIcons.eye));
    await tester.pump();
    expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
    expect(find.text('******** đ'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
  });
}
