import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import 'api_response.dart';

class CardRemoteDataSource {
  final Dio _dio;

  CardRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<Map<String, dynamic>>> getCards() async {
    final response = await _dio.get(ApiConstants.cards);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<Map<String, dynamic>> issueCard({
    required String type,
    bool physical = false,
    String? deliveryAddress,
  }) async {
    final response = await _dio.post(
      ApiConstants.cardIssue,
      data: {
        'type': type,
        'physical': physical,
        'deliveryAddress': deliveryAddress,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> updateStatus(String cardId, String status) async {
    final response = await _dio.patch(
      ApiConstants.cardStatus(cardId),
      data: {'status': status},
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> updateSettings(
    String cardId, {
    bool? onlinePayment,
    bool? intlPayment,
    bool? contactless,
    bool? atmWithdraw,
    num? limit,
  }) async {
    final response = await _dio.put(
      ApiConstants.cardSettings(cardId),
      data: {
        if (onlinePayment != null) 'onlinePayment': onlinePayment,
        if (intlPayment != null) 'intlPayment': intlPayment,
        if (contactless != null) 'contactless': contactless,
        if (atmWithdraw != null) 'atmWithdraw': atmWithdraw,
        if (limit != null) 'limit': limit,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> authorizeCard(
    String cardId, {
    required int amountVnd,
    required String channel,
    String currency = 'VND',
    String? merchantId,
    String? mcc,
    String? stan,
    String? rrn,
    bool pinBlockVerified = true,
    bool international = false,
    String? idempotencyKey,
  }) async {
    final idem = idempotencyKey ?? 'mob-auth-${DateTime.now().microsecondsSinceEpoch}';
    final response = await _dio.post(
      ApiConstants.cardAuthorize(cardId),
      options: Options(headers: {'X-Idempotency-Key': idem}),
      data: {
        'amountVnd': amountVnd,
        'currency': currency,
        'channel': channel,
        if (merchantId != null) 'merchantId': merchantId,
        if (mcc != null) 'mcc': mcc,
        if (stan != null) 'stan': stan,
        if (rrn != null) 'rrn': rrn,
        'pinBlockVerified': pinBlockVerified,
        'international': international,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }
}

