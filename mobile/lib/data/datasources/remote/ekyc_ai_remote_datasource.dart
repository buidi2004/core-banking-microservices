import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/app_secure_storage.dart';

/// DataSource kết nối tới Sen Hồng eKYC AI Microservice qua API Gateway.
/// Tích hợp toàn diện bộ SDK ekyc_sdk:
/// - Mã hóa lai AES-256-GCM + RSA-OAEP-SHA256
/// - Chống Replay Attack bằng nonce sử dụng 1 lần (Redis TTL cấu hình 15 phút)
/// - Xác thực Passive Liveness (MiniFASNetV2) & So khớp khuôn mặt (ArcFace 512-d)
class EkycAiRemoteDataSource {
  final Dio _dio;
  final FlutterSecureStorage _storage;
  final HybridCryptoClient _cryptoClient;

  EkycAiRemoteDataSource({
    Dio? dio,
    FlutterSecureStorage? storage,
    String? serverPublicKeyPem,
  })  : _dio = dio ?? DioClient().dio,
        _storage = storage ?? AppSecureStorage.instance,
        _cryptoClient = HybridCryptoClient(
          serverPublicKey: PemUtils.parseRsaPublicKey(
            serverPublicKeyPem ?? ApiConstants.ekycServerPublicKeyPem,
          ),
        );

  /// Kiểm tra trạng thái AI Pipeline (GPU/ONNX Runtime & Redis Session)
  Future<Map<String, dynamic>> checkHealth() async {
    final response = await _dio.get(ApiConstants.ekycAiHealth);
    return Map<String, dynamic>.from(response.data as Map);
  }

  /// Khởi tạo phiên eKYC bảo mật với Redis TTL 15 phút
  Future<EkycSession> createSession({
    String? userId,
    String purpose = 'EKYC_ONBOARDING',
  }) async {
    String? uid = userId;
    if (uid == null || uid.isEmpty) {
      uid = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyUserId);
    }
    if (uid == null || uid.trim().isEmpty) {
      throw StateError(
        'Không tìm thấy định danh tài khoản (userId). Vui lòng đăng nhập lại trước khi thực hiện eKYC.',
      );
    }

    final response = await _dio.post(
      ApiConstants.ekycAiSession,
      data: {
        'userId': uid,
        if (purpose != 'EKYC_ONBOARDING') 'purpose': purpose,
      },
    );

    final data = Map<String, dynamic>.from(response.data as Map);
    return EkycSession.fromJson(data);
  }

  /// Gửi dữ liệu sinh trắc học đã mã hóa lai (AES-256-GCM + RSA-OAEP)
  Future<EkycVerificationResult> verifyBiometrics({
    required EkycSession session,
    required Uint8List selfieBytes,
    required Uint8List chipPhotoBytes,
    Uint8List? frontImageBytes,
    Uint8List? backImageBytes,
    String? documentNumber,
    String? expiryDate,
    List<Uint8List>? auxFrames,
    List<Uint8List>? burstFrames,
    List<String>? challengesCompleted,
    Map<String, dynamic>? nfcData,
    Map<String, dynamic>? paEvidence,
    Map<String, dynamic>? cameraAttestation,
  }) async {
    final safeSelfie = await _prepareIfLarge(selfieBytes);
    final safeChip = await _prepareIfLarge(chipPhotoBytes);
    final safeFront = frontImageBytes != null ? await _prepareIfLarge(frontImageBytes) : null;
    final safeBack = backImageBytes != null ? await _prepareIfLarge(backImageBytes) : null;

    final innerPayload = {
      'selfie': base64Encode(safeSelfie),
      'chipPhoto': base64Encode(safeChip),
      if (safeFront != null) 'frontImage': base64Encode(safeFront),
      if (safeBack != null) 'backImage': base64Encode(safeBack),
      if (documentNumber != null && documentNumber.isNotEmpty)
        'documentNumber': documentNumber,
      if (expiryDate != null && expiryDate.isNotEmpty)
        'expiryDate': expiryDate,
      if (auxFrames != null && auxFrames.isNotEmpty)
        'auxFrames': auxFrames.take(3).map(base64Encode).toList(),
      if (burstFrames != null && burstFrames.isNotEmpty)
        'burstFrames': burstFrames.take(3).map(base64Encode).toList(),
      if (challengesCompleted != null && challengesCompleted.isNotEmpty)
        'challengesCompleted': challengesCompleted,
      if (nfcData != null && nfcData.isNotEmpty) 'nfcData': nfcData,
      if (paEvidence != null && paEvidence.isNotEmpty) 'paEvidence': paEvidence,
      if (cameraAttestation != null && cameraAttestation.isNotEmpty)
        'cameraAttestation': cameraAttestation,
    };

    return _postEncryptedVerify(
      path: ApiConstants.ekycAiVerify,
      session: session,
      innerPayload: innerPayload,
    );
  }

  /// Xác thực khuôn mặt 1:1 cho giao dịch >= 10.000.000 VND theo QĐ 2345/QĐ-NHNN
  Future<EkycVerificationResult> verifyFaceTransaction({
    required EkycSession session,
    required Uint8List selfieBytes,
    List<Uint8List>? auxFrames,
    List<Uint8List>? burstFrames,
    List<String>? challengesCompleted,
    Map<String, dynamic>? cameraAttestation,
  }) async {
    final safeSelfie = await _prepareIfLarge(selfieBytes);
    final innerPayload = {
      'selfie': base64Encode(safeSelfie),
      if (auxFrames != null && auxFrames.isNotEmpty)
        'auxFrames': auxFrames.take(3).map(base64Encode).toList(),
      if (burstFrames != null && burstFrames.isNotEmpty)
        'burstFrames': burstFrames.take(3).map(base64Encode).toList(),
      if (challengesCompleted != null && challengesCompleted.isNotEmpty)
        'challengesCompleted': challengesCompleted,
      if (cameraAttestation != null && cameraAttestation.isNotEmpty)
        'cameraAttestation': cameraAttestation,
    };

    return _postEncryptedVerify(
      path: ApiConstants.ekycAiFaceVerify,
      session: session,
      innerPayload: innerPayload,
    );
  }

  Future<EkycVerificationResult> _postEncryptedVerify({
    required String path,
    required EkycSession session,
    required Map<String, dynamic> innerPayload,
  }) async {
    final encryptedEnvelope = _cryptoClient.encryptPayload(
      sessionId: session.sessionId,
      nonce: session.nonce,
      payload: innerPayload,
    );

    final response = await _dio.post(
      path,
      data: encryptedEnvelope,
    );

    final data = Map<String, dynamic>.from(response.data as Map);
    return EkycVerificationResult.fromJson(data);
  }

  Future<Uint8List> _prepareIfLarge(Uint8List rawBytes) async {
    // Chỉ bỏ qua mảng byte giả lập rất nhỏ trong unit test; mọi ảnh thật từ camera
    // đều được chuẩn hóa qua EkycImageUtils.prepareImageBytes để khử lỗi xoay ngang EXIF.
    if (rawBytes.length <= 128) return rawBytes;
    try {
      return await EkycImageUtils.prepareImageBytes(rawBytes, targetWidth: 1080);
    } catch (_) {
      return rawBytes;
    }
  }
}
