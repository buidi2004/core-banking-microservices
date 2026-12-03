import 'dart:async';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCardScannerClient implements NativeCardScannerClient {
  final StreamController<NativeCardScanEvent> controller =
      StreamController<NativeCardScanEvent>.broadcast();
  final List<String> calls = <String>[];
  CardScanSide? lastTargetSide;
  bool? lastTorchState;
  Offset? lastFocusPoint;

  @override
  Stream<NativeCardScanEvent> get events => controller.stream;

  @override
  Stream<NativeCardScanEvent> eventsForSession(String sessionId) =>
      controller.stream;

  @override
  Future<NativeCardSessionInfo> initialize({
    CardScanSide initialSide = CardScanSide.front,
    int targetMaxWidth = 1080,
    String? sessionId,
  }) async {
    calls.add('initialize:${initialSide.wireName}');
    return const NativeCardSessionInfo(
      textureId: 99,
      previewWidth: 1280,
      previewHeight: 960,
      sensorOrientation: 90,
    );
  }

  @override
  Future<void> setTargetSide(CardScanSide side, {String? sessionId}) async {
    lastTargetSide = side;
    calls.add('setTargetSide:${side.wireName}');
  }

  @override
  Future<NativeCardSnapshot> captureSnapshot({
    required CardScanSide side,
    int maxWidth = 1080,
    int quality = 90,
    String? sessionId,
  }) async {
    calls.add('captureSnapshot:${side.wireName}');
    final marker = side == CardScanSide.front ? 1 : 2;
    return NativeCardSnapshot(
      jpegBytes: Uint8List.fromList([0xFF, 0xD8, marker, 0xFF, 0xD9]),
      width: 1080,
      height: 810,
      sharpnessScore: 155.0,
    );
  }

  @override
  Future<void> setFocusPoint(
    double xNorm,
    double yNorm, {
    String? sessionId,
  }) async {
    lastFocusPoint = Offset(xNorm, yNorm);
    calls.add('setFocusPoint');
  }

  @override
  Future<void> setTorch(bool enabled) async {
    lastTorchState = enabled;
    calls.add('setTorch:$enabled');
  }

  @override
  Future<NativeCardScanEvent?> scanCardImageBytes(
    Uint8List bytes, {
    required CardScanSide side,
  }) async {
    calls.add('scanCardImageBytes:${side.wireName}');
    return null;
  }

  @override
  Future<void> dispose({String? sessionId}) async {
    calls.add('dispose');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CCCD Front QR & Merge Tests', () {
    test('parseFrontQrCode decodes full 7-field Vietnam CCCD QR payload', () {
      const payload =
          '079099000123|024567891|NGUYỄN VĂN AN|01011999|Nam|123 Lê Lợi, Q.1, TP.HCM|15052021';
      final qr = MrzScanner.parseFrontQrCode(payload);

      expect(qr, isNotNull);
      expect(qr!.cccdNumber, '079099000123');
      expect(qr.documentNumber, '099000123');
      expect(qr.oldDocumentNumber, '024567891');
      expect(qr.fullName, 'NGUYỄN VĂN AN');
      expect(qr.birthDateDDMMYYYY, '01/01/1999');
      expect(qr.birthDateYYMMDD, '990101');
      expect(qr.gender, 'Nam');
      expect(qr.placeOfResidence, '123 Lê Lợi, Q.1, TP.HCM');
      expect(qr.issueDateDDMMYYYY, '15/05/2021');
    });

    test('parseFrontQrCode handles missing old CMND field (Căn cước 2024)', () {
      const payload =
          '079204001234||TRẦN THỊ BÌNH|15082004|Nữ|Phường Bến Nghé, TP.HCM|10072024';
      final qr = MrzScanner.parseFrontQrCode(payload);

      expect(qr, isNotNull);
      expect(qr!.cccdNumber, '079204001234');
      expect(qr.oldDocumentNumber, isNull);
      expect(qr.gender, 'Nữ');
      expect(qr.birthDateYYMMDD, '040815');
    });

    test('mergeFrontQrAndOcr prefers crisp QR identity fields and preserves OCR origin/expiry', () {
      final qr = MrzScanner.parseFrontQrCode(
        '079099000123||NGUYỄN VĂN AN|01011999|Nam|123 Lê Lợi, Q.1, TP.HCM|15052021',
      )!;
      const ocr = FrontCccdResult(
        cccdNumber: '079099000128', // OCR misread last digit
        documentNumber: '099000128',
        fullName: 'NGUYEN VAN AM',
        expiryDateYYMMDD: '390101',
        placeOfOrigin: 'Xã Trung An, Củ Chi, TP.HCM',
      );

      final merged = MrzScanner.mergeFrontQrAndOcr(qr: qr, ocr: ocr);
      expect(merged.cccdNumber, '079099000123');
      expect(merged.documentNumber, '099000123');
      expect(merged.fullName, 'NGUYỄN VĂN AN');
      expect(merged.birthDateYYMMDD, '990101');
      expect(merged.expiryDateYYMMDD, '390101');
      expect(merged.placeOfOrigin, 'Xã Trung An, Củ Chi, TP.HCM');
      expect(merged.placeOfResidence, '123 Lê Lợi, Q.1, TP.HCM');
      expect(merged.hasBacKeys, isTrue);
    });
  });

  group('MethodChannelNativeCardScannerClient Contract Tests', () {
    const channel = MethodChannel(EkycSdkChannels.cardScannerMethod);

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('initialize, setTargetSide, captureSnapshot, setFocusPoint, dispose match channel contract', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'initialize':
            return <String, Object?>{
              'textureId': 11,
              'previewWidth': 1280,
              'previewHeight': 960,
              'sensorOrientation': 90,
            };
          case 'captureSnapshot':
            return <String, Object?>{
              'jpegBytes': Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]),
              'width': 1080,
              'height': 810,
              'sharpnessScore': 142.5,
            };
          case 'setTargetSide':
          case 'setFocusPoint':
          case 'setTorch':
          case 'dispose':
            return true;
          default:
            return null;
        }
      });

      final client = MethodChannelNativeCardScannerClient();
      final info = await client.initialize(
        initialSide: CardScanSide.front,
        sessionId: 'card_s1',
      );
      expect(info.textureId, 11);
      expect(info.previewWidth, 1280);

      await client.setTargetSide(CardScanSide.back);
      await client.setFocusPoint(0.5, 0.5);
      await client.setTorch(true);
      final snap = await client.captureSnapshot(side: CardScanSide.back);
      expect(snap.jpegBytes, equals(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9])));
      expect(snap.sharpnessScore, 142.5);
      await client.dispose();

      expect(calls.map((c) => c.method).toList(), [
        'initialize',
        'setTargetSide',
        'setFocusPoint',
        'setTorch',
        'captureSnapshot',
        'dispose',
      ]);
      expect((calls.last.arguments as Map)['sessionId'], 'card_s1');
    });
  });

  group('EkycCardAutoScannerView Widget & State Machine Tests', () {
    testWidgets(
      'runs 1-session front QR+OCR -> live setTargetSide(back) -> back MRZ auto-complete',
      (tester) async {
        final fakeClient = _FakeCardScannerClient();
        CardAutoScanOutcome? outcome;

        await tester.pumpWidget(
          MaterialApp(
            home: EkycCardAutoScannerView(
              mode: CardScanMode.frontThenBack,
              scannerClient: fakeClient,
              onCompleted: (res) => outcome = res,
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(Texture), findsOneWidget);
        expect(fakeClient.calls, ['initialize:front']);

        // Glare frame must reject and display glare guidance
        fakeClient.controller.add(const NativeCardScanEvent(
          side: CardScanSide.front,
          orderedLines: ['079099000123'],
          fullText: '079099000123',
          sharpnessScore: 120.0,
          glareRatio: 0.42,
          hasTextInRoi: true,
        ));
        await tester.pump();
        expect(find.textContaining('chói'), findsOneWidget);

        // Blurry frame must reject
        fakeClient.controller.add(const NativeCardScanEvent(
          side: CardScanSide.front,
          orderedLines: ['079099000123'],
          fullText: '079099000123',
          sharpnessScore: 22.0,
          glareRatio: 0.0,
          hasTextInRoi: true,
        ));
        await tester.pump();
        expect(find.textContaining('lấy nét'), findsOneWidget);

        // 2 sharp frames with front QR + OCR expiry/origin complete Front automatically
        const frontEvent = NativeCardScanEvent(
          side: CardScanSide.front,
          orderedLines: [
            'Số / No.: 079099000123',
            'Họ và tên: NGUYỄN VĂN AN',
            'Quê quán: Xã Trung An, Củ Chi, TP.HCM',
            'Có giá trị đến: 01/01/2039',
          ],
          fullText:
              'Số / No.: 079099000123\nHọ và tên: NGUYỄN VĂN AN\nQuê quán: Xã Trung An, Củ Chi, TP.HCM\nCó giá trị đến: 01/01/2039',
          qrRawValue:
              '079099000123||NGUYỄN VĂN AN|01011999|Nam|123 Lê Lợi, Q.1, TP.HCM|15052021',
          sharpnessScore: 140.0,
          glareRatio: 0.02,
          hasTextInRoi: true,
        );
        fakeClient.controller.add(frontEvent);
        await tester.pump();
        fakeClient.controller.add(frontEvent);
        await tester.pump();
        // Wait past 700ms side transition cooldown
        await tester.pump(const Duration(milliseconds: 800));

        expect(fakeClient.lastTargetSide, CardScanSide.back);
        expect(fakeClient.calls, [
          'initialize:front',
          'captureSnapshot:front',
          'setTargetSide:back',
        ]);

        // Stale front event arriving after switching must be ignored
        fakeClient.controller.add(frontEvent);
        await tester.pump();
        expect(outcome, isNull);

        // 2 sharp frames with valid ICAO TD1 checksum MRZ complete Back automatically
        const mrzLine1 = 'IDVNM0990001232079099000123<<4';
        const mrzLine2 = '9901018M3901016VNM<<<<<<<<<<<8';
        const mrzLine3 = 'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<';
        const backEvent = NativeCardScanEvent(
          side: CardScanSide.back,
          orderedLines: [
            'Ngày cấp: 15/05/2021',
            mrzLine1,
            mrzLine2,
            mrzLine3,
          ],
          fullText: 'Ngày cấp: 15/05/2021\n$mrzLine1\n$mrzLine2\n$mrzLine3',
          sharpnessScore: 150.0,
          glareRatio: 0.01,
          hasTextInRoi: true,
        );
        fakeClient.controller.add(backEvent);
        await tester.pump();
        fakeClient.controller.add(backEvent);
        await tester.pump();

        expect(outcome, isNotNull);
        expect(outcome!.frontBytes![2], 1);
        expect(outcome!.backBytes![2], 2);
        expect(outcome!.frontData?.cccdNumber, '079099000123');
        expect(outcome!.mrzResult?.isValidChecksum, isTrue);
        expect(fakeClient.calls, [
          'initialize:front',
          'captureSnapshot:front',
          'setTargetSide:back',
          'captureSnapshot:back',
        ]);

        await fakeClient.controller.close();
      },
    );

    testWidgets(
      'reveals manual fallback button after delay and supports manual front-only capture',
      (tester) async {
        final fakeClient = _FakeCardScannerClient();
        CardAutoScanOutcome? outcome;

        await tester.pumpWidget(
          MaterialApp(
            home: EkycCardAutoScannerView(
              mode: CardScanMode.frontOnly,
              scannerClient: fakeClient,
              manualFallbackDelay: const Duration(milliseconds: 50),
              onCompleted: (res) => outcome = res,
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Chụp mặt trước thủ công'), findsNothing);

        await tester.pump(const Duration(milliseconds: 60));
        expect(find.text('Chụp mặt trước thủ công'), findsOneWidget);

        await tester.tap(find.text('Chụp mặt trước thủ công'));
        await tester.pump();
        await tester.pump();

        expect(outcome, isNotNull);
        expect(outcome!.frontBytes![2], 1);
        expect(fakeClient.calls, contains('scanCardImageBytes:front'));
        await fakeClient.controller.close();
      },
    );

    testWidgets(
      'locks valid front QR without false rejection on bright matte card or soft heuristic score',
      (tester) async {
        final fakeClient = _FakeCardScannerClient();
        CardAutoScanOutcome? outcome;

        await tester.pumpWidget(
          MaterialApp(
            home: EkycCardAutoScannerView(
              mode: CardScanMode.frontOnly,
              scannerClient: fakeClient,
              onCompleted: (res) => outcome = res,
            ),
          ),
        );
        await tester.pump();

        // Bright white card (glareRatio 0.24 < 0.28) + valid decoded QR (sharpness 25.0)
        // must lock smoothly rather than blocking on overly strict heuristics.
        const qrOnlyEvent = NativeCardScanEvent(
          side: CardScanSide.front,
          orderedLines: [
            'Quê quán: Xã Trung An, Củ Chi, TP.HCM',
            'Họ và tên: NGUYỄN VĂN AN',
          ],
          fullText: 'Quê quán: Xã Trung An, Củ Chi, TP.HCM\nHọ và tên: NGUYỄN VĂN AN',
          qrRawValue:
              '079099000123||NGUYỄN VĂN AN|01011999|Nam|123 Lê Lợi, Q.1, TP.HCM|15052021',
          sharpnessScore: 25.0,
          glareRatio: 0.24,
          hasTextInRoi: true,
        );
        fakeClient.controller.add(qrOnlyEvent);
        await tester.pump();
        fakeClient.controller.add(qrOnlyEvent);
        await tester.pump();
        await tester.pump();

        expect(outcome, isNotNull);
        expect(outcome!.frontData?.cccdNumber, '079099000123');
        expect(outcome!.frontData?.placeOfOrigin, 'Xã Trung An, Củ Chi, TP.HCM');
        await fakeClient.controller.close();
      },
    );

    testWidgets(
      'displays tap-to-focus ring and transition confirmation cleanly without layout overflow on compact screens',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final fakeClient = _FakeCardScannerClient();
        await tester.pumpWidget(
          MaterialApp(
            home: EkycCardAutoScannerView(
              mode: CardScanMode.frontThenBack,
              scannerClient: fakeClient,
              onCompleted: (_) {},
            ),
          ),
        );
        await tester.pump();

        expect(find.text('1. Mặt trước'), findsOneWidget);
        expect(find.text('2. Mặt sau MRZ'), findsOneWidget);

        // Tap inside preview triggers focus reticle & native setFocusPoint
        await tester.tapAt(const Offset(160, 280));
        await tester.pump();
        expect(fakeClient.lastFocusPoint, isNotNull);

        await tester.pump(const Duration(milliseconds: 700));
        await fakeClient.controller.close();
      },
    );
  });
}
