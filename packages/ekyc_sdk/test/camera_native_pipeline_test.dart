import 'dart:async';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNativeCameraClient implements NativeCameraClient {
  final StreamController<NativeCameraEvent> _events =
      StreamController<NativeCameraEvent>.broadcast();

  bool shouldThrowOnInit = false;
  bool disposed = false;
  int initCount = 0;

  @override
  Stream<NativeCameraEvent> get events => _events.stream;

  @override
  Stream<NativeCameraEvent> eventsForSession(String sessionId) =>
      _events.stream;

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
    initCount++;
    if (shouldThrowOnInit) {
      throw PlatformException(
          code: 'camera_error', message: 'Simulated init error');
    }
    return const NativeCameraSessionInfo(
      textureId: 42,
      previewWidth: 720,
      previewHeight: 1280,
      sensorOrientation: 270,
      cameraId: '1',
      lensFacing: 'FRONT',
      hardwareLevel: 'FULL',
      isMirrored: false,
    );
  }

  @override
  Future<void> startLivenessStream(
      {List<LivenessChallenge>? challenges}) async {}

  @override
  Future<void> stopStream() async {}

  @override
  Future<NativeVerificationBundle> captureVerificationBundle() async {
    return NativeVerificationBundle(
      bestFrameJpegBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      auxFramesJpegBytes: [
        Uint8List.fromList([0xFF, 0xD8, 0x01, 0xFF, 0xD9]),
      ],
      completedChallenges: const ['blink', 'smile'],
      cameraAttestation: const {
        'platform': 'android',
        'lensFacing': 'FRONT',
        'sensorTimestampsNs': [1000000000, 1400000000],
      },
    );
  }

  @override
  Future<void> setTorch(bool enabled) async {}

  @override
  Future<void> dispose({String? sessionId}) async {
    disposed = true;
  }

  void emitEvent(NativeCameraEvent event) {
    _events.add(event);
  }

  Future<void> closeController() => _events.close();
}

Uint8List _buildTestJpeg({
  required int width,
  required int height,
  int? exifOrientation,
  bool littleEndian = true,
}) {
  final bytes = <int>[0xFF, 0xD8];
  if (exifOrientation != null) {
    // APP1 EXIF segment: 6 ("Exif\0\0") + 8 (TIFF hdr) + 2 (count=1) + 12 (entry) = 28 bytes payload -> len = 30
    bytes.addAll([0xFF, 0xE1, 0x00, 30]);
    bytes.addAll([0x45, 0x78, 0x69, 0x66, 0x00, 0x00]); // Exif\0\0
    if (littleEndian) {
      bytes.addAll([0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00]);
      bytes.addAll([0x01, 0x00]); // 1 entry
      // Tag 0x0112 (Orientation), type SHORT (3), count 1, value
      bytes.addAll([0x12, 0x01, 0x03, 0x00, 0x01, 0x00, 0x00, 0x00]);
      bytes.addAll(
          [exifOrientation & 0xFF, (exifOrientation >> 8) & 0xFF, 0x00, 0x00]);
    } else {
      bytes.addAll([0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08]);
      bytes.addAll([0x00, 0x01]);
      bytes.addAll([0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01]);
      bytes.addAll(
          [(exifOrientation >> 8) & 0xFF, exifOrientation & 0xFF, 0x00, 0x00]);
    }
  }
  // SOF0 segment: precision(1) + height(2) + width(2) + components(1) = 6 bytes payload -> len = 8
  bytes.addAll([
    0xFF,
    0xC0,
    0x00,
    0x08,
    0x08,
    (height >> 8) & 0xFF,
    height & 0xFF,
    (width >> 8) & 0xFF,
    width & 0xFF,
    0x03,
  ]);
  bytes.addAll([0xFF, 0xD9]);
  return Uint8List.fromList(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MethodChannelNativeCameraClient Contract Tests', () {
    const channel = MethodChannel(EkycSdkChannels.cameraMethod);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test(
        'initialize, startLivenessStream, captureVerificationBundle, dispose use locked contract',
        () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'initialize':
            return <String, Object?>{
              'textureId': 7,
              'previewWidth': 720,
              'previewHeight': 1280,
              'sensorOrientation': 270,
              'cameraId': '1',
              'lensFacing': 'FRONT',
              'hardwareLevel': 'FULL',
            };
          case 'startLivenessStream':
          case 'dispose':
            return true;
          case 'captureVerificationBundle':
            return <String, Object?>{
              'bestFrameJpegBytes':
                  Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
              'bestFramePath': '',
              'auxFramesJpegBytes': [
                Uint8List.fromList([0xFF, 0xD8, 0x02, 0xFF, 0xD9]),
              ],
              'completedChallenges': ['blink'],
              'cameraAttestation': {
                'platform': 'android',
                'lensFacing': 'FRONT',
                'sensorTimestampsNs': [10, 20],
              },
            };
          default:
            return null;
        }
      });

      final client = MethodChannelNativeCameraClient();
      final info =
          await client.initialize(challenges: const [LivenessChallenge.blink]);
      expect(info.textureId, 7);
      expect(info.lensFacing, 'FRONT');

      await client
          .startLivenessStream(challenges: const [LivenessChallenge.blink]);
      final bundle = await client.captureVerificationBundle();
      expect(bundle.bestFrameJpegBytes.length, 4);
      expect(bundle.auxFramesJpegBytes, hasLength(1));
      expect(bundle.cameraAttestation['lensFacing'], 'FRONT');

      await client.dispose();
      expect(calls.map((c) => c.method).toList(), [
        'initialize',
        'startLivenessStream',
        'captureVerificationBundle',
        'dispose',
      ]);
    });
  });

  group('EkycCameraView Native Texture & Attestation Widget Tests', () {
    testWidgets(
        'renders native Texture, updates hints, and emits attestation bundle',
        (tester) async {
      final fake = _FakeNativeCameraClient();
      Uint8List? receivedBestBytes;
      List<Uint8List>? receivedAux;
      Map<String, dynamic>? receivedAttestation;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 640,
              child: EkycCameraView(
                cameraClient: fake,
                challenges: const [
                  LivenessChallenge.blink,
                  LivenessChallenge.smile
                ],
                onCompletedWithAttestation: (bestFrame, auxFrames,
                    completedChallenges, attestation) async {
                  receivedBestBytes = await bestFrame.readAsBytes();
                  receivedAux = auxFrames;
                  receivedAttestation = attestation;
                },
              ),
            ),
          ),
        ),
      );

      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(find.byType(Texture), findsOneWidget);
      expect(find.text('Bước 1/2'), findsOneWidget);

      fake.emitEvent(const NativeCameraEvent(
        faceDetected: true,
        inOval: true,
        hintCode: 'CHALLENGE',
        hintMessage: 'Vui lòng mỉm cười nhẹ',
        stepNumber: 2,
        totalSteps: 2,
        progress: 0.5,
        stepJustPassed: true,
        isCompleted: false,
      ));
      await tester.pump();
      await tester.pump();

      expect(find.text('Bước 2/2'), findsOneWidget);
      expect(find.text('Vui lòng mỉm cười nhẹ'), findsOneWidget);

      fake.emitEvent(const NativeCameraEvent(
        faceDetected: true,
        inOval: true,
        hintCode: 'COMPLETED',
        hintMessage: 'Đã thu nhận ảnh sinh trắc học',
        stepNumber: 2,
        totalSteps: 2,
        progress: 1.0,
        completedChallenges: ['blink', 'smile'],
        isCompleted: true,
      ));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(receivedBestBytes,
          equals(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9])));
      expect(receivedAux, hasLength(1));
      expect(receivedAttestation?['lensFacing'], 'FRONT');

      await fake.closeController();
    });

    testWidgets('shows error UI safely on init failure and recovers on retry',
        (tester) async {
      final fake = _FakeNativeCameraClient()..shouldThrowOnInit = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EkycCameraView(cameraClient: fake),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(find.text('Thử lại'), findsOneWidget);

      fake.shouldThrowOnInit = false;
      await tester.tap(find.text('Thử lại'));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(fake.initCount, 2);
      expect(find.byType(Texture), findsOneWidget);
      await fake.closeController();
    });

    testWidgets(
        'mirrors front un-mirrored Texture and ignores transient inactive permission lifecycle',
        (tester) async {
      final fake = _FakeNativeCameraClient();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EkycCameraView(cameraClient: fake),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(find.byType(Transform), findsWidgets);
      expect(fake.initCount, 1);

      // Simulate Android runtime permission prompt (inactive -> resumed)
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(fake.disposed, isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(fake.initCount, 1);

      await fake.closeController();
    });

    testWidgets(
        'renders circular Face ID ring, responds to state changes, cancel button, and compact 320x568 viewport',
        (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fake = _FakeNativeCameraClient();
      var cancelled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EkycCameraView(
              cameraClient: fake,
              title: 'Xác Thực Khuôn Mặt',
              challenges: const [
                LivenessChallenge.blink,
                LivenessChallenge.smile
              ],
              onCancel: () => cancelled = true,
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(find.text('Hủy'), findsOneWidget);
      expect(find.text('Xác Thực Khuôn Mặt'), findsOneWidget);
      expect(find.text('Đưa mặt vào khung tròn'), findsOneWidget);

      // Off-center -> reposition badge
      fake.emitEvent(const NativeCameraEvent(
        faceDetected: true,
        inOval: false,
        hintCode: 'NOT_IN_OVAL',
        hintMessage: 'Vui lòng đưa mặt vào giữa khung',
        stepNumber: 1,
        totalSteps: 2,
        progress: 0.0,
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Điều chỉnh vị trí khuôn mặt'), findsOneWidget);

      // Aligned -> active scan badge
      fake.emitEvent(const NativeCameraEvent(
        faceDetected: true,
        inOval: true,
        hintCode: 'CHALLENGE',
        hintMessage: 'Vui lòng nháy mắt tự nhiên',
        stepNumber: 1,
        totalSteps: 2,
        progress: 0.0,
        currentChallenge: 'blink',
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Đang nhận diện khuôn mặt'), findsOneWidget);

      // Tap Hủy
      await tester.tap(find.text('Hủy'));
      await tester.pump();
      expect(cancelled, isTrue);

      await fake.closeController();
    });

    testWidgets('respects disableAnimations reduced motion in EkycCameraView',
        (tester) async {
      final fake = _FakeNativeCameraClient();

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Scaffold(
              body: EkycCameraView(
                cameraClient: fake,
                challenges: const [LivenessChallenge.blink],
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }

      expect(find.byType(Texture), findsOneWidget);
      expect(find.text('Bước 1/1'), findsOneWidget);
      await fake.closeController();
    });
  });

  group('EkycImageUtils JPEG Fast-Path Tests', () {
    test('skips re-encoding for upright JPEG within targetWidth', () async {
      final upright =
          _buildTestJpeg(width: 720, height: 960, exifOrientation: 1);
      expect(EkycImageUtils.isUprightJpegWithinWidth(upright, 1080), isTrue);

      final result =
          await EkycImageUtils.prepareImageBytes(upright, targetWidth: 1080);
      expect(identical(result, upright), isTrue);
    });

    test(
        'rejects fast-path when width exceeds target or EXIF orientation is rotated',
        () {
      final tooWide = _buildTestJpeg(width: 1440, height: 1920);
      expect(EkycImageUtils.isUprightJpegWithinWidth(tooWide, 1080), isFalse);

      final rotatedLe = _buildTestJpeg(
          width: 720, height: 960, exifOrientation: 6, littleEndian: true);
      expect(EkycImageUtils.isUprightJpegWithinWidth(rotatedLe, 1080), isFalse);

      final rotatedBe = _buildTestJpeg(
          width: 720, height: 960, exifOrientation: 8, littleEndian: false);
      expect(EkycImageUtils.isUprightJpegWithinWidth(rotatedBe, 1080), isFalse);
    });
  });
}
