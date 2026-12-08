import 'dart:async';
import 'dart:typed_data';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:liquid_glass_widgets/utils/glass_quality_adapter.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/routes/smooth_page_transitions_builder.dart';
import 'package:sen_hong_bank/presentation/widgets/pin_auth_bottom_sheet.dart';

class _ProbeCamClient implements NativeCameraClient, ScreenFillLightCapable {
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
    String? ekycSessionId,
    Map<String, dynamic>? qualityConfig,
    String? playIntegrityToken,
  }) async {
    return const NativeCameraSessionInfo(
      textureId: 1,
      previewWidth: 720,
      previewHeight: 960,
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
  Future<void> setScreenFillLight(bool enabled) async {}

  @override
  Future<void> dispose({String? sessionId}) async {}

  void emit(NativeCameraEvent e) => _ctrl.add(e);
  Future<void> close() => _ctrl.close();
}

void main() {
  testWidgets('Scenario 1: EkycCameraView pop + viewPadding change + fillLight',
      (tester) async {
    final cam = _ProbeCamClient();
    final rootKey = GlobalKey<NavigatorState>();
    late BuildContext hostCtx;

    final router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/host',
      routes: [
        GoRoute(
          parentNavigatorKey: rootKey,
          path: '/host',
          builder: (context, state) {
            return Builder(builder: (ctx) {
              hostCtx = ctx;
              return Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      await Navigator.of(hostCtx).push(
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
                              body: EkycCameraView(
                                title: 'Xác Thực Khuôn Mặt',
                                cameraClient: cam,
                                challenges: const [LivenessChallenge.blink],
                                onCompletedWithBundle: (b) async {
                                  close(true);
                                },
                                onCancel: close,
                              ),
                            );
                          },
                        ),
                      );
                    },
                    child: const Text('Open'),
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

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'TOO_DARK',
      hintMessage: 'Ánh sáng yếu',
      stepNumber: 1,
      totalSteps: 1,
      progress: 0.0,
      meanBrightness: 45.0,
    ));
    await tester.pump(const Duration(milliseconds: 50));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Hoàn tất',
      stepNumber: 1,
      totalSteps: 1,
      progress: 1.0,
      completedChallenges: ['blink'],
      isCompleted: true,
    ));
    await tester.pump(const Duration(milliseconds: 16));
    tester.view.viewPadding = const FakeViewPadding(top: 48, bottom: 24);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    tester.view.resetViewPadding();
    await cam.close();
  });

  testWidgets('Scenario 2: ConfirmTransfer + PinBottomSheet + EkycCameraView + closePinSheet + context.go(/result)',
      (tester) async {
    GlassQualityAdapter.skipStaticProbeForTesting = true;
    addTearDown(() => GlassQualityAdapter.skipStaticProbeForTesting = false);
    final cam = _ProbeCamClient();
    final rootKey = GlobalKey<NavigatorState>();
    final pinNotifier = ValueNotifier<String>('');
    final submittingNotifier = ValueNotifier<bool>(false);

    final router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/confirm',
      routes: [
        GoRoute(
          parentNavigatorKey: rootKey,
          path: '/confirm',
          builder: (context, state) {
            return Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () {
                    showPinAuthBottomSheet(
                      context: context,
                      pinListenable: pinNotifier,
                      isSubmittingListenable: submittingNotifier,
                      onPinChanged: (val) async {
                        pinNotifier.value = val;
                        if (val.length == 6) {
                          submittingNotifier.value = true;
                          await Navigator.of(context).push(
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
                                  body: EkycCameraView(
                                    title: 'Xác Thực QĐ 2345',
                                    cameraClient: cam,
                                    challenges: const [LivenessChallenge.blink],
                                    onCompletedWithBundle: (b) async {
                                      close(true);
                                    },
                                    onCancel: close,
                                  ),
                                );
                              },
                            ),
                          );
                          await Future<void>.delayed(const Duration(milliseconds: 50));
                          if (context.mounted) {
                            Navigator.of(context).pop(); // _closePinSheetIfOpen
                            context.go('/result');
                          }
                        }
                      },
                    );
                  },
                  child: const Text('Pay'),
                ),
              ),
            );
          },
        ),
        GoRoute(
          parentNavigatorKey: rootKey,
          path: '/result',
          pageBuilder: (context, state) => AppPageTransitions.celebrationZoom(
            key: state.pageKey,
            child: const Scaffold(body: Center(child: Text('DONE'))),
          ),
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

    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();

    // Tap 6 digits on PIN sheet
    for (final d in ['1', '2', '3', '4', '5', '6']) {
      await tester.tap(find.text(d).last);
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(milliseconds: 400));

    cam.emit(const NativeCameraEvent(
      faceDetected: true,
      inOval: true,
      hintCode: 'COMPLETED',
      hintMessage: 'Hoàn tất',
      stepNumber: 1,
      totalSteps: 1,
      progress: 1.0,
      completedChallenges: ['blink'],
      isCompleted: true,
    ));
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    await cam.close();
    pinNotifier.dispose();
    submittingNotifier.dispose();
  });
}
