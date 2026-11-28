import 'dart:typed_data';

import 'package:ekyc_sdk/src/nfc/chip_reader_service.dart';
import 'package:ekyc_sdk/src/nfc/fast_cccd_session.dart';
import 'package:flutter_cccd_vn/cccd_vietnam.dart';
import 'package:flutter_cccd_vn/extensions.dart';
import 'package:flutter_cccd_vn/src/crypto/iso9797.dart';
import 'package:flutter_cccd_vn/src/lds/asn1ObjectIdentifiers.dart';
import 'package:flutter_cccd_vn/src/lds/df1/efcom.dart';
import 'package:flutter_cccd_vn/src/lds/df1/efdg1.dart';
import 'package:flutter_cccd_vn/src/lds/df1/efdg13.dart';
import 'package:flutter_cccd_vn/src/lds/df1/efdg2.dart';
import 'package:flutter_cccd_vn/src/lds/df1/efsod.dart';
import 'package:flutter_cccd_vn/src/lds/tlv.dart';
import 'package:flutter_cccd_vn/src/proto/bac.dart';
import 'package:flutter_cccd_vn/src/proto/dba_key.dart';
import 'package:flutter_cccd_vn/src/proto/des_smcipher.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/iso7816.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/response_apdu.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/sm.dart';
import 'package:flutter_cccd_vn/src/proto/ssc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';

void main() {
  group('FastCccdSession — tối ưu chunk APDU & lắp ghép O(N)', () {
    test('Chọn sẵn kích thước chunk short-APDU tối ưu theo cipher SM', () {
      expect(FastCccdSession.initialChunkSizeForCipher(null), 256);
      expect(
        FastCccdSession.initialChunkSizeForCipher(CipherAlgorithm.AES),
        223,
      );
      expect(
        FastCccdSession.initialChunkSizeForCipher(CipherAlgorithm.DESede),
        231,
      );
    });

    test(
        'Đọc BAC đa chunk (DG1/COM/DG2 ~950B/DG13/SOD): 0 lỗi 67 00, 0 re-auth, SELECT DF1 đúng 1 lần',
        () async {
      final portrait = Uint8List.fromList(
        List<int>.generate(900, (i) => (i * 37 + 11) & 0xFF),
      );
      final dg2Bytes = _buildDg2Bytes(portrait);
      final filesBySfi = <int, Uint8List>{
        EfDG1.SFI: _buildDg1Bytes(),
        EfCOM.SFI: _buildComBytes([0x61, 0x75, 0x6D]),
        EfDG2.SFI: dg2Bytes,
        EfDG13.SFI: Uint8List.fromList([0x6D, 0x02, 0x01, 0x00]),
        EfSOD.SFI: Uint8List.fromList([0x77, 0x04, 0x30, 0x02, 0x05, 0x00]),
      };

      const docNum = '099000123';
      final dob = DateTime(1995, 11, 20);
      final exp = DateTime(2035, 11, 20);

      final card = _FakeBacCardTransport(
        dbaKey: DBAKey(docNum, dob, exp),
        filesBySfi: filesBySfi,
        maxPlainReadLen: 231,
      );

      final protocol = SenHongCccdProtocol();
      await protocol.authenticate(
        transport: card,
        credential: CccdMrz(
          documentNumber: docNum,
          dateOfBirth: dob,
          dateOfExpiry: exp,
        ),
      );

      final progressSteps = <(int, int, String)>[];
      final data = await protocol.readData(
        transport: card,
        onProgress: (c, t, stage) => progressSteps.add((c, t, stage)),
      );

      expect(card.getChallengeCount, 1,
          reason: 'Không được re-handshake BAC khi đọc bình thường');
      expect(card.externalAuthCount, 1);
      expect(card.selectDf1Count, 1,
          reason: 'SELECT DF1 chỉ được gọi 1 lần cho toàn phiên');
      expect(card.wrongLengthErrorsReturned, 0,
          reason: 'Không được gửi Le=1024 gây lỗi 67 00');
      expect(data.portrait, equals(portrait));
      expect(data.extensions[SenHongCccdProtocol.extSodPresent], isTrue);
      expect(
        data.extensions[SenHongCccdProtocol.extDataGroupsRead],
        equals(['DG1', 'DG2', 'DG13', 'SOD']),
      );
      expect(progressSteps.length, greaterThan(5));
      expect(progressSteps.last.$1, progressSteps.last.$2);
    });

    test(
        'Vẫn fallback an toàn khi thẻ giới hạn buffer nhỏ (160B → trả 67 00 cho 231B)',
        () async {
      final portrait = Uint8List.fromList(
        List<int>.generate(500, (i) => (i * 13 + 3) & 0xFF),
      );
      final filesBySfi = <int, Uint8List>{
        EfDG1.SFI: _buildDg1Bytes(),
        EfCOM.SFI: _buildComBytes([0x61, 0x75]),
        EfDG2.SFI: _buildDg2Bytes(portrait),
        EfSOD.SFI: Uint8List.fromList([0x77, 0x02, 0x05, 0x00]),
      };

      const docNum = '099000123';
      final dob = DateTime(1995, 11, 20);
      final exp = DateTime(2035, 11, 20);

      final card = _FakeBacCardTransport(
        dbaKey: DBAKey(docNum, dob, exp),
        filesBySfi: filesBySfi,
        maxPlainReadLen: 160,
      );

      final protocol = SenHongCccdProtocol();
      await protocol.authenticate(
        transport: card,
        credential: CccdMrz(
          documentNumber: docNum,
          dateOfBirth: dob,
          dateOfExpiry: exp,
        ),
      );
      final data = await protocol.readData(transport: card);

      expect(card.wrongLengthErrorsReturned, greaterThan(0));
      expect(card.getChallengeCount, 1,
          reason:
              '67 00 bọc trong SM hợp lệ chỉ giảm _maxRead, KHÔNG được re-handshake BAC');
      expect(data.portrait, equals(portrait));
    });

    test('readEfCardAccess gửi short APDU Le <= 256 (không gửi 1024)', () async {
      final card = _FakeCardAccessTransport(
        cardAccessBytes: Uint8List.fromList(const [
          0x31, 0x14, 0x30, 0x12, 0x06, 0x0A, 0x04, 0x00, 0x7F, 0x00, 0x07,
          0x02, 0x02, 0x04, 0x02, 0x02, 0x02, 0x01, 0x02, 0x02, 0x01, 0x0C,
        ]),
      );
      final session = FastCccdSession(card);
      final access = await session.readEfCardAccess();

      expect(access.isPaceInfoSet, isTrue);
      expect(card.sawExtendedLe, isFalse,
          reason: 'EF.CardAccess phải dùng short APDU (<= 256B)');
    });

    test(
        'probeEfSOD chỉ gửi 1 APDU (8 byte header) thay vì tải toàn bộ 3KB EF.SOD',
        () async {
      final hugeSodContent = Uint8List.fromList(
        List<int>.generate(3000, (i) => (i * 7 + 3) & 0xFF),
      );
      final hugeSodEf = TLV.encode(EfSOD.TAG, hugeSodContent);
      final filesBySfi = <int, Uint8List>{
        EfDG1.SFI: _buildDg1Bytes(),
        EfCOM.SFI: _buildComBytes([0x61, 0x6D]),
        EfDG13.SFI: Uint8List.fromList([0x6D, 0x02, 0x01, 0x00]),
        EfSOD.SFI: hugeSodEf,
      };

      const docNum = '099000123';
      final dob = DateTime(1995, 11, 20);
      final exp = DateTime(2035, 11, 20);

      final card = _FakeBacCardTransport(
        dbaKey: DBAKey(docNum, dob, exp),
        filesBySfi: filesBySfi,
        maxPlainReadLen: 231,
      );

      final protocol = SenHongCccdProtocol();
      await protocol.authenticate(
        transport: card,
        credential: CccdMrz(
          documentNumber: docNum,
          dateOfBirth: dob,
          dateOfExpiry: exp,
        ),
      );
      final data = await protocol.readData(transport: card);

      expect(data.extensions[SenHongCccdProtocol.extSodPresent], isTrue);
      expect(card.readCountBySfi[EfSOD.SFI], 1,
          reason: 'EF.SOD 3KB chỉ được probe đúng 1 APDU header');
    });

    test(
        'Tự động fallback in-session từ PACE sang BAC trên cùng lần chạm thẻ khi thẻ không hỗ trợ PACE',
        () async {
      final filesBySfi = <int, Uint8List>{
        EfDG1.SFI: _buildDg1Bytes(),
        EfCOM.SFI: _buildComBytes([0x61]),
        EfSOD.SFI: Uint8List.fromList([0x77, 0x02, 0x05, 0x00]),
      };

      const docNum = '099000123';
      final dob = DateTime(1995, 11, 20);
      final exp = DateTime(2035, 11, 20);

      final card = _FakeBacCardTransport(
        dbaKey: DBAKey(docNum, dob, exp),
        filesBySfi: filesBySfi,
        maxPlainReadLen: 231,
      );

      final protocol = SenHongCccdProtocol(
        fallbackCredential: CccdMrz(
          documentNumber: docNum,
          dateOfBirth: dob,
          dateOfExpiry: exp,
        ),
      );

      await protocol.authenticate(
        transport: card,
        credential: CccdCan('000123'),
      );
      final data = await protocol.readData(transport: card);

      expect(protocol.establishedAuthMethod, 'BAC (MRZ)');
      expect(
        data.extensions[SenHongCccdProtocol.extAuthMethod],
        'BAC (MRZ)',
      );
      expect(card.externalAuthCount, 1);
    });
  });
}

class _FakeCardAccessTransport extends ComProvider {
  _FakeCardAccessTransport({required this.cardAccessBytes})
      : super(Logger('test.card_access'));

  final Uint8List cardAccessBytes;
  bool connected = true;
  bool sawExtendedLe = false;

  @override
  Future<void> connect() async => connected = true;

  @override
  Future<void> disconnect() async => connected = false;

  @override
  bool isConnected() => connected;

  @override
  Future<Uint8List> transceive(Uint8List data) async {
    final ins = data[1];
    if (ins == ISO7816_INS.SELECT_FILE) {
      return StatusWord.success.toBytes();
    }
    if (ins == ISO7816_INS.READ_BINARY) {
      if (data.length > 5) {
        sawExtendedLe = true;
        return StatusWord.wrongLength.toBytes();
      }
      return Uint8List.fromList(
        [...cardAccessBytes, ...StatusWord.success.toBytes()],
      );
    }
    return StatusWord.invalidInstructionCode.toBytes();
  }
}

class _FakeBacCardTransport extends ComProvider {
  _FakeBacCardTransport({
    required this.dbaKey,
    required this.filesBySfi,
    required this.maxPlainReadLen,
  }) : super(Logger('test.bac_card'));

  final DBAKey dbaKey;
  final Map<int, Uint8List> filesBySfi;
  final int maxPlainReadLen;

  bool connected = true;
  int getChallengeCount = 0;
  int externalAuthCount = 0;
  int selectDf1Count = 0;
  int wrongLengthErrorsReturned = 0;
  final Map<int, int> readCountBySfi = {};

  Uint8List? _rndIcc;
  DES_SMCipher? _cipher;
  DESedeSSC? _ssc;
  Uint8List? _selectedFile;
  int? _selectedSfi;

  @override
  Future<void> connect() async => connected = true;

  @override
  Future<void> disconnect() async => connected = false;

  @override
  bool isConnected() => connected;

  @override
  Future<Uint8List> transceive(Uint8List rawApdu) async {
    final cla = rawApdu[0];
    final ins = rawApdu[1];

    if ((cla & ISO7816_CLA.SM_HEADER_AUTHN) == 0) {
      if (ins == ISO7816_INS.SELECT_FILE) {
        selectDf1Count++;
        _cipher = null;
        _ssc = null;
        return StatusWord.success.toBytes();
      }
      if (ins == ISO7816_INS.GET_CHALLENGE) {
        getChallengeCount++;
        _rndIcc = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8]);
        return Uint8List.fromList(
            [..._rndIcc!, ...StatusWord.success.toBytes()]);
      }
      if (ins == ISO7816_INS.EXTERNAL_AUTHENTICATE) {
        externalAuthCount++;
        final lc = rawApdu[4];
        final data = rawApdu.sublist(5, 5 + lc);
        final eIfd = data.sublist(0, BAC.eLen);
        final mIfd = data.sublist(BAC.eLen, BAC.eLen + BAC.macLen);
        if (!BAC.verifyEicc(Eicc: eIfd, Kmac: dbaKey.macKey, Micc: mIfd)) {
          return StatusWord.securityStatusNotSatisfied.toBytes();
        }
        final s = BAC.D(Kdec: dbaKey.encKey, Eicc: eIfd);
        final rndIfd = s.sublist(0, BAC.nonceLen);
        final kIfd = s.sublist(2 * BAC.nonceLen);
        final kIcc =
            Uint8List.fromList(List<int>.generate(16, (i) => i + 0xA0));

        final r = Uint8List.fromList([..._rndIcc!, ...rndIfd, ...kIcc]);
        final eIcc = BAC.E(Kenc: dbaKey.encKey, S: r);
        final mIcc = BAC.MAC(Kmac: dbaKey.macKey, Eifd: eIcc);

        final pairKs = BAC.calculateSessionKeys(Kifd: kIfd, Kicc: kIcc);
        _cipher = DES_SMCipher(pairKs.first, pairKs.second);
        _ssc = BAC.calculateSCC(RNDifd: rndIfd, RNDicc: _rndIcc!);
        return Uint8List.fromList(
            [...eIcc, ...mIcc, ...StatusWord.success.toBytes()]);
      }
      return StatusWord.securityStatusNotSatisfied.toBytes();
    }

    // Secure Messaging wrapped READ BINARY
    final cipher = _cipher!;
    final ssc = _ssc!;
    ssc.increment(); // command SSC

    final p1 = rawApdu[2];
    final p2 = rawApdu[3];
    final lc = rawApdu[4];
    final cData = rawApdu.sublist(5, 5 + lc);

    // Parse DO97 (Le) from wrapped C-APDU
    var le = 0;
    var cursor = 0;
    while (cursor < cData.length) {
      final tv = TLV.decode(cData.sublist(cursor));
      cursor += tv.encodedLen;
      if (tv.tag.value == SecureMessaging.tagDO97) {
        for (final b in tv.value) {
          le = (le << 8) | b;
        }
        if (le == 0) le = tv.value.length == 1 ? 256 : 65536;
      }
    }

    ssc.increment(); // response SSC

    if (ins != ISO7816_INS.READ_BINARY) {
      return _wrapSmResponse(cipher, ssc, StatusWord.invalidInstructionCode, null);
    }

    if (le > maxPlainReadLen) {
      wrongLengthErrorsReturned++;
      return _wrapSmResponse(cipher, ssc, StatusWord.wrongLength, null);
    }

    int offset;
    if ((p1 & 0x80) != 0) {
      final sfi = p1 & 0x1F;
      _selectedSfi = sfi;
      _selectedFile = filesBySfi[sfi];
      offset = p2;
    } else {
      offset = (p1 << 8) | p2;
    }
    if (_selectedSfi != null) {
      readCountBySfi[_selectedSfi!] = (readCountBySfi[_selectedSfi!] ?? 0) + 1;
    }

    final file = _selectedFile;
    if (file == null) {
      return _wrapSmResponse(cipher, ssc, StatusWord.fileNotFound, null);
    }
    if (offset >= file.length) {
      return _wrapSmResponse(cipher, ssc, StatusWord.unexpectedEOF, Uint8List(0));
    }
    final end = (offset + le <= file.length) ? offset + le : file.length;
    final slice = Uint8List.sublistView(file, offset, end);
    return _wrapSmResponse(cipher, ssc, StatusWord.success, slice);
  }

  Uint8List _wrapSmResponse(
    DES_SMCipher cipher,
    DESedeSSC ssc,
    StatusWord sw,
    Uint8List? plainData,
  ) {
    final do87 = (plainData != null && plainData.isNotEmpty)
        ? SecureMessaging.do87(
            cipher.encrypt(ISO9797.pad(plainData, 8), ssc: ssc),
            dataIsPadded: true,
          )
        : Uint8List(0);
    final do99 = TLV.encode(SecureMessaging.tagDO99, sw.toBytes());
    final k = ISO9797.pad(
      Uint8List.fromList([...ssc.toBytes(), ...do87, ...do99]),
      8,
    );
    final cc = cipher.mac(k, ssc: ssc);
    final do8E = SecureMessaging.do8E(cc);
    return Uint8List.fromList([...do87, ...do99, ...do8E, ...StatusWord.success.toBytes()]);
  }
}

Uint8List _buildComBytes(List<int> tags) {
  final content = <int>[
    ...TLV.encode(0x5F01, Uint8List.fromList('0107'.codeUnits)),
    ...TLV.encode(0x5F36, Uint8List.fromList('040000'.codeUnits)),
    ...TLV.encode(0x5C, Uint8List.fromList(tags)),
  ];
  return TLV.encode(0x60, Uint8List.fromList(content));
}

Uint8List _buildDg1Bytes() => Uint8List.fromList(
      '614B5F1F48493C415441534D4954483C3C4A4F484E3C543C3C3C3C3C3C3C3C3C3C3C3C3C3C3C3C3C3C3132333435363738393C484D44373430363232314D31303132333132303132323C3C3C30'
          .parseHex(),
    );

Uint8List _buildDg2Bytes(Uint8List portrait) {
  final facHeader = Uint8List(46);
  // "FAC\0"
  facHeader[0] = 0x46;
  facHeader[1] = 0x41;
  facHeader[2] = 0x43;
  facHeader[3] = 0x00;
  // Version "010\0"
  facHeader[4] = 0x30;
  facHeader[5] = 0x31;
  facHeader[6] = 0x30;
  facHeader[7] = 0x00;
  // lengthOfRecord (4), numberOfFacialImages=1 (2), facialRecordDataLength (4)
  facHeader[13] = 0x01;
  // _imageDataType at offset 35 = 0 (JPEG)
  final facBlock = Uint8List.fromList([...facHeader, ...portrait]);
  final bht = TLV.encode(0xA1, Uint8List.fromList([0x80, 0x01, 0x01]));
  final bdb = TLV.encode(0x5F2E, facBlock);
  final bit = TLV.encode(0x7F60, Uint8List.fromList([...bht, ...bdb]));
  final bigt = TLV.encode(
    0x7F61,
    Uint8List.fromList([...TLV.encode(0x02, Uint8List.fromList([0x01])), ...bit]),
  );
  return TLV.encode(0x75, bigt);
}
