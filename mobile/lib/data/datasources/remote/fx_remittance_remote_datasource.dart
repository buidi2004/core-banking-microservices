import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import 'api_response.dart';

class FxRemittanceRemoteDataSource {
  final Dio _dio;

  FxRemittanceRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<List<Map<String, dynamic>>> getRates() async {
    final response = await _dio.get(ApiConstants.fxRates);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> createQuote({
    required String currency,
    required double foreignAmount,
  }) async {
    final response = await _dio.post(
      ApiConstants.fxQuotes,
      data: {
        'currency': currency.toUpperCase(),
        'foreignAmount': foreignAmount,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> submitSwiftTransfer({
    String? quoteId,
    required String currency,
    required double foreignAmount,
    required String beneficiaryName,
    required String beneficiaryAccount,
    required String swiftCode,
    required String bankName,
    required String countryCode,
    required String purpose,
  }) async {
    final response = await _dio.post(
      ApiConstants.remittanceSwift,
      data: {
        if (quoteId != null && quoteId.isNotEmpty) 'quoteId': quoteId,
        'currency': currency.toUpperCase(),
        'foreignAmount': foreignAmount,
        'beneficiaryName': beneficiaryName.trim(),
        'beneficiaryAccount': beneficiaryAccount.trim(),
        'swiftCode': swiftCode.trim().toUpperCase(),
        'bankName': bankName.trim(),
        'countryCode': countryCode.trim().toUpperCase(),
        'purpose': purpose,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> listTransfers() async {
    final response = await _dio.get(ApiConstants.remittanceSwift);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }
}
