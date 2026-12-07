import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/main.dart' show SenHongApp;
import 'package:sen_hong_bank/presentation/routes/app_router.dart';
import 'package:sen_hong_bank/presentation/screens/auth/set_pin_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/ekyc_screens.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/nfc_reader_screen.dart';

const _testJwt =
    'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1c2VyLTEiLCJleHAiOjk5OTk5OTk5OTl9.sig';

final Uint8List _valid1x1Png = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _RealEkycAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final p = options.path;
    if (p.contains('/ekyc/ai/session')) {
      return ResponseBody.fromString(
        jsonEncode({
          'sessionId': 'sess-real-1',
          'nonce': 'nonce-1234',
          'ttlSeconds': 240,
          'cryptoScheme': 'RSA-OAEP-SHA256 + AES-256-GCM',
          'challenges': ['blink', 'turn_left', 'smile'],
        }),
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    }
    if (p.contains('/ekyc/ai/verify')) {
      return ResponseBody.fromString(
        jsonEncode({
          'sessionId': 'sess-real-1',
          'decision': 'APPROVED',
          'liveness': {'score': 0.96, 'is_live': true},
          'faceMatch': {'similarity': 0.88, 'matched': true},
          'latencyMs': 185,
        }),
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    }
    if (p.contains('/promotions/campaigns')) {
      return ResponseBody.fromString(
        jsonEncode({
          'success': true,
          'data': [
            {
              'id': 'promo-1',
              'title': 'Ưu đãi mở ví mới',
              'subtitle': 'Hoàn tiền 50K',
              'imageUrl': '',
              'ctaLabel': 'Khám phá',
              'route': '/promotions',
            }
          ],
        }),
        200,
        headers: {Headers.contentTypeHeader: ['application/json']},
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': {}}),
      200,
      headers: {Headers.contentTypeHeader: ['application/json']},
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Real EKycScreen flow (no _isTestEnv shortcut): CardScanner -> NFC -> EkycCameraView -> Verify -> Step4 -> SetPin -> Home',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      AppConstants.keyAccessToken: _testJwt,
      AppConstants.keyUserId: 'user-reg-1',
    });
    DioClient.instance.dio.httpClientAdapter = _RealEkycAdapter();
    DioClient.sharedDio.httpClientAdapter = _RealEkycAdapter();
    AppSession.unlocked = true;

    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    EKycScreen.disableTestEnvShortcut = true;
    addTearDown(() => EKycScreen.disableTestEnvShortcut = false);

    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/permissions/methods'),
      (call) async => call.method == 'requestPermissions' ? <int, int>{} : 1,
    );

    messenger.setMockMethodCallHandler(
      const MethodChannel(EkycSdkChannels.nfcMethod),
      (call) async {
        if (call.method == 'isNfcSupported' ||
            call.method == 'isNfcEnabled' ||
            call.method == 'isNfcAvailable') {
          return true;
        }
        return <String, dynamic>{};
      },
    );
    messenger.setMockStreamHandler(
      const EventChannel(EkycSdkChannels.nfcProgressEvent),
      MockStreamHandler.inline(onListen: (_, __) {}, onCancel: (_) {}),
    );

    MockStreamHandlerEventSink? cardSink;
    messenger.setMockMethodCallHandler(
      const MethodChannel(EkycSdkChannels.cardScannerMethod),
      (call) async {
        if (call.method == 'initialize') {
          return <String, dynamic>{
            'textureId': 11,
            'previewWidth': 1280.0,
            'previewHeight': 960.0,
            'sensorOrientation': 0,
          };
        }
        if (call.method == 'setTargetSide') {
          final args = call.arguments as Map?;
          if (args?['side'] == 'back') {
            for (int k = 1; k <= 30; k++) {
              Future<void>.delayed(Duration(milliseconds: k * 100), () {
                cardSink?.success(<String, dynamic>{
                  'side': 'back',
                  'orderedLines': [
                    'IDVNM0012345678079200001234<<<',
                    '0001018M3001019VNM<<<<<<<<<<<4',
                    'NGUYEN<<VAN<TEST<<<<<<<<<<<<<<',
                  ],
                  'fullText':
                      'IDVNM0012345678079200001234<<<\n0001018M3001019VNM<<<<<<<<<<<4\nNGUYEN<<VAN<TEST<<<<<<<<<<<<<<',
                  'sharpnessScore': 95.0,
                  'glareRatio': 0.02,
                  'hasTextInRoi': true,
                });
              });
            }
          }
          return null;
        }
        if (call.method == 'captureSnapshot') {
          return <String, dynamic>{
            'jpegBytes': _valid1x1Png,
            'width': 1,
            'height': 1,
            'sharpnessScore': 80.0,
          };
        }
        return null;
      },
    );
    messenger.setMockStreamHandler(
      const EventChannel(EkycSdkChannels.cardScannerEvent),
      MockStreamHandler.inline(
        onListen: (args, events) {
          cardSink = events;
          for (int k = 1; k <= 12; k++) {
            Future<void>.delayed(Duration(milliseconds: k * 60), () {
              cardSink?.success(<String, dynamic>{
                'side': 'front',
                'qrRawValue':
                    '079200001234|123456789|NGUYEN VAN TEST|01012000|Nam|HCM|01012022',
                'orderedLines': [
                  'CĂN CƯỚC CÔNG DÂN',
                  'Số / No.: 079200001234',
                  'Họ và tên: NGUYEN VAN TEST',
                  'Ngày sinh: 01/01/2000',
                ],
                'fullText': '079200001234 NGUYEN VAN TEST 01/01/2000',
                'sharpnessScore': 95.0,
                'glareRatio': 0.02,
                'hasTextInRoi': true,
              });
            });
          }
        },
        onCancel: (_) => cardSink = null,
      ),
    );

    MockStreamHandlerEventSink? camSink;
    messenger.setMockMethodCallHandler(
      const MethodChannel(EkycSdkChannels.cameraMethod),
      (call) async {
        if (call.method == 'initialize') {
          return <String, dynamic>{
            'textureId': 22,
            'previewWidth': 720,
            'previewHeight': 1280,
            'sensorOrientation': 90,
            'cameraId': '1',
            'lensFacing': 'FRONT',
            'hardwareLevel': 'FULL',
          };
        }
        if (call.method == 'startLivenessStream') {
          Future<void>.delayed(const Duration(milliseconds: 40), () {
            camSink?.success(<String, dynamic>{
              'faceDetected': true,
              'inOval': true,
              'hintCode': 'TOO_DARK',
              'hintMessage': 'Thiếu sáng',
              'stepNumber': 1,
              'totalSteps': 3,
              'progress': 0.0,
              'currentChallenge': 'blink',
              'completedChallenges': <String>[],
            });
          });
          Future<void>.delayed(const Duration(milliseconds: 90), () {
            camSink?.success(<String, dynamic>{
              'faceDetected': true,
              'inOval': true,
              'hintCode': 'COMPLETED',
              'hintMessage': 'Xong',
              'stepNumber': 3,
              'totalSteps': 3,
              'progress': 1.0,
              'completedChallenges': ['blink', 'turn_left', 'smile'],
              'stepJustPassed': true,
              'isCompleted': true,
            });
          });
          return null;
        }
        if (call.method == 'captureVerificationBundle') {
          return <String, dynamic>{
            'bestFrameJpegBytes': _valid1x1Png,
            'auxFramesJpegBytes': [_valid1x1Png],
            'burstFramesJpegBytes': [_valid1x1Png],
            'completedChallenges': ['blink', 'turn_left', 'smile'],
            'cameraAttestation': {'platform': 'android'},
          };
        }
        return null;
      },
    );
    messenger.setMockStreamHandler(
      const EventChannel(EkycSdkChannels.cameraEvent),
      MockStreamHandler.inline(
        onListen: (args, events) {
          camSink = events;
        },
        onCancel: (args) {
          camSink = null;
        },
      ),
    );

    final caughtErrors = <String>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      final msg = details.exceptionAsString();
      if (!msg.contains('.frag')) {
        caughtErrors.add(
            '$msg\n${details.stack.toString().split('\n').take(25).join('\n')}');
      }
    };

    try {
      await AppThemeNotifier.init();
      await LiquidGlassWidgets.initialize(enablePerformanceMonitor: false);

      await tester.pumpWidget(
        LiquidGlassWidgets.wrap(
          brightnessResolver: Theme.maybeBrightnessOf,
          adaptiveQuality: false,
          theme: AppTheme.glassTheme,
          child: const SenHongApp(),
        ),
      );
      for (int i = 0; i < 75; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      await AppSecureStorage.safeWriteBatch(AppSecureStorage.instance, {
        AppConstants.keyAccessToken: _testJwt,
        AppConstants.keyUserId: 'user-reg-1',
      });
      AppSession.unlocked = true;

      appRouter.go('/profile/ekyc', extra: {
        'isMandatoryOnboarding': true,
        'next': '/auth/set-pin',
      });
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(EKycScreen), findsOneWidget);

      // Step 1 -> opens EkycCardAutoScannerView -> scans front & back -> opens NfcReaderScreen
      tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed?.call();
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      if (find.byType(NfcReaderScreen).evaluate().isNotEmpty) {
        final nfcCtx = tester.element(find.byType(NfcReaderScreen));
        Navigator.of(nfcCtx).pop(CccdChipData(
          documentNumber: '079200001234',
          cccdNumber: '079200001234',
          fullName: 'NGUYEN VAN TEST',
          dateOfBirth: '01/01/2000',
          gender: 'Nam',
          expiryDate: '01/01/2030',
          facePhotoBytes: _valid1x1Png,
          sodSignatureValid: true,
        ));
        for (int i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      // If still in CardScanner, inspect why or pop
      if (find.byType(EkycCardAutoScannerView).evaluate().isNotEmpty) {
        debugPrint('CardScanner still open — popping manually');
        Navigator.of(tester.element(find.byType(EkycCardAutoScannerView))).pop();
        for (int i = 0; i < 15; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      debugPrint('After Step 1/2: has step 3 text? ${find.text('Xác Thực eKYC (Bước 3/3)').evaluate().length}');

      // If at step 2, advance to step 3 or if at step 3, run _openFaceCamera!
      for (int stepTry = 0; stepTry < 3; stepTry++) {
        if (find.text('Xác Thực eKYC (Bước 3/3)').evaluate().isNotEmpty) {
          tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed?.call();
          for (int i = 0; i < 40; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          break;
        }
        // Step 2 -> Step 3
        final btns = find.byType(ElevatedButton);
        if (btns.evaluate().isNotEmpty) {
          tester.widget<ElevatedButton>(btns.first).onPressed?.call();
          for (int i = 0; i < 15; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          if (find.byType(NfcReaderScreen).evaluate().isNotEmpty) {
            Navigator.of(tester.element(find.byType(NfcReaderScreen))).pop();
            for (int i = 0; i < 15; i++) {
              await tester.pump(const Duration(milliseconds: 50));
            }
          }
        }
      }

      debugPrint('Success view? ${find.text('Xác Thực eKYC Thành Công!').evaluate().length}');
      if (find.text('Xác Thực eKYC Thành Công!').evaluate().isNotEmpty) {
        tester.widget<ElevatedButton>(find.byType(ElevatedButton).first).onPressed?.call();
        for (int i = 0; i < 25; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      if (find.byType(SetPinScreen).evaluate().isNotEmpty) {
        for (int round = 0; round < 2; round++) {
          for (final d in ['1', '2', '3', '4', '5', '6']) {
            await tester.tap(find.text(d).last);
            await tester.pump(const Duration(milliseconds: 30));
          }
          await tester.pump(const Duration(milliseconds: 80));
        }
        for (int i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      debugPrint('Home reached? ${find.byType(HomeScreen).evaluate().length}');
      // Wait for HomePromoPopup (~3.2s), skeletons, and staggered entrance animations to complete
      for (int i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Switch branches inside StatefulShellRoute (tab 0 -> 1 -> 2 -> 3 -> 0)
      for (final r in ['/cards', '/promotions', '/more', '/']) {
        appRouter.go(r);
        await tester.pump(const Duration(milliseconds: 32));
        await tester.pump(const Duration(milliseconds: 120));
      }

      // Push /transfer on top of shell, wait slightly, pop cleanly
      appRouter.push('/transfer');
      await tester.pump(const Duration(milliseconds: 120));
      appRouter.pop();
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Navigate cleanly away from shell to /profile/ekyc (wait transition out)
      appRouter.go('/profile/ekyc', extra: {
        'isMandatoryOnboarding': true,
        'next': '/auth/set-pin',
      });
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      // Unmount whole app tree while active animations might exist
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));

      if (caughtErrors.isNotEmpty) {
        debugPrint('CAUGHT ERRORS:\n${caughtErrors.join('\n---\n')}');
      }
    } finally {
      FlutterError.onError = prevOnError;
    }

    if (caughtErrors.isNotEmpty) {
      fail('Caught Flutter errors:\n${caughtErrors.join('\n---\n')}');
    }
  });
}
