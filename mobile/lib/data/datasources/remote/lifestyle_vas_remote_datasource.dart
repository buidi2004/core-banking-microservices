import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import 'api_response.dart';

class LifestyleVasRemoteDataSource {
  final Dio _dio;

  LifestyleVasRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<Map<String, dynamic>>> getFlightDeals() async {
    final response = await _dio.get(ApiConstants.lifestyleFlightsDeals);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> bookFlight({
    required String sku,
    bool addInsurance = false,
    bool addExtraBaggage = false,
  }) async {
    final response = await _dio.post(
      ApiConstants.lifestyleFlightsBook,
      data: {
        'sku': sku,
        'addInsurance': addInsurance,
        'addExtraBaggage': addExtraBaggage,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> quoteInsurance({
    required int serviceType,
    required int monthlyIncome,
    required int durationMonths,
    required int subsidyRate,
  }) async {
    final response = await _dio.post(
      ApiConstants.lifestyleInsuranceQuote,
      data: {
        'serviceType': serviceType,
        'monthlyIncome': monthlyIncome,
        'durationMonths': durationMonths,
        'subsidyRate': subsidyRate,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> payInsurance({
    required int serviceType,
    required int monthlyIncome,
    required int durationMonths,
    required int subsidyRate,
    required String bhxhCode,
    required String fullName,
    String? cccd,
    String? province,
  }) async {
    final response = await _dio.post(
      ApiConstants.lifestyleInsurancePay,
      data: {
        'serviceType': serviceType,
        'monthlyIncome': monthlyIncome,
        'durationMonths': durationMonths,
        'subsidyRate': subsidyRate,
        'bhxhCode': bhxhCode.trim(),
        'fullName': fullName.trim(),
        if (cccd != null && cccd.trim().isNotEmpty) 'cccd': cccd.trim(),
        if (province != null && province.trim().isNotEmpty) 'province': province.trim(),
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> getTelcoPackages() async {
    final response = await _dio.get(ApiConstants.lifestyleTelcoPackages);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> orderTelco({
    required String orderType,
    required String telco,
    required String phoneNumber,
    String? sku,
    String? packageCode,
    int? amountVnd,
  }) async {
    final normalizedType = orderType.toUpperCase();
    final effectiveSku = (sku != null && sku.trim().isNotEmpty)
        ? sku.trim()
        : (packageCode != null && packageCode.trim().isNotEmpty)
            ? packageCode.trim()
            : (normalizedType == 'TOPUP' && amountVnd != null && amountVnd >= 1000)
                ? 'TOPUP-${amountVnd ~/ 1000}K'
                : '';
    final response = await _dio.post(
      ApiConstants.lifestyleTelcoOrders,
      data: {
        'orderType': normalizedType,
        'telco': telco,
        'phoneNumber': phoneNumber.trim(),
        if (effectiveSku.isNotEmpty) 'sku': effectiveSku,
        if (effectiveSku.isNotEmpty) 'packageCode': effectiveSku,
        if (amountVnd != null && amountVnd > 0) 'amountVnd': amountVnd,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> orderGameCard({
    required String publisher,
    required int amountVnd,
    String? sku,
    String? phoneNumber,
  }) async {
    final normalizedPub =
        publisher.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]+'), '-');
    final effectiveSku = (sku != null && sku.trim().isNotEmpty)
        ? sku.trim()
        : (normalizedPub == 'GARENA' && amountVnd == 100000)
            ? 'GARENA-100K'
            : '$normalizedPub-${amountVnd ~/ 1000}K';
    final response = await _dio.post(
      ApiConstants.lifestyleGamecardOrders,
      data: {
        'orderType': 'GAMECARD',
        'telco': publisher.trim(),
        'publisher': publisher.trim(),
        'sku': effectiveSku,
        'amountVnd': amountVnd,
        if (phoneNumber != null && phoneNumber.trim().isNotEmpty)
          'phoneNumber': phoneNumber.trim(),
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> listMyOrders() async {
    final response = await _dio.get(ApiConstants.lifestyleOrders);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
