import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_presets.dart';
import 'package:sen_hong_bank/data/datasources/remote/promotion_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/curved_promo_banner.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_hong_smart_sliver_app_bar.dart';

class _HomeBannerFakeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    final payload = path.contains('campaigns')
        ? {
            'success': true,
            'data': [
              {
                'id': 'camp-carousel',
                'name': 'Tiết kiệm online',
                'type': 'SAVINGS',
                'category': 'savings',
                'placement': 'HOME_CAROUSEL',
                'targetRoute': '/bills/savings',
                'imageUrl': 'assets/images/banners/clean_stellar_banner.webp',
                'rewardAmount': 200000,
              },
              {
                'id': 'camp-slanted',
                'name': 'Gói tiết kiệm',
                'type': 'DEPOSIT',
                'category': 'deposit',
                'placement': 'HOME_SLANTED',
                'targetRoute': '/deposit',
                'imageUrl': 'assets/images/banners/slanted_travel_photo.jpg',
                'rewardAmount': 100000,
              },
            ],
          }
        : {
            'success': true,
            'data': <String, dynamic>{},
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
  FlutterSecureStorage.setMockInitialValues({});

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    PromotionRemoteDataSource.invalidateCampaignsCache(notify: false);
  });

  testWidgets(
      'HomeScreen 6 quick service cards paint shadows outside Material clip with unified 28dp radius and unclipped GridView',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _HomeBannerFakeAdapter();
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
      PromotionRemoteDataSource.invalidateCampaignsCache(notify: false);
    });

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final boundaryKey = GlobalKey();
    final violetTokens = AppThemePresets.byId('trang_an_violet').tokens;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLightTheme(violetTokens),
        home: ColoredBox(
          color: const Color(0xFFDDE0DF),
          child: RepaintBoundary(
            key: boundaryKey,
            child: const HomeScreen(showPromoPopupOnEnter: false),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    const expectedRadius = BorderRadius.all(Radius.circular(28));
    const serviceLabels = [
      'Chuyển tiền',
      'Nạp ĐT',
      'Điện nước',
      'Tiết kiệm',
      'Vay nhanh',
      'Vietlott',
    ];

    for (final label in serviceLabels) {
      final labelFinder = find.text(label);
      expect(labelFinder, findsOneWidget, reason: 'Missing card "$label"');

      // Không dùng Ink để tránh _RenderInkFeatures.clipRect cắt vuông boxShadow.
      expect(
        find.ancestor(of: labelFinder, matching: find.byType(Ink)),
        findsNothing,
        reason: 'Card "$label" must not use Ink with boxShadow',
      );

      final inkWell = tester.widget<InkWell>(
        find.ancestor(of: labelFinder, matching: find.byType(InkWell)).first,
      );
      expect(inkWell.borderRadius, expectedRadius,
          reason: 'InkWell radius mismatch on "$label"');

      final material = tester.widget<Material>(
        find.ancestor(of: labelFinder, matching: find.byType(Material)).first,
      );
      expect(material.type, MaterialType.transparency);
      expect(material.clipBehavior, Clip.antiAlias);
      expect(material.borderRadius, expectedRadius);

      final containerFinder = find.ancestor(
        of: find.ancestor(of: labelFinder, matching: find.byType(Material)).first,
        matching: find.byWidgetPredicate((widget) {
          if (widget is! Container) return false;
          final dec = widget.decoration;
          return dec is BoxDecoration &&
              dec.borderRadius == expectedRadius &&
              (dec.boxShadow?.isNotEmpty ?? false);
        }),
      );
      expect(containerFinder, findsOneWidget,
          reason: 'Outer shadow Container must wrap Material for "$label"');
    }

    // Hàng 4 thẻ nhỏ nằm trong GridView không được phép clip bóng đổ ở 4 cạnh.
    final tileGrid = tester.widget<GridView>(
      find
          .ancestor(
            of: find.text('Điện nước'),
            matching: find.byType(GridView),
          )
          .first,
    );
    expect(tileGrid.clipBehavior, Clip.none);

    // Kiểm tra cả thẻ featured ("Chuyển tiền") lẫn thẻ nhỏ ("Điện nước") ở mức pixel.
    final featuredRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Chuyển tiền'),
            matching: find.byType(Material),
          )
          .first,
    );
    final tileRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Điện nước'),
            matching: find.byType(Material),
          )
          .first,
    );

    final rgba = (await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()!
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return data!;
    }))!;

    const bgR = 0xDD;
    const bgG = 0xE0;
    const bgB = 0xDF;
    const width = 390;

    int lumaDiffFromBg(int x, int y) {
      final offset = (y * width + x) * 4;
      final r = rgba.getUint8(offset);
      final g = rgba.getUint8(offset + 1);
      final b = rgba.getUint8(offset + 2);
      return (bgR - r) + (bgG - g) + (bgB - b);
    }

    for (final entry in <String, Rect>{
      'Chuyển tiền': featuredRect,
      'Điện nước': tileRect,
    }.entries) {
      final name = entry.key;
      final rect = entry.value;

      // Dưới đáy thẻ 6dp phải còn bóng đổ lan xuống (không bị Material/GridView chém cụt tại rect.bottom).
      final centerBottomShadow = lumaDiffFromBg(
        rect.center.dx.round(),
        (rect.bottom + 6).round(),
      );
      expect(centerBottomShadow, greaterThan(4),
          reason: '$name bottom drop shadow was clipped');

      // Hai mép góc dưới không được nhảy bậc đột ngột do clipRect chữ nhật.
      final leftInside = lumaDiffFromBg(
        (rect.left + 1).round(),
        (rect.bottom - 2).round(),
      );
      final leftOutside = lumaDiffFromBg(
        (rect.left - 1).round(),
        (rect.bottom - 2).round(),
      );
      expect((leftInside - leftOutside).abs(), lessThanOrEqualTo(6),
          reason: '$name bottom-left corner has rectangular shadow cliff');

      final rightInside = lumaDiffFromBg(
        (rect.right - 1).round(),
        (rect.bottom - 2).round(),
      );
      final rightOutside = lumaDiffFromBg(
        (rect.right + 1).round(),
        (rect.bottom - 2).round(),
      );
      expect((rightInside - rightOutside).abs(), lessThanOrEqualTo(6),
          reason: '$name bottom-right corner has rectangular shadow cliff');
    }
  });

  testWidgets(
      'CurvedPromoBanner paints shadow outside ClipRRect and SenHongSmartHeaderBar keeps InkWell above white surface',
      (WidgetTester tester) async {
    final prevAdapter = DioClient.sharedDio.httpClientAdapter;
    DioClient.sharedDio.httpClientAdapter = _HomeBannerFakeAdapter();
    addTearDown(() {
      DioClient.sharedDio.httpClientAdapter = prevAdapter;
      PromotionRemoteDataSource.invalidateCampaignsCache(notify: false);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SenHongSmartHeaderBar(),
                SizedBox(height: 12),
                CurvedPromoBanner(),
                SizedBox(height: 12),
                CurvedPromoBanner(isDiagonalSlanted: true),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 200));

    // 1. Carousel promo card: Container có boxShadow bọc ngoài ClipRRect.
    final promoInkWell = find
        .descendant(
          of: find.byType(CurvedPromoBanner).first,
          matching: find.byType(InkWell),
        )
        .first;
    expect(
      tester.widget<InkWell>(promoInkWell).borderRadius,
      const BorderRadius.all(Radius.circular(20)),
    );
    final promoClip = find
        .ancestor(of: promoInkWell, matching: find.byType(ClipRRect))
        .first;
    expect(
      find.ancestor(
        of: promoClip,
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false)),
      ),
      findsOneWidget,
    );

    // 2. Diagonal slanted banner: Container có boxShadow bọc ngoài ClipRRect.
    final slantedClip = find
        .descendant(
          of: find.byType(CurvedPromoBanner).last,
          matching: find.byType(ClipRRect),
        )
        .first;
    expect(
      find.ancestor(
        of: slantedClip,
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            ((w.decoration as BoxDecoration).boxShadow?.isNotEmpty ?? false)),
      ),
      findsOneWidget,
    );

    // 3. SenHongSmartHeaderBar: Material(transparency) + InkWell nằm trong Container nền trắng.
    final searchInkWell = find
        .descendant(
          of: find.byType(SenHongSmartHeaderBar),
          matching: find.byType(InkWell),
        )
        .first;
    final searchMaterial = tester.widget<Material>(
      find.ancestor(of: searchInkWell, matching: find.byType(Material)).first,
    );
    expect(searchMaterial.type, MaterialType.transparency);
    expect(
      find.ancestor(
        of: find.ancestor(of: searchInkWell, matching: find.byType(Material)).first,
        matching: find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == Colors.white),
      ),
      findsOneWidget,
    );
  });
}
