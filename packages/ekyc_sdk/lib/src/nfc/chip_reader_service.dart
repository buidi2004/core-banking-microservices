import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cccd_vn/dmrtd.dart';
import 'package:flutter_cccd_vn/src/proto/can_key.dart';

import '../models/ekyc_models.dart';
import '../ocr/mrz_parser.dart';
import 'dg13_parser.dart';
import 'fast_cccd_session.dart';
import 'native_nfc_channel_client.dart';

/// Mã lỗi nghiệp vụ đọc chip — SDK map để UI hiển thị đúng hướng xử lý.
enum ChipReadErrorCode {
  nfcUnavailable,
  notIsoDepTag,
  authFailedBac, // BAC sai key (số thẻ / ngày sinh / hạn sai)
  authFailedCan, // CAN sai hoặc PACE không xác thực được
  paceRequired, // Thẻ mới từ chối BAC (69 82) — cần CAN để dùng PACE
  integrityFailure, // MAC/checksum hoặc tính toàn vẹn dữ liệu thất bại
  unsupportedCard,
  timeout,
  cancelled,
  readFailed,
}

class ChipReadException implements Exception {
  final ChipReadErrorCode code;
  final String message;
  final String? detail;

  const ChipReadException(this.code, this.message, {this.detail});

  @override
  String toString() => 'ChipReadException($code): $message'
      '${detail != null ? ' | $detail' : ''}';
}

/// Giao thức đọc chip CCCD/Căn cước VN mở rộng: đọc đủ EF.DG1 (kể cả optionalData
/// chứa 12 số CCCD & MRZ 3 dòng), EF.DG2, EF.DG13 (Dân tộc, Tôn giáo, Quê quán,
/// Thường trú, Đặc điểm nhận dạng, Ngày cấp, CMND cũ, Cha/Mẹ/Vợ-Chồng),
/// và best-effort EF.DG11 / EF.DG12 / EF.SOD.
final class SenHongCccdProtocol implements CccdProtocol {
  final CccdPassportFactory? _passportFactory;
  final bool includeSod;
  final CccdCredential? fallbackCredential;
  final List<CccdCredential> fallbackCredentials;
  Passport? _passport;
  FastCccdSession? _fastSession;
  String? _establishedAuthMethod;

  String? get establishedAuthMethod => _establishedAuthMethod;

  static const String extDg1Cccd12 = 'dg1Cccd12';
  static const String extDg1MrzLines = 'dg1MrzLines';
  static const String extDg11PermanentAddress = 'dg11PermanentAddress';
  static const String extDg11PlaceOfBirth = 'dg11PlaceOfBirth';
  static const String extDg11PersonalNumber = 'dg11PersonalNumber';
  static const String extDg11NameOfHolder = 'dg11NameOfHolder';
  static const String extDg12IssueDate = 'dg12IssueDate';
  static const String extDg12IssuingAuthority = 'dg12IssuingAuthority';
  static const String extDg13Bytes = 'dg13';
  static const String extDg13Parsed = 'dg13Parsed';
  static const String extSodPresent = 'sodPresent';
  static const String extDataGroupsRead = 'dataGroupsRead';
  static const String extDg11Present = 'dg11Present';
  static const String extDg12Present = 'dg12Present';
  static const String extAuthMethod = 'authMethod';

  SenHongCccdProtocol({
    CccdPassportFactory? passportFactory,
    this.includeSod = true,
    this.fallbackCredential,
    List<CccdCredential> fallbackCredentials = const [],
  })  : _passportFactory = passportFactory,
        fallbackCredentials = <CccdCredential>[
          if (fallbackCredential != null) fallbackCredential,
          ...fallbackCredentials,
        ];

  static String _labelForCredential(CccdCredential cred) =>
      cred is CccdCan ? 'PACE (CAN)' : 'BAC (MRZ)';

  static bool _isSameCredential(CccdCredential a, CccdCredential b) {
    if (a is CccdCan && b is CccdCan) {
      return a.value == b.value;
    }
    if (a is CccdMrz && b is CccdMrz) {
      return a.documentNumber == b.documentNumber &&
          a.dateOfBirth == b.dateOfBirth &&
          a.dateOfExpiry == b.dateOfExpiry;
    }
    return false;
  }

  static bool _isTransportDisconnect(Object error) =>
      error is ComProviderError ||
      error is CccdConnectionException ||
      error is CccdTagLostException ||
      error is CccdTimeoutException;

  Future<void> _authenticateOnce({
    required CccdCredential credential,
    required Passport? passport,
    required FastCccdSession? fastSession,
  }) async {
    if (credential case CccdCan(:final value)) {
      final EfCardAccess cardAccess;
      try {
        cardAccess = fastSession != null
            ? await fastSession.readEfCardAccess()
            : await passport!.readEfCardAccess();
      } on EfParseError catch (e) {
        throw CccdUnsupportedCardException(
          'Card EF.CardAccess does not contain valid PACEInfo: ${e.message}',
        );
      }
      if (!cardAccess.isPaceInfoSet) {
        throw const CccdUnsupportedCardException(
          'Card does not advertise PACE',
        );
      }
      if (fastSession != null) {
        await fastSession.startSessionPACE(CanKey(value), cardAccess);
      } else {
        await passport!.startSessionPACE(CanKey(value), cardAccess);
      }
    } else if (credential
        case CccdMrz(
          :final documentNumber,
          :final dateOfBirth,
          :final dateOfExpiry,
        )) {
      final dbaKey = DBAKey(documentNumber, dateOfBirth, dateOfExpiry);
      if (fastSession != null) {
        await fastSession.startSessionBAC(dbaKey);
      } else {
        await passport!.startSession(dbaKey);
      }
    } else {
      throw const CccdUnsupportedCardException(
        'Unsupported CCCD credential type',
      );
    }
  }

  @override
  Future<void> authenticate({
    required ComProvider transport,
    required CccdCredential credential,
  }) async {
    _passport = null;
    _fastSession = null;
    _establishedAuthMethod = null;
    final customFactory = _passportFactory;
    var passport = customFactory != null ? customFactory(transport) : null;
    final fastSession =
        customFactory == null ? FastCccdSession(transport) : null;

    try {
      try {
        await _authenticateOnce(
          credential: credential,
          passport: passport,
          fastSession: fastSession,
        );
        _establishedAuthMethod = _labelForCredential(credential);
      } catch (primaryError) {
        if (_isTransportDisconnect(primaryError) ||
            !transport.isConnected() ||
            fallbackCredentials.isEmpty) {
          rethrow;
        }
        var recovered = false;
        for (final fb in fallbackCredentials) {
          if (_isSameCredential(fb, credential)) continue;
          if (!transport.isConnected()) break;
          if (kDebugMode) {
            debugPrint(
              '[SEN HỒNG NFC] Xác thực ${_labelForCredential(credential)} thất bại '
              '($primaryError) — tự động chuyển sang ${_labelForCredential(fb)} '
              'ngay trên cùng phiên chạm thẻ...',
            );
          }
          fastSession?.resetState();
          if (customFactory != null) {
            passport = customFactory(transport);
          }
          try {
            await _authenticateOnce(
              credential: fb,
              passport: passport,
              fastSession: fastSession,
            );
            _establishedAuthMethod = _labelForCredential(fb);
            recovered = true;
            break;
          } catch (fbError) {
            if (_isTransportDisconnect(fbError)) {
              rethrow;
            }
          }
        }
        if (!recovered) {
          throw primaryError;
        }
      }

      _passport = passport;
      _fastSession = fastSession;
    } on CccdException {
      rethrow;
    } on EfParseError catch (error) {
      throw CccdParseException(error.message);
    } on PassportError catch (error) {
      throw CccdAuthenticationException(error.message);
    } on ComProviderError catch (error) {
      throw mapCccdTransportError(error);
    } catch (error) {
      throw CccdAuthenticationException(error.toString());
    }
  }

  @override
  Future<CccdData> readData({
    required ComProvider transport,
    CccdReadProgress? onProgress,
  }) async {
    final passport = _passport;
    final fastSession = _fastSession;
    if (passport == null && fastSession == null) {
      throw const CccdAuthenticationException(
          'CCCD session is not established');
    }

    try {
      const total = 100;
      var completed = 0;
      void report(int delta, String stage) {
        completed = (completed + delta).clamp(0, total);
        onProgress?.call(completed, total, stage);
      }

      final dataGroupsRead = <String>[];

      final dg1 = fastSession != null
          ? await fastSession.readEfDG1()
          : await passport!.readEfDG1();
      final mrz = dg1.mrz;
      dataGroupsRead.add('DG1');
      final dg1Cccd12 =
          Dg13Parser.extractCccd12FromOptionalData(mrz.optionalData);
      final dg1MrzLines = Dg13Parser.formatTd1MrzLines(mrz.toEncodedString());
      report(10, 'Đọc thông tin cơ bản (DG1)');

      final com = fastSession != null
          ? await fastSession.readEfCOM()
          : await passport!.readEfCOM();
      final tags = com.dgTags;
      final hasPortrait = tags.contains(DgTag(EfDG2.TAG.value));
      final hasDg13 = tags.contains(DgTag(EfDG13.TAG.value));
      final hasDg11 = tags.contains(DgTag(EfDG11.TAG.value));
      final hasDg12 = tags.contains(DgTag(EfDG12.TAG.value));
      report(5, 'Đọc mục lục dữ liệu (EF.COM)');

      Uint8List? portrait;
      var portraitFormat = CccdPortraitFormat.unknown;
      if (hasPortrait) {
        final dg2Base = completed;
        const dg2Weight = 55;
        var lastChunkBucket = -1;
        final dg2 = fastSession != null
            ? await fastSession.readEfDG2(
                onChunkProgress: (bytesRead, totalBytes) {
                  if (totalBytes <= 0) return;
                  final bucket = ((bytesRead * 5) ~/ totalBytes).clamp(0, 5);
                  if (bucket > lastChunkBucket && bucket < 5) {
                    lastChunkBucket = bucket;
                    completed = dg2Base + ((dg2Weight * bucket) ~/ 5);
                    onProgress?.call(
                      completed,
                      total,
                      'Đang đọc ảnh chân dung (DG2)...',
                    );
                  }
                },
              )
            : await passport!.readEfDG2();
        portrait = dg2.imageData;
        portraitFormat = switch (dg2.imageType) {
          ImageType.jpeg => CccdPortraitFormat.jpeg,
          ImageType.jpeg2000 => CccdPortraitFormat.jpeg2000,
          null => CccdPortraitFormat.unknown,
        };
        if (portrait != null && portrait.isNotEmpty) {
          dataGroupsRead.add('DG2');
        }
        completed = dg2Base + dg2Weight;
        onProgress?.call(completed, total, 'Đọc ảnh chân dung (DG2)');
      }

      Uint8List? dg13Bytes;
      Dg13Data? parsedDg13;
      if (hasDg13) {
        final rawDg13 = fastSession != null
            ? await fastSession.readEfDG13()
            : await passport!.readEfDG13();
        dg13Bytes = Uint8List.fromList(rawDg13.toBytes());
        if (dg13Bytes.isNotEmpty) {
          dataGroupsRead.add('DG13');
          parsedDg13 = Dg13Parser.parse(dg13Bytes);
        }
        report(15, 'Đọc dữ liệu chi tiết công dân (DG13)');
      }

      // Chỉ đọc thêm DG11 nếu thẻ có khai báo VÀ DG13 chưa cung cấp đủ
      // thông tin quê quán / thường trú / họ tên có dấu (tiết kiệm 1-2 APDU).
      final dg13HasCoreIdentity = parsedDg13 != null &&
          parsedDg13.fullName != null &&
          parsedDg13.placeOfOrigin != null &&
          parsedDg13.placeOfResidence != null;

      String? dg11PermAddress;
      String? dg11PlaceOfBirth;
      String? dg11PersonalNum;
      String? dg11Name;
      var dg11Ok = false;
      if (hasDg11 && !dg13HasCoreIdentity) {
        try {
          final dg11 = fastSession != null
              ? await fastSession.readEfDG11()
              : await passport!.readEfDG11();
          dg11Ok = true;
          dataGroupsRead.add('DG11');
          dg11Name = dg11.nameOfHolder?.trim();
          dg11PersonalNum = dg11.personalNumber?.trim();
          if (dg11.permanentAddress.isNotEmpty) {
            dg11PermAddress = dg11.permanentAddress
                .map((e) => e.replaceAll('<', ' ').trim())
                .where((e) => e.isNotEmpty)
                .join(', ');
          }
          if (dg11.placeOfBirth.isNotEmpty) {
            dg11PlaceOfBirth = dg11.placeOfBirth
                .map((e) => e.replaceAll('<', ' ').trim())
                .where((e) => e.isNotEmpty)
                .join(', ');
          }
        } catch (_) {
          // DG11 là best-effort theo từng phôi thẻ
        }
        report(5, 'Đọc dữ liệu mở rộng (DG11)');
      }

      String? dg12IssueDate;
      String? dg12Authority;
      var dg12Ok = false;
      if (hasDg12 && (parsedDg13?.issueDate == null)) {
        try {
          final dg12 = fastSession != null
              ? await fastSession.readEfDG12()
              : await passport!.readEfDG12();
          dg12Ok = true;
          dataGroupsRead.add('DG12');
          if (dg12.dateOfIssue != null) {
            final d = dg12.dateOfIssue!;
            dg12IssueDate =
                '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
          }
          dg12Authority = dg12.issuingAuthority?.trim();
        } catch (_) {
          // DG12 là best-effort theo từng phôi thẻ
        }
        report(5, 'Đọc thông tin cấp phát (DG12)');
      }

      var sodPresent = false;
      if (includeSod) {
        try {
          if (fastSession != null) {
            sodPresent = await fastSession.probeEfSOD();
          } else {
            final sod = await passport!.readEfSOD();
            sodPresent = sod.toBytes().isNotEmpty;
          }
          if (sodPresent) {
            dataGroupsRead.add('SOD');
          }
        } catch (_) {
          // Không làm rớt phiên đọc nếu chip không cho đọc EF.SOD
        }
        report(5, 'Kiểm tra EF.SOD (1 APDU)');
      }

      onProgress?.call(total, total, 'Hoàn tất');

      return CccdData(
        documentNumber: mrz.documentNumber,
        fullName: '${mrz.lastName} ${mrz.firstName}'.trim(),
        dateOfBirth: mrz.dateOfBirth,
        dateOfExpiry: mrz.dateOfExpiry,
        gender: mrz.gender,
        nationality: mrz.nationality,
        portrait: portrait,
        portraitFormat: portraitFormat,
        extensions: {
          if (dg1Cccd12 != null) extDg1Cccd12: dg1Cccd12,
          if (dg1MrzLines.isNotEmpty) extDg1MrzLines: dg1MrzLines,
          if (dg13Bytes != null) extDg13Bytes: dg13Bytes,
          if (parsedDg13 != null) extDg13Parsed: parsedDg13,
          if (dg11PermAddress != null) extDg11PermanentAddress: dg11PermAddress,
          if (dg11PlaceOfBirth != null) extDg11PlaceOfBirth: dg11PlaceOfBirth,
          if (dg11PersonalNum != null) extDg11PersonalNumber: dg11PersonalNum,
          if (dg11Name != null) extDg11NameOfHolder: dg11Name,
          if (dg12IssueDate != null) extDg12IssueDate: dg12IssueDate,
          if (dg12Authority != null) extDg12IssuingAuthority: dg12Authority,
          if (_establishedAuthMethod != null)
            extAuthMethod: _establishedAuthMethod,
          extDg11Present: dg11Ok,
          extDg12Present: dg12Ok,
          extSodPresent: sodPresent,
          extDataGroupsRead: List<String>.unmodifiable(dataGroupsRead),
        },
      );
    } on CccdException {
      rethrow;
    } on PassportError catch (error) {
      throw CccdParseException(error.message);
    } on ComProviderError catch (error) {
      throw mapCccdTransportError(error);
    } catch (error) {
      throw CccdParseException(error.toString());
    }
  }

  @override
  Future<void> reset() async {
    _passport = null;
    _fastSession = null;
    _establishedAuthMethod = null;
  }
}

/// Đọc chip CCCD gắn chip theo ICAO 9303 (fork ZeroPass/dmrtd + adapter VN).
///
/// Đọc đầy đủ EF.DG1 (MRZ + 12 số CCCD), EF.DG2 (ảnh chân dung), EF.DG13
/// (Quê quán, Thường trú, Ngày cấp, Đặc điểm nhận dạng, Dân tộc, Tôn giáo,
/// CMND cũ, Nhân thân) và best-effort EF.DG11 / EF.DG12 / EF.SOD.
class ChipReaderService {
  final NativeNfcChannelClient _nativeClient;

  ChipReaderService({NativeNfcChannelClient? nativeClient})
      : _nativeClient = nativeClient ?? NativeNfcChannelClient();

  /// NFC khả dụng qua native Android NfcAdapter / iOS CoreNFC.
  Future<bool> isNfcAvailable() async {
    return _nativeClient.isNfcAvailable();
  }

  /// Đọc chip bằng BAC key suy diễn từ MRZ (thẻ CCCD chuẩn).
  /// Nếu có [fallbackCan] hoặc [documentNumber] đủ 12 chữ số CCCD (6 số cuối là CAN),
  /// lớp native sẽ tự động fallback sang PACE (CAN) ngay trên cùng lần chạm thẻ
  /// nếu thẻ từ chối BAC (69 82) hoặc lệch ngày OCR.
  Future<CccdChipData> readCccdChip({
    required String documentNumber,
    required String birthDateYYMMDD,
    required String expiryDateYYMMDD,
    String? fallbackCan,
    Function(double progress, String status)? onProgress,
    bool skipAvailabilityCheck = false,
    bool includeSod = true,
  }) async {
    final cleanInput = documentNumber.replaceAll(RegExp(r'\s+'), '');
    final bacDocNum = _normalizeBacDocumentNumber(cleanInput);
    _parseYYMMDD(birthDateYYMMDD, isBirth: true);
    _parseYYMMDD(expiryDateYYMMDD);

    final candidateCan = fallbackCan?.trim() ??
        (RegExp(r'^\d{12}$').hasMatch(cleanInput)
            ? cleanInput.substring(6)
            : null);

    final fallbackExpiries = <String>[];
    for (final milestoneExp
        in MrzParser.candidateVietnameseCccdExpiryYYMMDDs(birthDateYYMMDD)) {
      if (milestoneExp != expiryDateYYMMDD.trim()) {
        try {
          _parseYYMMDD(milestoneExp);
          fallbackExpiries.add(milestoneExp);
        } catch (_) {}
      }
    }

    return _readViaNative(
      authMode: 'BAC',
      documentNumber: bacDocNum,
      callerDocumentNumber: cleanInput,
      birthDateYYMMDD: birthDateYYMMDD.trim(),
      expiryDateYYMMDD: expiryDateYYMMDD.trim(),
      can: null,
      fallbackCan: (candidateCan != null && RegExp(r'^\d{6}$').hasMatch(candidateCan))
          ? candidateCan
          : null,
      fallbackExpiryDates: fallbackExpiries,
      onProgress: onProgress,
      skipAvailabilityCheck: skipAvailabilityCheck,
      includeSod: includeSod,
    );
  }

  /// Đọc chip bằng PACE + CAN (thẻ Căn cước mẫu mới ưu tiên PACE hơn BAC).
  /// CAN là dãy 6 số in trên thẻ — không dùng làm số CCCD.
  /// Nếu truyền kèm [documentNumber], [fallbackBirthDateYYMMDD], [fallbackExpiryDateYYMMDD],
  /// lớp native sẽ tự động fallback sang BAC ngay trên cùng phiên chạm thẻ nếu thẻ không hỗ trợ PACE.
  Future<CccdChipData> readCccdChipWithCan({
    required String can,
    String? documentNumber,
    String? fallbackBirthDateYYMMDD,
    String? fallbackExpiryDateYYMMDD,
    Function(double progress, String status)? onProgress,
    bool skipAvailabilityCheck = false,
    bool includeSod = true,
  }) async {
    final cleanCan = can.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(cleanCan)) {
      throw const ChipReadException(
        ChipReadErrorCode.authFailedBac,
        'Số CAN phải gồm đúng 6 chữ số',
      );
    }
    final cleanCallerDoc = documentNumber?.replaceAll(RegExp(r'\s+'), '');
    String? bacDocNum;
    String? dobStr;
    String? primaryExp;
    final fallbackExpiries = <String>[];

    if (cleanCallerDoc != null &&
        cleanCallerDoc.length >= 9 &&
        fallbackBirthDateYYMMDD != null &&
        RegExp(r'^\d{6}$').hasMatch(fallbackBirthDateYYMMDD.trim())) {
      try {
        bacDocNum = _normalizeBacDocumentNumber(cleanCallerDoc);
        dobStr = fallbackBirthDateYYMMDD.trim();
        _parseYYMMDD(dobStr, isBirth: true);
        final expCandidates = <String>[
          if (fallbackExpiryDateYYMMDD != null &&
              RegExp(r'^\d{6}$').hasMatch(fallbackExpiryDateYYMMDD.trim()))
            fallbackExpiryDateYYMMDD.trim(),
          ...MrzParser.candidateVietnameseCccdExpiryYYMMDDs(dobStr),
        ];
        final seenExp = <String>{};
        for (final expStr in expCandidates) {
          if (seenExp.add(expStr)) {
            _parseYYMMDD(expStr);
            if (primaryExp == null) {
              primaryExp = expStr;
            } else {
              fallbackExpiries.add(expStr);
            }
          }
        }
      } catch (_) {}
    }

    return _readViaNative(
      authMode: 'PACE',
      documentNumber: bacDocNum,
      callerDocumentNumber: cleanCallerDoc,
      birthDateYYMMDD: dobStr,
      expiryDateYYMMDD: primaryExp,
      can: cleanCan,
      fallbackCan: null,
      fallbackExpiryDates: fallbackExpiries,
      onProgress: onProgress,
      skipAvailabilityCheck: skipAvailabilityCheck,
      includeSod: includeSod,
    );
  }

  Future<CccdChipData> _readViaNative({
    required String authMode,
    String? documentNumber,
    String? callerDocumentNumber,
    String? birthDateYYMMDD,
    String? expiryDateYYMMDD,
    String? can,
    String? fallbackCan,
    List<String> fallbackExpiryDates = const [],
    Function(double progress, String status)? onProgress,
    bool skipAvailabilityCheck = false,
    bool includeSod = true,
  }) async {
    if (!skipAvailabilityCheck && !await isNfcAvailable()) {
      throw const ChipReadException(
        ChipReadErrorCode.nfcUnavailable,
        'Thiết bị không hỗ trợ NFC hoặc chưa bật NFC trong cài đặt',
      );
    }

    onProgress?.call(0.05, 'Đang chờ áp thẻ CCCD vào mặt lưng điện thoại...');

    StreamSubscription<NativeNfcProgressEvent>? progressSub;
    try {
      if (onProgress != null) {
        progressSub = _nativeClient.progressStream().listen(
              (ev) {
                if (ev.message.isNotEmpty) {
                  onProgress(ev.progress.clamp(0.0, 1.0), ev.message);
                }
              },
              onError: (_) {},
              cancelOnError: false,
            );
      }

      final rawMap = await _nativeClient.readChip(
        authMode: authMode,
        documentNumber: documentNumber,
        dateOfBirth: birthDateYYMMDD,
        dateOfExpiry: expiryDateYYMMDD,
        can: can,
        fallbackCan: fallbackCan,
        fallbackExpiryDates: fallbackExpiryDates,
        includeSod: includeSod,
      );

      final chipData = buildChipDataFromNativeMap(
        rawMap,
        callerDocumentNumber: callerDocumentNumber,
      );
      if (kDebugMode) {
        final durationMs = rawMap['readDurationMs'];
        if (durationMs != null) {
          debugPrint(
            '[SEN HỒNG NFC] Đọc chip xong trong ${durationMs}ms '
            '(mode=${chipData.chipAuthMethod}, groups=${chipData.dataGroupsRead.join(",")})',
          );
        }
      }
      onProgress?.call(1.0, 'Đọc chip thành công');
      return chipData;
    } on MissingPluginException catch (e) {
      throw ChipReadException(
        ChipReadErrorCode.nfcUnavailable,
        'Plugin native NFC chưa được khởi tạo trên thiết bị này.',
        detail: e.toString(),
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    } catch (e) {
      if (e is ChipReadException) rethrow;
      throw ChipReadException(
        ChipReadErrorCode.readFailed,
        'Lỗi không xác định khi đọc thẻ NFC',
        detail: e.toString(),
      );
    } finally {
      try {
        await progressSub?.cancel();
      } catch (_) {}
    }
  }

  static ChipReadException _mapPlatformException(PlatformException e) {
    final code = e.code.toUpperCase();
    final msg = (e.message != null && e.message!.trim().isNotEmpty)
        ? e.message!.trim()
        : 'Lỗi đọc chip CCCD';
    final detail = e.details?.toString() ?? e.toString();

    return switch (code) {
      'NFC_UNAVAILABLE' => ChipReadException(
          ChipReadErrorCode.nfcUnavailable,
          msg,
          detail: detail,
        ),
      'NOT_ISODEP' => ChipReadException(
          ChipReadErrorCode.notIsoDepTag,
          msg,
          detail: detail,
        ),
      'AUTH_FAILED_BAC' => ChipReadException(
          ChipReadErrorCode.authFailedBac,
          msg,
          detail: detail,
        ),
      'AUTH_FAILED_CAN' => ChipReadException(
          ChipReadErrorCode.authFailedCan,
          msg,
          detail: detail,
        ),
      'PACE_REQUIRED' => ChipReadException(
          ChipReadErrorCode.paceRequired,
          msg,
          detail: detail,
        ),
      'INTEGRITY_FAILURE' => ChipReadException(
          ChipReadErrorCode.integrityFailure,
          msg,
          detail: detail,
        ),
      'UNSUPPORTED_CARD' => ChipReadException(
          ChipReadErrorCode.unsupportedCard,
          msg,
          detail: detail,
        ),
      'TIMEOUT' => ChipReadException(
          ChipReadErrorCode.timeout,
          msg,
          detail: detail,
        ),
      'CANCELLED' => ChipReadException(
          ChipReadErrorCode.cancelled,
          msg,
          detail: detail,
        ),
      _ => ChipReadException(
          ChipReadErrorCode.readFailed,
          msg,
          detail: detail,
        ),
    };
  }

  /// Ánh xạ Map trả về từ Native MethodChannel (`com.senhong.ekyc/nfc`) thành [CccdChipData].
  @visibleForTesting
  static CccdChipData buildChipDataFromNativeMap(
    Map<String, dynamic> raw, {
    String? callerDocumentNumber,
    DateTime? now,
  }) {
    final rawDg13 = raw['dg13Bytes'];
    Uint8List? dg13Bytes;
    if (rawDg13 is Uint8List) {
      dg13Bytes = rawDg13;
    } else if (rawDg13 is List) {
      dg13Bytes = Uint8List.fromList(rawDg13.cast<int>());
    }
    final dg13 = (dg13Bytes != null && dg13Bytes.isNotEmpty)
        ? Dg13Parser.parse(dg13Bytes)
        : const Dg13Data();

    final rawPhoto = raw['facePhotoBytes'];
    Uint8List? facePhotoBytes;
    if (rawPhoto is Uint8List) {
      facePhotoBytes = rawPhoto;
    } else if (rawPhoto is List) {
      facePhotoBytes = Uint8List.fromList(rawPhoto.cast<int>());
    }
    final facePhotoMime = raw['facePhotoMime']?.toString();

    final dg11 = raw['dg11'] is Map
        ? Map<String, dynamic>.from(raw['dg11'] as Map)
        : const <String, dynamic>{};
    final dg12 = raw['dg12'] is Map
        ? Map<String, dynamic>.from(raw['dg12'] as Map)
        : const <String, dynamic>{};

    final rawMrzLines = raw['mrzRawLines'];
    final mrzRawLines = rawMrzLines is List
        ? rawMrzLines.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final rawDgsRead = raw['dataGroupsRead'];
    final dataGroupsRead = rawDgsRead is List
        ? rawDgsRead.map((e) => e.toString()).toList(growable: false)
        : <String>['DG1'];

    final mrzDocNum = raw['mrzDocumentNumber']?.toString().trim();
    final dg1Cccd12 = raw['cccdNumber']?.toString().trim();
    final dg11PersonalNum = dg11['personalNumber']?.toString().trim();

    final callerClean = callerDocumentNumber?.replaceAll(RegExp(r'\s+'), '');
    final callerIsValid12 = callerClean != null &&
        RegExp(r'^\d{12}$').hasMatch(callerClean) &&
        (mrzDocNum == null ||
            mrzDocNum.isEmpty ||
            callerClean.endsWith(mrzDocNum));
    final dg11Is12 =
        dg11PersonalNum != null && RegExp(r'^\d{12}$').hasMatch(dg11PersonalNum);

    final resolvedCccd12 = _firstNonEmpty([
      dg13.cccdNumber,
      dg1Cccd12,
      if (dg11Is12) dg11PersonalNum,
      if (callerIsValid12) callerClean,
    ]);

    final resolvedDisplayDocNum = _firstNonEmpty([
          resolvedCccd12,
          mrzDocNum,
          if (callerClean != null && RegExp(r'^\d{9,12}$').hasMatch(callerClean))
            callerClean,
        ]) ??
        '';

    final resolvedFullName = _firstNonEmpty([
          dg13.fullName,
          dg11['nameOfHolder']?.toString(),
          raw['fullName']?.toString(),
        ]) ??
        '';

    final dobStr = _firstNonEmpty([
          dg13.dateOfBirth,
          raw['dateOfBirth']?.toString(),
        ]) ??
        '';

    final expiryStr = _firstNonEmpty([
          dg13.expiryDate,
          raw['expiryDate']?.toString(),
        ]) ??
        '';

    final genderStr = _firstNonEmpty([
          dg13.gender,
          raw['gender']?.toString(),
        ]) ??
        '';

    final nationalityStr = _firstNonEmpty([
      dg13.nationality,
      raw['nationality']?.toString(),
    ]);

    final placeOfOriginStr = _firstNonEmpty([
      dg13.placeOfOrigin,
      dg11['placeOfBirth']?.toString(),
    ]);

    final placeOfResidenceStr = _firstNonEmpty([
      dg13.placeOfResidence,
      dg11['permanentAddress']?.toString(),
    ]);

    final issueDateStr = _firstNonEmpty([
      dg13.issueDate,
      dg12['issueDate']?.toString(),
    ]);

    final paEvidence = raw['paEvidence'] is Map
        ? Map<String, dynamic>.from(raw['paEvidence'] as Map)
        : null;

    final ts = now ?? DateTime.now();
    final readAtStr =
        '${ts.day.toString().padLeft(2, '0')}/${ts.month.toString().padLeft(2, '0')}/${ts.year} '
        '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';

    return CccdChipData(
      documentNumber: resolvedDisplayDocNum,
      cccdNumber: resolvedCccd12,
      mrzDocumentNumber:
          (mrzDocNum != null && mrzDocNum.isNotEmpty) ? mrzDocNum : null,
      oldDocumentNumber: dg13.oldDocumentNumber,
      fullName: resolvedFullName,
      dateOfBirth: dobStr,
      gender: genderStr,
      nationality: nationalityStr,
      ethnicity: dg13.ethnicity,
      religion: dg13.religion,
      placeOfOrigin: placeOfOriginStr,
      placeOfResidence: placeOfResidenceStr,
      personalIdentification: dg13.personalIdentification,
      issueDate: issueDateStr,
      issuingAuthority: dg12['issuingAuthority']?.toString(),
      expiryDate: expiryStr,
      fatherName: dg13.fatherName,
      motherName: dg13.motherName,
      spouseName: dg13.spouseName,
      mrzRawLines: mrzRawLines,
      readAt: readAtStr,
      chipAuthMethod: raw['authMethod']?.toString(),
      dg1Present: raw['dg1Present'] as bool? ?? true,
      dg2Present: (raw['dg2Present'] as bool? ?? false) ||
          (facePhotoBytes != null && facePhotoBytes.isNotEmpty),
      dg11Present: raw['dg11Present'] as bool? ?? false,
      dg12Present: raw['dg12Present'] as bool? ?? false,
      dg13Present: (raw['dg13Present'] as bool? ?? false) ||
          (dg13Bytes != null && dg13Bytes.isNotEmpty),
      sodPresent: raw['sodPresent'] as bool? ??
          (paEvidence != null && paEvidence['sodBytes'] != null),
      sodVerifiedLocally: false,
      dataGroupsRead: dataGroupsRead,
      facePhotoBytes: facePhotoBytes,
      facePhotoMime: facePhotoMime,
      // EF.SOD PKI validation is enforced server-side by PassiveAuthenticationService.
      sodSignatureValid: false,
      paEvidence: paEvidence,
    );
  }

  /// Ánh xạ [CccdData] thô (từ DG1/DG2/DG11/DG12/DG13/SOD) thành [CccdChipData] đầy đủ.
  @visibleForTesting
  static CccdChipData buildChipDataFromRaw(
    CccdData data, {
    String? callerDocumentNumber,
    String? authMethod,
    DateTime? now,
  }) {
    final ext = data.extensions;
    final dg13Raw = ext[SenHongCccdProtocol.extDg13Bytes] as Uint8List?;
    final preParsedDg13 = ext[SenHongCccdProtocol.extDg13Parsed] as Dg13Data?;
    final dg13 = preParsedDg13 ??
        ((dg13Raw != null && dg13Raw.isNotEmpty)
            ? Dg13Parser.parse(dg13Raw)
            : const Dg13Data());

    final dg1Cccd12 = ext[SenHongCccdProtocol.extDg1Cccd12] as String?;
    final dg1MrzLinesRaw = ext[SenHongCccdProtocol.extDg1MrzLines];
    final dg1MrzLines = dg1MrzLinesRaw is List
        ? dg1MrzLinesRaw.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final dg11PermAddr =
        ext[SenHongCccdProtocol.extDg11PermanentAddress] as String?;
    final dg11BirthPlace =
        ext[SenHongCccdProtocol.extDg11PlaceOfBirth] as String?;
    final dg11PersonalNum =
        ext[SenHongCccdProtocol.extDg11PersonalNumber] as String?;
    final dg11Name = ext[SenHongCccdProtocol.extDg11NameOfHolder] as String?;
    final dg12IssueDate = ext[SenHongCccdProtocol.extDg12IssueDate] as String?;
    final dg12Authority =
        ext[SenHongCccdProtocol.extDg12IssuingAuthority] as String?;
    final dg11Present =
        ext[SenHongCccdProtocol.extDg11Present] as bool? ?? false;
    final dg12Present =
        ext[SenHongCccdProtocol.extDg12Present] as bool? ?? false;
    final sodPresent = ext[SenHongCccdProtocol.extSodPresent] as bool? ?? false;
    final rawDgsRead = ext[SenHongCccdProtocol.extDataGroupsRead];
    final dataGroupsRead = rawDgsRead is List
        ? rawDgsRead.map((e) => e.toString()).toList(growable: false)
        : <String>[
            'DG1',
            if (data.portrait != null && data.portrait!.isNotEmpty) 'DG2',
            if (dg13Raw != null && dg13Raw.isNotEmpty) 'DG13',
          ];

    final mrzDocNum = data.documentNumber?.trim();

    // Giải quyết số CCCD 12 số chuẩn — tuyệt đối không lấy 6 số CAN thay thế!
    final callerClean = callerDocumentNumber?.replaceAll(RegExp(r'\s+'), '');
    final callerIsValid12 = callerClean != null &&
        RegExp(r'^\d{12}$').hasMatch(callerClean) &&
        (mrzDocNum == null ||
            mrzDocNum.isEmpty ||
            callerClean.endsWith(mrzDocNum));

    final dg11Is12 = dg11PersonalNum != null &&
        RegExp(r'^\d{12}$').hasMatch(dg11PersonalNum);

    final resolvedCccd12 = _firstNonEmpty([
      dg13.cccdNumber,
      dg1Cccd12,
      if (dg11Is12) dg11PersonalNum,
      if (callerIsValid12) callerClean,
    ]);

    final resolvedDisplayDocNum = _firstNonEmpty([
          resolvedCccd12,
          mrzDocNum,
          if (callerClean != null &&
              RegExp(r'^\d{9,12}$').hasMatch(callerClean))
            callerClean,
        ]) ??
        '';

    final resolvedFullName = _firstNonEmpty([
          dg13.fullName,
          dg11Name,
          data.fullName?.trim(),
        ]) ??
        '';

    final dobStr = _firstNonEmpty([
          dg13.dateOfBirth,
          data.dateOfBirth == null ? null : _formatDDMMYYYY(data.dateOfBirth!),
        ]) ??
        '';

    final expiryStr = _firstNonEmpty([
          dg13.expiryDate,
          data.dateOfExpiry == null
              ? null
              : _formatDDMMYYYY(data.dateOfExpiry!),
        ]) ??
        '';

    final genderStr = _firstNonEmpty([
          dg13.gender,
          _normalizeMrzGender(data.gender),
        ]) ??
        '';

    final nationalityStr = _firstNonEmpty([
      dg13.nationality,
      _normalizeCountryCode(data.nationality),
    ]);

    final placeOfOriginStr = _firstNonEmpty([
      dg13.placeOfOrigin,
      dg11BirthPlace,
    ]);

    final placeOfResidenceStr = _firstNonEmpty([
      dg13.placeOfResidence,
      dg11PermAddr,
    ]);

    final issueDateStr = _firstNonEmpty([
      dg13.issueDate,
      dg12IssueDate,
    ]);

    final ts = now ?? DateTime.now();
    final readAtStr =
        '${ts.day.toString().padLeft(2, '0')}/${ts.month.toString().padLeft(2, '0')}/${ts.year} '
        '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}';

    return CccdChipData(
      documentNumber: resolvedDisplayDocNum,
      cccdNumber: resolvedCccd12,
      mrzDocumentNumber:
          (mrzDocNum != null && mrzDocNum.isNotEmpty) ? mrzDocNum : null,
      oldDocumentNumber: dg13.oldDocumentNumber,
      fullName: resolvedFullName,
      dateOfBirth: dobStr,
      gender: genderStr,
      nationality: nationalityStr,
      ethnicity: dg13.ethnicity,
      religion: dg13.religion,
      placeOfOrigin: placeOfOriginStr,
      placeOfResidence: placeOfResidenceStr,
      personalIdentification: dg13.personalIdentification,
      issueDate: issueDateStr,
      issuingAuthority: dg12Authority,
      expiryDate: expiryStr,
      fatherName: dg13.fatherName,
      motherName: dg13.motherName,
      spouseName: dg13.spouseName,
      mrzRawLines: dg1MrzLines,
      readAt: readAtStr,
      chipAuthMethod: authMethod,
      dg1Present: true,
      dg2Present: data.portrait != null && data.portrait!.isNotEmpty,
      dg11Present: dg11Present,
      dg12Present: dg12Present,
      dg13Present: dg13Raw != null && dg13Raw.isNotEmpty,
      sodPresent: sodPresent,
      sodVerifiedLocally: false,
      dataGroupsRead: dataGroupsRead,
      facePhotoBytes: data.portrait,
      // EF.SOD presence alone does not validate its PKI signature or DG hashes.
      sodSignatureValid: false,
    );
  }

  /// Dừng phiên NFC nếu người dùng bấm hủy (tắt ReaderMode)
  Future<void> cancelSession() async {
    await _nativeClient.cancelRead();
  }

  // ------------------------------------------------------------------

  /// MRZ doc number chuẩn ICAO TD1 của VN: 9 ký tự (12 số CCCD → bỏ 3 số mã tỉnh)
  String _normalizeBacDocumentNumber(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    return clean.length == 12 ? clean.substring(3) : clean;
  }

  DateTime _parseYYMMDD(String value, {bool isBirth = false}) {
    final clean = value.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      throw const ChipReadException(
        ChipReadErrorCode.authFailedBac,
        'Ngày phải có định dạng YYMMDD (đúng 6 chữ số)',
      );
    }
    final yy = int.parse(clean.substring(0, 2));
    final nowYy = DateTime.now().year % 100;
    final year = isBirth ? (yy > nowYy ? 1900 + yy : 2000 + yy) : 2000 + yy;
    final month = int.parse(clean.substring(2, 4));
    final day = int.parse(clean.substring(4, 6));
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      throw const ChipReadException(
        ChipReadErrorCode.authFailedBac,
        'Ngày BAC không hợp lệ. Kiểm tra lại ngày sinh và hạn thẻ (YYMMDD).',
      );
    }
    return DateTime(year, month, day);
  }

  static String _formatDDMMYYYY(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String? _normalizeMrzGender(String? g) {
    if (g == null) return null;
    final upper = g.trim().toUpperCase();
    if (upper == 'M') return 'Nam';
    if (upper == 'F') return 'Nữ';
    return g.trim().isEmpty ? null : g.trim();
  }

  static String? _normalizeCountryCode(String? code) {
    if (code == null) return null;
    final upper = code.trim().toUpperCase();
    if (upper.isEmpty) return null;
    if (upper == 'VNM') return 'Việt Nam';
    return upper;
  }

  static String? _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      if (c != null && c.trim().isNotEmpty) return c.trim();
    }
    return null;
  }
}
