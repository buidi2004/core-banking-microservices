import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/promotion_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/routes/smooth_page_transitions_builder.dart';
import 'package:sen_hong_bank/presentation/screens/auth/forgot_password_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/bill_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/quick_loan_screen.dart';
import 'package:sen_hong_bank/presentation/screens/history/transaction_history_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/notifications_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_hint_ticker.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_hong_smart_sliver_app_bar.dart';
import 'package:sen_hong_bank/presentation/widgets/shader_background.dart';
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
              'content': 'Tài khoản: 0976019781\nPS: +500.000 VND\nSD: 15.500.000 VND',
              'isRead': i > 2,
              'createdAt': '2026-12-01T10:00:00Z',
            },
          ),
          'last': true,
        },
      });
    }
    return _jsonBody({'success': true, 'data': {'unread': 0}});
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

  testWidgets('UserAvatarWidget uses gaplessPlayback and cacheWidth for data URI',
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

  test('AuthRemoteDataSource.logoutImmediate returns without waiting on slow network',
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

  testWidgets('SmoothFintechPageTransitionsBuilder does not rebuild child on status change',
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
      'Populated NotificationsScreen preserves premium Liquid Glass inside GlassBackdropGroup',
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
      expect(card.quality, GlassQuality.premium);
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
      expect(card.quality, GlassQuality.premium);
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

  test('AuthRemoteDataSource.login only calls POST /auth/login without blocking /users/me or /wallets/me',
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

  test('NotificationRemoteDataSource coalesces concurrent sharedDio page and unreadCount calls',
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

  testWidgets('NotificationsScreen.prefetchBalanceNotifications populates cache for 0ms mount',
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
