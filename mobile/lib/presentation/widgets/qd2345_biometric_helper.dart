import 'dart:typed_data';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import '../../data/datasources/remote/biometric_remote_datasource.dart';
import '../../data/datasources/remote/ekyc_ai_remote_datasource.dart';

class Qd2345BiometricHelper {
  Qd2345BiometricHelper._();

  /// Kiểm tra ngưỡng QĐ 2345 (>= 10tr hoặc tổng ngày > 20tr) hoặc ngưỡng cấu hình của user.
  /// Nếu cần, mở camera quét khuôn mặt eKYC AI và trả về `biometricToken`.
  static Future<String?> verifyIfNeeded(
    BuildContext context, {
    required double amount,
    double dailySpent = 0,
  }) async {
    bool needFaceScan = amount >= 10000000 || (dailySpent + amount) > 20000000;
    if (!needFaceScan) {
      try {
        final settings = await BiometricRemoteDataSource().getSettings();
        final enabled = settings['biometricPaymentEnabled'] as bool? ?? true;
        final threshold = (settings['biometricThresholdAmount'] as num?)?.toDouble() ?? 10000000.0;
        if (enabled && amount >= threshold) {
          needFaceScan = true;
        }
      } catch (_) {}
    }

    if (!needFaceScan) return null;
    if (!context.mounted) {
      throw Exception('Màn hình đã đóng trước khi xác thực khuôn mặt.');
    }

    final aiDs = EkycAiRemoteDataSource();
    final session = await aiDs.createSession(purpose: 'TRANSACTION_QD2345');
    if (!context.mounted) {
      throw Exception('Màn hình đã đóng trước khi xác thực khuôn mặt.');
    }

    final captureResult = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (routeCtx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: const Text('Xác Thực Khuôn Mặt QĐ 2345'),
          ),
          body: SafeArea(
            child: EkycCameraView(
              challenges: session.challenges.isNotEmpty
                  ? session.challenges
                  : const [LivenessChallenge.blink],
              onCompletedWithDetails: (bestFrame, auxFrames, completedChallenges) async {
                final bytes = await bestFrame.readAsBytes();
                if (routeCtx.mounted) {
                  Navigator.of(routeCtx).pop({
                    'selfie': bytes,
                    'auxFrames': auxFrames,
                    'challenges': completedChallenges,
                  });
                }
              },
              onCancel: () => Navigator.of(routeCtx).pop(),
            ),
          ),
        ),
      ),
    );

    if (captureResult == null || captureResult['selfie'] is! Uint8List) {
      throw Exception('Bạn đã hủy xác thực khuôn mặt bắt buộc theo QĐ 2345/QĐ-NHNN.');
    }

    final verifyRes = await aiDs.verifyFaceTransaction(
      session: session,
      selfieBytes: captureResult['selfie'] as Uint8List,
      auxFrames: captureResult['auxFrames'] as List<Uint8List>?,
      challengesCompleted: captureResult['challenges'] as List<String>?,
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
