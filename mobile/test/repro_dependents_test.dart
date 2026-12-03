import 'dart:async';
import 'dart:typed_data';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';

class _FakeCamClient implements NativeCameraClient {
  final StreamController<NativeCameraEvent> _ctrl =
      StreamController<NativeCameraEvent>.broadcast();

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
  }) async {
    return const NativeCameraSessionInfo(
      textureId: 1,
      previewWidth: 720,
      previewHeight: 1280,
      sensorOrientation: 270,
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
      bestFrameJpegBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
      auxFramesJpegBytes: const [],
      completedChallenges: const ['blink', 'smile'],
      cameraAttestation: const {},
    );
  }

  @override
  Future<void> setTorch(bool enabled) async {}

  @override
  Future<void> dispose({String? sessionId}) async {}

  void emit(NativeCameraEvent e) => _ctrl.add(e);
  Future<void> close() => _ctrl.close();
}

void main() {
  testWidgets('GoRouter + ConfirmTransfer-like push/pop + viewport change',
      (tester) async {
    final cam = _FakeCamClient();
    final rootKey = GlobalKey<NavigatorState>();
    late BuildContext confirmCtx;

    final router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/confirm',
      routes: [
        GoRoute(
          parentNavigatorKey: rootKey,
          path: '/confirm',
          builder: (context, state) {
            return Builder(builder: (ctx) {
              confirmCtx = ctx;
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      await Navigator.of(confirmCtx).push(
                        MaterialPageRoute(
                          builder: (routeCtx) {
                            var closed = false;
                            void close([dynamic r]) {
                              if (closed || !routeCtx.mounted) return;
                              closed = true;
                              Navigator.of(routeCtx).pop(r);
                            }

                            return Scaffold(
                              backgroundColor: Colors.black,
                              body: SafeArea(
                                child: EkycCameraView(
                                  title: 'Xác Thực QĐ 2345',
                                  cameraClient: cam,
                                  challenges: const [
                                    LivenessChallenge.blink,
                                    LivenessChallenge.smile,
                                  ],
                                  onCompletedWithAttestation:
                                      (b, a, c, att) async {
                                    await b.readAsBytes();
                                    close(true);
                                  },
                                  onCancel: close,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                      await Future<void>.delayed(
                          const Duration(milliseconds: 850));
                      if (confirmCtx.mounted) {
                        AppAlerts.showError(confirmCtx, 'Test error');
                      }
                    },
                    child: const Text('Go'),
                  ),
                ),
              );
            });
          },
        ),
      ],
    );

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        brightnessResolver: Theme.maybeBrightnessOf,
        adaptiveQuality: false,
        theme: AppTheme.glassTheme,
        child: MaterialApp.router(
          theme: AppTheme.buildLightTheme(SenThemeTokens.classicSapphire),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    cam.emit(const NativeCameraEvent(
      faceDetected: false,
      inOval: false,
      hintCode: 'NO_FACE',
      hintMessage: 'Không tìm thấy khuôn mặt',
      stepNumber: 1,
      totalSteps: 2,
      progress: 0.0,
    ));
    await tester.pump(const Duration(milliseconds: 80));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: false,
      hintCode: 'NOT_IN_OVAL',
      hintMessage: 'Vui lòng đưa mặt vào giữa',
      stepNumber: 1,
      totalSteps: 2,
      progress: 0.0,
    ));
    await tester.pump(const Duration(milliseconds: 80));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'CHALLENGE',
      hintMessage: 'Vui lòng nháy mắt',
      stepNumber: 1,
      totalSteps: 2,
      progress: 0.0,
      currentChallenge: 'blink',
    ));
    await tester.pump(const Duration(milliseconds: 80));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'CHALLENGE',
      hintMessage: 'Mỉm cười nhẹ',
      stepNumber: 2,
      totalSteps: 2,
      progress: 0.5,
      currentChallenge: 'smile',
      completedChallenges: ['blink'],
      stepJustPassed: true,
    ));
    await tester.pump(const Duration(milliseconds: 80));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Hoàn tất',
      stepNumber: 2,
      totalSteps: 2,
      progress: 1.0,
      completedChallenges: ['blink', 'smile'],
      isCompleted: true,
    ));
    await tester.pump(const Duration(milliseconds: 20));
    tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 24);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    tester.view.resetViewPadding();
    await cam.close();
  });
}
