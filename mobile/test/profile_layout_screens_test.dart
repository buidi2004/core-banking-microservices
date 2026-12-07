import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/digital_signature_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/identity_document_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/kyc_level_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/user_profile_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/transfer_result_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';

import 'support/contrast_audit.dart';

class _MockLayoutAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final p = options.path;
    if (p.contains('users/me')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {
            'id': '0923158725',
            'fullName': 'BUI VAN DI',
            'phoneNumber': '0923158725',
            'email': 'buivandi@senbank.vn',
            'dob': '1998-04-12',
            'createdAt': '2026-01-01T00:00:00Z',
            'loyaltyPoints': 0,
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (p.contains('kyc/status')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {
            'verificationStatus': 'APPROVED',
            'currentKycTier': 'VERIFIED',
            'ocrExtractedData': {
              'fullName': 'BUI VAN DI',
              'documentNumber': '038098001234',
              'dateOfBirth': '12/04/1998',
              'gender': 'Nam',
              'expiryDate': '12/04/2038',
              'placeOfResidence': 'TP. Hồ Chí Minh',
            },
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    if (p.contains('wallets/me')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {
            'id': 'w-1',
            'balance': 12500000,
            'dailyLimit': 100000000,
            'dailySpent': 1500000,
            'ecomDailyLimit': 50000000,
            'atmDailyLimit': 30000000,
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      '{"success":true,"data":{}}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  late HttpClientAdapter previousAdapter;

  setUp(() {
    ProfileRemoteDataSource.invalidateCache();
    previousAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _MockLayoutAdapter();
  });

  tearDown(() {
    ProfileRemoteDataSource.invalidateCache();
    DioClient.sharedDio.httpClientAdapter = previousAdapter;
  });

  Future<void> verifyScreenAcrossViewports(
    WidgetTester tester,
    Widget Function() buildScreen, {
    required String screenName,
    bool isProfileKitScreen = true,
    required void Function() verifyLoadedContent,
  }) async {
    final configs = [
      (size: const Size(360, 780), textScale: 1.0, label: '360x780 @1.0x'),
      (size: const Size(390, 844), textScale: 1.0, label: '390x844 @1.0x'),
      (size: const Size(390, 844), textScale: 1.25, label: '390x844 @1.25x'),
    ];

    for (final cfg in configs) {
      tester.view.physicalSize = cfg.size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(cfg.textScale),
            ),
            child: child!,
          ),
          home: ColoredBox(
            color: kAppBackgroundLight,
            child: buildScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(tester.takeException(), isNull,
          reason: '$screenName bị lỗi layout/exception ở ${cfg.label}');

      if (isProfileKitScreen) {
        expect(find.byType(ProfileHomeIconButton), findsOneWidget);
        expect(find.byType(ProfileHeroOverlapCard), findsOneWidget,
            reason: '$screenName phải hiển thị Hero Card ở ${cfg.label}');
        expect(find.byType(ProfileStatusMiniTile), findsNWidgets(2),
            reason: '$screenName phải hiển thị 2 mini-card ở ${cfg.label}');
        expect(find.byType(ProfileHighlightActionBox), findsOneWidget,
            reason: '$screenName phải hiển thị khung CTA nội bộ ở ${cfg.label}');
        expect(find.byType(ProfileActionMenuCard), findsAtLeastNWidgets(1),
            reason: '$screenName phải hiển thị khối menu ở ${cfg.label}');
      }

      verifyLoadedContent();

      final textFindings = collectTextFindings(tester);
      final iconFindings = collectIconFindings(tester);
      expect(countReversed(textFindings), 0,
          reason: '$screenName không được có chữ bị phản quan ở ${cfg.label}');
      expect(countIconReversed(iconFindings), 0,
          reason: '$screenName không được có icon bị phản quan ở ${cfg.label}');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    }

    tester.view.reset();
  }

  group('Kiểm tra bố cục 4 màn Hồ sơ & Màn Kết quả trên nhiều kích thước', () {
    testWidgets('1. UserProfileScreen (Hồ sơ người dùng)', (tester) async {
      await verifyScreenAcrossViewports(
        tester,
        () => const UserProfileScreen(),
        screenName: 'UserProfileScreen',
        verifyLoadedContent: () {
          expect(find.text('Hồ sơ người dùng'), findsOneWidget);
          expect(find.text('BUI VAN DI'), findsOneWidget);
          expect(find.text('Đang được bảo vệ'), findsOneWidget);
          expect(find.text('Gói hội viên Sen'), findsOneWidget);
          expect(find.text('ĐIỂM LOYALTY'), findsOneWidget);
          expect(find.text('Đổi quà'), findsOneWidget);
          expect(find.text('Mức định danh'), findsOneWidget);
          expect(find.text('Chữ ký số'), findsOneWidget);
          expect(find.text('Giấy tờ tùy thân'), findsOneWidget);
          expect(find.text('Email'), findsOneWidget);
          expect(find.text('Đổi mật khẩu'), findsOneWidget);
        },
      );
    });

    testWidgets('2. KycLevelScreen (Mức định danh)', (tester) async {
      await verifyScreenAcrossViewports(
        tester,
        () => const KycLevelScreen(),
        screenName: 'KycLevelScreen',
        verifyLoadedContent: () {
          expect(find.text('Mức định danh'), findsOneWidget);
          expect(find.text('ĐỊNH DANH CẤP ĐỘ 2'), findsOneWidget);
          expect(find.text('HẠN MỨC NGÀY HIỆN TẠI'), findsOneWidget);
          expect(find.text('Điều chỉnh'), findsOneWidget);
        },
      );
    });

    testWidgets('3. DigitalSignatureScreen (Chữ ký số)', (tester) async {
      await verifyScreenAcrossViewports(
        tester,
        () => const DigitalSignatureScreen(),
        screenName: 'DigitalSignatureScreen',
        verifyLoadedContent: () {
          expect(find.text('Chữ ký số'), findsOneWidget);
          expect(find.text('MÃ SMART OTP (TOTP)'), findsOneWidget);
          expect(find.textContaining('Mã tự động đổi sau'), findsOneWidget);
        },
      );
    });

    testWidgets('4. IdentityDocumentScreen (Giấy tờ tùy thân)', (tester) async {
      await verifyScreenAcrossViewports(
        tester,
        () => const IdentityDocumentScreen(),
        screenName: 'IdentityDocumentScreen',
        verifyLoadedContent: () {
          expect(find.text('Giấy tờ tùy thân'), findsOneWidget);
          expect(find.text('ĐỐI SOÁT CHIP NFC & QĐ 2345'), findsOneWidget);
          expect(find.text('Quét NFC'), findsOneWidget);
        },
      );
    });

    testWidgets('5. TransferResultScreen (Màn kết quả giao dịch)',
        (tester) async {
      await verifyScreenAcrossViewports(
        tester,
        () => const TransferResultScreen(
          recipient: 'BUI VAN DI',
          phoneNumber: 'VQRQAHSJL2786',
          amount: 500000,
          note: 'BUI THI THUY TIEN chuyen tien',
          transactionId: '17412760826',
        ),
        screenName: 'TransferResultScreen',
        isProfileKitScreen: false,
        verifyLoadedContent: () {
          expect(find.text('Giao dịch thành công!'), findsOneWidget);
          expect(find.text('VND'), findsOneWidget);
          expect(find.text('Tài khoản nhận'), findsOneWidget);
          expect(find.text('Tên người nhận'), findsOneWidget);
          expect(find.text('Ngân hàng nhận'), findsOneWidget);
          expect(find.text('Nội dung'), findsOneWidget);
          expect(find.text('Phí chuyển tiền'), findsOneWidget);
          expect(find.text('Hình thức chuyển'), findsOneWidget);
          expect(find.text('Mã giao dịch'), findsOneWidget);
          expect(find.text('Lưu mẫu chuyển tiền'), findsOneWidget);
          expect(find.text('Thực hiện giao dịch mới'), findsOneWidget);
          expect(find.byIcon(LucideIcons.house), findsOneWidget);
          expect(find.byIcon(LucideIcons.check), findsOneWidget);
        },
      );
    });
  });
}
