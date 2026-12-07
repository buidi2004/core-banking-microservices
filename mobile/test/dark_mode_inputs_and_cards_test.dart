import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/cards/lucky_account_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/digital_signature_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/identity_document_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/kyc_level_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/user_profile_screen.dart';
import 'package:sen_hong_bank/presentation/screens/support/help_center_screen.dart';
import 'package:sen_hong_bank/presentation/screens/support/live_chat_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/choose_recipient_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/enter_amount_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/contrast_audit.dart';

class _MockDarkModeAdapter implements HttpClientAdapter {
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
            'loyaltyPoints': 120,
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

  late HttpClientAdapter previousAdapter;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ProfileRemoteDataSource.invalidateCache();
    previousAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _MockDarkModeAdapter();
  });

  tearDown(() {
    ProfileRemoteDataSource.invalidateCache();
    DioClient.sharedDio.httpClientAdapter = previousAdapter;
  });

  Widget wrapDark(Widget child) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      home: ColoredBox(
        color: const Color(0xFF100304),
        child: child,
      ),
    );
  }

  InputDecoration effectiveDecorationOf(WidgetTester tester, Finder finder) {
    final tf = tester.widget<TextField>(finder);
    final ctx = tester.element(finder);
    final theme = Theme.of(ctx).inputDecorationTheme;
    return (tf.decoration ?? const InputDecoration()).applyDefaults(theme);
  }

  group('Chế độ Tối · Kiểm tra InputDecoration & Thẻ card', () {
    test('AppTheme.darkTheme không ép filled=true hay enabled/focused outline',
        () {
      final inputTheme = AppTheme.darkTheme.inputDecorationTheme;
      expect(inputTheme.filled, isFalse);
      expect(inputTheme.enabledBorder, isNull);
      expect(inputTheme.focusedBorder, isNull);
    });

    testWidgets('LoginScreen dùng nền trong suốt cho ô SĐT và Mật khẩu',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(wrapDark(const LoginScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(tester.takeException(), isNull);

      final textFields = find.byType(TextField);
      expect(textFields, findsNWidgets(2));

      for (var i = 0; i < 2; i++) {
        final effective = effectiveDecorationOf(tester, textFields.at(i));
        expect(effective.filled, isNot(true),
            reason: 'Login TextField #$i không được tô nền đen vuông trong dark mode');
        expect(effective.fillColor, Colors.transparent);
        expect(effective.enabledBorder, isA<UnderlineInputBorder>());
        expect(effective.focusedBorder, isA<UnderlineInputBorder>());
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      tester.view.reset();
    });

    testWidgets(
        'ChooseRecipientScreen, EnterAmountScreen & LiveChatScreen giữ input không viền/không nền đục trong dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      // 1. ChooseRecipientScreen
      await tester.pumpWidget(wrapDark(const ChooseRecipientScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
      final recipientField = find.byType(TextField).first;
      final recipientDeco = effectiveDecorationOf(tester, recipientField);
      expect(recipientDeco.filled, isNot(true));
      expect(recipientDeco.fillColor, Colors.transparent);
      expect(recipientDeco.enabledBorder, InputBorder.none);
      expect(recipientDeco.focusedBorder, InputBorder.none);

      // 2. EnterAmountScreen
      await tester.pumpWidget(wrapDark(const EnterAmountScreen(
        recipient: 'NGUYEN VAN A',
        phoneNumber: '0901234567',
        walletId: 'wallet-1',
      )));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
      final amountField = find.byType(TextField).first;
      final amountDeco = effectiveDecorationOf(tester, amountField);
      expect(amountDeco.filled, isNot(true));
      expect(amountDeco.fillColor, Colors.transparent);
      expect(amountDeco.enabledBorder, InputBorder.none);
      expect(amountDeco.focusedBorder, InputBorder.none);

      // 3. LiveChatScreen
      await tester.pumpWidget(wrapDark(const LiveChatScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
      final chatField = find.byType(TextField).first;
      final chatDeco = effectiveDecorationOf(tester, chatField);
      expect(chatDeco.filled, isNot(true));
      expect(chatDeco.fillColor, Colors.transparent);
      expect(chatDeco.enabledBorder, InputBorder.none);
      expect(chatDeco.focusedBorder, InputBorder.none);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      tester.view.reset();
    });

    testWidgets(
        'Ô tìm kiếm nền sáng (LuckyAccount, HelpCenter) giữ chữ tối trong dark mode',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(wrapDark(const LuckyAccountScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);
      final luckyTf = tester.widget<TextField>(find.byType(TextField).first);
      expect(luckyTf.style?.color, const Color(0xFF0F172A));

      await tester.pumpWidget(wrapDark(const HelpCenterScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byType(TextField),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      final faqFinder = find.byType(TextField).first;
      final faqTf = tester.widget<TextField>(faqFinder);
      expect(faqTf.style?.color, AppColors.textPrimaryLight);
      final faqDeco = effectiveDecorationOf(tester, faqFinder);
      expect(faqDeco.hintStyle?.color, AppColors.textMutedLight);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      tester.view.reset();
    });

    testWidgets('4 màn Hồ sơ & eKYC thích ứng tối (ProfileLayoutKit) & đủ tương phản',
        (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;

      final screens = <(String, Widget Function())>[
        ('UserProfileScreen', () => const UserProfileScreen()),
        ('KycLevelScreen', () => const KycLevelScreen()),
        ('DigitalSignatureScreen', () => const DigitalSignatureScreen()),
        ('IdentityDocumentScreen', () => const IdentityDocumentScreen()),
      ];

      for (final (name, builder) in screens) {
        await tester.pumpWidget(wrapDark(builder()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));

        expect(tester.takeException(), isNull,
            reason: '$name không được lỗi trong dark mode');

        final homeBtn = tester
            .widget<ProfileHomeIconButton>(find.byType(ProfileHomeIconButton));
        final homeIcon = tester.widget<Icon>(find.descendant(
          of: find.byWidget(homeBtn),
          matching: find.byType(Icon),
        ));
        expect(homeIcon.color, SenThemeTokens.darkCrimsonAura.pageTextPrimary,
            reason: '$name Home icon phải đổi sang màu sáng trong dark mode');

        final surfaceBox = tester.widget<DecoratedBox>(find
            .descendant(
              of: find.byType(ProfileSurfaceCard).first,
              matching: find.byType(DecoratedBox),
            )
            .first);
        final decoration = surfaceBox.decoration as BoxDecoration;
        expect(decoration.color, SenThemeTokens.darkCrimsonAura.cardSurface,
            reason: '$name ProfileSurfaceCard phải dùng cardSurface tối');

        final textFindings = collectTextFindings(tester);
        final iconFindings = collectIconFindings(tester);
        expect(countReversed(textFindings), 0,
            reason: '$name không được có chữ bị phản quan trong dark mode');
        expect(countIconReversed(iconFindings), 0,
            reason: '$name không được có icon bị phản quan trong dark mode');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
      }

      tester.view.reset();
    });
  });
}
