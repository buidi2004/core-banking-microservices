import 'dart:convert';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:ekyc_sdk/src/nfc/native_nfc_channel_client.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const methodChannel = MethodChannel('test.senhong.ekyc/nfc');
  const eventChannel = EventChannel('test.senhong.ekyc/nfc_progress');

  late List<MethodCall> recordedCalls;

  setUp(() {
    recordedCalls = <MethodCall>[];
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(methodChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(eventChannel, null);
  });

  group('NativeNfcChannelClient & ChipReaderService native bridge', () {
    test('readCccdChip (BAC) forwards arguments, streams progress, parses DG13, and attaches paEvidence', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockStreamHandler(
        eventChannel,
        MockStreamHandler.inline(
          onListen: (arguments, events) {
            events.success({
              'progress': 0.35,
              'message': 'Đang đọc dữ liệu nhân thân (EF.DG1)...',
              'stage': 'DG1',
            });
            events.success({
              'progress': 0.92,
              'message': 'Đang đọc chứng thư số EF.SOD...',
              'stage': 'SOD',
            });
          },
        ),
      );

      final fakeJpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);
      final fakeDg13 = Uint8List.fromList([
        0x6D,
        0x12,
        0x0C,
        0x10,
        ...'NGUYEN VAN AN'.codeUnits,
      ]);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        recordedCalls.add(call);
        if (call.method == 'isNfcAvailable') return true;
        if (call.method == 'readChip') {
          return <String, dynamic>{
            'authMethod': 'BAC (MRZ)',
            'dataGroupsRead': ['DG1', 'DG2', 'DG13', 'SOD'],
            'dg1Present': true,
            'dg2Present': true,
            'dg11Present': false,
            'dg12Present': false,
            'dg13Present': true,
            'sodPresent': true,
            'mrzDocumentNumber': '204001234',
            'cccdNumber': '079204001234',
            'fullName': 'NGUYEN VAN AN',
            'dateOfBirth': '01/01/1999',
            'expiryDate': '01/01/2035',
            'gender': 'Nam',
            'nationality': 'Việt Nam',
            'mrzRawLines': [
              'IDVNM2040012340079204001234<<<',
              '9901015M3501012VNM<<<<<<<<<<<8',
              'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<',
            ],
            'facePhotoBytes': fakeJpeg,
            'facePhotoMime': 'image/jpeg',
            'dg13Bytes': fakeDg13,
            'paEvidence': <String, dynamic>{
              'format': 'ICAO_9303_PA_V1',
              'authMethod': 'BAC (MRZ)',
              'cardAccessPresent': true,
              'sodBytes': base64Encode([0x77, 0x02, 0x05, 0x00]),
              'dataGroups': <String, dynamic>{
                'DG1': base64Encode([0x61, 0x02, 0x00, 0x00]),
                'DG2': base64Encode([0x75, 0x02, 0x00, 0x00]),
                'DG13': base64Encode(fakeDg13),
              },
            },
          };
        }
        return null;
      });

      final service = ChipReaderService(
        nativeClient: NativeNfcChannelClient(
          methodChannel: methodChannel,
          progressChannel: eventChannel,
        ),
      );

      final progressEvents = <(double, String)>[];
      final result = await service.readCccdChip(
        documentNumber: '079204001234',
        birthDateYYMMDD: '990101',
        expiryDateYYMMDD: '350101',
        onProgress: (p, msg) => progressEvents.add((p, msg)),
      );

      expect(recordedCalls.map((c) => c.method), ['isNfcAvailable', 'readChip']);
      final readArgs = recordedCalls[1].arguments as Map<dynamic, dynamic>;
      expect(readArgs['authMode'], 'BAC');
      expect(readArgs['documentNumber'], '204001234');
      expect(readArgs['fallbackCan'], '001234');
      expect(readArgs['includeSod'], isTrue);

      expect(result.cccdNumber, '079204001234');
      expect(result.facePhotoBytes, equals(fakeJpeg));
      expect(result.facePhotoMime, 'image/jpeg');
      expect(result.sodPresent, isTrue);
      expect(result.sodVerifiedLocally, isFalse);
      expect(result.sodSignatureValid, isFalse);
      expect(result.paEvidence, isNotNull);
      expect(result.paEvidence!['format'], 'ICAO_9303_PA_V1');
      expect(
        (result.paEvidence!['dataGroups'] as Map).keys,
        containsAll(['DG1', 'DG2', 'DG13']),
      );
      expect(progressEvents.length, greaterThanOrEqualTo(2));
    });

    test('readCccdChipWithCan maps native PACE_REQUIRED / AUTH_FAILED_CAN / CANCELLED codes', () async {
      for (final pair in [
        ('PACE_REQUIRED', ChipReadErrorCode.paceRequired),
        ('AUTH_FAILED_CAN', ChipReadErrorCode.authFailedCan),
        ('NOT_ISODEP', ChipReadErrorCode.notIsoDepTag),
        ('INTEGRITY_FAILURE', ChipReadErrorCode.integrityFailure),
        ('TIMEOUT', ChipReadErrorCode.timeout),
        ('CANCELLED', ChipReadErrorCode.cancelled),
      ]) {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(methodChannel, (call) async {
          if (call.method == 'isNfcAvailable') return true;
          if (call.method == 'readChip') {
            throw PlatformException(code: pair.$1, message: 'err ${pair.$1}');
          }
          if (call.method == 'cancelRead') return true;
          return null;
        });

        final service = ChipReaderService(
          nativeClient: NativeNfcChannelClient(
            methodChannel: methodChannel,
            progressChannel: eventChannel,
          ),
        );

        await expectLater(
          () => service.readCccdChipWithCan(can: '123456'),
          throwsA(
            isA<ChipReadException>().having((e) => e.code, 'code', pair.$2),
          ),
        );
      }
    });

    test('readCccdChip skips isNfcAvailable check when skipAvailabilityCheck is true', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        recordedCalls.add(call);
        if (call.method == 'readChip') {
          return <String, dynamic>{
            'authMethod': 'BAC (MRZ)',
            'dataGroupsRead': ['DG1', 'DG2', 'DG13', 'SOD'],
            'dg1Present': true,
            'dg2Present': false,
            'dg11Present': false,
            'dg12Present': false,
            'dg13Present': false,
            'sodPresent': true,
            'mrzDocumentNumber': '204001234',
            'cccdNumber': '079204001234',
            'fullName': 'NGUYEN VAN AN',
            'dateOfBirth': '01/01/1999',
            'expiryDate': '01/01/2035',
            'gender': 'Nam',
            'nationality': 'Việt Nam',
            'readDurationMs': 840,
            'paEvidence': <String, dynamic>{
              'format': 'ICAO_9303_PA_V1',
              'authMethod': 'BAC (MRZ)',
              'cardAccessPresent': false,
              'sodBytes': base64Encode([0x77, 0x02, 0x05, 0x00]),
              'dataGroups': <String, dynamic>{
                'DG1': base64Encode([0x61, 0x02, 0x00, 0x00]),
                'DG2': base64Encode([0x75, 0x02, 0x00, 0x00]),
              },
            },
          };
        }
        return null;
      });

      final service = ChipReaderService(
        nativeClient: NativeNfcChannelClient(
          methodChannel: methodChannel,
          progressChannel: eventChannel,
        ),
      );
      await service.readCccdChip(
        documentNumber: '079204001234',
        birthDateYYMMDD: '990101',
        expiryDateYYMMDD: '350101',
        skipAvailabilityCheck: true,
      );

      expect(recordedCalls.map((c) => c.method), ['readChip']);
    });

    test('cancelSession invokes cancelRead on native channel', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(methodChannel, (call) async {
        recordedCalls.add(call);
        return true;
      });

      final service = ChipReaderService(
        nativeClient: NativeNfcChannelClient(
          methodChannel: methodChannel,
          progressChannel: eventChannel,
        ),
      );
      await service.cancelSession();
      expect(recordedCalls.single.method, 'cancelRead');
    });
  });
}
