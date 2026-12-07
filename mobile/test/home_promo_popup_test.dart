import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/imedia_flight_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/home_promo_popup.dart';

class _FakeHomeHttpAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final payload = path.contains('campaigns')
        ? {'success': true, 'data': <Object>[]}
        : path.contains('wallets/me')
            ? {
                'success': true,
                'data': {
                  'id': 'w-test',
                  'ownerId': 'u-test',
                  'balance': 2500000,
                  'currency': 'VND',
                },
              }
            : path.contains('users/me')
                ? {
                    'success': true,
                    'data': {'id': 'u-test', 'fullName': 'Nguyễn Văn Test'},
                  }
                : path.contains('notifications')
                    ? {
                        'success': true,
                        'data': {
                          'content': <Object>[],
                          'last': true,
                          'unread': 0,
                        },
                      }
                    : {
                        'success': true,
                        'data': {'unread': 0},
                      };

    return ResponseBody.fromString(
      jsonEncode(payload),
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

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        if (call.method == 'readAll') return <String, String>{};
        if (call.method == 'containsKey') return false;
        return null;
      },
    );
  });

  test('du_lich_viet_nam_popup.webp asset exists and is non-empty', () async {
    final bytes = await rootBundle.load(kHomePromoPopupAssetPath);
    expect(bytes.lengthInBytes, greaterThan(10000));
  });

  testWidgets(
      'HomeScreen shows centered promo popup with X button once per unlocked session',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    final prevUnlocked = AppSession.unlocked;
    final prevShown = AppSession.homePromoPopupShown;
    DioClient.sharedDio.httpClientAdapter = _FakeHomeHttpAdapter();
    AppSession.unlocked = false;
    AppSession.unlocked = true;

    tester.view.physicalSize = const Size(1170, 2532); // 390x844 @3x
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
      AppSession.unlocked = prevUnlocked;
      AppSession.homePromoPopupShown = prevShown;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(),
      ),
    );
    await tester.pump();
    // Chờ timer 350ms + animation mở popup 400ms
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 450));

    final popupFinder = find.byKey(const Key('home_promo_popup'));
    final closeFinder = find.byKey(const Key('home_promo_popup_close'));
    expect(popupFinder, findsOneWidget);
    expect(closeFinder, findsOneWidget);
    expect(find.byIcon(CupertinoIcons.xmark), findsOneWidget);
    expect(AppSession.homePromoPopupShown, isTrue);

    // Đảm bảo popup nằm ở chính giữa màn hình
    final popupRect = tester.getRect(popupFinder);
    const viewportCenter = Offset(390 / 2, 844 / 2);
    expect((popupRect.center.dx - viewportCenter.dx).abs(), lessThan(2.0));
    expect((popupRect.center.dy - viewportCenter.dy).abs(), lessThan(20.0));

    // Đảm bảo vùng chạm nút X >= 44x44dp theo Apple HIG
    final closeSize = tester.getSize(closeFinder);
    expect(closeSize.width, greaterThanOrEqualTo(44.0));
    expect(closeSize.height, greaterThanOrEqualTo(44.0));

    // Chạm nút X để đóng popup
    await tester.tap(closeFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(popupFinder, findsNothing);
    expect(tester.takeException(), isNull);

    // Vào lại HomeScreen trong cùng phiên đã mở khóa -> không bật lại popup
    await tester.pumpWidget(
      const MaterialApp(
        key: ValueKey('reenter-same-session'),
        home: HomeScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(popupFinder, findsNothing);

    // Đăng xuất (AppSession.unlocked = false) -> reset cờ để lần đăng nhập sau bật lại
    AppSession.unlocked = false;
    expect(AppSession.homePromoPopupShown, isFalse);
  });

  testWidgets(
      'Tapping HomePromoPopup CTA dismisses popup and opens travel screen',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    final prevUnlocked = AppSession.unlocked;
    final prevShown = AppSession.homePromoPopupShown;
    DioClient.sharedDio.httpClientAdapter = _FakeHomeHttpAdapter();
    AppSession.unlocked = false;
    AppSession.unlocked = true;

    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
      AppSession.unlocked = prevUnlocked;
      AppSession.homePromoPopupShown = prevShown;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const HomeScreen(),
        ),
        GoRoute(
          path: '/imedia-flight',
          builder: (_, __) => const ImediaFlightScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: router,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 450));

    final popupFinder = find.byKey(const Key('home_promo_popup'));
    expect(popupFinder, findsOneWidget);

    // Chạm vùng nút "Đặt Tour Ngay >" ở góc dưới phải ảnh popup
    final rect = tester.getRect(popupFinder);
    final ctaOffset = Offset(
      rect.left + rect.width * 0.83,
      rect.top + rect.height * 0.85,
    );
    await tester.tapAt(ctaOffset);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(popupFinder, findsNothing);
    expect(find.byType(ImediaFlightScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'HomePromoPopup fits cleanly without overflow across narrow & landscape viewports and reduced motion',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _FakeHomeHttpAdapter();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final size in const [
      Size(360, 640),
      Size(844, 360),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey<Size>(size),
          home: const HomeScreen(showPromoPopupOnEnter: true),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('home_promo_popup')), findsOneWidget);
      expect(find.byKey(const Key('home_promo_popup_close')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('home_promo_popup_close')));
      await tester.pump();
      expect(find.byKey(const Key('home_promo_popup')), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
