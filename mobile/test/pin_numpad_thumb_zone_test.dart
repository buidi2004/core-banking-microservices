import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/screens/auth/otp_verification_screen.dart';
import 'package:sen_hong_bank/presentation/screens/auth/set_pin_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/bill_payment_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/phone_topup_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/confirm_transfer_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/pin_auth_bottom_sheet.dart';
import 'package:sen_hong_bank/presentation/widgets/sticky_bottom_dock.dart';

class _FakeHttpAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final payload = path.contains('wallets/me')
        ? {'balance': 12580000.0, 'overdraftLimit': 0.0, 'walletId': 'w1'}
        : path.contains('fees/estimate')
            ? {'fee': 0.0}
            : <String, dynamic>{};
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': payload}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  late HttpClientAdapter prevAdapter;

  setUp(() {
    prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _FakeHttpAdapter();
  });

  tearDown(() {
    DioClient.sharedDio.httpClientAdapter = prevAdapter;
  });

  Widget wrapScreen(Widget child, {Size size = const Size(412, 915)}) {
    return MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: true),
      child: MaterialApp(
        theme: AppTheme.buildLightTheme(SenThemeTokens.classicSapphire),
        home: child,
      ),
    );
  }

  testWidgets('ConfirmTransferScreen mở bottom sheet PIN trượt từ dưới lên ở vùng ngón cái',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      wrapScreen(
        const ConfirmTransferScreen(
          recipient: 'NGUYEN VAN A',
          phoneNumber: '0901234567',
          walletId: 'wallet-a',
          amount: 50000,
          note: 'Chuyen tien',
        ),
      ),
    );
    await tester.pump();

    final pinBtn = find.text('Xác nhận & Ký mã PIN');
    await tester.ensureVisible(pinBtn);
    await tester.tap(pinBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final sheetFinder = find.byType(PinAuthBottomSheet);
    final numpadFinder = find.byType(CustomPinNumpad);
    final dotsFinder = find.byType(PinDotsIndicator);

    expect(sheetFinder, findsOneWidget);
    expect(numpadFinder, findsOneWidget);
    expect(dotsFinder, findsOneWidget);

    final sheetRect = tester.getRect(sheetFinder);
    final numpadRect = tester.getRect(numpadFinder);
    final dotsRect = tester.getRect(dotsFinder);

    // Bottom sheet phủ từ dưới lên (hở nền phía trên), chấm PIN ở trên, bàn phím neo sát đáy
    expect(sheetRect.top, greaterThan(120));
    expect(dotsRect.bottom, lessThan(numpadRect.top));
    expect(numpadRect.top, greaterThan(915 * 0.48));
    expect(numpadRect.bottom, greaterThan(915 * 0.85));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('Các màn hình PIN/OTP toàn trang neo StickyBottomDock không tràn trên màn 360x640',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final screen in const [
      SetPinScreen(),
      OtpVerificationScreen(phone: '0901234567'),
      BillPaymentConfirmScreen(
        billId: 'B1',
        amount: 100000,
        provider: 'EVN',
        customerCode: 'PE01',
      ),
      PhoneTopupConfirmScreen(
        phoneNumber: '0901234567',
        amount: 100000,
        telco: 'Viettel',
      ),
    ]) {
      await tester.pumpWidget(
        wrapScreen(screen, size: const Size(360, 640)),
      );
      await tester.pump();

      expect(find.byType(StickyBottomDock), findsOneWidget);
      expect(find.byType(CustomPinNumpad), findsOneWidget);
      expect(find.byType(PinDotsIndicator), findsOneWidget);

      final numpadRect = tester.getRect(find.byType(CustomPinNumpad));
      expect(numpadRect.top, greaterThan(640 * 0.42));
      expect(tester.takeException(), isNull);
    }
  });
}
