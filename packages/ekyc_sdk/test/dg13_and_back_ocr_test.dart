import 'dart:convert';
import 'dart:typed_data';

import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:flutter_cccd_vn/cccd_vietnam.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _berTlv(int tag, List<int> value) {
  final len = value.length;
  final header = <int>[tag];
  if (len < 0x80) {
    header.add(len);
  } else if (len <= 0xFF) {
    header.addAll([0x81, len]);
  } else {
    header.addAll([0x82, (len >> 8) & 0xFF, len & 0xFF]);
  }
  return Uint8List.fromList([...header, ...value]);
}

Uint8List _taggedField(int id, String text) {
  final idNode = _berTlv(0x02, [id]);
  final strNode = _berTlv(0x0C, utf8.encode(text));
  return _berTlv(0x30, [...idNode, ...strNode]);
}

void main() {
  group('Dg13Parser — giải mã BER-TLV EF.DG13 & DG1', () {
    test(
        'Parse chuẩn C06 keyed TLV [1..16] đủ 12 số CCCD, quê quán, ngày cấp, mặt sau',
        () {
      final fields = <int>[
        ..._taggedField(1, '079099000123'),
        ..._taggedField(2, 'NGUYỄN VĂN AN'),
        ..._taggedField(3, '01/01/1999'),
        ..._taggedField(4, 'Nam'),
        ..._taggedField(5, 'Việt Nam'),
        ..._taggedField(6, 'Kinh'),
        ..._taggedField(7, 'Không'),
        ..._taggedField(8, 'Phường Bến Nghé, Quận 1, TP. Hồ Chí Minh'),
        ..._taggedField(
            9, '123 Lê Lợi, Phường Bến Thành, Quận 1, TP. Hồ Chí Minh'),
        ..._taggedField(10, 'Sẹo chấm C:2cm dưới đuôi mắt trái'),
        ..._taggedField(11, '15/05/2021'),
        ..._taggedField(12, '01/01/2039'),
        ..._taggedField(13, 'NGUYỄN VĂN BÌNH'),
        ..._taggedField(14, 'TRẦN THỊ CÚC'),
        ..._taggedField(15, 'LÊ THỊ DUNG'),
        ..._taggedField(16, '024567891'),
      ];
      final dg13Bytes = _berTlv(0x6D, _berTlv(0x30, fields));

      final parsed = Dg13Parser.parse(dg13Bytes);
      expect(parsed.cccdNumber, '079099000123');
      expect(parsed.fullName, 'NGUYỄN VĂN AN');
      expect(parsed.dateOfBirth, '01/01/1999');
      expect(parsed.gender, 'Nam');
      expect(parsed.nationality, 'Việt Nam');
      expect(parsed.ethnicity, 'Kinh');
      expect(parsed.religion, 'Không');
      expect(parsed.placeOfOrigin, 'Phường Bến Nghé, Quận 1, TP. Hồ Chí Minh');
      expect(parsed.placeOfResidence,
          '123 Lê Lợi, Phường Bến Thành, Quận 1, TP. Hồ Chí Minh');
      expect(
          parsed.personalIdentification, 'Sẹo chấm C:2cm dưới đuôi mắt trái');
      expect(parsed.issueDate, '15/05/2021');
      expect(parsed.expiryDate, '01/01/2039');
      expect(parsed.fatherName, 'NGUYỄN VĂN BÌNH');
      expect(parsed.motherName, 'TRẦN THỊ CÚC');
      expect(parsed.spouseName, 'LÊ THỊ DUNG');
      expect(parsed.oldDocumentNumber, '024567891');
    });

    test(
        'Parse mẫu Căn cước 2024 gọn (unkeyed leaves) không bị lệch ngày cấp/hết hạn',
        () {
      final compactNodes = <int>[
        ..._berTlv(0x0C, utf8.encode('001204005678')),
        ..._berTlv(0x0C, utf8.encode('TRẦN MINH KHÔI')),
        ..._berTlv(0x0C, utf8.encode('15/08/2004')),
        ..._berTlv(0x0C, utf8.encode('Nam')),
        ..._berTlv(0x0C, utf8.encode('Việt Nam')),
        ..._berTlv(0x0C, utf8.encode('Đông Anh, Hà Nội')),
        ..._berTlv(0x0C, utf8.encode('15/08/2044')),
      ];
      final dg13Bytes = _berTlv(0x6D, _berTlv(0x30, compactNodes));

      final parsed = Dg13Parser.parse(dg13Bytes);
      expect(parsed.cccdNumber, '001204005678');
      expect(parsed.fullName, 'TRẦN MINH KHÔI');
      expect(parsed.dateOfBirth, '15/08/2004');
      expect(parsed.placeOfOrigin, 'Đông Anh, Hà Nội');
      expect(parsed.expiryDate, '15/08/2044');
    });

    test('Bỏ qua ngày DG13 không tồn tại thay vì chuẩn hóa thành ngày khác',
        () {
      final fields = <int>[
        ..._taggedField(1, '079099000123'),
        ..._taggedField(3, '31/02/1999'),
        ..._taggedField(11, '20241301'),
      ];
      final parsed = Dg13Parser.parse(_berTlv(0x6D, _berTlv(0x30, fields)));

      expect(parsed.dateOfBirth, isNull);
      expect(parsed.issueDate, isNull);
    });

    test(
        'Trích xuất 12 số CCCD từ MRZ Line 1 optionalData chuẩn VN & format 3 dòng TD1',
        () {
      const line1 = 'IDVNM0990001232079099000123<<<';
      expect(Dg13Parser.extractCccd12FromTd1Line1(line1), '079099000123');
      expect(
        Dg13Parser.extractCccd12FromOptionalData('079099000123<<<'),
        '079099000123',
      );

      final lines = Dg13Parser.formatTd1MrzLines(
        'IDVNM0990001232079099000123<<<'
        '9901015M3901012VNM<<<<<<<<<<<8'
        'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<',
      );
      expect(lines.length, 3);
      expect(lines[0], 'IDVNM0990001232079099000123<<<');
    });
  });

  group('ChipReaderService.buildChipDataFromRaw', () {
    test(
        'CAN mode không truyền documentNumber vẫn lấy đúng 12 số CCCD từ DG13/DG1 (không bao giờ lấy 6 số CAN)',
        () {
      final fields = <int>[
        ..._taggedField(1, '079099000123'),
        ..._taggedField(2, 'PHẠM THỊ MAI'),
        ..._taggedField(3, '20/11/1995'),
        ..._taggedField(4, 'Nữ'),
        ..._taggedField(5, 'Việt Nam'),
        ..._taggedField(6, 'Kinh'),
        ..._taggedField(7, 'Không'),
        ..._taggedField(8, 'Hải Châu, Đà Nẵng'),
        ..._taggedField(9, '45 Nguyễn Văn Linh, Đà Nẵng'),
        ..._taggedField(10, 'Sẹo nhỏ 1cm cánh mũi phải'),
        ..._taggedField(11, '10/06/2022'),
        ..._taggedField(12, '20/11/2035'),
      ];
      final dg13Bytes = _berTlv(0x6D, _berTlv(0x30, fields));

      final raw = CccdData(
        documentNumber: '099000123', // 9 số MRZ
        fullName: 'PHAM THI MAI', // ASCII từ DG1
        dateOfBirth: DateTime(1995, 11, 20),
        dateOfExpiry: DateTime(2035, 11, 20),
        gender: 'F',
        nationality: 'VNM',
        portrait: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]),
        extensions: {
          SenHongCccdProtocol.extDg1Cccd12: '079099000123',
          SenHongCccdProtocol.extDg1MrzLines: [
            'IDVNM0990001232079099000123<<<',
            '9511202F3511205VNM<<<<<<<<<<<4',
            'PHAM<<THI<MAI<<<<<<<<<<<<<<<<<',
          ],
          SenHongCccdProtocol.extDg13Bytes: dg13Bytes,
          SenHongCccdProtocol.extSodPresent: true,
          SenHongCccdProtocol.extDataGroupsRead: ['DG1', 'DG2', 'DG13', 'SOD'],
        },
      );

      final chip = ChipReaderService.buildChipDataFromRaw(
        raw,
        callerDocumentNumber: null, // CAN-only call!
        authMethod: 'PACE (CAN)',
        now: DateTime(2026, 11, 26, 22, 10),
      );

      expect(chip.documentNumber, '079099000123');
      expect(chip.cccdNumber, '079099000123');
      expect(chip.mrzDocumentNumber, '099000123');
      expect(
          chip.fullName, 'PHẠM THỊ MAI'); // Ưu tiên tiếng Việt có dấu từ DG13
      expect(chip.placeOfOrigin, 'Hải Châu, Đà Nẵng');
      expect(chip.placeOfResidence, '45 Nguyễn Văn Linh, Đà Nẵng');
      expect(chip.issueDate, '10/06/2022');
      expect(chip.expiryDate, '20/11/2035');
      expect(chip.personalIdentification, 'Sẹo nhỏ 1cm cánh mũi phải');
      expect(chip.mrzRawLines.length, 3);
      expect(chip.readAt, '26/11/2026 22:10');
      expect(chip.dg13Present, isTrue);
      expect(chip.sodPresent, isTrue);
      expect(chip.sodSignatureValid, isFalse,
          reason: 'SOD được đọc nhưng chưa được kiểm chữ ký PKI cục bộ');
    });
  });

  group('MrzScanner OCR Mặt Trước, Mặt Sau & Merge', () {
    test(
        'parseFrontText xử lý nhãn song ngữ không nuốt đuôi tiếng Anh và giữ đủ quê quán/thường trú đa dòng',
        () {
      const ocrFront = '''
CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM
CĂN CƯỚC CÔNG DÂN
Số / No.: 079099000123
Họ và tên / Full name:
NGUYỄN VĂN AN
Ngày sinh / Date of birth: 01/01/1999
Giới tính / Sex: Nam
Quốc tịch / Nationality: Việt Nam
Quê quán / Place of origin:
Xã Trung An, Huyện Củ Chi,
TP. Hồ Chí Minh
Nơi thường trú / Place of residence:
123 Lê Lợi, Phường Bến Thành,
Quận 1, TP. Hồ Chí Minh
Có giá trị đến / Date of expiry: 01/01/2039
''';
      final front = MrzScanner.parseFrontText(ocrFront);
      expect(front.cccdNumber, '079099000123');
      expect(front.documentNumber, '099000123');
      expect(front.fullName, 'NGUYỄN VĂN AN');
      expect(front.gender, 'Nam');
      expect(front.nationality, 'Việt Nam');
      expect(front.placeOfOrigin, 'Xã Trung An, Huyện Củ Chi, TP. Hồ Chí Minh');
      expect(front.placeOfResidence,
          '123 Lê Lợi, Phường Bến Thành, Quận 1, TP. Hồ Chí Minh');
      expect(front.hasBacKeys, isTrue);
    });

    test(
        'parseBackTextLines trích xuất Đặc điểm nhận dạng, Ngày cấp, Nơi cấp, CAN, 12 số CCCD từ MRZ & 3 dòng MRZ',
        () {
      final lines = [
        'Đặc điểm nhận dạng / Personal identification:',
        'Nốt ruồi cách 2cm dưới sau đuôi mắt phải',
        'Ngày, tháng, năm / Date, month, year: 15/05/2021',
        'CỤC TRƯỞNG CỤC CẢNH SÁT',
        'QUẢN LÝ HÀNH CHÍNH VỀ TRẬT TỰ XÃ HỘI',
        'CAN: 123456',
        'IDVNM0990001232079099000123<<<',
        '9901015M3901012VNM<<<<<<<<<<<8',
        'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<',
      ];

      final back = MrzScanner.parseBackTextLines(lines);
      expect(back.personalIdentification,
          'Nốt ruồi cách 2cm dưới sau đuôi mắt phải');
      expect(back.issueDate, '15/05/2021');
      expect(back.issuingAuthority, 'Cục Cảnh sát QLHC về TTXH');
      expect(back.canNumber, '123456');
      expect(back.mrzRawLines.length, 3);
      expect(back.cccdNumber, '079099000123');
      expect(back.mrzResult?.fullCccdNumber, '079099000123');
      expect(back.mrzResult?.gender, 'Nam');
      expect(back.mrzResult?.nationality, 'Việt Nam');
    });

    test(
        'mergeWithOcr giữ dữ liệu chip, bổ sung trường mặt sau/quê quán/tên có dấu còn thiếu',
        () {
      const chipOnlyDg1 = CccdChipData(
        documentNumber: '099000123',
        fullName: 'NGUYEN VAN AN',
        dateOfBirth: '01/01/1999',
        gender: 'Nam',
        expiryDate: '01/01/2039',
        sodSignatureValid: true,
        dg1Present: true,
      );
      const front = FrontCccdResult(
        cccdNumber: '079099000123',
        documentNumber: '099000123',
        fullName: 'NGUYỄN VĂN AN',
        placeOfOrigin: 'Củ Chi, TP. Hồ Chí Minh',
        placeOfResidence: 'Quận 1, TP. Hồ Chí Minh',
      );
      const back = BackCccdResult(
        issueDate: '15/05/2021',
        personalIdentification: 'Nốt ruồi C:2cm dưới mắt phải',
        issuingAuthority: 'Cục Cảnh sát QLHC về TTXH',
        mrzRawLines: [
          'IDVNM0990001232079099000123<<<',
          '9901015M3901012VNM<<<<<<<<<<<8',
          'NGUYEN<<VAN<AN<<<<<<<<<<<<<<<<',
        ],
      );

      final merged = chipOnlyDg1.mergeWithOcr(front: front, back: back);
      expect(merged.documentNumber, '079099000123');
      expect(merged.cccdNumber, '079099000123');
      expect(merged.fullName, 'NGUYỄN VĂN AN');
      expect(merged.placeOfOrigin, 'Củ Chi, TP. Hồ Chí Minh');
      expect(merged.placeOfResidence, 'Quận 1, TP. Hồ Chí Minh');
      expect(merged.issueDate, '15/05/2021');
      expect(merged.personalIdentification, 'Nốt ruồi C:2cm dưới mắt phải');
      expect(merged.issuingAuthority, 'Cục Cảnh sát QLHC về TTXH');
      expect(merged.mrzRawLines.length, 3);
    });

    test(
        'parseFrontText và mergeWithOcr loại bỏ nhiễu nhãn OCR như Full nane, Ngly sinhi Date of birth',
        () {
      const noisyFrontOcr = '''
Số / No.: 079099000123
Họ và tên / Full nane, BÙI VĂN DĨ, Ngly sinhi Date of birth: 15/08/1998
Giới tính / Sex: Nam
Có giá trị đến / Date of expiry: 15/08/2038
''';
      final front = MrzScanner.parseFrontText(noisyFrontOcr);
      expect(front.fullName, 'BÙI VĂN DĨ');
      expect(front.birthDateYYMMDD, '980815');

      const chipOnlyDg1 = CccdChipData(
        documentNumber: '099000123',
        fullName: 'BUI VAN DI',
        dateOfBirth: '15/08/1998',
        gender: 'Nam',
        expiryDate: '15/08/2038',
        sodSignatureValid: true,
        dg1Present: true,
      );
      const corruptedFrontResult = FrontCccdResult(
        cccdNumber: '079099000123',
        documentNumber: '099000123',
        fullName: 'Full nane, BÙI VÀNDĨ, Ngly sinhi Dat...',
      );

      final merged = chipOnlyDg1.mergeWithOcr(front: corruptedFrontResult);
      expect(merged.fullName, 'BUI VAN DI');
    });
  });
}
