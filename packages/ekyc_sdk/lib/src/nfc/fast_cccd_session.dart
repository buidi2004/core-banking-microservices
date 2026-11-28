import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_cccd_vn/dmrtd.dart';
import 'package:flutter_cccd_vn/src/lds/asn1ObjectIdentifiers.dart';
import 'package:flutter_cccd_vn/src/lds/df1/df1.dart';
import 'package:flutter_cccd_vn/src/proto/bac.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/icc.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/iso7816.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/response_apdu.dart';
import 'package:flutter_cccd_vn/src/proto/iso7816/sm.dart';
import 'package:flutter_cccd_vn/src/proto/mrtd_api.dart';
import 'package:flutter_cccd_vn/src/proto/pace.dart';

/// Phiên đọc chip tối ưu tốc độ dựa trên primitive của `flutter_cccd_vn`.
///
/// Khắc phục 3 điểm nghẽn lớn của `MrtdApi` mặc định:
/// 1. `MrtdApi` khởi tạo `_maxRead = 1024`, trong khi `MrtdSM.protect()` luôn ép
///    outer `Le = 256` — gây lỗi `67 00` ngay lệnh đọc đầu tiên và kích hoạt
///    `_reinitSession` (chạy lại toàn bộ bắt tay BAC hoặc PACE ECDH 1-2 giây).
///    Phiên này chọn sẵn kích thước chunk tối ưu cho short-APDU SM:
///    - **223 byte** với AES-SM (PACE): `223 + 1 pad = 224` → gói R-APDU 242B ≤ 256B
///      (tránh cả `67 00` lẫn tràn `61 02` khi dùng 224B).
///    - **231 byte** với 3DES-SM (BAC): `231 + 1 pad = 232` → gói R-APDU 250B ≤ 256B.
///    - **256 byte** trước khi bật SM (đọc `EF.CardAccess`).
/// 2. Thay `Uint8List.fromList(data + chunk)` ($O(N^2)$ copy mỗi chunk DG2) bằng
///    `BytesBuilder(copy: false)` ($O(N)$).
/// 3. Chỉ khởi tạo lại SM khi thực sự có lỗi SM (`SMError` / `69 87` / `69 88`),
///    và hỗ trợ callback tiến độ từng chunk cho các tệp lớn như `EF.DG2`.
class FastCccdSession {
  static const int _defaultPlainReadLength = 256;
  static const int _defaultAesSmReadLength = 223;
  static const int _defaultDesSmReadLength = 231;
  static const int _sodProbeReadLength = 8;

  static const int _selectP2NoData =
      ISO97816_SelectFileP2.returnFCP | ISO97816_SelectFileP2.returnFMD;

  final ICC icc;
  int _maxRead = _defaultPlainReadLength;
  Future<void> Function()? _reinitSession;
  bool _mfSelected = false;
  bool _df1Selected = false;
  bool _everSelectedDf1 = false;

  FastCccdSession(ComProvider transport) : icc = ICC(transport);

  /// Đặt lại trạng thái chọn DF/SM khi đổi phương thức xác thực trên cùng phiên thẻ.
  void resetState() {
    icc.sm = null;
    _reinitSession = null;
    _maxRead = _defaultPlainReadLength;
    _mfSelected = false;
    _df1Selected = false;
  }

  @visibleForTesting
  static int initialChunkSizeForCipher(CipherAlgorithm? cipher) {
    return switch (cipher) {
      CipherAlgorithm.AES => _defaultAesSmReadLength,
      CipherAlgorithm.DESede => _defaultDesSmReadLength,
      null => _defaultPlainReadLength,
    };
  }

  Future<EfCardAccess> readEfCardAccess() async {
    // Khi thẻ vừa chạm (chưa chọn DF1), chip mặc định ở MF và READ BINARY
    // theo SFI 0x1C đọc trực tiếp EF.CardAccess trong 1 APDU duy nhất.
    // Nếu trước đó đã chọn DF1 (ví dụ BAC thất bại rồi fallback sang PACE),
    // bắt buộc chuyển lại về MF trước khi đọc EF.CardAccess.
    if (_df1Selected || _everSelectedDf1) {
      await _selectMF();
    }
    try {
      final bytes = await _exec(() => _readFileBySFI(EfCardAccess.SFI));
      return EfCardAccess.fromBytes(bytes);
    } on PassportError {
      if (!_mfSelected) {
        await _selectMF();
        final bytes = await _exec(() => _readFileBySFI(EfCardAccess.SFI));
        return EfCardAccess.fromBytes(bytes);
      }
      rethrow;
    }
  }

  Future<void> startSessionPACE(
    AccessKey accessKey,
    EfCardAccess cardAccess,
  ) async {
    await _exec(() async {
      await _initPaceSessionFast(
        accessKey: accessKey,
        icc: icc,
        efCardAccess: cardAccess,
      );
      _applyOptimalSmChunkSize();
      _reinitSession = () async {
        icc.sm = null;
        await _initPaceSessionFast(
          accessKey: accessKey,
          icc: icc,
          efCardAccess: cardAccess,
        );
      };
    });
  }

  Future<void> startSessionBAC(DBAKey keys) async {
    await _selectDF1();
    await _exec(() async {
      await BAC.initSession(dbaKeys: keys, icc: icc);
      _applyOptimalSmChunkSize();
      _reinitSession = () async {
        icc.sm = null;
        await BAC.initSession(dbaKeys: keys, icc: icc);
      };
    });
  }

  Future<EfDG1> readEfDG1() async {
    await _selectDF1();
    return EfDG1.fromBytes(await _exec(() => _readFileBySFI(EfDG1.SFI)));
  }

  Future<EfCOM> readEfCOM() async {
    await _selectDF1();
    return EfCOM.fromBytes(await _exec(() => _readFileBySFI(EfCOM.SFI)));
  }

  Future<EfDG2> readEfDG2({
    void Function(int bytesRead, int totalBytes)? onChunkProgress,
  }) async {
    await _selectDF1();
    return EfDG2.fromBytes(
      await _exec(
        () => _readFileBySFI(EfDG2.SFI, onChunkProgress: onChunkProgress),
      ),
    );
  }

  Future<EfDG13> readEfDG13() async {
    await _selectDF1();
    return EfDG13.fromBytes(await _exec(() => _readFileBySFI(EfDG13.SFI)));
  }

  Future<EfDG11> readEfDG11() async {
    await _selectDF1();
    return EfDG11.fromBytes(await _exec(() => _readFileBySFI(EfDG11.SFI)));
  }

  Future<EfDG12> readEfDG12() async {
    await _selectDF1();
    return EfDG12.fromBytes(await _exec(() => _readFileBySFI(EfDG12.SFI)));
  }

  Future<EfSOD> readEfSOD() async {
    await _selectDF1();
    return EfSOD.fromBytes(await _exec(() => _readFileBySFI(EfSOD.SFI)));
  }

  /// Kiểm tra nhanh sự tồn tại & tính hợp lệ BER-TLV của EF.SOD chỉ bằng 1 APDU
  /// (8 byte header), tránh tải toàn bộ 2.5–4 KB chứng thư SOD (~15 APDU) khi
  /// phiên đọc chưa thực hiện đối soát chữ ký PKI cục bộ.
  Future<bool> probeEfSOD() async {
    await _selectDF1();
    return _exec(() async {
      final sfiParam = EfSOD.SFI | 0x80;
      final probeLen =
          _maxRead < _sodProbeReadLength ? _maxRead : _sodProbeReadLength;
      final rapdu = await _readInitialChunk(
        (ne) => icc.readBinaryBySFI(
          sfi: sfiParam,
          offset: 0,
          ne: ne < probeLen ? ne : probeLen,
        ),
      );
      final raw = rapdu.data;
      if (raw == null || raw.isEmpty) return false;
      final dtl = TLV.decodeTagAndLength(raw);
      return dtl.tag.value == EfSOD.TAG && dtl.length.value > 0;
    });
  }

  /// Thực thi PACE (ICAO 9303 Part 11) không có `Future.delayed(1000ms)` thừa
  /// như `PACE.initSession` gốc của `flutter_cccd_vn`, giúp tiết kiệm trọn 1 giây
  /// thời gian giữ thẻ trên mặt lưng điện thoại.
  static Future<void> _initPaceSessionFast({
    required AccessKey accessKey,
    required ICC icc,
    required EfCardAccess efCardAccess,
  }) async {
    final paceInfo = efCardAccess.paceInfo;
    if (paceInfo == null) {
      throw PACEError('PACEInfo is not present in EF.CardAccess');
    }
    if (!paceInfo.isPaceDomainParameterSupported) {
      throw PACEError('PACE domain parameter is not supported');
    }
    final paceProtocol = paceInfo.protocol;
    final paceDomainParameterId = paceInfo.parameterId!;

    // Step 0: MSE:Set AT
    final step0data =
        PACE.generateAuthenticationTemplateForMutualAuthenticationData(
      cryptographicMechanism: Uint8List.fromList(paceProtocol.identifier),
      paceRefType: accessKey.PACE_REF_KEY_TAG,
    );
    await icc.setAT(data: step0data);

    // Step 1: General Authenticate (Request Encrypted Nonce) — 0ms delay!
    final step1data = PACE.generateGeneralAuthenticateDataStep1();
    final step1Response =
        await icc.generalAuthenticatePACEstep1(data: step1data);
    final apduStep1Pace = ResponseAPDUStep1Pace(step1Response)..parse();
    final decryptedNonce = PACE.decryptNonce(
      paceProtocol: paceProtocol,
      nonce: apduStep1Pace.nonce,
      accessKey: accessKey,
    );

    // Steps 2, 3, 4: Key Agreement & Mutual Authentication
    if (paceProtocol.tokenAgreementAlgorithm == TOKEN_AGREEMENT_ALGO.ECDH) {
      await PACE.ecdh(
        icc: icc,
        nonce: decryptedNonce,
        paceDomainParameterId: paceDomainParameterId,
        paceProtocol: paceProtocol,
      );
    } else if (paceProtocol.tokenAgreementAlgorithm ==
        TOKEN_AGREEMENT_ALGO.DH) {
      await PACE.dh(
        icc: icc,
        nonce: decryptedNonce,
        paceDomainParameterId: paceDomainParameterId,
        paceProtocol: paceProtocol,
      );
    } else {
      throw PACEError('PACE token agreement algorithm is not supported');
    }
  }

  void _applyOptimalSmChunkSize() {
    _maxRead = initialChunkSizeForCipher(icc.sm?.cipher.type);
  }

  Future<void> _selectMF() async {
    if (_mfSelected) return;
    await _exec(() async {
      await icc
          .selectFileById(
            p2: _selectP2NoData,
            fileId: Uint8List.fromList([0x3F, 0x00]),
          )
          .onError<ICCError>((_, __) async {
        return await icc
            .selectFile(cla: ISO7816_CLA.NO_SM, p1: 0, p2: _selectP2NoData)
            .onError<ICCError>((_, __) async {
          return await icc
              .selectFile(
                cla: ISO7816_CLA.NO_SM,
                p1: 0,
                p2: 0,
                data: Uint8List.fromList([0x3F, 0x00]),
              )
              .onError<ICCError>((_, __) async {
            return await icc.selectFile(cla: ISO7816_CLA.NO_SM, p1: 0, p2: 0);
          });
        });
      });
    });
    _mfSelected = true;
    _df1Selected = false;
    _everSelectedDf1 = false;
  }

  Future<void> _selectDF1() async {
    if (_df1Selected) return;
    await _exec(() => icc.selectFileByDFName(
          dfName: DF1.AID,
          p2: _selectP2NoData,
        ));
    _df1Selected = true;
    _everSelectedDf1 = true;
    _mfSelected = false;
  }

  Future<Uint8List> _readFileBySFI(
    int sfi, {
    void Function(int bytesRead, int totalBytes)? onChunkProgress,
  }) async {
    final sfiParam = sfi | 0x80;
    if (sfiParam > 0x9F) {
      throw ArgumentError.value(sfi, 'sfi', 'Invalid SFI value');
    }

    final chunk1 = await _readInitialChunk(
      (ne) => icc.readBinaryBySFI(sfi: sfiParam, offset: 0, ne: ne),
    );
    final rawInitial = chunk1.data;
    if (rawInitial == null || rawInitial.isEmpty) {
      throw const MrtdApiError('Empty initial EF chunk');
    }

    final initialData = _trimInitialChunk(rawInitial);
    final dtl = TLV.decodeTagAndLength(initialData);
    final totalExpected = dtl.encodedLen + dtl.length.value;
    final remaining = totalExpected - initialData.length;

    if (remaining <= 0) {
      onChunkProgress?.call(totalExpected, totalExpected);
      return initialData;
    }

    onChunkProgress?.call(initialData.length, totalExpected);
    final rest = await _readBinary(
      offset: initialData.length,
      length: remaining,
      totalExpected: totalExpected,
      onChunkProgress: onChunkProgress,
    );

    final builder = BytesBuilder(copy: false)
      ..add(initialData)
      ..add(rest);
    final full = builder.takeBytes();
    if (full.length > totalExpected) {
      return full.sublist(0, totalExpected);
    }
    return full;
  }

  Future<ResponseAPDU> _readInitialChunk(
    Future<ResponseAPDU> Function(int ne) read,
  ) async {
    var smReinitAttempts = 0;
    while (true) {
      try {
        return await read(_maxRead);
      } on ICCError catch (error) {
        if (error.sw == StatusWord.wrongLength && _maxRead != 1) {
          _reduceMaxRead();
        } else if (error.sw.sw1 == StatusWord.sw1WrongLengthWithExactLength) {
          _maxRead = error.sw.sw2 == 0 ? 256 : error.sw.sw2;
        } else if (icc.sm != null &&
            (error.sw == StatusWord.smDataMissing ||
                error.sw == StatusWord.smDataInvalid) &&
            smReinitAttempts < 1 &&
            _reinitSession != null) {
          smReinitAttempts++;
          await _reinitSession!.call();
          continue;
        } else {
          _applyOptimalSmChunkSize();
          rethrow;
        }
        // Chỉ khởi tạo lại SM khi thẻ thực sự báo lỗi kênh SM (69 87 / 69 88).
        // Với lỗi 67 00 / 6C xx bọc trong SM (DO99 + DO8E hợp lệ), MrtdSM.unprotect
        // đã kiểm chứng MAC và tăng SSC đúng nhịp nên KHÔNG được re-auth.
        if (icc.sm != null &&
            (error.sw == StatusWord.smDataMissing ||
                error.sw == StatusWord.smDataInvalid) &&
            smReinitAttempts < 1) {
          smReinitAttempts++;
          await _reinitSession?.call();
        }
      } on SMError {
        if (smReinitAttempts >= 1 || _reinitSession == null) rethrow;
        smReinitAttempts++;
        await _reinitSession!.call();
      }
    }
  }

  Uint8List _trimInitialChunk(Uint8List data) {
    final dtl = TLV.decodeTagAndLength(data);
    final expectedLength = dtl.encodedLen + dtl.length.value;
    if (data.length <= expectedLength) return data;
    return data.sublist(0, expectedLength);
  }

  Future<Uint8List> _readBinary({
    required int offset,
    required int length,
    required int totalExpected,
    void Function(int bytesRead, int totalBytes)? onChunkProgress,
  }) async {
    final builder = BytesBuilder(copy: false);
    var remaining = length;
    var curOffset = offset;
    var smReinitAttempts = 0;

    while (remaining > 0) {
      var nRead = remaining > _maxRead ? _maxRead : remaining;
      try {
        ResponseAPDU rapdu;
        if (curOffset > 0x7FFF) {
          rapdu = await icc.readBinaryExt(offset: curOffset, ne: nRead);
        } else {
          if (curOffset + nRead > 0x7FFF) {
            nRead = 0x7FFF - curOffset;
          }
          rapdu = await icc.readBinary(offset: curOffset, ne: nRead);
        }

        if (rapdu.status == StatusWord.smDataMissing ||
            rapdu.status == StatusWord.smDataInvalid) {
          if (smReinitAttempts < 1 && _reinitSession != null) {
            smReinitAttempts++;
            await _reinitSession!.call();
            continue;
          }
        }

        final chunk = rapdu.data;
        if (chunk != null && chunk.isNotEmpty) {
          builder.add(chunk);
          curOffset += chunk.length;
          remaining -= chunk.length;
          onChunkProgress?.call(
            curOffset > totalExpected ? totalExpected : curOffset,
            totalExpected,
          );
        } else if (rapdu.status == StatusWord.unexpectedEOF) {
          break;
        } else {
          throw MrtdApiError(
            'Empty chunk while reading binary at offset=$curOffset',
            code: rapdu.status,
          );
        }
      } on ICCError catch (e) {
        if (e.sw == StatusWord.wrongLength && _maxRead != 1) {
          _reduceMaxRead();
        } else if (e.sw.sw1 == StatusWord.sw1WrongLengthWithExactLength) {
          _maxRead = e.sw.sw2 == 0 ? 256 : e.sw.sw2;
        } else if (icc.sm != null &&
            (e.sw == StatusWord.smDataMissing ||
                e.sw == StatusWord.smDataInvalid) &&
            smReinitAttempts < 1 &&
            _reinitSession != null) {
          smReinitAttempts++;
          await _reinitSession!.call();
          continue;
        } else {
          _applyOptimalSmChunkSize();
          throw MrtdApiError(
            'An error has occurred while trying to read file chunk.',
            code: e.sw,
          );
        }
        if (icc.sm != null &&
            (e.sw == StatusWord.smDataMissing ||
                e.sw == StatusWord.smDataInvalid) &&
            smReinitAttempts < 1) {
          smReinitAttempts++;
          await _reinitSession?.call();
        }
      } on SMError {
        if (smReinitAttempts >= 1 || _reinitSession == null) rethrow;
        smReinitAttempts++;
        await _reinitSession!.call();
      }
    }

    return builder.takeBytes();
  }

  void _reduceMaxRead() {
    if (_maxRead > 231) {
      _maxRead = 231;
    } else if (_maxRead > 223) {
      _maxRead = 223;
    } else if (_maxRead > 160) {
      _maxRead = 160;
    } else if (_maxRead > 128) {
      _maxRead = 128;
    } else if (_maxRead > 96) {
      _maxRead = 96;
    } else if (_maxRead > 64) {
      _maxRead = 64;
    } else if (_maxRead > 32) {
      _maxRead = 32;
    } else if (_maxRead > 16) {
      _maxRead = 16;
    } else if (_maxRead > 8) {
      _maxRead = 8;
    } else {
      _maxRead = 1;
    }
  }

  Future<T> _exec<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on ICCError catch (e) {
      var msg = e.sw.description();
      if (e.sw.sw1 == 0x63 && e.sw.sw2 == 0xcf) {
        msg = StatusWord.securityStatusNotSatisfied.description();
      }
      throw PassportError(msg, code: e.sw);
    } on MrtdApiError catch (e) {
      throw PassportError(e.message, code: e.code);
    }
  }
}
