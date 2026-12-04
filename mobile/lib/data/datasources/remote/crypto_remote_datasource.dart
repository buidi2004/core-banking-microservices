import 'package:dio/dio.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/dio_client.dart';
import 'api_response.dart';

class CryptoRemoteDataSource {
  final Dio _dio;

  CryptoRemoteDataSource({Dio? dio}) : _dio = dio ?? DioClient().dio;

  Future<Map<String, dynamic>> getStatus() async {
    final res = await _dio.get(ApiConstants.cryptoSmartOtpStatus);
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> activate({
    required String smartOtpPin,
    String? deviceId,
    String? deviceName,
    String? signerName,
    bool biometricBinding = true,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoSmartOtpActivate,
      data: {
        'smartOtpPin': smartOtpPin,
        if (deviceId != null) 'deviceId': deviceId,
        if (deviceName != null) 'deviceName': deviceName,
        if (signerName != null) 'signerName': signerName,
        'biometricBinding': biometricBinding,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<void> changePin({required String oldPin, required String newPin}) async {
    final res = await _dio.post(
      ApiConstants.cryptoSmartOtpChangePin,
      data: {'oldPin': oldPin, 'newPin': newPin},
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  Future<Map<String, dynamic>> toggleSettings({
    bool? smartOtpEnabled,
    bool? biometricBinding,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoSmartOtpToggle,
      data: {
        if (smartOtpEnabled != null) 'smartOtpEnabled': smartOtpEnabled,
        if (biometricBinding != null) 'biometricBinding': biometricBinding,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> syncTime() async {
    final res = await _dio.post(ApiConstants.cryptoSmartOtpSync);
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> generateOtp({
    String? smartOtpPin,
    String? transactionChallenge,
    bool biometricVerified = false,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoSmartOtpGenerate,
      data: {
        if (smartOtpPin != null) 'smartOtpPin': smartOtpPin,
        if (transactionChallenge != null) 'transactionChallenge': transactionChallenge,
        'biometricVerified': biometricVerified,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> verifyOtp({
    required String otpCode,
    String? transactionChallenge,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoSmartOtpVerify,
      data: {
        'otpCode': otpCode,
        if (transactionChallenge != null) 'transactionChallenge': transactionChallenge,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> signPayload({
    required String entityType,
    required String entityId,
    required String payloadText,
    String? title,
    int? amountVnd,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoPkiSign,
      data: {
        'entityType': entityType,
        'entityId': entityId,
        'payloadText': payloadText,
        if (title != null) 'title': title,
        if (amountVnd != null) 'amountVnd': amountVnd,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> getSigningLogs() async {
    final res = await _dio.get(ApiConstants.cryptoPkiLogs);
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! List) throw apiException(json);
    return (json['data'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, dynamic>> signReceipt({
    required String transactionId,
    String? transactionCode,
    int? amountVnd,
    String currency = 'VND',
    String? txType,
    String? sourceWalletId,
    String? targetWalletId,
    String? note,
    String? occurredAt,
    String? signerName,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoSignReceipt(transactionId),
      data: {
        if (transactionCode != null) 'transactionCode': transactionCode,
        if (amountVnd != null) 'amountVnd': amountVnd,
        'currency': currency,
        if (txType != null) 'txType': txType,
        if (sourceWalletId != null) 'sourceWalletId': sourceWalletId,
        if (targetWalletId != null) 'targetWalletId': targetWalletId,
        if (note != null) 'note': note,
        if (occurredAt != null) 'occurredAt': occurredAt,
        if (signerName != null) 'signerName': signerName,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }

  Future<Map<String, dynamic>> verifySignature({
    required String payloadText,
    required String signatureBase64,
    required String publicKeyBase64,
  }) async {
    final res = await _dio.post(
      ApiConstants.cryptoPkiVerify,
      data: {
        'payloadText': payloadText,
        'signatureBase64': signatureBase64,
        'publicKeyBase64': publicKeyBase64,
      },
    );
    final json = Map<String, dynamic>.from(res.data as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }
}
