import 'dart:async';
import 'dart:typed_data';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ActiveLivenessFakeCameraClient
    implements NativeCameraClient, ScreenFillLightCapable {
  final StreamController<NativeCameraEvent> _ctrl =
      StreamController<NativeCameraEvent>.broadcast();

  bool throwOnceOnCapture = false;
  int startStreamCount = 0;
  int captureBundleCount = 0;
  int disposeCount = 0;
  final List<bool> fillLightCalls = [];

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
  Future<void> startLivenessStream({List<LivenessChallenge>? challenges}) async {
    startStreamCount++;
  }

  @override
  Future<void> stopStream() async {}

  @override
  Future<NativeVerificationBundle> captureVerificationBundle() async {
    captureBundleCount++;
    if (throwOnceOnCapture) {
      throwOnceOnCapture = false;
      throw StateError('Simulated ImageCapture busy');
    }
    return NativeVerificationBundle(
      bestFrameJpegBytes: Uint8List.fromList([1, 2, 3, 4]),
      auxFramesJpegBytes: [Uint8List.fromList([5, 6])],
      burstFramesJpegBytes: [Uint8List.fromList([7, 8])],
      completedChallenges: const ['blink', 'turn_left', 'smile'],
      cameraAttestation: const {'platform': 'android'},
    );
  }

  @override
  Future<void> setTorch(bool enabled) async {}

  @override
  Future<void> setScreenFillLight(bool enabled) async {
    fillLightCalls.add(enabled);
  }

  @override
  Future<void> dispose({String? sessionId}) async {
    disposeCount++;
    await _ctrl.close();
  }

  void emitEvent(NativeCameraEvent event) => _ctrl.add(event);
}

void main() {
  testWidgets('EkycCameraView switches overlay to bright fill light & high-contrast dark text on TOO_DARK',
      (tester) async {
    final client = _ActiveLivenessFakeCameraClient();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [LivenessChallenge.turnLeft],
            title: 'Xác thực khuôn mặt',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'TOO_DARK',
      hintMessage: 'Ánh sáng hơi yếu — đang tăng sáng màn hình',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'turn_left',
      completedChallenges: [],
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final hintText = tester.widget<Text>(
      find.text('Ánh sáng hơi yếu — đang tăng sáng màn hình'),
    );
    expect(hintText.style?.color, isNot(Colors.white));
    expect(hintText.style?.color?.computeLuminance(), lessThan(0.25));

    await client.dispose();
  });

  testWidgets('EkycCameraView displays directional warning state for WRONG_TURN_DIRECTION',
      (tester) async {
    final client = _ActiveLivenessFakeCameraClient();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [LivenessChallenge.turnLeft],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'WRONG_TURN_DIRECTION',
      hintMessage: 'Bạn đang quay nhầm chiều — vui lòng nghiêng sang trái',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'turn_left',
      completedChallenges: [],
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Điều chỉnh vị trí khuôn mặt'), findsOneWidget);
    expect(
      find.text('Bạn đang quay nhầm chiều — vui lòng nghiêng sang trái'),
      findsOneWidget,
    );

    await client.dispose();
  });

  testWidgets('EkycCameraView recovers cleanly when bundle capture throws once then succeeds',
      (tester) async {
    final client = _ActiveLivenessFakeCameraClient()..throwOnceOnCapture = true;
    NativeVerificationBundle? completedBundle;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [
              LivenessChallenge.blink,
              LivenessChallenge.turnLeft,
              LivenessChallenge.smile,
            ],
            onCompletedWithBundle: (b) => completedBundle = b,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(client.startStreamCount, 1);

    // Lan 1: COMPLETED nhung capture nem loi -> tu dong khoi dong lai stream
    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Hoàn tất',
      stepNumber: 3,
      totalSteps: 3,
      progress: 1.0,
      completedChallenges: ['blink', 'turn_left', 'smile'],
      isCompleted: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(completedBundle, isNull);
    expect(client.captureBundleCount, 1);
    expect(client.startStreamCount, 2);

    // Lan 2: COMPLETED thanh cong
    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Hoàn tất',
      stepNumber: 3,
      totalSteps: 3,
      progress: 1.0,
      completedChallenges: ['blink', 'turn_left', 'smile'],
      isCompleted: true,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(completedBundle, isNotNull);
    expect(completedBundle!.completedChallenges, ['blink', 'turn_left', 'smile']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(client.disposeCount, greaterThanOrEqualTo(1));
  });

  testWidgets(
      'EkycCameraView latches screen fill-light in dim rooms (even on NO_FACE) without flicker and supports manual toggle',
      (tester) async {
    final client = _ActiveLivenessFakeCameraClient();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [LivenessChallenge.blink],
            title: 'Xác thực khuôn mặt',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Phòng tối chưa thấy mặt (NO_FACE + meanBrightness = 52 < 72) -> tự bật đèn bù sáng
    client.emitEvent(const NativeCameraEvent(
      faceDetected: false,
      inOval: false,
      hintCode: 'NO_FACE',
      hintMessage: 'Không tìm thấy khuôn mặt',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      meanBrightness: 52.0,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(client.fillLightCalls, [true]);
    final hintWhenDark = tester.widget<Text>(find.text('Không tìm thấy khuôn mặt'));
    expect(hintWhenDark.style?.color?.computeLuminance(), lessThan(0.25));

    // Frame kế tiếp sáng lên 98 (nhờ đèn màn hình) -> KHÔNG tắt đèn (chống nhấp nháy!)
    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'CHALLENGE',
      hintMessage: 'Vui lòng nháy mắt tự nhiên',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'blink',
      meanBrightness: 98.0,
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final hintAfterBrighten =
        tester.widget<Text>(find.text('Vui lòng nháy mắt tự nhiên'));
    expect(hintAfterBrighten.style?.color?.computeLuminance(), lessThan(0.25));
    expect(client.fillLightCalls, [true]);

    // Bấm nút tắt đèn bù sáng thủ công -> chuyển về nền tối + báo native
    await tester.tap(find.byTooltip('Đèn bù sáng màn hình'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(client.fillLightCalls, [true, false]);
    final hintManualOff =
        tester.widget<Text>(find.text('Vui lòng nháy mắt tự nhiên'));
    expect(hintManualOff.style?.color, Colors.white);

    await client.dispose();
  });

  testWidgets(
      'EkycCameraView debounces a single transient TOO_BLURRY frame and shows warning only on consecutive blur',
      (tester) async {
    final client = _ActiveLivenessFakeCameraClient();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EkycCameraView(
            cameraClient: client,
            challenges: const [LivenessChallenge.blink],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'CHALLENGE',
      hintMessage: 'Vui lòng nháy mắt tự nhiên',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'blink',
    ));
    await tester.pump();

    // 1 frame TOO_BLURRY thoáng qua -> không nhảy cảnh báo
    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'TOO_BLURRY',
      hintMessage: 'Ảnh hơi mờ, vui lòng giữ yên điện thoại',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'blink',
    ));
    await tester.pump();
    expect(find.text('Vui lòng nháy mắt tự nhiên'), findsOneWidget);
    expect(find.text('Ảnh hơi mờ, vui lòng giữ yên điện thoại'), findsNothing);

    // Frame thứ 2 liên tiếp vẫn mờ -> mới hiển thị cảnh báo
    client.emitEvent(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'TOO_BLURRY',
      hintMessage: 'Ảnh hơi mờ, vui lòng giữ yên điện thoại',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      currentChallenge: 'blink',
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Ảnh hơi mờ, vui lòng giữ yên điện thoại'), findsOneWidget);

    await client.dispose();
  });

  test('computeFacePreviewRect avoids 1.62x cover zoom-crop on 20:9 phone and aligns 1:1 with circleCenter', () {
    const viewport = Size(390, 844);
    const circleRadius = 132.6;
    const circleCenter = Offset(195, 354.5);

    final rect = computeFacePreviewRect(
      viewport: viewport,
      circleCenter: circleCenter,
      circleRadius: circleRadius,
      previewWidth: 720,
      previewHeight: 960,
    );

    // Không bị phóng to thành ~633px như BoxFit.cover mà giữ đúng 390px khớp màn hình
    expect(rect.width, closeTo(390.0, 0.5));
    expect(rect.height, closeTo(520.0, 0.5));
    // Điểm (0.5*W, 0.45*H) của preview trùng khớp tâm vòng tròn
    expect(rect.left + rect.width * 0.5, closeTo(circleCenter.dx, 0.01));
    expect(rect.top + rect.height * 0.45, closeTo(circleCenter.dy, 0.01));
    // Phủ kín toàn bộ hình tròn cả 4 phía
    expect(rect.left, lessThanOrEqualTo(circleCenter.dx - circleRadius));
    expect(rect.right, greaterThanOrEqualTo(circleCenter.dx + circleRadius));
    expect(rect.top, lessThanOrEqualTo(circleCenter.dy - circleRadius));
    expect(rect.bottom, greaterThanOrEqualTo(circleCenter.dy + circleRadius));
  });
}
