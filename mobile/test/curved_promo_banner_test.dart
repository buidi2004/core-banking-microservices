import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_carousel_widget/flutter_carousel_widget.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/data/datasources/remote/promotion_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/banner_image_helper.dart';
import 'package:sen_hong_bank/presentation/widgets/curved_promo_banner.dart';

class _FakeBannerAdapter implements HttpClientAdapter {
  List<Map<String, dynamic>> campaigns = const [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': campaigns}),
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

  group('CurvedPromoBanner (nội dung thật từ Backend /campaigns)', () {
    setUp(() {
      PromotionRemoteDataSource.invalidateCampaignsCache(notify: false);
    });

    testWidgets('ẩn banner khi chưa tải được campaign (không còn quảng cáo giả)',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CurvedPromoBanner(),
          ),
        ),
      );
      // Cho phép future lỗi mạng hoàn tất (không có backend trong môi trường test)
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Dữ liệu mock đã bị loại bỏ: khi API không khả dụng, banner ẩn đi
      // thay vì hiển thị quảng cáo thương hiệu hardcode (ZARA/NIKE/GUCCI...).
      expect(find.byType(FlutterCarousel), findsNothing);
      expect(find.textContaining('ZARA'), findsNothing);
      expect(find.textContaining('NIKE'), findsNothing);
      expect(find.textContaining('GUCCI'), findsNothing);
    });

    testWidgets('biến thể diagonal slanted cũng ẩn khi không có dữ liệu',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: CurvedPromoBanner(isDiagonalSlanted: true),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(CurvedPromoBanner), findsOneWidget);
      expect(find.byType(FlutterCarousel), findsNothing);
    });

    testWidgets(
        'hiển thị banner thuần ảnh từ CMS không phủ chữ/lớp mờ, bấm vào ảnh điều hướng đúng targetRoute và cập nhật khi invalidate cache',
        (WidgetTester tester) async {
      final prevAdapter = DioClient.sharedDio.httpClientAdapter;
      final fakeAdapter = _FakeBannerAdapter()
        ..campaigns = [
          {
            'id': 'camp-1',
            'name': 'Giới Thiệu Bạn Bè — Nhận 100K',
            'type': 'REFERRAL',
            'category': 'referral',
            'placement': 'HOME_CAROUSEL',
            'displayOrder': 1,
            'badgeText': 'MỜI BẠN NHẬN QUÀ',
            'highlightText': 'TỪ SEN HỒNG BANK',
            'buttonText': 'Mời bạn bè',
            'targetRoute': '/referral',
            'imageUrl': 'assets/images/banners/vietnam_halong_bay.jpg',
            'rewardAmount': 100000,
            'rulesJson':
                '{"category":"referral","badge":"MỜI BẠN NHẬN QUÀ","buttonText":"Mời bạn bè","route":"/referral"}',
          }
        ];
      DioClient.sharedDio.httpClientAdapter = fakeAdapter;
      addTearDown(() {
        DioClient.sharedDio.httpClientAdapter = prevAdapter;
        PromotionRemoteDataSource.invalidateCampaignsCache(notify: false);
      });

      String? navigatedTo;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: CurvedPromoBanner()),
          ),
          GoRoute(
            path: '/referral',
            builder: (_, __) {
              navigatedTo = '/referral';
              return const Scaffold(body: Text('REFERRAL_TARGET'));
            },
          ),
          GoRoute(
            path: '/deposit',
            builder: (_, __) {
              navigatedTo = '/deposit';
              return const Scaffold(body: Text('DEPOSIT_TARGET'));
            },
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // Dải banner chỉ hiển thị ảnh sạch — không chèn chữ đè hay nút phụ
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('MỜI BẠN NHẬN QUÀ'), findsNothing);
      expect(find.text('GIỚI THIỆU BẠN BÈ — NHẬN 100K'), findsNothing);
      expect(find.text('THƯỞNG 100K'), findsNothing);
      expect(find.text('MỜI BẠN BÈ'), findsNothing);

      // Cập nhật banner mới từ Web và invalidate cache -> tự cập nhật tức thì sang route mới
      fakeAdapter.campaigns = [
        {
          'id': 'camp-2',
          'name': 'Banner Tết Siêu Khủng',
          'type': 'DEPOSIT',
          'category': 'deposit',
          'placement': 'ALL',
          'displayOrder': 1,
          'targetRoute': '/deposit',
          'imageUrl': 'assets/images/banners/clean_visa_banner.webp',
          'rewardAmount': 250000,
          'rulesJson': '{"route":"/deposit"}',
        }
      ];
      PromotionRemoteDataSource.invalidateCampaignsCache();
      await tester.pumpAndSettle();

      expect(find.text('BANNER TẾT SIÊU KHỦNG'), findsNothing);
      await tester.tap(find.byType(InkWell).first);
      await tester.pumpAndSettle();
      expect(navigatedTo, '/deposit');
      expect(find.text('DEPOSIT_TARGET'), findsOneWidget);
    });

    test('resolveBannerImageUrl chuẩn hóa đúng /promotions/media và https', () {
      final prevBase = DioClient.sharedDio.options.baseUrl;
      DioClient.sharedDio.options.baseUrl = 'https://demo.senhong.vn/api/v1/';
      addTearDown(() => DioClient.sharedDio.options.baseUrl = prevBase);

      expect(
        resolveBannerImageUrl('/promotions/media/abc-123'),
        'https://demo.senhong.vn/api/v1/promotions/media/abc-123',
      );
      expect(
        resolveBannerImageUrl('/api/v1/promotions/media/abc-123'),
        'https://demo.senhong.vn/api/v1/promotions/media/abc-123',
      );
      expect(
        resolveBannerImageUrl('https://cdn.example.com/banner.webp'),
        'https://cdn.example.com/banner.webp',
      );
      expect(resolveBannerImageUrl('assets/images/banners/halong_bay.webp'), isNull);
    });
  });
}
