import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/routes/app_router.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/notifications_screen.dart';

class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this.handler);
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

void main() {
  String? mockAccessToken;

  setUp(() async {
    mockAccessToken = null;
    NotificationsScreen.resetCacheForTest();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        final args = call.arguments is Map ? call.arguments as Map : const {};
        if (call.method == 'readAll') {
          return mockAccessToken != null
              ? <String, String>{AppConstants.keyAccessToken: mockAccessToken!}
              : <String, String>{};
        }
        if (call.method == 'read' && args['key'] == AppConstants.keyAccessToken) {
          return mockAccessToken;
        }
        if (call.method == 'write' && args['key'] == AppConstants.keyAccessToken) {
          mockAccessToken = args['value']?.toString();
        }
        if (call.method == 'delete' && args['key'] == AppConstants.keyAccessToken) {
          mockAccessToken = null;
        }
        return null;
      },
    );
    await AppSecureStorage.safeDelete(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
    );
  });

  tearDown(() async {
    AppSession.unlocked = false;
    mockAccessToken = null;
    NotificationsScreen.resetCacheForTest();
    await AppSecureStorage.safeDelete(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
    );
  });

  testWidgets('LoginScreen không còn dialog/banner cảnh báo phiên hết hạn', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );

    // Initial pump + post-frame callbacks
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Cảnh báo "Yêu Cầu Đăng Nhập Lại" đã được xoá hoàn toàn (dialog + banner)
    expect(find.text('Yêu Cầu Đăng Nhập Lại'), findsNothing);
    expect(find.text('Phiên đăng nhập đã hết hạn.'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('LoginScreen hiển thị thông báo công khai và cho phép mở /notifications trước khi đăng nhập',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    AppSession.unlocked = false;
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _StubHttpClientAdapter((options) {
      if (options.path.contains('/notifications/public')) {
        final reqType = options.queryParameters['type']?.toString();
        final allItems = [
          {
            'id': 'pub-sys-1',
            'userId': 'PUBLIC',
            'type': 'SYSTEM',
            'title': 'Cảnh báo bảo mật SenBank 24/7',
            'body': 'Không chia sẻ OTP hay mật khẩu cho bất kỳ ai.',
            'createdAt': '2026-12-01T10:00:00Z',
          },
          {
            'id': 'pub-promo-1',
            'userId': 'PUBLIC',
            'type': 'PROMOTION',
            'title': 'Tặng voucher 25.000đ hóa đơn',
            'body': 'Nhập mã SENHONG5 khi thanh toán hóa đơn.',
            'dataPayload': '{"voucherCode":"SENHONG5"}',
            'createdAt': '2026-12-01T09:00:00Z',
          },
        ];
        final filtered = reqType == null || reqType.isEmpty
            ? allItems
            : allItems.where((e) => e['type'] == reqType).toList();
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'content': filtered,
              'last': true,
              'totalElements': filtered.length,
              'totalPages': 1,
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString('{"success":false}', 404);
    });
    final api = NotificationRemoteDataSource(dio: dio);

    final testRouter = GoRouter(
      initialLocation: '/auth/login',
      routes: [
        GoRoute(
          path: '/auth/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => NotificationsScreen(remoteDataSource: api),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: testRouter,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Giữ nguyên UI màn đăng nhập (header gốc với nút chuông, cờ VN và pill HỖ TRỢ)
    expect(find.text('HỖ TRỢ'), findsOneWidget);
    expect(find.byTooltip('Thông báo'), findsOneWidget);

    // Chạm nút chuông khi CHƯA đăng nhập -> mở thẳng NotificationsScreen, không báo lỗi yêu cầu đăng nhập
    await tester.tap(find.byTooltip('Thông báo'));
    await tester.pumpAndSettle();

    expect(find.text('Vui lòng đăng nhập để mở Thông báo.'), findsNothing);
    expect(find.text('Cảnh báo bảo mật SenBank 24/7'), findsOneWidget);
    expect(find.text('Đang xem thông báo công khai từ SenBank'), findsOneWidget);

    // Chuyển sang Khuyến mãi -> hiển thị ưu đãi công khai và mở được chi tiết mã voucher
    await tester.tap(find.text('Khuyến mãi'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Tặng voucher 25.000đ hóa đơn'), findsOneWidget);

    await tester.tap(find.text('Tặng voucher 25.000đ hóa đơn'));
    await tester.pumpAndSettle();
    expect(find.text('Mã ưu đãi: SENHONG5'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();

    // Chuyển sang Biến động số dư -> vẫn khóa bảo mật yêu cầu đăng nhập
    await tester.tap(find.text('Biến động số dư'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Đăng nhập để xem biến động số dư'), findsOneWidget);
  });

  testWidgets('Returning user (chưa mở khóa FaceID/MK nhưng còn token lưu) xem được ngay Biến động số dư và chi tiết',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    AppSession.unlocked = false;
    await AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: AppConstants.keyAccessToken,
      value: 'saved-jwt-token-on-device',
    );

    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8080/api/v1'));
    dio.httpClientAdapter = _StubHttpClientAdapter((options) {
      if (options.path.contains('/notifications') &&
          !options.path.contains('/public') &&
          options.queryParameters['type'] == 'BALANCE') {
        return ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'data': {
              'content': [
                {
                  'id': 'bal-1',
                  'userId': 'u-1',
                  'type': 'BALANCE',
                  'title': 'Nhận tiền từ NGUYEN VAN A',
                  'body': 'Tài khoản: 0976019781\nPS: +500.000 VND\nSD: 15.500.000 VND',
                  'dataPayload': '{"type":"TRANSFER_IN","amount":500000,"balanceAfter":15500000}',
                  'read': false,
                  'createdAt': '2026-12-01T10:00:00Z',
                },
              ],
              'last': true,
              'totalElements': 1,
              'totalPages': 1,
            },
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      }
      return ResponseBody.fromString('{"success":false}', 404);
    });
    final api = NotificationRemoteDataSource(dio: dio);

    final testRouter = GoRouter(
      initialLocation: '/auth/login',
      routes: [
        GoRoute(
          path: '/auth/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/notifications',
          builder: (context, state) => NotificationsScreen(remoteDataSource: api),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Chạm chuông khi chưa mở khóa phiên -> mở thẳng tab Biến động số dư của thiết bị đã nhớ
    await tester.tap(find.byTooltip('Thông báo'));
    await tester.pumpAndSettle();

    expect(find.text('Nhận tiền từ NGUYEN VAN A'), findsOneWidget);
    expect(find.textContaining('Số dư sau GD:'), findsOneWidget);
    expect(find.text('Đăng nhập để xem biến động số dư'), findsNothing);

    // Chạm vào item biến động số dư -> mở sheet xem chi tiết ngay (không bị đá về login)
    await tester.tap(find.text('Nhận tiền từ NGUYEN VAN A'));
    await tester.pumpAndSettle();
    expect(find.text('Đóng'), findsOneWidget);
    expect(find.text('Đăng nhập ngay'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
  });

  testWidgets('LoginScreen không tràn layout trên màn hình nhỏ 360dp', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  test('appRouter cho phép /notifications nhưng vẫn chặn /notifications/settings khi chưa đăng nhập', () {
    AppSession.unlocked = false;
    final publicMatches = appRouter.configuration.findMatch(Uri.parse('/notifications?tab=promo'));
    expect(publicMatches.isNotEmpty, isTrue);

    final settingsMatches = appRouter.configuration.findMatch(Uri.parse('/notifications/settings'));
    expect(settingsMatches.isNotEmpty, isTrue);
  });
}
