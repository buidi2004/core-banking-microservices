import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';

void main() {
  testWidgets('AppAlerts renders warning toast with X button and dismisses on tap',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () {
                  AppAlerts.showWarning(
                    context,
                    'Số dư ví không đủ để thực hiện giao dịch',
                    title: 'Cảnh báo số dư',
                    actionLabel: 'Nạp tiền',
                    onAction: () {},
                  );
                },
                child: const Text('Show Toast'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show Toast'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Cảnh báo số dư'), findsOneWidget);
    expect(
        find.text('Số dư ví không đủ để thực hiện giao dịch'), findsOneWidget);
    expect(find.text('Nạp tiền'), findsOneWidget);

    final closeBtn = find.byIcon(CupertinoIcons.xmark);
    expect(closeBtn, findsOneWidget);
    await tester.tap(closeBtn);
    await tester.pumpAndSettle();

    expect(find.text('Cảnh báo số dư'), findsNothing);
  });

  testWidgets(
      'InlineWarningBanner renders compactly, triggers action, and dismisses via X button',
      (tester) async {
    bool actionTriggered = false;
    bool closeTriggered = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InlineWarningBanner(
            title: 'Lưu ý bảo mật',
            message: 'Không chia sẻ mã PIN cho bất kỳ ai',
            actionLabel: 'Nạp tiền ngay',
            onAction: () => actionTriggered = true,
            onClose: () => closeTriggered = true,
          ),
        ),
      ),
    );

    expect(find.text('Lưu ý bảo mật'), findsOneWidget);
    expect(find.text('Không chia sẻ mã PIN cho bất kỳ ai'), findsOneWidget);
    expect(find.text('Nạp tiền ngay'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);

    await tester.tap(find.text('Nạp tiền ngay'));
    expect(actionTriggered, isTrue);

    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();

    expect(closeTriggered, isTrue);
    expect(find.text('Lưu ý bảo mật'), findsNothing);
  });

  testWidgets('InlineWarningBanner hides X button when dismissible is false',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: InlineWarningBanner(
            message: 'Thông báo cố định',
            dismissible: false,
          ),
        ),
      ),
    );

    expect(find.text('Thông báo cố định'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsNothing);
  });

  testWidgets('AppAlerts.showSecurityConfirmDialog displays, confirms, and closes via X',
      (tester) async {
    bool? confirmed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () async {
                  confirmed = await AppAlerts.showSecurityConfirmDialog(
                    context,
                    title: 'Xác nhận chuyển khoản',
                    message: 'Quý khách có chắc chắn muốn chuyển tiền không?',
                    subMessage: 'Giao dịch không thể hoàn tác sau khi gửi đi.',
                    confirmText: 'Đồng ý',
                  );
                },
                child: const Text('Show Dialog'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show Dialog'));
    await tester.pumpAndSettle();

    expect(find.text('Xác nhận chuyển khoản'), findsOneWidget);
    expect(find.text('Quý khách có chắc chắn muốn chuyển tiền không?'),
        findsOneWidget);
    expect(find.text('Giao dịch không thể hoàn tác sau khi gửi đi.'),
        findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);

    await tester.tap(find.text('Đồng ý'));
    await tester.pumpAndSettle();
    expect(confirmed, isTrue);

    await tester.tap(find.text('Show Dialog'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(confirmed, isFalse);
  });

  testWidgets('showFeatureUnavailable closes via X button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () => showFeatureUnavailable(
                  context,
                  feature: 'Test',
                  reason: 'Đang bảo trì',
                ),
                child: const Text('Open'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Đang bảo trì'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.xmark));
    await tester.pumpAndSettle();
    expect(find.text('Đang bảo trì'), findsNothing);
  });

  testWidgets('AppTheme.lightTheme gives raw SnackBar floating behavior and close icon',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đã sao chép')),
                );
              },
              child: const Text('Trigger'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Đã sao chép'), findsOneWidget);
    final closeIcon = find.byIcon(Icons.close);
    expect(closeIcon, findsOneWidget);

    await tester.tap(closeIcon);
    await tester.pumpAndSettle();
    expect(find.text('Đã sao chép'), findsNothing);
  });

  group('extractErrorMessage unit tests', () {
    test('translates insufficient balance error', () {
      final msg = extractErrorMessage('Exception: INSUFFICIENT_BALANCE');
      expect(msg, contains('Số dư khả dụng trong ví không đủ'));
    });

    test('translates limit exceeded error', () {
      final msg = extractErrorMessage('Exception: LIMIT_EXCEEDED');
      expect(msg, contains('vượt quá hạn mức'));
    });

    test('translates invalid pin error', () {
      final msg = extractErrorMessage('Exception: INVALID_PIN');
      expect(msg, contains('Mã PIN giao dịch không chính xác'));
    });

    test('translates account locked error', () {
      final msg =
          extractErrorMessage('Exception: User account temporarily locked');
      expect(msg, contains('khóa 15 phút'));
    });

    test('translates expired otp error', () {
      final msg = extractErrorMessage('Exception: Mã OTP đã hết hạn');
      expect(msg, contains('Mã OTP đã hết thời hạn hiệu lực'));
    });

    test('translates network socket error', () {
      final msg = extractErrorMessage('SocketException: Failed host lookup');
      expect(msg, contains('Không có kết nối mạng'));
    });

    test('translates self transfer error', () {
      final msg = extractErrorMessage('CANNOT_TRANSFER_TO_SELF');
      expect(msg, contains('Không thể thực hiện chuyển tiền cho chính tài khoản'));
    });
  });
}
