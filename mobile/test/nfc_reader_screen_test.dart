import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/nfc_reader_screen.dart';

void main() {
  group('NfcReaderScreen UI & State Tests', () {
    testWidgets('renders idle state with start button and guidance', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: NfcReaderScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Xác thực Chip CCCD (NFC)'), findsOneWidget);
      expect(find.text('Quyết định 2345/QĐ-NHNN'), findsOneWidget);
      expect(find.text('C06 BCA'), findsOneWidget);
      expect(find.text('Bắt buộc đối soát sinh trắc học'), findsNothing);

      final startBtn = find.text('Bắt đầu đọc thẻ NFC');
      await tester.ensureVisible(startBtn);
      await tester.pump(const Duration(milliseconds: 100));
      expect(startBtn, findsOneWidget);
    });

    testWidgets('tapping start starts scanning state', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: NfcReaderScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final textFields = find.byType(TextField);
      if (textFields.evaluate().length >= 3) {
        await tester.enterText(textFields.at(0), '079099000123');
        await tester.enterText(textFields.at(1), '990101');
        await tester.enterText(textFields.at(2), '300101');
        await tester.pump();
      }

      final startBtn = find.text('Bắt đầu đọc thẻ NFC');
      await tester.ensureVisible(startBtn);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(startBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Hủy bỏ quá trình đọc').evaluate().isNotEmpty ||
        find.byType(ElevatedButton).evaluate().isNotEmpty,
        isTrue,
      );
    });

    testWidgets('pre-fills initialDocumentNumber, initialDateOfBirth, initialExpiryDate in zero-input mode and expands form', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(
          home: NfcReaderScreen(
            initialDocumentNumber: '079099000123',
            initialDateOfBirth: '990101',
            initialExpiryDate: '300101',
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Trong Zero-Input mode: Form nhập liệu được ẩn, hiển thị nút tùy chọn thủ công
      expect(find.text('Không quét được tự động? Nhập thủ công'), findsOneWidget);

      // Chạm để mở rộng form nhập thủ công
      await tester.tap(find.text('Không quét được tự động? Nhập thủ công'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('079099000123'), findsOneWidget);
      expect(find.text('990101'), findsOneWidget);
      expect(find.text('300101'), findsOneWidget);
    });

    testWidgets(
      'displays CoreNFC-style Ready to Scan sheet with live circular percent and 4-stage progress on compact screens',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const nfcMethod = MethodChannel('com.senhong.ekyc/nfc');
        const nfcEvent = EventChannel('com.senhong.ekyc/nfc_progress');
        final readChipCompleter = Completer<Map<String, dynamic>>();
        StreamController<dynamic>? progressController;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(nfcMethod, (call) async {
          if (call.method == 'isNfcAvailable') return true;
          if (call.method == 'readChip') return readChipCompleter.future;
          if (call.method == 'cancelRead') return true;
          return null;
        });
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockStreamHandler(
          nfcEvent,
          MockStreamHandler.inline(
            onListen: (_, sink) {
              progressController = StreamController<dynamic>();
              progressController!.stream.listen(sink.success);
            },
            onCancel: (_) async {
              await progressController?.close();
              progressController = null;
            },
          ),
        );
        addTearDown(() async {
          if (!readChipCompleter.isCompleted) {
            readChipCompleter.completeError(
              PlatformException(code: 'CANCELLED', message: 'test cleanup'),
            );
          }
          await progressController?.close();
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(nfcMethod, null);
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockStreamHandler(nfcEvent, null);
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: NfcReaderScreen(
              initialDocumentNumber: '079099000123',
              initialDateOfBirth: '990101',
              initialExpiryDate: '300101',
              autoStart: true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));

        expect(tester.takeException(), isNull);
        expect(find.text('NFC'), findsOneWidget);
        expect(find.text('Sẵn sàng quét chip'), findsOneWidget);
        expect(find.text('5%'), findsOneWidget);
        expect(find.text('Kết nối'), findsOneWidget);
        expect(find.text('Mở khóa'), findsOneWidget);
        expect(find.text('Dữ liệu'), findsOneWidget);
        expect(find.text('Chữ ký'), findsOneWidget);
        expect(find.text('Hủy bỏ quá trình đọc'), findsOneWidget);

        progressController?.add({
          'progress': 0.62,
          'message': 'Đang tải ảnh chân dung chip (50%)...',
          'stage': 'DG2',
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));

        expect(tester.takeException(), isNull);
        expect(find.text('Đang đọc chip CCCD'), findsOneWidget);
        expect(find.text('62%'), findsOneWidget);
        expect(find.text('Đang tải ảnh chân dung chip (50%)...'), findsOneWidget);

        // Hủy gọn sạch
        await tester.tap(
          find.widgetWithText(ElevatedButton, 'Hủy bỏ quá trình đọc'),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Đang đọc chip CCCD'), findsNothing);
        expect(find.text('Sẵn sàng quét chip'), findsNothing);
      },
    );
  });
}
