import 'dart:typed_data';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import '../../data/datasources/remote/biometric_remote_datasource.dart';
import '../../data/datasources/remote/ekyc_ai_remote_datasource.dart';

/// Người dùng chủ động hủy màn quét khuôn mặt — không phải lỗi hệ thống,
/// màn gọi nên hiển thị thông báo nhẹ thay vì "Giao dịch thất bại".
class BiometricCancelledException implements Exception {
  final String message;
  const BiometricCancelledException(
      [this.message =
          'Bạn đã hủy xác thực khuôn mặt bắt buộc theo QĐ 2345/QĐ-NHNN.']);

  @override
  String toString() => message;
}

class Qd2345BiometricHelper {
  Qd2345BiometricHelper._();

  /// Ngưỡng bắt buộc QĐ 2345 (>= 10tr/GD hoặc tổng ngày > 20tr), hoặc ngưỡng
  /// thấp hơn mà người dùng bật trong Cài đặt bảo mật.
  static Future<bool> isFaceScanRequired({
    required double amount,
    double dailySpent = 0,
  }) async {
    if (amount >= 10000000 || (dailySpent + amount) > 20000000) return true;
    try {
      final settings = await BiometricRemoteDataSource().getSettings();
      final enabled = settings['biometricPaymentEnabled'] as bool? ?? true;
      final threshold =
          (settings['biometricThresholdAmount'] as num?)?.toDouble() ??
              10000000.0;
      return enabled && amount >= threshold;
    } catch (_) {
      return false;
    }
  }

  /// Kiểm tra ngưỡng QĐ 2345 (>= 10tr hoặc tổng ngày > 20tr) hoặc ngưỡng cấu hình của user.
  /// Nếu cần, mở camera quét khuôn mặt eKYC AI và trả về `biometricToken`.
  static Future<String?> verifyIfNeeded(
    BuildContext context, {
    required double amount,
    double dailySpent = 0,
  }) async {
    final needFaceScan =
        await isFaceScanRequired(amount: amount, dailySpent: dailySpent);
    if (!needFaceScan) return null;
    if (!context.mounted) {
      throw Exception('Màn hình đã đóng trước khi xác thực khuôn mặt.');
    }
    return verifyFace(context);
  }

  /// Luôn mở camera liveness + đối soát 1:1 với mẫu khuôn mặt eKYC đã lưu,
  /// trả về `biometricToken` dùng cho giao dịch.
  static Future<String> verifyFace(BuildContext context) async {
    final aiDs = EkycAiRemoteDataSource();
    final session = await aiDs.createSession(purpose: 'TRANSACTION_QD2345');
    if (!context.mounted) {
      throw Exception('Màn hình đã đóng trước khi xác thực khuôn mặt.');
    }

    final captureResult = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (routeCtx) {
          // Chặn pop 2 lần (vừa bấm Hủy vừa chụp xong) — pop thừa sẽ đóng luôn
          // màn xác nhận giao dịch phía dưới.
          var closed = false;
          void close([Map<String, dynamic>? result]) {
            if (closed || !routeCtx.mounted) return;
            closed = true;
            Navigator.of(routeCtx).pop(result);
          }

          return Scaffold(
            backgroundColor: Colors.black,
            body: SafeArea(
              child: EkycCameraView(
                title: 'Xác Thực QĐ 2345',
                ekycSessionId: session.sessionId,
                challenges: session.challenges.isNotEmpty
                    ? session.challenges
                    : const [LivenessChallenge.blink],
                onCompletedWithBundle: (bundle) async {
                  if (closed) return;
                  final bytes = bundle.bestFrameJpegBytes.isNotEmpty
                      ? bundle.bestFrameJpegBytes
                      : await XFile(bundle.bestFramePath ?? '').readAsBytes();
                  close({
                    'selfie': bytes,
                    'auxFrames': bundle.auxFramesJpegBytes,
                    'burstFrames': bundle.burstFramesJpegBytes,
                    'challenges': bundle.completedChallenges,
                    'cameraAttestation': bundle.cameraAttestation,
                  });
                },
                onCancel: close,
              ),
            ),
          );
        },
      ),
    );

    if (captureResult == null || captureResult['selfie'] is! Uint8List) {
      throw const BiometricCancelledException();
    }

    final verifyRes = await aiDs.verifyFaceTransaction(
      session: session,
      selfieBytes: captureResult['selfie'] as Uint8List,
      auxFrames: captureResult['auxFrames'] as List<Uint8List>?,
      burstFrames: captureResult['burstFrames'] as List<Uint8List>?,
      challengesCompleted: captureResult['challenges'] as List<String>?,
      cameraAttestation:
          captureResult['cameraAttestation'] as Map<String, dynamic>?,
    );

    if (verifyRes.decision != EkycDecision.approved ||
        verifyRes.biometricProof == null ||
        verifyRes.biometricProof!.isEmpty) {
      throw Exception(verifyRes.errorMessage ??
          'Xác thực khuôn mặt không đạt chuẩn QĐ 2345/QĐ-NHNN.');
    }

    final bioRes = await BiometricRemoteDataSource().verify(
      metadata: {
        'biometricProof': verifyRes.biometricProof,
        'sessionId': verifyRes.sessionId,
        'similarity': verifyRes.similarity,
        'livenessScore': verifyRes.livenessScore,
      },
    );
    final token =
        bioRes['biometricToken']?.toString() ?? bioRes['pinToken']?.toString() ?? '';
    if (token.isEmpty) {
      throw Exception('Không nhận được mã xác thực sinh trắc học từ hệ thống.');
    }
    return token;
  }
}
