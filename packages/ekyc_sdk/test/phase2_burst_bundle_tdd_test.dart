import 'dart:async';
import 'dart:typed_data';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CapturingNativeCameraClient implements NativeCameraClient {
  final StreamController<NativeCameraEvent> _ctrl =
      StreamController<NativeCameraEvent>.broadcast();

  String? capturedEkycSessionId;
  Map<String, dynamic>? capturedQualityConfig;
  String? capturedPlayIntegrityToken;

  @override
  Stream<NativeCameraEvent> get events => _ctrl.stream;

  @override
  Stream<NativeCameraEvent> eventsForSession(String sessionId) => _ctrl.stream;

  @override
  Future<NativeCameraSessionInfo> initialize({
    String lensDirection = 'front',
    int targetMaxWidth = 1080,
    int auxMaxWidth = 480,
    List<LivenessChallenge>? challenges,
    String? sessionId,
    String? ekycSessionId,
    Map<String, dynamic>? qualityConfig,
    String? playIntegrityToken,
  }) async {
    capturedEkycSessionId = ekycSessionId;
    capturedQualityConfig = qualityConfig;
    capturedPlayIntegrityToken = playIntegrityToken;
    return const NativeCameraSessionInfo(
      textureId: 1,
      previewWidth: 720,
      previewHeight: 1280,
      sensorOrientation: 90,
      cameraId: '1',
      lensFacing: 'FRONT',
      hardwareLevel: 'FULL',
    );
  }

  @override
  Future<void> startLivenessStream({List<LivenessChallenge>? challenges}) async {}

  @override
  Future<void> stopStream() async {}

  @override
  Future<NativeVerificationBundle> captureVerificationBundle() async {
    return NativeVerificationBundle(
      bestFrameJpegBytes: Uint8List.fromList([1, 2, 3, 4]),
      auxFramesJpegBytes: [Uint8List.fromList([5, 6])],
      burstFramesJpegBytes: [
        Uint8List.fromList([7, 8]),
        Uint8List.fromList([9, 10]),
      ],
      completedChallenges: const ['blink'],
      cameraAttestation: const {'platform': 'android'},
      qualityTelemetry: const {'sharpnessScore': 42.0},
    );
  }

  @override
  Future<void> setTorch(bool enabled) async {}

  @override
  Future<void> dispose({String? sessionId}) async {
    await _ctrl.close();
  }

  void emitCompleted() {
    _ctrl.add(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Done',
      stepNumber: 1,
      totalSteps: 1,
      progress: 1.0,
      completedChallenges: ['blink'],
      isCompleted: true,
    ));
  }
}

void main() {
  testWidgets('EkycCameraView forwards session binding and burst bundle',
      (tester) async {
    final client = _CapturingNativeCameraClient();
    NativeVerificationBundle? receivedBundle;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [LivenessChallenge.blink],
            ekycSessionId: 'sess-flutter-bind-1',
            qualityConfig: const {'requiredStableFrames': 6},
            playIntegrityToken: 'pi-tok-1',
            onCompletedWithBundle: (bundle) {
              receivedBundle = bundle;
            },
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(client.capturedEkycSessionId, 'sess-flutter-bind-1');
    expect(client.capturedQualityConfig?['requiredStableFrames'], 6);
    expect(client.capturedPlayIntegrityToken, 'pi-tok-1');

    client.emitCompleted();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(receivedBundle, isNotNull);
    expect(receivedBundle!.burstFramesJpegBytes.length, 2);
    expect(receivedBundle!.qualityTelemetry['sharpnessScore'], 42.0);
  });
}
