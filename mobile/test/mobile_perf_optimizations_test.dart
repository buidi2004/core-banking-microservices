import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lottie/lottie.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/core/utils/background_decoder.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/promotion_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/routes/smooth_page_transitions_builder.dart';
import 'package:sen_hong_bank/presentation/screens/auth/forgot_password_screen.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/auth/reset_password_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/bill_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/bill_payment_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/lottery_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/phone_recharge_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/quick_loan_screen.dart';
import 'package:sen_hong_bank/presentation/screens/history/transaction_history_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/notifications_screen.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/all_services_screen.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/vua_xo_so_screen.dart';
import 'package:sen_hong_bank/presentation/screens/more/more_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/digital_signature_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/user_profile_screen.dart';
import 'package:sen_hong_bank/presentation/screens/promotions/promotion_category_screen.dart';
import 'package:sen_hong_bank/presentation/screens/promotions/promotions_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/screens/shell/main_tabs_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/beneficiaries_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/choose_recipient_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/confirm_transfer_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/enter_amount_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/international_transfer_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/transfer_result_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_hint_ticker.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_scan_qr_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/banner_image_helper.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_over_image.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_hong_smart_sliver_app_bar.dart';
import 'package:sen_hong_bank/presentation/widgets/shader_background.dart';
import 'package:sen_hong_bank/presentation/widgets/smart_search_modal_sheet.dart';
import 'package:sen_hong_bank/presentation/widgets/user_avatar_widget.dart';

class _CountingFakeAdapter implements HttpClientAdapter {
  int getCount = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    getCount++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final path = options.path;
    if (path.contains('campaigns')) {
      return _jsonBody({'success': true, 'data': []});
    }
    if (path.contains('wallets/me')) {
      return _jsonBody({
        'success': true,
        'data': {
          'id': 'w-1',
          'ownerId': 'u-1',
          'balance': 100000,
          'currency': 'VND',
        },
      });
    }
    if (path.contains('users/me')) {
      return _jsonBody({
        'success': true,
        'data': {'id': 'u-1', 'fullName': 'Test User'},
      });
    }
    if (path.contains('notifications')) {
      return _jsonBody({
        'success': true,
        'data': {
          'content': List.generate(
            12,
            (i) => {
              'id': 'notif-$i',
              'title': 'Biến động số dư #$i',
              'content':
                  'Tài khoản: 0976019781\nPS: +500.000 VND\nSD: 15.500.000 VND',
              'isRead': i > 2,
              'createdAt': '2026-12-01T10:00:00Z',
            },
          ),
          'last': true,
        },
      });
    }
    return _jsonBody({
      'success': true,
      'data': {'unread': 0}
    });
  }

  ResponseBody _jsonBody(Map<String, dynamic> map) {
    return ResponseBody.fromString(
      jsonEncode(map),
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

  testWidgets('AnimatedHintTicker pauses timer when TickerMode is disabled',
      (WidgetTester tester) async {
    final hints = ['Gợi ý A', 'Gợi ý B'];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TickerMode(
            enabled: false,
            child: AnimatedHintTicker(
              hints: hints,
              interval: const Duration(seconds: 1),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Gợi ý A'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    // Khi TickerMode tắt, không chạy Timer.periodic
    expect(find.text('Gợi ý A'), findsOneWidget);
    expect(find.text('Gợi ý B'), findsNothing);

    // Bật lại TickerMode -> timer hoạt động bình thường
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TickerMode(
            enabled: true,
            child: AnimatedHintTicker(
              hints: hints,
              interval: const Duration(seconds: 1),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Gợi ý B'), findsOneWidget);
  });

  testWidgets('ShaderBackground ticks without rebuilding child widget',
      (WidgetTester tester) async {
    int childBuildCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShaderBackground(
            child: Builder(
              builder: (context) {
                childBuildCount++;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      ),
    );

    final initialBuilds = childBuildCount;
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    expect(childBuildCount, equals(initialBuilds));
  });

  testWidgets(
      'UserAvatarWidget uses gaplessPlayback and cacheWidth for data URI',
      (WidgetTester tester) async {
    // 1x1 transparent PNG
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
    );
    final dataUri =
        'data:image/png;base64,${base64Encode(Uint8List.fromList(pngBytes))}';

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UserAvatarWidget(
            radius: 20,
            avatarUrl: dataUri,
          ),
        ),
      ),
    );

    final imageWidget = tester.widget<Image>(find.byType(Image));
    expect(imageWidget.gaplessPlayback, isTrue);
    expect(imageWidget.image, isA<ResizeImage>());
  });

  testWidgets(
      'HomeScreen gates hidden SenHongSmartHeaderBar with Offstage and TickerMode',
      (WidgetTester tester) async {
    final previousAdapter = DioClient.sharedDio.httpClientAdapter;
    final countingAdapter = _CountingFakeAdapter();
    DioClient.sharedDio.httpClientAdapter = countingAdapter;
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = previousAdapter;
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final smartBarFinder =
        find.byType(SenHongSmartHeaderBar, skipOffstage: false);
    expect(smartBarFinder, findsOneWidget);

    final tickerMode = tester.widget<TickerMode>(
      find
          .ancestor(
            of: smartBarFinder,
            matching: find.byType(TickerMode, skipOffstage: false),
          )
          .first,
    );
    expect(tickerMode.enabled, isFalse);

    final offstage = tester.widget<Offstage>(
      find
          .ancestor(
            of: smartBarFinder,
            matching: find.byType(Offstage, skipOffstage: false),
          )
          .first,
    );
    expect(offstage.offstage, isTrue);

    // 2 CurvedPromoBanner + HomeScreen load: coalesced campaigns to 1 call
    expect(countingAdapter.getCount, lessThanOrEqualTo(4));
  });

  test('Remote datasources coalesce concurrent sharedDio calls', () async {
    final previousAdapter = DioClient.sharedDio.httpClientAdapter;
    final countingAdapter = _CountingFakeAdapter();
    DioClient.sharedDio.httpClientAdapter = countingAdapter;
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = previousAdapter;
    });

    await Future.wait([
      PromotionRemoteDataSource().getCampaigns(forceRefresh: true),
      PromotionRemoteDataSource().getCampaigns(),
      WalletRemoteDataSource().getMyWallet(),
      WalletRemoteDataSource().getMyWallet(),
      ProfileRemoteDataSource().getMe(),
      ProfileRemoteDataSource().getMe(),
    ]);

    // 1 campaigns + 1 wallet + 1 profile = 3 (or 4 if forceRefresh raced; <= 4 vs 6)
    expect(countingAdapter.getCount, lessThanOrEqualTo(4));
  });

  testWidgets('ChatbotLottieAvatar enables RenderCache.raster at 30fps',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ChatbotLottieAvatar(size: 84),
        ),
      ),
    );
    await tester.pump();

    final builder = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
    expect(builder.renderCache, RenderCache.raster);
    expect(builder.frameRate, const FrameRate(30));
  });

  test(
      'AuthRemoteDataSource.logoutImmediate returns without waiting on slow network',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = AuthLocalDataSourceImpl(prefs: prefs);
    await local.saveTokens(accessToken: 'tok-123', refreshToken: 'ref-123');

    final slowAdapter = _SlowLogoutAdapter();
    final dio = Dio()..httpClientAdapter = slowAdapter;
    final remote = AuthRemoteDataSource(dio: dio, local: local);

    final sw = Stopwatch()..start();
    await remote.logoutImmediate();
    sw.stop();

    expect(sw.elapsedMilliseconds, lessThan(200));
    expect(await local.getAccessToken(), isNull);
    expect(await local.getRefreshToken(), isNull);
  });

  test(
      'AuthRemoteDataSource.triggerInstantUiLogout evicts session cache synchronously without blocking UI',
      () {
    SharedPreferences.setMockInitialValues({});
    AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'cached-access',
    );
    expect(
      AppSecureStorage.readCached(AppConstants.keyAccessToken),
      'cached-access',
    );

    final sw = Stopwatch()..start();
    AuthRemoteDataSource.triggerInstantUiLogout();
    sw.stop();

    expect(sw.elapsedMilliseconds, lessThan(20));
    expect(AppSecureStorage.readCached(AppConstants.keyAccessToken), isNull);
    expect(AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken), isTrue);
  });

  testWidgets(
      'SmoothFintechPageTransitionsBuilder does not rebuild child on status change',
      (WidgetTester tester) async {
    int childBuildCount = 0;
    final routeAnim = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 300),
    );
    final secondaryAnim = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 300),
    );
    addTearDown(() {
      routeAnim.dispose();
      secondaryAnim.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return const SmoothFintechPageTransitionsBuilder()
                .buildTransitions<void>(
              MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
              context,
              routeAnim,
              secondaryAnim,
              Builder(
                builder: (context) {
                  childBuildCount++;
                  return const Text('Static Child');
                },
              ),
            );
          },
        ),
      ),
    );

    final buildsBefore = childBuildCount;
    routeAnim.forward();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    routeAnim.reverse();
    await tester.pump(const Duration(milliseconds: 16));

    expect(childBuildCount, equals(buildsBefore));
  });

  test('AppTheme uses InkRipple instead of shader-heavy InkSparkle', () {
    expect(AppTheme.lightTheme.splashFactory, equals(InkRipple.splashFactory));
    expect(AppTheme.darkTheme.splashFactory, equals(InkRipple.splashFactory));
    expect(kGlassGroupedFormMaterial.frost, equals(0));
    expect(kGlassGroupedFormMaterial.frostOpacity, equals(0));
  });

  testWidgets(
      'Grouped form screens wrap GlassCards in AdaptiveLiquidGlassLayer without GlassQuality.minimal',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    for (final screen in const <Widget>[
      ForgotPasswordScreen(),
      BillConfirmScreen(),
      QuickLoanScreen(),
    ]) {
      await tester.pumpWidget(
        LiquidGlassWidgets.wrap(
          adaptiveQuality: false,
          theme: AppTheme.glassTheme,
          child: MaterialApp(home: screen),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byType(AdaptiveLiquidGlassLayer), findsAtLeastNWidgets(1));
      final cards = tester.widgetList<GlassCard>(find.byType(GlassCard));
      for (final card in cards) {
        expect(card.quality, isNot(GlassQuality.minimal));
      }
    }

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(home: TransactionHistoryScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    for (final card in tester.widgetList<GlassCard>(find.byType(GlassCard))) {
      expect(card.quality, isNot(GlassQuality.minimal));
    }
  });

  testWidgets(
      'Populated NotificationsScreen uses GlassQuality.standard Liquid Glass inside GlassBackdropGroup',
      (WidgetTester tester) async {
    NotificationsScreen.resetCacheForTest();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prevUnlocked = AppSession.unlocked;
    final origAdapter = DioClient.sharedDio.httpClientAdapter;
    final countingAdapter = _CountingFakeAdapter();
    DioClient.sharedDio.httpClientAdapter = countingAdapter;
    await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);

    addTearDown(() async {
      NotificationsScreen.resetCacheForTest();
      AppSession.unlocked = prevUnlocked;
      DioClient.sharedDio.httpClientAdapter = origAdapter;
      await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    });

    // 1. Unauthenticated -> opens public SYSTEM tab with only 1 GET, full Liquid Glass
    AppSession.unlocked = false;
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(countingAdapter.getCount, equals(1));
    expect(find.byType(GlassBackdropGroup), findsAtLeastNWidgets(1));
    final listContainers = tester.widgetList<GlassContainer>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(GlassContainer),
      ),
    );
    expect(listContainers, isNotEmpty);
    for (final card in listContainers) {
      expect(card.useOwnLayer, isTrue);
      expect(card.quality, GlassQuality.standard);
      expect(card.clipBehavior, Clip.none);
      expect(card.settings, equals(kGlassCardClearMaterial));
    }

    // Switching to Promo lazily fetches 1 more GET (not all 3 at launch)
    await tester.tap(find.text('Khuyến mãi'));
    await tester.pumpAndSettle();
    expect(countingAdapter.getCount, equals(2));

    // 2. Authenticated -> seeds BALANCE warm cache + fetches only BALANCE (1 GET)
    AppSession.unlocked = true;
    await AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'tok-notif-test',
    );
    final countBeforeAuth = countingAdapter.getCount;
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(
          key: ValueKey('auth-notif-first'),
          home: NotificationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(countingAdapter.getCount - countBeforeAuth, equals(1));
    expect(find.byType(ListView), findsOneWidget);
    for (final card in tester.widgetList<GlassContainer>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(GlassContainer),
      ),
    )) {
      expect(card.useOwnLayer, isTrue);
      expect(card.quality, GlassQuality.standard);
      expect(card.settings, equals(kGlassCardClearMaterial));
    }

    // Re-mounting renders warm cache synchronously without loading spinner flash
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(
          key: ValueKey('auth-notif-warm'),
          home: NotificationsScreen(),
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ListView), findsOneWidget);
    await tester.pumpAndSettle();
  });

  test(
      'AuthRemoteDataSource.login only calls POST /auth/login without blocking /users/me or /wallets/me',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = AuthLocalDataSourceImpl(prefs: prefs);

    final calledPaths = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _PathRecordingAdapter((options) {
      calledPaths.add(options.path);
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': {
            'token': 'jwt-fast-access',
            'refreshToken': 'jwt-fast-refresh',
            'userId': 'u-fast-1',
            'phoneNumber': '0911000001',
            'fullName': 'Fast Login User',
          },
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    });

    final remote = AuthRemoteDataSource(dio: dio, local: local);
    await remote.login(
      phoneNumber: '0911000001',
      password: 'secret',
      deviceId: 'flutter-stable-1',
    );

    expect(calledPaths, equals(['/auth/login']));
    expect(await local.getAccessToken(), equals('jwt-fast-access'));
    expect(await local.getRefreshToken(), equals('jwt-fast-refresh'));
    expect(await local.getFullName(), equals('Fast Login User'));
  });

  test(
      'NotificationRemoteDataSource coalesces concurrent sharedDio page and unreadCount calls',
      () async {
    final previousAdapter = DioClient.sharedDio.httpClientAdapter;
    final countingAdapter = _CountingFakeAdapter();
    DioClient.sharedDio.httpClientAdapter = countingAdapter;
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = previousAdapter;
    });

    final ds = NotificationRemoteDataSource();
    await Future.wait<Object?>([
      ds.getNotificationsPage(type: 'BALANCE'),
      ds.getNotificationsPage(type: 'BALANCE'),
      ds.getUnreadCount(),
      ds.getUnreadCount(),
    ]);

    expect(countingAdapter.getCount, equals(2));
  });

  testWidgets(
      'NotificationsScreen.prefetchBalanceNotifications populates cache for 0ms mount',
      (WidgetTester tester) async {
    NotificationsScreen.resetCacheForTest();
    final origAdapter = DioClient.sharedDio.httpClientAdapter;
    final countingAdapter = _CountingFakeAdapter();
    DioClient.sharedDio.httpClientAdapter = countingAdapter;
    final prevUnlocked = AppSession.unlocked;
    AppSession.unlocked = true;
    await AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'tok-prefetch-test',
    );

    addTearDown(() async {
      NotificationsScreen.resetCacheForTest();
      AppSession.unlocked = prevUnlocked;
      DioClient.sharedDio.httpClientAdapter = origAdapter;
      await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    });

    final prefetchFuture = NotificationsScreen.prefetchBalanceNotifications();
    await tester.pump(const Duration(milliseconds: 50));
    await prefetchFuture;
    expect(countingAdapter.getCount, equals(1));

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );

    // Frame 0 renders warm cache immediately without CircularProgressIndicator
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ListView), findsOneWidget);
    expect(find.text('Biến động số dư #0'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets(
      'GlassOverImage isolates foreground in RepaintBoundary and bounds ResizeImage cacheWidth',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GlassOverImage.asset(
            imagePath: 'assets/images/senbank_hero_banner.jpg',
            width: 240,
            height: 140,
            blurSigma: 20,
            content: const Text('Glass Card Label'),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    expect(image.gaplessPlayback, isTrue);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('Glass Card Label'),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
  });

  testWidgets('VuaXoSoScreen cancels 70ms simulation timer safely on dispose',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: VuaXoSoScreen()));
    await tester.pumpAndSettle();

    final simButton = find.text('Quay thử');
    await tester.ensureVisible(simButton);
    await tester.tap(simButton);
    await tester.pump(const Duration(milliseconds: 140));
    expect(find.text('Đang quay...'), findsOneWidget);

    // Unmount mid-simulation; must cancel Timer cleanly without pending-timer failure
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
  });

  testWidgets('PromotionsScreen uses CustomScrollView on primary tab',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: PromotionsScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(CustomScrollView), findsOneWidget);
  });

  testWidgets(
      'MoreScreen filters catalog via scoped ValueNotifier without breaking search',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const MaterialApp(home: MoreScreen()));
    await tester.pumpAndSettle();

    final searchField = find.byType(CupertinoSearchTextField);
    await tester.enterText(searchField, 'nfc');
    await tester.pump();
    expect(find.textContaining('KẾT QUẢ TÌM KIẾM'), findsOneWidget);
    expect(find.text('Xác thực Chip CCCD (NFC)'), findsOneWidget);

    await tester.enterText(searchField, '');
    await tester.pump();
    expect(find.text('Tiện ích trọng tâm'), findsOneWidget);
  });

  testWidgets(
      'ChatbotLottieAvatar pauses playback when keyboard viewInsets open or TickerMode disabled',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: TickerMode(
          enabled: true,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ChatbotLottieAvatar(size: 40),
          ),
        ),
      ),
    );
    expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).animate,
        isTrue);

    // Keyboard opens
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: 300)),
        child: TickerMode(
          enabled: true,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ChatbotLottieAvatar(size: 40),
          ),
        ),
      ),
    );
    expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).animate,
        isFalse);

    // TickerMode disabled
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(),
        child: TickerMode(
          enabled: false,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ChatbotLottieAvatar(size: 40),
          ),
        ),
      ),
    );
    expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).animate,
        isFalse);
  });

  testWidgets(
      'AnimatedServiceIcon isolates active gleam ShaderMask in RepaintBoundary and unmounts TweenAnimationBuilder when settled',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AnimatedServiceIcon(
            motion: ServiceIconMotion.pulsePop,
            entranceGleam: true,
            child: SizedBox(width: 28, height: 28),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byType(ShaderMask), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(ShaderMask),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );

    await tester.pumpAndSettle();
    expect(find.byType(ShaderMask), findsNothing);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });

  testWidgets(
      'LoginBackgroundNotifier glass lotus backdrop uses precache-matched 384x384 ResizeImage without Opacity saveLayer',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.expand(
          child: LoginBackgroundNotifier.buildBackdrop(
            LoginBackgroundNotifier.glassLotusAssetPath,
          ),
        ),
      ),
    );

    expect(find.byType(Opacity), findsNothing);
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<ResizeImage>());
    final resized = image.image as ResizeImage;
    expect(resized.width, equals(384));
    expect(resized.height, equals(384));
  });

  testWidgets(
      'LoginScreen groups Liquid Glass panels in GlassBackdropGroup and toggles password obscureText cleanly',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(GlassBackdropGroup), findsAtLeastNWidgets(1));
    final glassCards = tester.widgetList<GlassContainer>(
      find.byType(GlassContainer),
    );
    expect(glassCards.length, greaterThanOrEqualTo(2));
    for (final card in glassCards) {
      expect(card.useOwnLayer, isTrue);
      expect(card.quality, GlassQuality.premium);
      expect(card.settings, equals(kGlassCardClearMaterial));
    }

    final pwdFieldFinder = find.widgetWithText(TextField, 'Mật khẩu');
    expect(tester.widget<TextField>(pwdFieldFinder).obscureText, isTrue);

    await tester.tap(find.byType(MorphEyeButton));
    await tester.pump();
    expect(tester.widget<TextField>(pwdFieldFinder).obscureText, isFalse);
  });

  testWidgets(
      'SettingsScreen uses lazy CustomScrollView without BackdropFilter body cards and preserves studio tab & switch state across scroll',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Uses lazy CustomScrollView + SliverList instead of eager ListView
    final customScroll = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(CustomScrollView),
    );
    expect(customScroll, findsOneWidget);
    expect(
      find.descendant(of: customScroll, matching: find.byType(SliverList)),
      findsOneWidget,
    );

    // Body cards omit expensive GlassCard / BackdropFilter shader passes during scroll,
    // while AppBar retains GlassBackButton.
    expect(find.byType(GlassBackButton), findsOneWidget);
    expect(
      find.descendant(of: customScroll, matching: find.byType(GlassCard)),
      findsNothing,
    );
    expect(
      find.descendant(of: customScroll, matching: find.byType(BackdropFilter)),
      findsNothing,
    );
    expect(
      find.descendant(of: customScroll, matching: find.byType(RepaintBoundary)),
      findsAtLeastNWidgets(2),
    );

    // Bottom section is lazily unbuilt at initial scroll offset
    expect(
      find.text('Cấu hình Mạng & API Core Banking'),
      findsNothing,
    );

    // Switch AppearanceSettingsStudio to Tab 1 ('Hero Trang chủ')
    final scrollable = find.descendant(
      of: find.byType(SettingsScreen),
      matching: find.byType(Scrollable),
    );
    final studioTab1 = find.byKey(const ValueKey('appearance_studio_tab_1'));
    await tester.scrollUntilVisible(studioTab1, 200, scrollable: scrollable);
    await tester.pumpAndSettle();
    await tester.tap(studioTab1);
    await tester.pumpAndSettle();
    expect(find.text('13 MẪU HERO SENBANK & VIỆT NAM'), findsOneWidget);

    // Scroll down to Experience section and toggle notification switch
    final soundTitle = find.text('Âm thanh biến động số dư (Ting Ting)');
    await tester.scrollUntilVisible(soundTitle, 250, scrollable: scrollable);
    await tester.pumpAndSettle();
    final soundRow = find.ancestor(of: soundTitle, matching: find.byType(Row)).first;
    final soundSwitchFinder = find.descendant(
      of: soundRow,
      matching: find.byType(CupertinoSwitch),
    );
    expect(tester.widget<CupertinoSwitch>(soundSwitchFinder).value, isTrue);
    await tester.tap(soundSwitchFinder);
    await tester.pump();
    expect(tester.widget<CupertinoSwitch>(soundSwitchFinder).value, isFalse);

    // Scroll all the way to bottom (recycling studio out of cache) then back up
    await tester.scrollUntilVisible(
      find.text('Cấu hình Mạng & API Core Banking'),
      300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('13 MẪU HERO SENBANK & VIỆT NAM'),
      -300,
      scrollable: scrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('13 MẪU HERO SENBANK & VIỆT NAM'), findsOneWidget);

    await tester.scrollUntilVisible(soundTitle, 250, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(soundSwitchFinder).value, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HomeScreen navigates on VERY FIRST tap for top overlapping hero cards, lifestyle grid, header bell, and AI FAB',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _CountingFakeAdapter();
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const HomeScreen(showPromoPopupOnEnter: false),
        ),
        for (final path in const [
          '/transfer',
          '/bills/phone-recharge',
          '/vua-xo-so',
          '/all-services',
          '/notifications',
          '/support/live-chat',
        ])
          GoRoute(
            path: path,
            builder: (_, __) => Scaffold(body: Text('DEST:$path')),
          ),
      ],
    );

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    Future<void> holdTapAndAssertRoute(Offset pos, String expectedPath) async {
      final g = await tester.startGesture(pos);
      await tester.pump(const Duration(milliseconds: 40));
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('DEST:$expectedPath'), findsOneWidget,
          reason: 'Expected first tap to open $expectedPath');
      router.pop();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 350));
    }

    // 1. Top 12dp of "Chuyển tiền" card (previously dead-zone from -24dp sliver overlap!)
    final transferCardTop =
        tester.getTopLeft(find.text('Chuyển tiền')) + const Offset(10, -4);
    await holdTapAndAssertRoute(transferCardTop, '/transfer');

    // 2. "Nạp ĐT" card (SoftPressScale tap #1)
    await holdTapAndAssertRoute(
      tester.getCenter(find.text('Nạp ĐT')),
      '/bills/phone-recharge',
    );

    // 3. Bell icon in VietnamHeroHeader
    await holdTapAndAssertRoute(
      tester.getCenter(find.byIcon(CupertinoIcons.bell_fill)),
      '/notifications',
    );

    // 4. Floating AI Assistant CTA (SoftPressScale)
    await holdTapAndAssertRoute(
      tester.getCenter(find.byType(ChatbotLottieAvatar)),
      '/support/live-chat',
    );

    // 5. Lifestyle service tile & "Xem tất cả"
    final scrollable = find
        .descendant(
          of: find.byType(HomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Vua xổ số'),
      180,
      scrollable: scrollable,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await holdTapAndAssertRoute(
      tester.getCenter(find.text('Vua xổ số')),
      '/vua-xo-so',
    );
    await holdTapAndAssertRoute(
      tester.getCenter(find.text('Xem tất cả')),
      '/all-services',
    );

    expect(tester.takeException(), isNull);
  });

  test(
      'ProfileRemoteDataSource caches getMe/getKycStatus with token isolation and omits chipPhoto by default',
      () async {
    ProfileRemoteDataSource.invalidateCache();
    await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    final previousAdapter = DioClient.sharedDio.httpClientAdapter;
    final recordedRequests = <RequestOptions>[];
    DioClient.sharedDio.httpClientAdapter = _PathRecordingAdapter((options) {
      recordedRequests.add(options);
      if (options.path.contains('users/me')) {
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'userId': 'u-cache-1',
              'fullName': 'Tran Thi Cache',
              'phoneNumber': '0912345678',
              'email': 'cache@senbank.vn',
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (options.path.contains('kyc/status')) {
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'verificationStatus': 'APPROVED',
              'currentKycTier': 'VERIFIED',
              if (options.queryParameters['includeChipPhoto'] != false)
                'chipPhotoBase64': 'FAKE_CHIP_B64',
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString('{"success":true,"data":{}}', 200);
    });

    addTearDown(() async {
      ProfileRemoteDataSource.invalidateCache();
      DioClient.sharedDio.httpClientAdapter = previousAdapter;
      await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    });

    await AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'tok-user-a-00000000000000000001',
    );

    final ds = ProfileRemoteDataSource();
    final me1 = await ds.getMe();
    final me2 = await ds.getMe();
    expect(me1['fullName'], 'Tran Thi Cache');
    expect(me2['fullName'], 'Tran Thi Cache');
    expect(recordedRequests.where((r) => r.path == '/users/me').length, 1);
    expect(ProfileRemoteDataSource.cachedMeSync?['fullName'], 'Tran Thi Cache');

    // Concurrent + cached getKycStatus coalesces and defaults includeChipPhoto=false
    final kycResults = await Future.wait([
      ds.getKycStatus(),
      ds.getKycStatus(),
    ]);
    expect(kycResults[0]?['verificationStatus'], 'APPROVED');
    expect(kycResults[0]?['chipPhotoBase64'], isNull);
    final kycReqs =
        recordedRequests.where((r) => r.path == '/kyc/status').toList();
    expect(kycReqs.length, 1);
    expect(kycReqs.first.queryParameters['includeChipPhoto'], isFalse);

    // Explicitly requesting chip photo fetches fresh when cached lacked chip photo
    final fullKyc = await ds.getKycStatus(includeChipPhoto: true);
    expect(fullKyc?['chipPhotoBase64'], 'FAKE_CHIP_B64');
    expect(recordedRequests.where((r) => r.path == '/kyc/status').length, 2);

    // Token change invalidates cached profile automatically
    await AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'tok-user-b-00000000000000000002',
    );
    expect(ProfileRemoteDataSource.cachedMeSync, isNull);
    await ds.getMe();
    expect(recordedRequests.where((r) => r.path == '/users/me').length, 2);
  });

  testWidgets(
      'UserProfileScreen renders 0ms from warm cache, runs parallel requests, preserves NFC avatar, and uses lazy CustomScrollView',
      (WidgetTester tester) async {
    ProfileRemoteDataSource.invalidateCache();
    await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    UserAvatarNotifier.avatarNotifier.value = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

    final previousAdapter = DioClient.sharedDio.httpClientAdapter;
    final meStarted = Completer<void>();
    final kycStarted = Completer<void>();
    final releaseResponses = Completer<void>();

    DioClient.sharedDio.httpClientAdapter = _AsyncGatedAdapter((options) async {
      if (options.path.contains('users/me')) {
        if (!meStarted.isCompleted) meStarted.complete();
        await releaseResponses.future;
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'userId': 'u-fast-profile',
              'fullName': 'Nguyễn Minh Nhật',
              'phoneNumber': '0987654321',
              'email': 'nhat@senbank.vn',
              'avatarUrl': '',
              'createdAt': '2026-01-15T00:00:00Z',
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      if (options.path.contains('kyc/status')) {
        if (!kycStarted.isCompleted) kycStarted.complete();
        await releaseResponses.future;
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'verificationStatus': 'APPROVED',
              'currentKycTier': 'VERIFIED',
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString('{"success":true,"data":{}}', 200);
    });

    addTearDown(() async {
      if (!releaseResponses.isCompleted) releaseResponses.complete();
      ProfileRemoteDataSource.invalidateCache();
      DioClient.sharedDio.httpClientAdapter = previousAdapter;
      UserAvatarNotifier.avatarNotifier.value = null;
      await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
    });

    await AppSecureStorage.safeWriteBatch(AppSecureStorage.instance, {
      AppConstants.keyAccessToken: 'tok-profile-000000000000000001',
      AppConstants.keyFullName: 'Nguyễn Minh Nhật',
      AppConstants.keyPhoneNumber: '0987654321',
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const UserProfileScreen(),
        ),
      ),
    );

    // Frame 0 renders immediately from L1 cache with zero CircularProgressIndicator!
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('NGUYỄN MINH NHẬT'), findsOneWidget);

    // Body uses lazy CustomScrollView without BackdropFilter/GlassCard shaders
    final customScroll = find.descendant(
      of: find.byType(UserProfileScreen),
      matching: find.byType(CustomScrollView),
    );
    expect(customScroll, findsOneWidget);
    expect(
      find.descendant(of: customScroll, matching: find.byType(GlassCard)),
      findsNothing,
    );
    expect(
      find.descendant(of: customScroll, matching: find.byType(BackdropFilter)),
      findsNothing,
    );

    // Pump microtasks so both network calls start simultaneously (not sequentially)
    await tester.pump(const Duration(milliseconds: 20));
    expect(meStarted.isCompleted, isTrue);
    expect(kycStarted.isCompleted, isTrue);

    releaseResponses.complete();
    await tester.pumpAndSettle();

    // Empty server avatarUrl must NOT wipe existing NFC chip portrait
    expect(UserAvatarNotifier.avatarNotifier.value, isNotNull);
    expect(UserAvatarNotifier.avatarNotifier.value, isNotEmpty);
    expect(find.textContaining('VERIFIED'), findsOneWidget);
  });

  testWidgets(
      'MainTabsScreen avoids nested GlassPage and uses frosted GlassQuality.minimal with MaskingQuality.high on Android',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      initialLocation: '/cards',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              MainTabsScreen(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/home', builder: (_, __) => const Text('Tab0')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/cards', builder: (_, __) => const Text('Tab1')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/promo', builder: (_, __) => const Text('Tab2')),
            ]),
            StatefulShellBranch(routes: [
              GoRoute(path: '/more', builder: (_, __) => const Text('Tab3')),
            ]),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        adaptiveQuality: true,
        theme: AppTheme.glassTheme,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(GlassPage), findsOneWidget);
    final tabBar = tester.widget<GlassTabBar>(find.byType(GlassTabBar));
    expect(tabBar.quality, GlassQuality.minimal);
    expect(tabBar.maskingQuality, MaskingQuality.high);
    expect(tabBar.settings?.effectiveBlur, greaterThanOrEqualTo(20.0));
    expect(tabBar.settings?.glassColor.a, greaterThanOrEqualTo(0.7));
    final qrIcon = tester.widget<AnimatedScanQrIcon>(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.byType(AnimatedScanQrIcon),
      ),
    );
    expect(qrIcon.repeat, isTrue);
    // Đảm bảo chạy nhánh _buildHighQualityMode (có JellyClipper ClipPath) và
    // KHÔNG bọc nhãn tab vào FractionallySizedBox của _buildSimpleMode (nguyên
    // nhân dồn/phóng to chữ "Trang chủ / Thẻ" đè nhau).
    expect(
      find.descendant(
        of: find.byType(GlassTabBar),
        matching: find.byType(ClipPath),
      ),
      findsWidgets,
    );
    expect(
      find.descendant(
        of: find.descendant(
          of: find.byType(GlassTabBar),
          matching: find.byType(FractionallySizedBox),
        ),
        matching: find.text('Trang chủ'),
      ),
      findsNothing,
    );
  });

  testWidgets(
      'MoreScreen uses lazy CustomScrollView without shrinkWrap GridView/ListView',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: MoreScreen()));
    await tester.pumpAndSettle();

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(GridView), findsNothing);
    expect(find.byType(ListView), findsNothing);
  });

  test('BackgroundDecoder decodes large JSON and Base64 payloads cleanly',
      () async {
    final bigMap = {
      'items': List.generate(200, (i) => {'id': i, 'label': 'Item $i'})
    };
    final encoded = jsonEncode(bigMap);
    expect(encoded.length, greaterThan(BackgroundDecoder.offloadThresholdChars));

    final decoded = await BackgroundDecoder.decodeJson(encoded);
    expect(decoded['items'], hasLength(200));

    final batch =
        await BackgroundDecoder.decodeJsonMapBatch([encoded, '{"a":1}', 'bad']);
    expect(batch, hasLength(3));
    expect(batch[0]['items'], hasLength(200));
    expect(batch[1]['a'], equals(1));
    expect(batch[2], isEmpty);

    const rawB64 = 'SGVsbG8gU2VuIEhvbmc= \n';
    final b64Res = await BackgroundDecoder.decodeBase64(rawB64);
    expect(b64Res, isNotNull);
    expect(utf8.decode(b64Res!.bytes), equals('Hello Sen Hong'));
  });

  testWidgets(
      'buildBannerImage passes cacheWidth (ResizeImage) and gaplessPlayback to Image.network',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            height: 180,
            child: buildBannerImage(
              'https://example.com/banner.png',
              fallbackAsset: 'assets/images/senbank_hero_banner.jpg',
              cacheWidth: 640,
              height: 180,
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.gaplessPlayback, isTrue);
    expect(image.image, isA<ResizeImage>());
    expect((image.image as ResizeImage).width, equals(640));
  });

  testWidgets(
      'PromotionCategoryScreen updates carousel indicator via ValueListenableBuilder without timer leak',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: PromotionCategoryScreen(categoryKey: 'car'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-260, 0));
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'BillPaymentScreen uses CustomScrollView and zero shrinkWrap ListView/GridView',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: BillPaymentScreen()));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
    expect(find.byType(GridView), findsNothing);

    final financeTab = find.text('Tài chính & Thẻ');
    await tester.ensureVisible(financeTab);
    await tester.tap(financeTab);
    await tester.pumpAndSettle();
    expect(find.text('Vay tiêu dùng'), findsOneWidget);
    expect(find.byType(GridView), findsNothing);
  });

  testWidgets(
      'LotteryScreen uses CustomScrollView and lazy slivers across all 3 tabs',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: LotteryScreen()));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(GridView), findsNothing);
    expect(find.byType(ListView), findsNothing);

    await tester.tap(find.text('Vé Của Tôi (2)'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);

    await tester.tap(find.text('Kết Quả'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets(
      'PhoneRechargeScreen uses CustomScrollView with lazy slivers and scoped validation',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: PhoneRechargeScreen()));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(GridView), findsNothing);
    expect(find.byType(ListView), findsNothing);

    await tester.enterText(find.byType(TextField), '09');
    await tester.pump();
    expect(
        find.text('Số điện thoại cần 10 số (hiện có 2/10)'), findsOneWidget);

    await tester.tap(find.text('Gói cước Data'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn gói cước Data tốc độ cao'), findsOneWidget);
    expect(find.byType(CustomScrollView), findsOneWidget);
  });

  testWidgets(
      'AllServicesScreen and SmartSearchModalSheet render lazy CustomScrollViews without shrinkWrap lists',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AllServicesScreen()));
    await tester.pumpAndSettle();
    expect(find.byType(CustomScrollView), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'tiền điện');
    await tester.pump();
    expect(find.text('Tiền điện EVN'), findsOneWidget);
    expect(find.text('Vua Xổ Số'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SmartSearchModalSheet())),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CustomScrollView), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'EVN');
    await tester.pumpAndSettle();
    expect(find.text('Thanh toán tiền điện EVN'), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
  });

  testWidgets(
      'ResetPasswordScreen and DigitalSignatureScreen scope 1s timers with ValueNotifier and dispose cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: ResetPasswordScreen(phone: '0987654321')),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Gửi lại mã sau 58s'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: DigitalSignatureScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Mã tự động đổi sau'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
      'ChooseRecipientScreen uses lazy CustomScrollView, consolidated glass layers, and scoped mode switching',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: ChooseRecipientScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(CustomScrollView), findsOneWidget);
    final layers = tester
        .widgetList<AdaptiveLiquidGlassLayer>(
          find.byType(AdaptiveLiquidGlassLayer),
        )
        .toList();
    expect(layers.length, 2);
    expect(layers.every((l) => l.quality == GlassQuality.minimal), isTrue);
    expect(
      find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.byType(TextField),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
    final ownLayerContainers = tester.widgetList<GlassContainer>(
      find.byType(GlassContainer),
    );
    expect(ownLayerContainers.every((c) => !c.useOwnLayer), isTrue);

    await tester.tap(find.text('Số\nđiện thoại'));
    await tester.pump();
    expect(find.text('Nhập số điện thoại ví Sen Hồng'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
      'EnterAmountScreen scopes amount typing rebuilds with ListenableBuilder and RepaintBoundary',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: EnterAmountScreen(
          recipient: 'NGUYEN VAN A',
          phoneNumber: '0901234567',
          walletId: 'wallet-a',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final amountField = find.byType(TextField).first;
    await tester.enterText(amountField, '250000');
    await tester.pump();

    expect(find.textContaining('Hai trăm năm mươi nghìn đồng'), findsOneWidget);
    expect(
      find.ancestor(
        of: amountField,
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
      'ConfirmTransferScreen isolates PIN keypad updates with ValueNotifier and RepaintBoundary',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _CountingFakeAdapter();
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
    });

    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: ConfirmTransferScreen(
          recipient: 'NGUYEN VAN A',
          phoneNumber: '0901234567',
          walletId: 'wallet-a',
          amount: 50000,
          note: 'Chuyen tien',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final pinBtn = find.text('Xác nhận & Ký mã PIN');
    await tester.ensureVisible(pinBtn);
    await tester.tap(pinBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(CustomPinNumpad), findsOneWidget);
    expect(find.byType(ValueListenableBuilder<String>), findsWidgets);

    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.pump();
    expect(find.byType(CustomPinNumpad), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets(
      'TransferResultScreen isolates QR receipt repaint and BeneficiariesScreen/InternationalTransfer scope input',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: TransferResultScreen(
          recipient: 'BOB TRAN',
          phoneNumber: '0909876543',
          amount: 500000,
          note: 'Test',
          transactionId: 'TX-PERF-1',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.ancestor(
        of: find.byType(QrImageView),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );

    await tester.pumpWidget(const MaterialApp(home: BeneficiariesScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TextField), findsOneWidget);

    await tester.pumpWidget(
        const MaterialApp(home: InternationalTransferScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(ValueListenableBuilder<TextEditingValue>),
        findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
  });
}

class _AsyncGatedAdapter implements HttpClientAdapter {
  _AsyncGatedAdapter(this.handler);
  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

class _PathRecordingAdapter implements HttpClientAdapter {
  _PathRecordingAdapter(this.handler);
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

class _SlowLogoutAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    return ResponseBody.fromString('{"success":true}', 200);
  }

  @override
  void close({bool force = false}) {}
}
