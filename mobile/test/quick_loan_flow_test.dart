import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_transaction_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/screens/bills/loan_schedule_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/quick_loan_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';

class _StubLoanAdapter implements HttpClientAdapter {
  _StubLoanAdapter(this.handler);
  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Map<String, dynamic> body, [int status = 200]) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  test('verifyPin ném lỗi rõ ràng nếu server không trả pinToken', () async {
    final dio = Dio(BaseOptions(baseUrl: ApiConstants.baseUrl));
    dio.httpClientAdapter = _StubLoanAdapter((_) => _json({
          'success': true,
          'data': '',
        }));

    final ds = WalletTransactionRemoteDataSource(dio: dio);
    await expectLater(ds.verifyPin('123456'), throwsException);
  });

  testWidgets('QuickLoanScreen xác thực PIN qua verifyPin và gửi pinToken tới /loans/apply thành công',
      (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final origAdapter = DioClient.sharedDio.httpClientAdapter;
    addTearDown(() => DioClient.sharedDio.httpClientAdapter = origAdapter);

    String? appliedPinToken;
    String? verifiedPinInput;
    DioClient.sharedDio.httpClientAdapter = _StubLoanAdapter((options) {
      if (options.path.contains('/loans/products')) {
        return _json({
          'success': true,
          'data': [
            {
              'productType': 'VAY_TIEU_DUNG_NHANH',
              'productName': 'Vay Tiêu Dùng Sen Hồng',
              'minAmount': 5000000,
              'maxAmount': 50000000,
              'annualRate': 14.4,
              'availableTerms': [3, 6, 12, 24],
            }
          ],
        });
      }
      if (options.path.endsWith('/loans') && options.method == 'GET') {
        return _json({'success': true, 'data': []});
      }
      if (options.path.contains('/wallets/me')) {
        return _json({
          'success': true,
          'data': {
            'walletId': 'w-loan-test-1',
            'userId': 'u-loan-test-1',
            'balance': 5000000,
            'currency': 'VND',
            'status': 'ACTIVE',
          },
        });
      }
      if (options.path.contains('/users/pin/verify')) {
        final reqMap = Map<String, dynamic>.from(options.data as Map);
        verifiedPinInput = reqMap['pin']?.toString();
        return _json({
          'success': true,
          'data': 'hs512-pin-token-ok',
          'message': 'Xác thực mã PIN thành công',
        });
      }
      if (options.path.contains('/loans/apply')) {
        final reqMap = Map<String, dynamic>.from(options.data as Map);
        appliedPinToken = reqMap['pinToken']?.toString();
        return _json({
          'success': true,
          'data': {
            'id': 'loan-123',
            'contractNumber': 'LN-TEST-001',
            'status': 'PENDING_APPROVAL',
            'principalAmount': 15000000,
          },
        });
      }
      return _json({'success': false, 'message': 'Not found'}, 404);
    });

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(home: QuickLoanScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final submitBtn = find.text('Nộp hồ sơ vay ngay');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    // Modal ký số chỉ hiển thị đúng 1 bàn phím PIN với 1 hàng chấm PIN (không lặp đôi)
    expect(find.text('Ký Số Hợp Đồng Tín Dụng'), findsOneWidget);
    expect(find.byType(CustomPinNumpad), findsOneWidget);

    for (final digit in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.descendant(
        of: find.byType(CustomPinNumpad),
        matching: find.text(digit),
      ));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(verifiedPinInput, equals('123456'));
    expect(appliedPinToken, equals('hs512-pin-token-ok'));
    expect(find.text('Nộp Hồ Sơ Thành Công!'), findsOneWidget);
    expect(find.textContaining('LN-TEST-001'), findsOneWidget);
  });

  testWidgets('LoanScheduleScreen hiển thị đúng hồ sơ PENDING_APPROVAL có lịch rỗng mà không crash',
      (tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final origAdapter = DioClient.sharedDio.httpClientAdapter;
    addTearDown(() => DioClient.sharedDio.httpClientAdapter = origAdapter);

    DioClient.sharedDio.httpClientAdapter = _StubLoanAdapter((options) {
      if (options.path.contains('/loans/loan-pending-1/schedule')) {
        return _json({
          'success': true,
          'data': {
            'contractNumber': 'LN-PENDING-999',
            'principalAmount': 20000000,
            'termMonths': 12,
            'schedule': [],
          },
        });
      }
      return _json({'success': false}, 404);
    });

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(
          home: LoanScheduleScreen(
            loanData: {
              'id': 'loan-pending-1',
              'contractNumber': 'LN-PENDING-999',
              'productType': 'VAY_TIEU_DUNG_NHANH',
              'productName': 'Vay Tiêu Dùng Sen Hồng',
              'principalAmount': 20000000,
              'remainingPrincipal': 20000000,
              'annualInterestRate': 14.4,
              'termMonths': 12,
              'totalInterest': 1560000,
              'status': 'PENDING_APPROVAL',
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('LN-PENDING-999'), findsOneWidget);
    expect(find.text('CHỜ DUYỆT'), findsOneWidget);
    expect(find.text('Thanh toán Kỳ 3 (2.620.000 đ)'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
