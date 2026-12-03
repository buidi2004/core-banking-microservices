import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import 'api_response.dart';

class PromotionRemoteDataSource {
  final Dio _dio;

  static Future<List<Map<String, dynamic>>>? _campaignsInFlight;
  static List<Map<String, dynamic>>? _campaignsCache;
  static DateTime? _campaignsCacheAt;
  static const Duration _campaignsCacheTtl = Duration(seconds: 60);

  /// Đọc đồng bộ cache campaigns nếu còn hạn (tránh banner nhảy chiều cao lúc mở màn).
  static List<Map<String, dynamic>>? get cachedCampaignsSync {
    final cached = _campaignsCache;
    final cachedAt = _campaignsCacheAt;
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _campaignsCacheTtl) {
      return cached;
    }
    return null;
  }

  /// Thông báo cho các widget banner tải lại ngay khi admin sửa từ Web hoặc kéo refresh.
  static final ValueNotifier<int> campaignsRevision = ValueNotifier<int>(0);

  static void invalidateCampaignsCache({bool notify = true}) {
    _campaignsInFlight = null;
    _campaignsCache = null;
    _campaignsCacheAt = null;
    if (notify) {
      campaignsRevision.value++;
    }
  }

  PromotionRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<Map<String, dynamic>>> getPromotions() async {
    final response = await _dio.get(ApiConstants.promotions);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Danh mục chiến dịch khuyến mãi đang chạy (notification-service /campaigns).
  /// Gộp request trùng lặp khi nhiều banner trên HomeScreen khởi tạo đồng thời.
  Future<List<Map<String, dynamic>>> getCampaigns({bool forceRefresh = false}) async {
    final useSharedCache = identical(_dio, DioClient.sharedDio);
    if (useSharedCache && !forceRefresh) {
      final cached = _campaignsCache;
      final cachedAt = _campaignsCacheAt;
      if (cached != null &&
          cachedAt != null &&
          DateTime.now().difference(cachedAt) < _campaignsCacheTtl) {
        return cached;
      }
      final inFlight = _campaignsInFlight;
      if (inFlight != null) {
        return await inFlight;
      }
    }

    final future = _fetchCampaigns();
    if (!useSharedCache) {
      return await future;
    }

    _campaignsInFlight = future;
    try {
      final result = await future;
      _campaignsCache = result;
      _campaignsCacheAt = DateTime.now();
      return result;
    } finally {
      if (identical(_campaignsInFlight, future)) {
        _campaignsInFlight = null;
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchCampaigns() async {
    final response = await _dio.get(ApiConstants.promotionCampaigns);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getMyVouchers() async {
    final response = await _dio.get(ApiConstants.myVouchers);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> apply({required String code, required double orderAmount}) async {
    final response = await _dio.post(
      ApiConstants.applyPromotion,
      queryParameters: {'code': code, 'orderAmount': orderAmount},
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> redeem(String code) async {
    final response = await _dio.post(
      ApiConstants.redeemPromotion,
      queryParameters: {'code': code},
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }
}
