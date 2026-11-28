// Harness TẠM THỜI (không commit): render banner ra PNG để so sánh trước/sau.
// Chạy: PHASE=before flutter test test/zz_banner_preview_render_test.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/presentation/screens/bills/bill_payment_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/lottery_screen.dart';
import 'package:sen_hong_bank/presentation/screens/bills/savings_screen.dart';
import 'package:sen_hong_bank/presentation/screens/deposit_withdraw/deposit_screen.dart';
import 'package:sen_hong_bank/presentation/screens/promotions/promotions_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/curved_promo_banner.dart';

String get _phase => Platform.environment['PHASE'] ?? 'before';
String get _outDir => '/tmp/banner_audit/out/$_phase';

List<Map<String, dynamic>> _campaign(String category) => [
      {
        'id': 1,
        'name': switch (category) {
          'referral' => 'Giới thiệu bạn bè — Nhận 100K',
          'savings' => 'Gói tiết kiệm Sen Lộc Phát',
          'bills' => 'Thanh toán hóa đơn 0 phí',
          'p2p' => 'Chuyển tiền miễn phí 24/7',
          _ => 'Chào bạn mới — Nạp tiền lần đầu',
        },
        'type': category.toUpperCase(),
        'description': switch (category) {
          'referral' =>
            'Mời bạn bè mở ví Sen Hồng thành công, rinh ngay 100.000 VND tiền mặt',
          'savings' =>
            'Lãi suất vượt trội đến 7,4%/năm, rút gốc từng phần bảo toàn lãi suất',
          'bills' =>
            'Thanh toán hóa đơn điện nước tặng ngay voucher Highlands Coffee',
          'p2p' =>
            'Chuyển tiền 24/7 miễn phí, tức thì trong 5 giây cho mọi ngân hàng',
          _ =>
            'Nạp tiền lần đầu từ 500.000 VND nhận ngay ưu đãi 50.000 VND vào ví',
        },
        'rewardAmount': switch (category) {
          'referral' => 100000,
          'savings' => 2000000,
          'bills' => 30000,
          _ => 50000,
        },
        'participantsCount': 1284,
        'endDate': '2026-12-31',
        'rulesJson': jsonEncode({
          'category': category,
          'badge': switch (category) {
            'referral' => 'MỜI BẠN NHẬN QUÀ',
            'savings' => 'GÓI TIẾT KIỆM',
            'bills' => 'ĐỜI SỐNG HẰNG NGÀY',
            'p2p' => 'CHUYỂN TIỀN MIỄN PHÍ',
            _ => 'CHÀO BẠN MỚI',
          },
          'buttonText': switch (category) {
            'referral' => 'Mời ngay',
            'savings' => 'Mở sổ tiết kiệm',
            'bills' => 'Thanh toán ngay',
            'p2p' => 'Chuyển tiền',
            _ => 'Nạp tiền ngay',
          },
          'route': '/promotions',
        }),
      },
    ];

List<Map<String, dynamic>> get _allCampaigns => [
      ..._campaign('deposit'),
      ..._campaign('referral'),
      ..._campaign('savings'),
      ..._campaign('bills'),
      ..._campaign('p2p'),
      ..._campaign('travel'),
      ..._campaign('car'),
    ];

class _FakeHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeHttpClient();
}

class _FakeHttpClient implements HttpClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(url);
}

class _FakeHeaders implements HttpHeaders {
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}

  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.url);
  final Uri url;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;

  @override
  Future<HttpClientResponse> close() async {
    final Object body;
    if (url.path.contains('/campaigns')) {
      body = {'success': true, 'data': _allCampaigns};
    } else if (url.path.contains('/promotions')) {
      body = {
        'success': true,
        'data': [
          {
            'id': 'v1',
            'title': 'Giảm 50K thanh toán hóa đơn',
            'description': 'Áp dụng cho hóa đơn điện, nước, internet',
            'discountValue': 50000,
            'discountType': 'FIXED',
            'minOrderAmount': 200000,
            'validUntil': '2026-12-31',
            'code': 'SENBANK50K',
          },
          {
            'id': 'v2',
            'title': 'Giảm 10% nạp tiền điện thoại',
            'description': 'Tối đa 20.000đ cho mọi nhà mạng',
            'discountValue': 10,
            'discountType': 'PERCENT',
            'minOrderAmount': 0,
            'validUntil': '2026-12-31',
            'code': 'SENBANK10',
          },
        ],
      };
    } else {
      body = {'success': false, 'message': 'not mocked'};
    }
    return _FakeResponse(jsonEncode(body));
  }
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this.body);
  final String body;
  late final Stream<List<int>> _stream = Stream.value(utf8.encode(body));

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  HttpHeaders get headers => _FakeHeaders();

  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  X509Certificate? get certificate => null;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      _stream.listen(onData, onError: onError, onDone: onDone);

  @override
  Stream<R> cast<R>() => _stream.cast<R>();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

final GlobalKey _shotKey = GlobalKey();
bool _fontsLoaded = false;

Future<void> _ensureFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final loader = FontLoader('Be Vietnam Pro')
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'));
  await loader.load();
}

Future<void> _pump(
  WidgetTester tester,
  Widget child,
  Size size,
) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: const Color(0xFFE0E2E1),
        body: RepaintBoundary(
          key: _shotKey,
          child: Align(
            alignment: Alignment.topCenter,
            child: ColoredBox(
              color: const Color(0xFFE0E2E1),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
  // Đợi đủ lâu để request giả + decode ảnh asset hoàn tất (lần decode đầu chậm).
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 300));
  await tester.runAsync(() async {
    final boundary =
        _shotKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 3);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  SharedPreferences.setMockInitialValues(<String, Object>{});
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async {
      switch (call.method) {
        case 'read':
          return null;
        case 'readAll':
          return <String, String>{};
        case 'containsKey':
          return false;
        default:
          return null;
      }
    },
  );
  HttpOverrides.global = _FakeHttpOverrides();

  testWidgets('render other dark banners', (tester) async {
    for (final entry in {
      'savings': const SavingsScreen(),
      'deposit': const DepositScreen(),
      'bill_payment': const BillPaymentScreen(),
      'lottery': const LotteryScreen(),
    }.entries) {
      await _pump(tester, entry.value, const Size(390, 844));
      await _shot(tester, entry.key);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
testWidgets('render promotions screen tabs', (tester) async {
    await _pump(tester, const PromotionsScreen(), const Size(390, 844));
    await _shot(tester, 'promotions_tab0');
    await tester.tap(find.text('Trả Góp Nhà & Xe'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _shot(tester, 'promotions_tab1');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('render home carousel + diagonal', (tester) async {
    await _ensureFonts();
    for (final category in ['deposit', 'referral', 'savings', 'bills', 'p2p']) {
      await _pump(
        tester,
        CurvedPromoBanner(
          key: ValueKey('home_$category'),
          onlyCategory: category,
        ),
        const Size(390, 200),
      );
      await _shot(tester, 'home_$category');
      await tester.pumpWidget(const SizedBox());
    }
    await _pump(
      tester,
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: CurvedPromoBanner(isDiagonalSlanted: true),
      ),
      const Size(430, 220),
    );
    await _shot(tester, 'home_diagonal');
    await tester.pumpWidget(const SizedBox());
  });

  }
