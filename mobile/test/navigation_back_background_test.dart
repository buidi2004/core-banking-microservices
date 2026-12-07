import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/main.dart';
import 'package:sen_hong_bank/presentation/routes/app_router.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/identity_document_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/user_profile_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/config_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_mesh_background.dart';

const _testJwt =
    'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1c2VyLTEiLCJleHAiOjk5OTk5OTk5OTl9.sig';

class _OkAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpSenHongApp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      AppConstants.keyAccessToken: _testJwt,
      AppConstants.keyUserId: 'user-1',
      AppConstants.keyPhoneNumber: '0901234567',
      AppConstants.keyFullName: 'Nguyen Van A',
      AppConstants.keyWalletId: 'wallet-1',
    });
    DioClient.instance.dio.httpClientAdapter = _OkAdapter();
    DioClient.sharedDio.httpClientAdapter = _OkAdapter();

    await AppSecureStorage.safeWriteBatch(AppSecureStorage.instance, {
      AppConstants.keyAccessToken: _testJwt,
      AppConstants.keyUserId: 'user-1',
      AppConstants.keyPhoneNumber: '0901234567',
      AppConstants.keyFullName: 'Nguyen Van A',
      AppConstants.keyWalletId: 'wallet-1',
    });
    AppSession.unlocked = true;

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;

    await AppThemeNotifier.init();
    await LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: const SenHongApp(),
      ),
    );

    // Cho Splash hoàn tất và vào '/'
    for (int i = 0; i < 70; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Offstage findRootAppBackgroundOffstage(WidgetTester tester) {
    final bgFinder =
        find.byType(ThemeMeshBackground, skipOffstage: false).first;
    return tester.widget<Offstage>(
      find
          .ancestor(
            of: bgFinder,
            matching: find.byType(Offstage, skipOffstage: false),
          )
          .first,
    );
  }

  testWidgets(
      'SenHongApp keeps _AppBackground visible after multi-level push and pop back to transparent screens',
      (tester) async {
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (_) {};
    addTearDown(() {
      FlutterError.onError = prevOnError;
      tester.view.reset();
    });

    await pumpSenHongApp(tester);

    // Đang ở '/' -> _AppBackground offstage
    expect(resolveTopRouteUri(appRouter).path, '/');
    expect(findRootAppBackgroundOffstage(tester).offstage, isTrue);

    // 1. Luồng / -> /profile -> /profile/identity-document -> pop về /profile
    appRouter.push('/profile');
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(UserProfileScreen), findsOneWidget);
    expect(resolveTopRouteUri(appRouter).path, '/profile');
    expect(findRootAppBackgroundOffstage(tester).offstage, isFalse);

    appRouter.push('/profile/identity-document');
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(IdentityDocumentScreen), findsOneWidget);
    expect(resolveTopRouteUri(appRouter).path, '/profile/identity-document');
    expect(findRootAppBackgroundOffstage(tester).offstage, isFalse);

    // Bấm GlassBackButton trên IdentityDocumentScreen
    await tester.tap(
      find.descendant(
        of: find.byType(IdentityDocumentScreen),
        matching: find.byType(GlassBackButton),
      ),
    );
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(find.byType(UserProfileScreen), findsOneWidget);
    expect(find.byType(IdentityDocumentScreen), findsNothing);
    expect(resolveTopRouteUri(appRouter).path, '/profile');
    expect(
      findRootAppBackgroundOffstage(tester).offstage,
      isFalse,
      reason:
          '_AppBackground must remain visible after popping back to /profile',
    );

    // 2. Pop tiếp 1 cấp về '/' -> giữ _AppBackground trong khi đang trượt về,
    // và chỉ ẩn sau khi transition hoàn tất.
    await tester.tap(
      find.descendant(
        of: find.byType(UserProfileScreen),
        matching: find.byType(GlassBackButton),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(rootTransitionObserver.hasActiveTransition.value, isTrue);
    expect(
      findRootAppBackgroundOffstage(tester).offstage,
      isFalse,
      reason:
          '_AppBackground must stay visible during pop animation back to /',
    );

    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(rootTransitionObserver.hasActiveTransition.value, isFalse);
    expect(resolveTopRouteUri(appRouter).path, '/');
    expect(findRootAppBackgroundOffstage(tester).offstage, isTrue);

    // 3. Luồng /more -> /settings -> /settings/config -> pop về /settings
    appRouter.go('/more');
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    appRouter.push('/settings');
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    appRouter.push('/settings/config');
    for (int i = 0; i < 15; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(ConfigScreen), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byType(ConfigScreen),
        matching: find.byType(GlassBackButton),
      ),
    );
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(resolveTopRouteUri(appRouter).path, '/settings');
    expect(findRootAppBackgroundOffstage(tester).offstage, isFalse);

    appRouter.go('/');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('GlassBackButton falls back cleanly when GoRouter cannot pop',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/profile',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('HOME_ROOT')),
        ),
        GoRoute(
          path: '/auth/login',
          builder: (_, __) => const Scaffold(body: Text('LOGIN_ROOT')),
        ),
        GoRoute(
          path: '/profile',
          builder: (_, __) => Scaffold(
            appBar: AppBar(leading: const GlassBackButton()),
            body: const Text('PROFILE_ONLY'),
          ),
        ),
        GoRoute(
          path: '/auth/register',
          builder: (_, __) => Scaffold(
            appBar: AppBar(leading: const GlassBackButton()),
            body: const Text('REGISTER_ONLY'),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(GlassBackButton));
    await tester.pumpAndSettle();
    expect(find.text('HOME_ROOT'), findsOneWidget);

    router.go('/auth/register');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GlassBackButton));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN_ROOT'), findsOneWidget);
  });

  testWidgets(
      'safePopOrGo pops when possible, falls back on empty GoRouter stack, and works without GoRouter',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/detail',
      routes: [
        GoRoute(
          path: '/fallback',
          builder: (_, __) => const Scaffold(body: Text('FALLBACK')),
        ),
        GoRoute(
          path: '/detail',
          builder: (context, __) => Scaffold(
            body: ElevatedButton(
              onPressed: () => safePopOrGo(context, fallback: '/fallback'),
              child: const Text('POP_OR_GO'),
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    await tester.tap(find.text('POP_OR_GO'));
    await tester.pumpAndSettle();
    expect(find.text('FALLBACK'), findsOneWidget);

    router.push('/detail');
    await tester.pumpAndSettle();
    await tester.tap(find.text('POP_OR_GO'));
    await tester.pumpAndSettle();
    expect(find.text('FALLBACK'), findsOneWidget);

    // Standalone MaterialApp (không có GoRouter)
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () => safePopOrGo(context),
              child: const Text('NO_ROUTER'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('NO_ROUTER'));
    await tester.pumpAndSettle();
    expect(find.text('NO_ROUTER'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('/search redirect resolves to / instead of non-existent /home', () {
    final searchRoute = appRouter.configuration.routes
        .whereType<GoRoute>()
        .firstWhere((r) => r.path == '/search');
    expect(searchRoute.redirect, isNotNull);
    expect(appRouter.configuration.findMatch(Uri.parse('/')).isNotEmpty, isTrue);
    expect(
      appRouter.configuration.findMatch(Uri.parse('/home')).isError,
      isTrue,
    );
  });
}
