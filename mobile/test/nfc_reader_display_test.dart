import 'dart:typed_data';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/presentation/screens/profile_ekyc/nfc_reader_screen.dart';

void main() {
  group('NfcReaderScreen.normalizeToYYMMDD', () {
    test('chuẩn hóa đúng ngày ISO YYYY-MM-DD từ backend getMe()', () {
      expect(NfcReaderScreen.normalizeToYYMMDD('1999-01-01'), '990101');
      expect(NfcReaderScreen.normalizeToYYMMDD('2004-08-15'), '040815');
    });

    test('chuẩn hóa đúng ngày DD/MM/YYYY, DDMMYYYY, YYYYMMDD và YYMMDD', () {
      expect(NfcReaderScreen.normalizeToYYMMDD('01/05/1995'), '950501');
      expect(NfcReaderScreen.normalizeToYYMMDD('15082035'), '350815');
      expect(NfcReaderScreen.normalizeToYYMMDD('19990101'), '990101');
      expect(NfcReaderScreen.normalizeToYYMMDD('990101'), '990101');
    });
  });

  group('CccdExtractedDataCard UI & Overflow Verification', () {
    CccdChipData buildFullChipData() {
      return CccdChipData(
        documentNumber: '079099000123',
        cccdNumber: '079099000123',
        mrzDocumentNumber: '099000123',
        oldDocumentNumber: '024567891',
        fullName: 'NGUYỄN VĂN AN',
        dateOfBirth: '01/01/1999',
        gender: 'Nam',
        nationality: 'Việt Nam',
        ethnicity: 'Kinh',
        religion: 'Không',
        placeOfOrigin: 'Xã Trung An, Huyện Củ Chi, Thành phố Hồ Chí Minh',
        placeOfResidence:
            '123 Lê Lợi, Phường Bến Thành, Quận 1, Thành phố Hồ Chí Minh',
        personalIdentification: 'Nốt ruồi C:2cm dưới sau đuôi mắt phải',
        issueDate: '15/05/2021',
        expiryDate: '01/01/2039',
        issuingAuthority: 'Cục Cảnh sát QLHC về TTXH',
        fatherName: 'NGUYỄN VĂN BÌNH',
        motherName: 'TRẦN THỊ CÚC',
        spouseName: 'LÊ THỊ DUNG',
        mrzRawLines: const [
          'IDVNM0990001232079099000123<<<',
          '9901015M3901012VNM<<<<<<<<<<<8',
          'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<',
        ],
        readAt: '26/11/2026 22:15',
        chipAuthMethod: 'PACE (CAN)',
        dg1Present: true,
        dg2Present: true,
        dg13Present: true,
        sodPresent: true,
        dataGroupsRead: const ['DG1', 'DG2', 'DG13', 'SOD'],
        facePhotoBytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        sodSignatureValid: true,
      );
    }

    testWidgets(
      'hiển thị đầy đủ 12 số CCCD, quê quán, thường trú, ngày cấp/tạo & thông tin mặt sau trên màn nhỏ không tràn layout',
      (tester) async {
        tester.view.physicalSize = const Size(375, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: AppColors.surfaceLight,
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CccdExtractedDataCard(
                  chipData: buildFullChipData(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('079099000123'), findsOneWidget);
        expect(find.text('024567891'), findsOneWidget);
        expect(find.text('NGUYỄN VĂN AN'), findsOneWidget);
        expect(
            find.text('Xã Trung An, Huyện Củ Chi, Thành phố Hồ Chí Minh'),
            findsOneWidget);
        expect(
            find.text(
                '123 Lê Lợi, Phường Bến Thành, Quận 1, Thành phố Hồ Chí Minh'),
            findsOneWidget);
        expect(find.text('15/05/2021'), findsOneWidget);
        expect(find.text('01/01/2039'), findsOneWidget);
        expect(find.text('Nốt ruồi C:2cm dưới sau đuôi mắt phải'),
            findsOneWidget);
        expect(find.text('26/11/2026 22:15'), findsOneWidget);
        expect(find.text('IDVNM0990001232079099000123<<<'), findsOneWidget);
        expect(find.text('9901015M3901012VNM<<<<<<<<<<<8'), findsOneWidget);
        expect(find.text('NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<'), findsOneWidget);
        expect(find.text('DG1, DG2, DG13, SOD'), findsOneWidget);
      },
    );

    testWidgets(
      'khi thiếu quê quán/ngày cấp/mặt sau hiển thị gợi ý quét OCR bổ sung và không bịa dữ liệu',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              backgroundColor: AppColors.surfaceLight,
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CccdExtractedDataCard(
                  chipData: const CccdChipData(
                    documentNumber: '099000123',
                    fullName: 'NGUYEN VAN AN',
                    dateOfBirth: '01/01/1999',
                    gender: 'Nam',
                    expiryDate: '01/01/2039',
                    sodSignatureValid: true,
                    dg1Present: true,
                  ),
                  onScanFrontOcr: () {},
                  onScanBackOcr: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('099000123 (9 số MRZ)'), findsOneWidget);
        expect(find.text('Quét mặt trước'), findsOneWidget);
        expect(find.text('Quét mặt sau'), findsOneWidget);
        expect(find.text('Đồng Tháp'), findsNothing);
      },
    );
  });

  group('NfcReaderScreen nền trắng & Hướng dẫn đặt thẻ NFC', () {
    testWidgets(
      'sử dụng nền trắng hệ thống và cho phép chuyển đổi sơ đồ đặt thẻ Samsung / iPhone / Xiaomi',
      (tester) async {
        tester.view.physicalSize = const Size(390, 900);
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

        expect(tester.takeException(), isNull);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, AppColors.surfaceLight);

        // Nhấn nút "Xem sơ đồ" trên radar để cuộn nhanh xuống hướng dẫn đặt thẻ
        final seeDiagramBtn = find.text('Xem sơ đồ');
        expect(seeDiagramBtn, findsOneWidget);
        await tester.ensureVisible(seeDiagramBtn);
        await tester.tap(seeDiagramBtn);
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.text('Hướng dẫn đặt thẻ đúng vị trí NFC'), findsOneWidget);
        expect(find.text('Samsung'), findsOneWidget);
        expect(find.text('iPhone'), findsOneWidget);
        expect(find.text('Xiaomi / OPPO'), findsOneWidget);

        // Chuyển sang iPhone và xác nhận nội dung đỉnh lưng máy
        final iphoneTab = find.text('iPhone');
        await tester.ensureVisible(iphoneTab);
        await tester.tap(iphoneTab);
        await tester.pump();
        expect(find.text('VÙNG ĐỈNH LƯNG MÁY'), findsOneWidget);

        // Chuyển sang Xiaomi / OPPO và xác nhận nội dung dưới camera
        final xiaomiTab = find.text('Xiaomi / OPPO');
        await tester.ensureVisible(xiaomiTab);
        await tester.tap(xiaomiTab);
        await tester.pump();
        expect(find.text('VÙNG DƯỚI CỤM CAMERA'), findsOneWidget);

        expect(tester.takeException(), isNull);
      },
    );
  });
}
