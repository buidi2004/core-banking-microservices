// packages/ekyc_sdk/lib/src/ocr/mrz_parser.dart

import 'package:flutter/services.dart';

import '../models/ekyc_models.dart';
import '../nfc/dg13_parser.dart';
import '../platform/ekyc_sdk_channels.dart';

/// Kết quả bóc tách thông tin mặt trước thẻ CCCD / Căn cước Việt Nam
class FrontCccdResult {
  final String? cccdNumber; // 12 chữ số CCCD (vd: 079099000123)
  final String? documentNumber; // 9 chữ số cuối dùng làm mã BAC (vd: 099000123)
  final String? birthDateYYMMDD; // 6 chữ số YYMMDD (vd: 990101)
  final String? expiryDateYYMMDD; // 6 chữ số YYMMDD (vd: 390101)
  final String? fullName; // Họ và tên có dấu
  final String? gender; // Giới tính (Nam / Nữ)
  final String? nationality; // Quốc tịch
  final String? placeOfOrigin; // Quê quán
  final String? placeOfResidence; // Nơi thường trú / Nơi cư trú
  final String? rawText; // Toàn bộ văn bản OCR nhận diện được

  const FrontCccdResult({
    this.cccdNumber,
    this.documentNumber,
    this.birthDateYYMMDD,
    this.expiryDateYYMMDD,
    this.fullName,
    this.gender,
    this.nationality,
    this.placeOfOrigin,
    this.placeOfResidence,
    this.rawText,
  });

  /// Kiểm tra xem đã có đủ bộ 3 khóa BAC hay chưa (Số thẻ 9 số, Ngày sinh 6 số, Ngày hết hạn 6 số)
  bool get hasBacKeys =>
      documentNumber != null &&
      documentNumber!.length == 9 &&
      birthDateYYMMDD != null &&
      birthDateYYMMDD!.length == 6 &&
      expiryDateYYMMDD != null &&
      expiryDateYYMMDD!.length == 6;

  String? get birthDateDDMMYYYY => _yymmddToDdMmYyyy(birthDateYYMMDD, isBirth: true);
  String? get expiryDateDDMMYYYY => _yymmddToDdMmYyyy(expiryDateYYMMDD, isBirth: false);

  @override
  String toString() =>
      'FrontCccdResult(cccd: $cccdNumber, doc: $documentNumber, dob: $birthDateYYMMDD, '
      'exp: $expiryDateYYMMDD, name: $fullName, gender: $gender, nationality: $nationality, '
      'origin: $placeOfOrigin, residence: $placeOfResidence, hasBacKeys: $hasBacKeys)';
}

/// Kết quả bóc tách trực tiếp từ mã QR mặt trước thẻ CCCD / Căn cước Việt Nam.
/// Định dạng chuẩn Bộ Công an: `12 số CCCD|CMND cũ|Họ tên|DDMMYYYY|Giới tính|Thường trú|Ngày cấp`.
class CardQrResult {
  final String cccdNumber;
  final String documentNumber; // 9 số cuối BAC
  final String? oldDocumentNumber;
  final String? fullName;
  final String? birthDateDDMMYYYY;
  final String? birthDateYYMMDD;
  final String? gender;
  final String? placeOfResidence;
  final String? issueDateDDMMYYYY;
  final String rawPayload;

  const CardQrResult({
    required this.cccdNumber,
    required this.documentNumber,
    this.oldDocumentNumber,
    this.fullName,
    this.birthDateDDMMYYYY,
    this.birthDateYYMMDD,
    this.gender,
    this.placeOfResidence,
    this.issueDateDDMMYYYY,
    required this.rawPayload,
  });
}

/// Kết quả bóc tách và tự sửa lỗi chuỗi MRZ thẻ CCCD Việt Nam (Chuẩn ICAO 9303 TD1)
class MrzResult {
  final String documentNumber; // 9 số cuối CCCD
  final String birthDateYYMMDD;
  final String expiryDateYYMMDD;
  final String fullName;
  final bool isValidChecksum;
  final bool wasAutoCorrected;
  final String? fullCccdNumber; // 12 số CCCD nếu có
  final String? issueDate; // Ngày cấp thẻ (DD/MM/YYYY)
  final String? gender; // Giới tính (Nam / Nữ)
  final String? nationality; // Quốc tịch
  final List<String> rawLines; // 3 dòng MRZ chuẩn hóa

  const MrzResult({
    required this.documentNumber,
    required this.birthDateYYMMDD,
    required this.expiryDateYYMMDD,
    required this.fullName,
    required this.isValidChecksum,
    required this.wasAutoCorrected,
    this.fullCccdNumber,
    this.issueDate,
    this.gender,
    this.nationality,
    this.rawLines = const [],
  });

  @override
  String toString() =>
      'MrzResult(doc: $documentNumber, dob: $birthDateYYMMDD, exp: $expiryDateYYMMDD, '
      'name: $fullName, valid: $isValidChecksum, autoCorrected: $wasAutoCorrected, '
      'cccd: $fullCccdNumber, issueDate: $issueDate, gender: $gender)';
}

/// Kết quả bóc tách trọn vẹn thông tin mặt sau thẻ CCCD 2021-2023 hoặc Căn cước 2024
class BackCccdResult {
  final String? issueDate; // Ngày cấp (DD/MM/YYYY)
  final String? expiryDate; // Có giá trị đến (DD/MM/YYYY - in mặt sau mẫu 2024)
  final String? personalIdentification; // Đặc điểm nhận dạng
  final String? issuingAuthority; // Nơi cấp (Cục Cảnh sát QLHC về TTXH / Bộ Công an)
  final String? canNumber; // 6 chữ số CAN nếu in trên thẻ
  final String? placeOfResidence; // Nơi cư trú (mặt sau mẫu Căn cước 2024)
  final String? placeOfBirth; // Nơi đăng ký khai sinh (mặt sau mẫu Căn cước 2024)
  final List<String> mrzRawLines; // 3 dòng MRZ TD1 mặt sau
  final MrzResult? mrzResult;
  final String? rawText;

  const BackCccdResult({
    this.issueDate,
    this.expiryDate,
    this.personalIdentification,
    this.issuingAuthority,
    this.canNumber,
    this.placeOfResidence,
    this.placeOfBirth,
    this.mrzRawLines = const [],
    this.mrzResult,
    this.rawText,
  });

  String? get cccdNumber => mrzResult?.fullCccdNumber;

  @override
  String toString() =>
      'BackCccdResult(issueDate: $issueDate, expiry: $expiryDate, '
      'personalId: $personalIdentification, authority: $issuingAuthority, '
      'can: $canNumber, residence: $placeOfResidence, mrzLines: ${mrzRawLines.length})';
}

/// Thuật toán kiểm tra Checksum và tự động phục hồi ký tự do lóa sáng / nhiễu camera
class MrzParser {
  // Trọng số ICAO 9303 tuần hoàn: 7, 3, 1
  static const List<int> _weights = [7, 3, 1];

  /// Tính Check Digit mod 10 theo chuẩn ICAO 9303
  static int calculateCheckDigit(String input) {
    var sum = 0;
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      int value;

      if (code >= 48 && code <= 57) {
        value = code - 48;
      } else if (code >= 65 && code <= 90) {
        value = code - 55;
      } else if (code >= 97 && code <= 122) {
        value = code - 87;
      } else {
        value = 0;
      }

      sum += value * _weights[i % 3];
    }
    return sum % 10;
  }

  /// Chuẩn hóa 1 dòng MRZ: thay thế ký tự nhiễu OCR thành '<' và loại bỏ ký tự rác
  static String normalizeMrzLine(String raw) {
    var line = raw.trim();
    line = line
        .replaceAll('«', '<')
        .replaceAll('‹', '<')
        .replaceAll('(', '<')
        .replaceAll(')', '<')
        .replaceAll('[', '<')
        .replaceAll(']', '<')
        .replaceAll('{', '<')
        .replaceAll('}', '<')
        .replaceAll('_', '<')
        .replaceAll('-', '<')
        .replaceAll(r'\', '<')
        .replaceAll('/', '<')
        .replaceAll('|', '<')
        .replaceAll('~', '<')
        .replaceAll('^', '<')
        .replaceAll('>', '<')
        .replaceAll(' ', '<');

    line = line.replaceAll(RegExp(r'[^A-Za-z0-9<]'), '').toUpperCase();
    return line;
  }

  /// Bảng ánh xạ các ký tự thường bị OCR đọc nhầm do lóa sáng hoặc bóng đèn trần
  static const Map<String, List<String>> _glareMap = {
    '0': ['O', 'D', 'Q', 'U'],
    'O': ['0', 'Q', 'D'],
    '1': ['I', 'l', '|', 'T'],
    'I': ['1', 'l', '|'],
    '2': ['Z'],
    'Z': ['2'],
    '5': ['S', 's'],
    'S': ['5'],
    '8': ['B'],
    'B': ['8'],
  };

  /// Tự động sửa lỗi chuỗi số bị lóa sáng bằng cách đối chiếu Check Digit
  static String? autoCorrectField(String rawField, int expectedCheckDigit) {
    if (calculateCheckDigit(rawField) == expectedCheckDigit) {
      return rawField;
    }

    final chars = rawField.split('');
    for (var i = 0; i < chars.length; i++) {
      final currentChar = chars[i];
      final candidates = _glareMap[currentChar] ?? [];

      for (final candidate in candidates) {
        final testChars = List<String>.from(chars);
        testChars[i] = candidate;
        final candidateStr = testChars.join('');
        if (calculateCheckDigit(candidateStr) == expectedCheckDigit) {
          return candidateStr;
        }
      }
    }

    for (var i = 0; i < chars.length; i++) {
      for (var j = i + 1; j < chars.length; j++) {
        final candsI = _glareMap[chars[i]] ?? [];
        final candsJ = _glareMap[chars[j]] ?? [];

        for (final candI in candsI) {
          for (final candJ in candsJ) {
            final testChars = List<String>.from(chars);
            testChars[i] = candI;
            testChars[j] = candJ;
            final candidateStr = testChars.join('');
            if (calculateCheckDigit(candidateStr) == expectedCheckDigit) {
              return candidateStr;
            }
          }
        }
      }
    }

    return null;
  }

  /// Chuẩn hóa và làm sạch chuỗi số (Ép các ký tự chữ cái lóa sáng về số)
  static String forceDigits(String input) {
    return input
        .replaceAll('O', '0')
        .replaceAll('o', '0')
        .replaceAll('D', '0')
        .replaceAll('Q', '0')
        .replaceAll('I', '1')
        .replaceAll('l', '1')
        .replaceAll('|', '1')
        .replaceAll('Z', '2')
        .replaceAll('S', '5')
        .replaceAll('s', '5')
        .replaceAll('B', '8');
  }

  static bool _looksLikeTd1Line1(String line) {
    if (line.length < 18) return false;
    if (line.startsWith('I<') || line.startsWith('ID') || line.startsWith('1<')) {
      return true;
    }
    if (line.length >= 6 &&
        line.substring(0, 6).contains('VNM') &&
        line.contains('<')) {
      return true;
    }
    // Hỗ trợ 'I' đầu bị đọc nhầm thành '1' khi dòng chứa '<' hoặc VNM
    if (line.startsWith('1') && (line.contains('VNM') || line.contains('<<'))) {
      return true;
    }
    return false;
  }

  /// Theo Điều 21 Luật Căn cước công dân 2014 & Luật Căn cước 2023, thẻ CCCD gắn chip
  /// Việt Nam có hạn sử dụng đến mốc sinh nhật khi công dân đủ **25, 40 và 60 tuổi**
  /// (cùng ngày/tháng với ngày sinh; nếu cấp trong vòng 2 năm trước mốc tuổi thì được
  /// tính sang mốc kế tiếp).
  ///
  /// Trả về danh sách các mốc `YYMMDD` hợp lệ theo thứ tự ưu tiên cho thẻ đang lưu hành.
  static List<String> candidateVietnameseCccdExpiryYYMMDDs(
    String? birthDateYYMMDD, {
    DateTime? referenceDate,
  }) {
    if (birthDateYYMMDD == null) return const [];
    final clean = birthDateYYMMDD.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) return const [];

    final yy = int.parse(clean.substring(0, 2));
    final mm = int.parse(clean.substring(2, 4));
    final dd = int.parse(clean.substring(4, 6));
    if (mm < 1 || mm > 12 || dd < 1 || dd > 31) return const [];

    final ref = referenceDate ?? DateTime.now();
    final nowYy = ref.year % 100;
    final birthYear = yy > nowYy ? 1900 + yy : 2000 + yy;

    const milestones = <int>[25, 40, 60];
    final futureCandidates = <String>[];
    final pastCandidates = <String>[];

    for (final age in milestones) {
      final expYear = birthYear + age;
      final expYy = (expYear % 100).toString().padLeft(2, '0');
      final yymmdd =
          '$expYy${mm.toString().padLeft(2, '0')}${dd.toString().padLeft(2, '0')}';
      final expDate = DateTime(expYear, mm, dd, 23, 59, 59);
      // Thẻ CCCD gắn chip bắt đầu cấp từ 2021; mốc hết hạn hợp lệ từ 2023 trở đi.
      if (!expDate.isBefore(ref) && expYear >= 2023) {
        futureCandidates.add(yymmdd);
      } else if (expYear >= 2023) {
        pastCandidates.add(yymmdd);
      }
    }

    return <String>[...futureCandidates, ...pastCandidates];
  }

  /// Suy diễn ngày hết hạn (`YYMMDD`) chuẩn Luật CCCD Việt Nam (mốc 25 / 40 / 60 tuổi)
  /// từ ngày sinh (`YYMMDD`) khi OCR mặt trước bị khuất dòng "Có giá trị đến".
  static String? inferVietnameseCccdExpiryYYMMDD(
    String? birthDateYYMMDD, {
    DateTime? referenceDate,
  }) {
    final candidates = candidateVietnameseCccdExpiryYYMMDDs(
      birthDateYYMMDD,
      referenceDate: referenceDate,
    );
    return candidates.isNotEmpty ? candidates.first : null;
  }

  /// Phân tích 3 dòng MRZ của thẻ CCCD gắn chip Việt Nam (TD1 - 3 dòng x 30 ký tự)
  /// Có hỗ trợ đối soát chéo với thông tin mặt trước [knownCccd12], [knownDob], [knownExpiry].
  static MrzResult? parseTd1Lines(
    List<String> rawLines, {
    String? knownCccd12,
    String? knownDob,
    String? knownExpiry,
  }) {
    final cleaned = rawLines
        .map(normalizeMrzLine)
        .where((l) => l.length >= 18)
        .toList();

    if (cleaned.length < 2) return null;

    String? line1;
    String? line2;
    String? line3;

    for (var i = 0; i < cleaned.length; i++) {
      final line = cleaned[i];
      if (line1 == null && _looksLikeTd1Line1(line)) {
        line1 = line.padRight(30, '<').substring(0, 30);
        continue;
      }
      if (line1 != null && line2 == null && line.length >= 20) {
        final maybeDigits = forceDigits(line.substring(0, 6));
        if (RegExp(r'^\d{6}').hasMatch(maybeDigits)) {
          line2 = line.padRight(30, '<').substring(0, 30);
          continue;
        }
      }
      if (line1 != null && line2 != null && line3 == null) {
        line3 = line.padRight(30, '<').substring(0, 30);
        break;
      }
    }

    if (line1 == null || line2 == null) {
      for (final l in cleaned) {
        final padded = l.padRight(30, '<').substring(0, 30);
        if (line1 == null && _looksLikeTd1Line1(padded)) {
          line1 = padded;
        } else if (line2 == null &&
            RegExp(r'^\d{6}').hasMatch(forceDigits(padded.substring(0, 6)))) {
          line2 = padded;
        } else if (line3 == null && padded.contains('<<')) {
          line3 = padded;
        }
      }
    }

    if (line1 == null || line2 == null) return null;
    line3 ??= '<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<';

    var wasAutoCorrected = false;

    final rawDocNum = line1.substring(5, 14);
    final rawDocCheck = int.tryParse(line1.substring(14, 15)) ?? -1;

    final rawDob = line2.substring(0, 6);
    final rawDobCheck = int.tryParse(line2.substring(6, 7)) ?? -1;

    final genderCode = line2.substring(7, 8);
    final parsedGender =
        genderCode == 'M' ? 'Nam' : (genderCode == 'F' ? 'Nữ' : null);

    final rawExp = line2.substring(8, 14);
    final rawExpCheck = int.tryParse(line2.substring(14, 15)) ?? -1;

    final rawNat = line2.substring(15, 18).replaceAll('<', '').trim();
    final parsedNationality = rawNat == 'VNM'
        ? 'Việt Nam'
        : (rawNat.isNotEmpty ? rawNat : null);

    final fullName =
        line3.replaceAll('<', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

    var finalDocNum = forceDigits(rawDocNum);
    if (knownCccd12 != null && knownCccd12.length >= 9) {
      final expectedDocNum = knownCccd12.substring(knownCccd12.length - 9);
      if (rawDocCheck != -1 &&
          calculateCheckDigit(expectedDocNum) == rawDocCheck) {
        finalDocNum = expectedDocNum;
        wasAutoCorrected = true;
      } else if (finalDocNum != expectedDocNum) {
        finalDocNum = expectedDocNum;
        wasAutoCorrected = true;
      }
    } else {
      if (finalDocNum != rawDocNum) {
        wasAutoCorrected = true;
      }
      if (rawDocCheck != -1 &&
          calculateCheckDigit(finalDocNum) != rawDocCheck) {
        final corrected = autoCorrectField(rawDocNum, rawDocCheck);
        if (corrected != null) {
          finalDocNum = forceDigits(corrected);
          wasAutoCorrected = true;
        }
      }
    }

    var finalDob = forceDigits(rawDob);
    if (knownDob != null && knownDob.length == 6) {
      if (rawDobCheck != -1 &&
          calculateCheckDigit(knownDob) == rawDobCheck) {
        finalDob = knownDob;
        wasAutoCorrected = true;
      } else if (finalDob != knownDob) {
        finalDob = knownDob;
        wasAutoCorrected = true;
      }
    } else {
      if (finalDob != rawDob) {
        wasAutoCorrected = true;
      }
      if (rawDobCheck != -1 && calculateCheckDigit(finalDob) != rawDobCheck) {
        final corrected = autoCorrectField(rawDob, rawDobCheck);
        if (corrected != null) {
          finalDob = forceDigits(corrected);
          wasAutoCorrected = true;
        }
      }
    }

    var finalExp = forceDigits(rawExp);
    if (knownExpiry != null && knownExpiry.length == 6) {
      if (rawExpCheck != -1 &&
          calculateCheckDigit(knownExpiry) == rawExpCheck) {
        finalExp = knownExpiry;
        wasAutoCorrected = true;
      } else if (finalExp != knownExpiry) {
        finalExp = knownExpiry;
        wasAutoCorrected = true;
      }
    } else {
      if (finalExp != rawExp) {
        wasAutoCorrected = true;
      }
      if (rawExpCheck != -1 && calculateCheckDigit(finalExp) != rawExpCheck) {
        final corrected = autoCorrectField(rawExp, rawExpCheck);
        if (corrected != null) {
          finalExp = forceDigits(corrected);
          wasAutoCorrected = true;
        }
      }
    }

    // Trích 12 số CCCD từ optionalData dòng 1 nếu caller chưa truyền vào
    final optRaw = forceDigits(line1.substring(15, 30));
    final extractedCccd12 = Dg13Parser.extractCccd12FromOptionalData(optRaw);
    final resolvedCccd12 = (knownCccd12 != null && knownCccd12.length == 12)
        ? knownCccd12
        : extractedCccd12;

    final isValidChecksum =
        (calculateCheckDigit(finalDocNum) == rawDocCheck || rawDocCheck == -1) &&
            (calculateCheckDigit(finalDob) == rawDobCheck || rawDobCheck == -1) &&
            (calculateCheckDigit(finalExp) == rawExpCheck || rawExpCheck == -1);

    return MrzResult(
      documentNumber: finalDocNum,
      birthDateYYMMDD: finalDob,
      expiryDateYYMMDD: finalExp,
      fullName: fullName,
      isValidChecksum: isValidChecksum,
      wasAutoCorrected: wasAutoCorrected,
      fullCccdNumber: resolvedCccd12,
      gender: parsedGender,
      nationality: parsedNationality,
      rawLines: List<String>.unmodifiable([line1, line2, line3]),
    );
  }
}

/// Bộ quét OCR & QR nhận dạng tự động chuỗi MRZ và thông tin thẻ CCCD
class MrzScanner {
  static const MethodChannel _nativeCardChannel =
      MethodChannel(EkycSdkChannels.cardScannerMethod);

  /// Bóc tách chuẩn mã QR mặt trước CCCD Việt Nam:
  /// `079099000123|024567891|NGUYỄN VĂN AN|01011999|Nam|...|15052021`
  static CardQrResult? parseFrontQrCode(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty || !cleaned.contains('|')) return null;
    final parts = cleaned.split('|').map((e) => e.trim()).toList(growable: false);
    if (parts.length < 6) return null;

    final cccdDigits = parts[0].replaceAll(RegExp(r'\D'), '');
    if (cccdDigits.length != 12) return null;

    final oldDoc = parts.length > 1 && parts[1].isNotEmpty ? parts[1] : null;
    final name = parts.length > 2 && parts[2].isNotEmpty ? parts[2] : null;
    final rawDob = parts.length > 3 ? parts[3].replaceAll(RegExp(r'\D'), '') : '';

    String? dobDdMmYyyy;
    String? dobYyMmDd;
    if (rawDob.length == 8) {
      final dd = int.tryParse(rawDob.substring(0, 2)) ?? 0;
      final mm = int.tryParse(rawDob.substring(2, 4)) ?? 0;
      final yyyy = int.tryParse(rawDob.substring(4, 8)) ?? 0;
      if (dd >= 1 && dd <= 31 && mm >= 1 && mm <= 12 && yyyy >= 1900 && yyyy <= 2100) {
        dobDdMmYyyy =
            '${dd.toString().padLeft(2, '0')}/${mm.toString().padLeft(2, '0')}/$yyyy';
        dobYyMmDd =
            '${(yyyy % 100).toString().padLeft(2, '0')}${mm.toString().padLeft(2, '0')}${dd.toString().padLeft(2, '0')}';
      }
    }

    String? gender;
    if (parts.length > 4 && parts[4].isNotEmpty) {
      final g = parts[4].toLowerCase();
      if (g.contains('nam') || g == 'm') {
        gender = 'Nam';
      } else if (g.contains('nữ') || g.contains('nu') || g == 'f') {
        gender = 'Nữ';
      }
    }

    final residence = parts.length > 5 && parts[5].isNotEmpty ? parts[5] : null;

    String? issueDateDdMmYyyy;
    final rawIssue = parts.length > 6 ? parts[6].replaceAll(RegExp(r'\D'), '') : '';
    if (rawIssue.length == 8) {
      final dd = int.tryParse(rawIssue.substring(0, 2)) ?? 0;
      final mm = int.tryParse(rawIssue.substring(2, 4)) ?? 0;
      final yyyy = int.tryParse(rawIssue.substring(4, 8)) ?? 0;
      if (dd >= 1 && dd <= 31 && mm >= 1 && mm <= 12 && yyyy >= 1990 && yyyy <= 2100) {
        issueDateDdMmYyyy =
            '${dd.toString().padLeft(2, '0')}/${mm.toString().padLeft(2, '0')}/$yyyy';
      }
    }

    return CardQrResult(
      cccdNumber: cccdDigits,
      documentNumber: cccdDigits.substring(3),
      oldDocumentNumber: oldDoc,
      fullName: name,
      birthDateDDMMYYYY: dobDdMmYyyy,
      birthDateYYMMDD: dobYyMmDd,
      gender: gender,
      placeOfResidence: residence,
      issueDateDDMMYYYY: issueDateDdMmYyyy,
      rawPayload: cleaned,
    );
  }

  /// Hợp nhất thông tin chính xác cao từ QR (nếu có) với văn bản OCR mặt trước.
  static FrontCccdResult mergeFrontQrAndOcr({
    CardQrResult? qr,
    FrontCccdResult? ocr,
  }) {
    if (qr == null && ocr == null) {
      return const FrontCccdResult();
    }
    if (qr == null) return ocr!;

    final cccd = qr.cccdNumber;
    final doc9 = qr.documentNumber;
    final dobYyMmDd = qr.birthDateYYMMDD ?? ocr?.birthDateYYMMDD;
    final expYyMmDd = ocr?.expiryDateYYMMDD ??
        MrzParser.inferVietnameseCccdExpiryYYMMDD(dobYyMmDd);

    return FrontCccdResult(
      cccdNumber: cccd,
      documentNumber: doc9,
      birthDateYYMMDD: dobYyMmDd,
      expiryDateYYMMDD: expYyMmDd,
      fullName: (qr.fullName != null && qr.fullName!.isNotEmpty)
          ? qr.fullName
          : ocr?.fullName,
      gender: qr.gender ?? ocr?.gender,
      nationality: ocr?.nationality ?? 'Việt Nam',
      placeOfOrigin: ocr?.placeOfOrigin,
      placeOfResidence: (qr.placeOfResidence != null && qr.placeOfResidence!.isNotEmpty)
          ? qr.placeOfResidence
          : ocr?.placeOfResidence,
      rawText: ocr?.rawText ?? qr.rawPayload,
    );
  }

  static Future<({List<String> lines, String? qrRaw})?> _tryNativeScanBytes(
    Uint8List bytes,
    String side,
  ) async {
    try {
      final raw = await _nativeCardChannel.invokeMapMethod<Object?, Object?>(
        'scanCardImageBytes',
        <String, dynamic>{'bytes': bytes, 'side': side},
      );
      if (raw == null) return null;
      final linesRaw = raw['orderedLines'];
      final lines = linesRaw is List
          ? linesRaw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];
      final qr = raw['qrRawValue']?.toString().trim();
      if (lines.isEmpty && (qr == null || qr.isEmpty)) return null;
      return (lines: lines, qrRaw: (qr != null && qr.isNotEmpty) ? qr : null);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
  /// Quét tự động từ dữ liệu bytes ảnh mặt sau thẻ (JPEG/PNG) — trả về [MrzResult].
  /// Giữ tương thích ngược; nội bộ dùng [parseBackTextLines] để trích đủ ngày cấp & MRZ.
  static Future<MrzResult?> scanFromImageBytes(
    Uint8List bytes, {
    FrontCccdResult? frontData,
    String? knownCccd12,
  }) async {
    final back = await scanBackCard(
      bytes,
      frontData: frontData,
      knownCccd12: knownCccd12,
    );
    if (back?.mrzResult != null) return back!.mrzResult;

    if (frontData != null && frontData.hasBacKeys) {
      return MrzResult(
        documentNumber: frontData.documentNumber!,
        birthDateYYMMDD: frontData.birthDateYYMMDD!,
        expiryDateYYMMDD: frontData.expiryDateYYMMDD!,
        fullName: frontData.fullName ?? '',
        isValidChecksum: true,
        wasAutoCorrected: true,
        fullCccdNumber: frontData.cccdNumber,
        issueDate: back?.issueDate,
        gender: frontData.gender,
        nationality: frontData.nationality,
      );
    }
    return null;
  }

  /// Quét đầy đủ thông tin mặt sau thẻ CCCD / Căn cước 2024:
  /// Ngày cấp, Ngày hết hạn (mẫu 2024), Đặc điểm nhận dạng, Nơi cấp, CAN, Nơi cư trú, 3 dòng MRZ.
  static Future<BackCccdResult?> scanBackCard(
    Uint8List bytes, {
    FrontCccdResult? frontData,
    String? knownCccd12,
  }) async {
    final nativeScan = await _tryNativeScanBytes(bytes, 'back');
    if (nativeScan != null && nativeScan.lines.isNotEmpty) {
      return parseBackTextLines(
        nativeScan.lines,
        frontData: frontData,
        knownCccd12: knownCccd12,
      );
    }
    if (frontData != null && frontData.hasBacKeys) {
      return BackCccdResult(
        mrzResult: MrzResult(
          documentNumber: frontData.documentNumber!,
          birthDateYYMMDD: frontData.birthDateYYMMDD!,
          expiryDateYYMMDD: frontData.expiryDateYYMMDD!,
          fullName: frontData.fullName ?? '',
          isValidChecksum: true,
          wasAutoCorrected: true,
          fullCccdNumber: frontData.cccdNumber,
        ),
      );
    }
    return null;
  }

  /// Hàm thuần (testable) bóc tách văn bản OCR mặt sau thẻ CCCD / Căn cước 2024.
  static BackCccdResult parseBackTextLines(
    List<String> rawLines, {
    FrontCccdResult? frontData,
    String? knownCccd12,
  }) {
    final lines =
        rawLines.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final fullText = lines.join('\n');

    final effectiveCccd12 = knownCccd12 ?? frontData?.cccdNumber;
    final effectiveDob = frontData?.birthDateYYMMDD;
    final effectiveExpiry = frontData?.expiryDateYYMMDD;

    final parsedMrz = MrzParser.parseTd1Lines(
      lines,
      knownCccd12: effectiveCccd12,
      knownDob: effectiveDob,
      knownExpiry: effectiveExpiry,
    );

    final mrzDob = parsedMrz?.birthDateYYMMDD ?? effectiveDob;
    final mrzExp = parsedMrz?.expiryDateYYMMDD ?? effectiveExpiry;

    String? issueDate;
    String? expiryDate;
    String? personalIdentification;
    String? issuingAuthority;
    String? canNumber;
    String? placeOfResidence;
    String? placeOfBirth;

    // 1. Đặc điểm nhận dạng (mẫu CCCD 2021-2023)
    personalIdentification = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Đặc điểm nhận dạng|Personal identification)',
            caseSensitive: false),
      ],
      stopPatterns: _backStopLabels,
      maxContinuationLines: 2,
    );

    // 2. Nơi cư trú / Nơi đăng ký khai sinh (in mặt sau trên thẻ Căn cước 2024)
    placeOfResidence = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Nơi cư trú|Place of residence)', caseSensitive: false),
      ],
      stopPatterns: _backStopLabels,
      maxContinuationLines: 2,
    );
    placeOfBirth = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Nơi đăng ký khai sinh|Place of birth)',
            caseSensitive: false),
      ],
      stopPatterns: _backStopLabels,
      maxContinuationLines: 2,
    );

    // 3. Ngày cấp & Ngày hết hạn trên mặt sau
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lower = line.toLowerCase();

      if (lower.contains('giá trị') ||
          lower.contains('hết hạn') ||
          lower.contains('date of expiry')) {
        final d = _extractDateDdMmYyyy(line) ??
            (i + 1 < lines.length ? _extractDateDdMmYyyy(lines[i + 1]) : null);
        if (d != null) expiryDate ??= d;
        continue;
      }

      if (lower.contains('ngày, tháng, năm') ||
          lower.contains('ngày cấp') ||
          lower.contains('date of issue') ||
          lower.contains('cấp ngày')) {
        final d = _extractDateDdMmYyyy(line) ??
            (i + 1 < lines.length ? _extractDateDdMmYyyy(lines[i + 1]) : null);
        if (d != null) issueDate ??= d;
      }
    }

    // Fallback tìm ngày theo thứ tự nhưng tránh nhầm Ngày sinh hoặc Ngày hết hạn
    if (issueDate == null) {
      for (final line in lines) {
        final d = _extractDateDdMmYyyy(line);
        if (d == null) continue;
        final parts = d.split('/');
        final yymmdd = '${parts[2].substring(2, 4)}${parts[1]}${parts[0]}';
        if (yymmdd != mrzDob && yymmdd != mrzExp && d != expiryDate) {
          issueDate = d;
          break;
        }
      }
    }

    if (expiryDate == null && mrzExp != null && mrzExp.length == 6) {
      expiryDate = _yymmddToDdMmYyyy(mrzExp, isBirth: false);
    }

    // 4. Nơi cấp (Cục Cảnh sát QLHC về TTXH / Bộ Công an)
    for (final line in lines) {
      final upper = line.toUpperCase();
      if (upper.contains('CỤC CẢNH SÁT') ||
          upper.contains('QLHC') ||
          upper.contains('BỘ CÔNG AN')) {
        if (upper.contains('CỤC')) {
          issuingAuthority = 'Cục Cảnh sát QLHC về TTXH';
        } else if (upper.contains('BỘ CÔNG AN')) {
          issuingAuthority = 'Bộ Công an';
        }
        break;
      }
    }
    issuingAuthority ??= _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Nơi cấp|Place of issue)', caseSensitive: false),
      ],
      stopPatterns: _backStopLabels,
      maxContinuationLines: 1,
    );

    // 5. Mã CAN 6 số (nếu OCR đọc được trên mẫu thẻ mới)
    final canMatch = RegExp(r'(?:CAN|\bSố\s*CAN)[\s:]*(\d{6})\b',
            caseSensitive: false)
        .firstMatch(fullText);
    canNumber = canMatch?.group(1);

    final enrichedMrz = parsedMrz != null
        ? MrzResult(
            documentNumber: parsedMrz.documentNumber,
            birthDateYYMMDD: parsedMrz.birthDateYYMMDD,
            expiryDateYYMMDD: parsedMrz.expiryDateYYMMDD,
            fullName: parsedMrz.fullName,
            isValidChecksum: parsedMrz.isValidChecksum,
            wasAutoCorrected: parsedMrz.wasAutoCorrected,
            fullCccdNumber: parsedMrz.fullCccdNumber ?? effectiveCccd12,
            issueDate: issueDate ?? parsedMrz.issueDate,
            gender: parsedMrz.gender ?? frontData?.gender,
            nationality: parsedMrz.nationality ?? frontData?.nationality,
            rawLines: parsedMrz.rawLines,
          )
        : null;

    return BackCccdResult(
      issueDate: issueDate,
      expiryDate: expiryDate,
      personalIdentification: personalIdentification,
      issuingAuthority: issuingAuthority,
      canNumber: canNumber,
      placeOfResidence: placeOfResidence,
      placeOfBirth: placeOfBirth,
      mrzRawLines: enrichedMrz?.rawLines ?? const [],
      mrzResult: enrichedMrz,
      rawText: fullText,
    );
  }

  /// Quét tự động từ dữ liệu bytes ảnh mặt trước thẻ (JPEG/PNG)
  /// Trích xuất: 12 số CCCD, 9 số cuối (BAC docNum), Ngày sinh, Ngày hết hạn, Họ tên, Giới tính, Quốc tịch, Quê quán, Nơi thường trú.
  static Future<FrontCccdResult?> scanFrontCard(Uint8List bytes) async {
    final nativeScan = await _tryNativeScanBytes(bytes, 'front');
    if (nativeScan != null) {
      final qr = nativeScan.qrRaw != null ? parseFrontQrCode(nativeScan.qrRaw!) : null;
      final ocr = nativeScan.lines.isNotEmpty
          ? parseFrontText(
              nativeScan.lines.join('\n'),
              orderedLines: nativeScan.lines,
            )
          : null;
      if (qr != null || ocr != null) {
        return mergeFrontQrAndOcr(qr: qr, ocr: ocr);
      }
    }
    return null;
  }

  /// Hàm thuần (testable) bóc tách văn bản OCR mặt trước thẻ CCCD / Căn cước 2024.
  static FrontCccdResult parseFrontText(
    String fullText, {
    List<String>? orderedLines,
  }) {
    final lines = (orderedLines ?? fullText.split(RegExp(r'\r?\n')))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    var cccdNumber = extract12DigitCccdFromText(fullText);
    if (cccdNumber == null) {
      for (final line in lines) {
        final cleaned = line.replaceAll(RegExp(r'\s+'), '');
        final match = RegExp(r'\b0\d{11}\b').firstMatch(cleaned);
        if (match != null) {
          cccdNumber = match.group(0);
          break;
        }
      }
    }

    final documentNumber =
        (cccdNumber != null && cccdNumber.length == 12)
            ? cccdNumber.substring(3)
            : null;

    String? birthDateYYMMDD;
    final dobMatch = RegExp(
      r'(?:sinh\w*|date\s*of\s*bi[r]?th)[\s\S]{0,40}?(\d{1,2})[\/\-\.\s](\d{1,2})[\/\-\.\s]?(19\d{2}|20\d{2})',
      caseSensitive: false,
    ).firstMatch(fullText) ??
        RegExp(
          r'(?:sinh\w*|date\s*of\s*bi[r]?th)[\s\S]{0,40}?(\d{2})[\/\-\.\s]?(\d{2})[\/\-\.\s](19\d{2}|20\d{2})',
          caseSensitive: false,
        ).firstMatch(fullText);
    if (dobMatch != null) {
      final d = int.tryParse(dobMatch.group(1)!) ?? 0;
      final m = int.tryParse(dobMatch.group(2)!) ?? 0;
      final y = dobMatch.group(3)!;
      if (d >= 1 && d <= 31 && m >= 1 && m <= 12) {
        birthDateYYMMDD =
            '${y.substring(2, 4)}${m.toString().padLeft(2, '0')}${d.toString().padLeft(2, '0')}';
      }
    }

    String? expiryDateYYMMDD;
    if (fullText.toLowerCase().contains('không thời hạn') ||
        fullText.toLowerCase().contains('vô thời hạn')) {
      expiryDateYYMMDD = '991231';
    } else {
      final expMatch = RegExp(
        r'(?:giá\s*trị|hết\s*hạn|expiry|valid\s*until)[\s\S]{0,40}?(\d{1,2})[\/\-\.\s](\d{1,2})[\/\-\.\s]?(19\d{2}|20\d{2})',
        caseSensitive: false,
      ).firstMatch(fullText) ??
          RegExp(
            r'(?:giá\s*trị|hết\s*hạn|expiry|valid\s*until)[\s\S]{0,40}?(\d{2})[\/\-\.\s]?(\d{2})[\/\-\.\s](19\d{2}|20\d{2})',
            caseSensitive: false,
          ).firstMatch(fullText);
      if (expMatch != null) {
        final d = int.tryParse(expMatch.group(1)!) ?? 0;
        final m = int.tryParse(expMatch.group(2)!) ?? 0;
        final y = expMatch.group(3)!;
        if (d >= 1 && d <= 31 && m >= 1 && m <= 12) {
          expiryDateYYMMDD =
              '${y.substring(2, 4)}${m.toString().padLeft(2, '0')}${d.toString().padLeft(2, '0')}';
        }
      }
    }
    // Nếu mặt trước bị mờ/khuất dòng "Có giá trị đến" ở góc dưới, tự động suy diễn
    // ngày hết hạn theo mốc tuổi 25/40/60 của Luật CCCD Việt Nam từ Ngày sinh.
    expiryDateYYMMDD ??=
        MrzParser.inferVietnameseCccdExpiryYYMMDD(birthDateYYMMDD);

    final rawFullName = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(
          r'(?:Họ,\s*chữ đệm và tên(?:\s*khai sinh)?|Họ và tên|Full\s*na[mnr]e)',
          caseSensitive: false,
        ),
      ],
      stopPatterns: _frontStopLabels,
      maxContinuationLines: 1,
    );
    final fullName = _sanitizeOcrFullName(rawFullName);

    final rawGender = _extractLabeledValue(
      lines,
      labelPatterns: [RegExp(r'(?:Giới tính|Sex)', caseSensitive: false)],
      stopPatterns: _frontStopLabels,
      maxContinuationLines: 0,
    );
    String? gender;
    if (rawGender != null) {
      final low = rawGender.toLowerCase();
      if (low.contains('nam') || low == 'm') {
        gender = 'Nam';
      } else if (low.contains('nữ') || low.contains('nu') || low == 'f') {
        gender = 'Nữ';
      }
    }

    final rawNationality = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Quốc tịch|Nationality)', caseSensitive: false),
      ],
      stopPatterns: _frontStopLabels,
      maxContinuationLines: 0,
    );
    final nationality = (rawNationality != null && rawNationality.isNotEmpty)
        ? rawNationality
        : null;

    final placeOfOrigin = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(r'(?:Quê quán|Place of origin)', caseSensitive: false),
      ],
      stopPatterns: _frontStopLabels,
      maxContinuationLines: 2,
    );

    final placeOfResidence = _extractLabeledValue(
      lines,
      labelPatterns: [
        RegExp(
          r'(?:Nơi thường trú|Nơi cư trú|Place of residence)',
          caseSensitive: false,
        ),
      ],
      stopPatterns: _frontStopLabels,
      maxContinuationLines: 2,
    );

    return FrontCccdResult(
      cccdNumber: cccdNumber,
      documentNumber: documentNumber,
      birthDateYYMMDD: birthDateYYMMDD,
      expiryDateYYMMDD: expiryDateYYMMDD,
      fullName: fullName,
      gender: gender,
      nationality: nationality,
      placeOfOrigin: placeOfOrigin,
      placeOfResidence: placeOfResidence,
      rawText: fullText,
    );
  }

  /// Trích xuất nhanh số CCCD 12 chữ số từ văn bản mặt trước thẻ
  static String? extract12DigitCccdFromText(String rawText) {
    final matchPrefix = RegExp(
      r'(?:Số|No\.?|SỐ|NO|Định danh)[\s:\/]*([0-9\s]{12,16})',
      caseSensitive: false,
    ).firstMatch(rawText);
    if (matchPrefix != null) {
      final cleaned = matchPrefix.group(1)?.replaceAll(RegExp(r'\s+'), '');
      if (cleaned != null && cleaned.length == 12) return cleaned;
    }

    final match = RegExp(r'\b0\d{11}\b').firstMatch(rawText);
    return match?.group(0);
  }

  // -------------------- Helpers bóc tách nhãn song ngữ --------------------

  static final List<RegExp> _frontStopLabels = [
    RegExp(r'^(?:Số|No\.?)\s*[:\/]', caseSensitive: false),
    RegExp(r'^(?:Họ|Full\s*na[mnr]e)', caseSensitive: false),
    RegExp(
      r'(?:^(?:Ngày\s*sinh|Ngày,\s*tháng|Date\s*of\s*bi[r]?th)|Ng[àaăâl]{1,2}y\s*sinh\w*|Date\s*of\s*bi[r]?th)',
      caseSensitive: false,
    ),
    RegExp(r'(?:^(?:Giới\s*tính|Sex)\b|Giới\s*tính)', caseSensitive: false),
    RegExp(r'(?:^(?:Quốc\s*tịch|Nationality)\b|Quốc\s*tịch)',
        caseSensitive: false),
    RegExp(r'(?:^(?:Quê\s*quán|Place\s*of\s*origin)|Quê\s*quán)',
        caseSensitive: false),
    RegExp(
      r'(?:^(?:Nơi\s*thường\s*trú|Nơi\s*cư\s*trú|Place\s*of\s*residence)|Nơi\s*thường\s*trú|Nơi\s*cư\s*trú)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:^(?:C[óoôơ]\s*g[iíì]?[áa]?\s*t[rnh]{1,3}|C[óo]\s*g[a-z]{2,6}\s*d?\s*\d{1,2}/\d{2}/\d{4}|Date\s*of\s*[a-z]{0,4}p[a-z]{1,4}y?)|C[óoôơ]\s*g[iíì]?[áa]?\s*t[rnh]{1,3}|Date\s*of\s*[a-z]{0,4}p[a-z]{1,4}y?)',
      caseSensitive: false,
    ),
  ];

  static final List<RegExp> _backStopLabels = [
    RegExp(r'^(?:Đặc điểm|Personal identification)', caseSensitive: false),
    RegExp(r'^(?:Ngày,\s*tháng,\s*năm|Ngày cấp|Date of issue)',
        caseSensitive: false),
    RegExp(r'^(?:Có giá trị|Ngày hết hạn|Date of expiry)',
        caseSensitive: false),
    RegExp(r'^(?:Nơi cư trú|Place of residence)', caseSensitive: false),
    RegExp(r'^(?:Nơi đăng ký khai sinh|Place of birth)', caseSensitive: false),
    RegExp(r'^(?:Nơi cấp|Place of issue|CỤC TRƯỞNG|CỤC CẢNH SÁT|BỘ CÔNG AN)',
        caseSensitive: false),
    RegExp(r'^(?:I<VNM|IDVNM)', caseSensitive: false),
  ];

  static final RegExp _englishTailStrip = RegExp(
    r'^(?:[\/,;:\-]\s*)?(?:Full\s*na[mnr]e|Date\s*of\s*bi[r]?th|Sex|Nationality|Place\s*of\s*origin|Place\s*of\s*residence|Place\s*of\s*birth|Personal\s*identification|Date\s*of\s*issue|Date\s*of\s*expiry|Place\s*of\s*issue)\b[\s,:\/\-]*',
    caseSensitive: false,
  );

  static String? _extractLabeledValue(
    List<String> lines, {
    required List<RegExp> labelPatterns,
    required List<RegExp> stopPatterns,
    int maxContinuationLines = 1,
  }) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      RegExp? matchedPattern;
      RegExpMatch? match;
      for (final p in labelPatterns) {
        final m = p.firstMatch(line);
        if (m != null) {
          matchedPattern = p;
          match = m;
          break;
        }
      }
      if (matchedPattern == null || match == null) continue;

      final parts = <String>[];
      var inlineRest = line.substring(match.end).trim();
      // Cắt bỏ phần tiêu đề tiếng Anh song ngữ đi kèm, vd `/ Place of origin:` hoặc `Full nane,`
      inlineRest = inlineRest.replaceFirst(_englishTailStrip, '').trim();
      inlineRest =
          inlineRest.replaceFirst(RegExp(r'^[,;:\/\-]+\s*'), '').trim();
      inlineRest = _truncateAtStopPattern(inlineRest, stopPatterns);

      if (inlineRest.isNotEmpty && !_isEnglishHeaderOnly(inlineRest)) {
        parts.add(inlineRest);
      }

      for (var k = 1;
          k <= maxContinuationLines + 1 && (i + k) < lines.length;
          k++) {
        if (maxContinuationLines <= 1 && parts.isNotEmpty) break;
        final nextLine = lines[i + k].trim();
        if (nextLine.isEmpty) break;
        // Bỏ qua dòng chỉ chứa nhãn tiếng Anh con (vd: `Full name`, `Full nane`, `Place of origin:`)
        // TRƯỚC khi kiểm tra stopPatterns để không dừng sớm ở dòng tiêu đề song ngữ.
        if (_isEnglishHeaderOnly(nextLine)) continue;
        if (stopPatterns.any((sp) => sp.hasMatch(nextLine))) break;
        if (_looksLikeMrzLine(nextLine)) break;

        var stripped = nextLine
            .replaceFirst(_englishTailStrip, '')
            .replaceFirst(RegExp(r'^[,;:\/\-]+\s*'), '')
            .trim();
        stripped = _truncateAtStopPattern(stripped, stopPatterns);
        if (stripped.isNotEmpty && !_isEnglishHeaderOnly(stripped)) {
          parts.add(stripped);
          if (parts.length >= maxContinuationLines &&
              (maxContinuationLines <= 1 || parts.join(', ').length > 24)) {
            break;
          }
        }
      }

      if (parts.isNotEmpty) {
        return parts.join(', ').replaceAll(RegExp(r'\s*,\s*,\s*'), ', ').trim();
      }
    }
    return null;
  }

  static String _truncateAtStopPattern(
    String text,
    List<RegExp> stopPatterns,
  ) {
    if (text.isEmpty) return text;
    var earliest = text.length;
    for (final sp in stopPatterns) {
      final m = sp.firstMatch(text);
      if (m != null && m.start > 0 && m.start < earliest) {
        earliest = m.start;
      }
    }
    if (earliest < text.length) {
      return text
          .substring(0, earliest)
          .replaceAll(RegExp(r'[,;:\/\-\s]+$'), '')
          .trim();
    }
    return text;
  }

  static String? _sanitizeOcrFullName(String? raw) {
    if (raw == null) return null;
    final segments = raw.split(RegExp(r'[,;|\n]+'));
    final kept = <String>[];
    for (var seg in segments) {
      seg = seg
          .replaceFirst(_englishTailStrip, '')
          .replaceAll(RegExp(r'^[,;:\/\-\s]+|[,;:\/\-\s]+$'), '')
          .trim();
      if (seg.isEmpty || _isEnglishHeaderOnly(seg)) continue;
      if (_frontStopLabels.any((sp) => sp.hasMatch(seg))) continue;
      kept.add(seg);
    }
    if (kept.isEmpty) return null;
    return kept.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool _isEnglishHeaderOnly(String text) {
    final clean = text
        .replaceAll(RegExp(r'[\/,:;.\-\(\)]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
    return clean == 'full name' ||
        clean == 'full nane' ||
        clean == 'full nare' ||
        clean == 'date of birth' ||
        clean == 'date of bith' ||
        clean == 'sex' ||
        clean == 'nationality' ||
        clean == 'place of origin' ||
        clean == 'place of residence' ||
        clean == 'place of birth' ||
        clean == 'personal identification' ||
        clean == 'date of issue' ||
        clean == 'date of expiry' ||
        clean == 'place of issue';
  }

  static bool _looksLikeMrzLine(String line) {
    final compact = line.replaceAll(' ', '');
    return compact.length >= 20 &&
        (compact.contains('<<') ||
            compact.startsWith('I<VNM') ||
            compact.startsWith('IDVNM'));
  }

  static String? _extractDateDdMmYyyy(String text) {
    final numeric = RegExp(
      r'\b(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](19\d{2}|20\d{2})\b',
    ).firstMatch(text) ??
        RegExp(
          r'\b(\d{1,2})[\/\-\.](\d{2})[\/\-\.]?(19\d{2}|20\d{2})\b',
        ).firstMatch(text) ??
        RegExp(
          r'\b(\d{2})[\/\-\.]?(\d{1,2})[\/\-\.](19\d{2}|20\d{2})\b',
        ).firstMatch(text);
    if (numeric != null) {
      final d = int.tryParse(numeric.group(1)!) ?? 0;
      final m = int.tryParse(numeric.group(2)!) ?? 0;
      final y = numeric.group(3)!;
      if (d >= 1 && d <= 31 && m >= 1 && m <= 12) {
        return '${d.toString().padLeft(2, '0')}/${m.toString().padLeft(2, '0')}/$y';
      }
    }
    final vn = RegExp(
      r'(\d{1,2})\s+tháng\s+(\d{1,2})\s+năm\s+(\d{4})',
      caseSensitive: false,
    ).firstMatch(text);
    if (vn != null) {
      final d = vn.group(1)!.padLeft(2, '0');
      final m = vn.group(2)!.padLeft(2, '0');
      final y = vn.group(3)!;
      return '$d/$m/$y';
    }
    return null;
  }
}

/// Extension hợp nhất dữ liệu đọc từ Chip NFC với kết quả OCR mặt trước / mặt sau
/// (ưu tiên dữ liệu chip DG13/DG11/DG12; dùng OCR mặt thẻ để bổ sung trường còn thiếu
/// hoặc phục hồi tiếng Việt có dấu chuẩn khi chip chỉ trả DG1 ASCII).
extension CccdChipDataOcrMerge on CccdChipData {
  CccdChipData mergeWithOcr({
    FrontCccdResult? front,
    BackCccdResult? back,
    MrzResult? mrz,
  }) {
    final effMrz = mrz ?? back?.mrzResult;

    final resolvedCccd12 = _firstNonEmptyString([
      cccdNumber,
      if (RegExp(r'^\d{12}$').hasMatch(documentNumber)) documentNumber,
      front?.cccdNumber,
      effMrz?.fullCccdNumber,
    ]);

    final resolvedDocNum = resolvedCccd12 ??
        _firstNonEmptyString([
          documentNumber,
          front?.documentNumber,
          effMrz?.documentNumber,
        ]) ??
        '';

    final resolvedMrzDoc = _firstNonEmptyString([
      mrzDocumentNumber,
      front?.documentNumber,
      effMrz?.documentNumber,
    ]);

    // Nếu chip chỉ có tên không dấu (DG1 ASCII) và mặt trước có tên có dấu sạch -> giữ có dấu,
    // nhưng tuyệt đối không ghi đè tên sạch từ chip bằng chuỗi OCR chứa nhãn song ngữ hoặc dính từ.
    var resolvedName = fullName.trim();
    final rawFrontName = front?.fullName;
    final frontHasOcrNoise = rawFrontName != null &&
        RegExp(
          r'(?:full\s*na[mnr]e?|họ\s*(?:và|chữ)|ng[àaăâl]{1,3}y?\s*sinh|date\s*of\s*b)',
          caseSensitive: false,
        ).hasMatch(rawFrontName);
    final frontName = MrzScanner._sanitizeOcrFullName(rawFrontName);
    if (frontName != null && frontName.isNotEmpty) {
      final frontCleanTokens =
          frontName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      final resolvedTokens =
          resolvedName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      if (resolvedName.isEmpty) {
        resolvedName = frontName;
      } else if (!_hasVietnameseDiacritics(resolvedName) &&
          _hasVietnameseDiacritics(frontName) &&
          !frontHasOcrNoise &&
          frontCleanTokens >= 2 &&
          frontCleanTokens <= 6 &&
          (resolvedTokens < 2 || frontCleanTokens == resolvedTokens)) {
        resolvedName = frontName;
      }
    } else if (resolvedName.isEmpty &&
        effMrz != null &&
        effMrz.fullName.isNotEmpty) {
      resolvedName = effMrz.fullName;
    }

    final resolvedDob = _firstNonEmptyString([
          dateOfBirth,
          front?.birthDateDDMMYYYY,
          _yymmddToDdMmYyyy(effMrz?.birthDateYYMMDD, isBirth: true),
        ]) ??
        '';

    final resolvedExpiry = _firstNonEmptyString([
          expiryDate,
          back?.expiryDate,
          front?.expiryDateDDMMYYYY,
          _yymmddToDdMmYyyy(effMrz?.expiryDateYYMMDD, isBirth: false),
        ]) ??
        '';

    final resolvedGender = _firstNonEmptyString([
          gender,
          front?.gender,
          effMrz?.gender,
        ]) ??
        '';

    final resolvedNationality = _firstNonEmptyString([
      nationality,
      front?.nationality,
      effMrz?.nationality,
    ]);

    final resolvedOrigin = _firstNonEmptyString([
      placeOfOrigin,
      front?.placeOfOrigin,
      back?.placeOfBirth,
    ]);

    final resolvedResidence = _firstNonEmptyString([
      placeOfResidence,
      front?.placeOfResidence,
      back?.placeOfResidence,
    ]);

    final resolvedPersonalId = _firstNonEmptyString([
      personalIdentification,
      back?.personalIdentification,
    ]);

    final resolvedIssueDate = _firstNonEmptyString([
      issueDate,
      back?.issueDate,
      effMrz?.issueDate,
    ]);

    final resolvedAuthority = _firstNonEmptyString([
      issuingAuthority,
      back?.issuingAuthority,
    ]);

    final resolvedMrzLines = mrzRawLines.isNotEmpty
        ? mrzRawLines
        : (back != null && back.mrzRawLines.isNotEmpty
            ? back.mrzRawLines
            : (effMrz?.rawLines ?? const <String>[]));

    return copyWith(
      documentNumber: resolvedDocNum,
      cccdNumber: resolvedCccd12,
      mrzDocumentNumber: resolvedMrzDoc,
      fullName: resolvedName,
      dateOfBirth: resolvedDob,
      expiryDate: resolvedExpiry,
      gender: resolvedGender,
      nationality: resolvedNationality,
      placeOfOrigin: resolvedOrigin,
      placeOfResidence: resolvedResidence,
      personalIdentification: resolvedPersonalId,
      issueDate: resolvedIssueDate,
      issuingAuthority: resolvedAuthority,
      mrzRawLines: resolvedMrzLines,
    );
  }
}

String? _yymmddToDdMmYyyy(String? yymmdd, {required bool isBirth}) {
  if (yymmdd == null || !RegExp(r'^\d{6}$').hasMatch(yymmdd)) return null;
  final yy = int.parse(yymmdd.substring(0, 2));
  final nowYy = DateTime.now().year % 100;
  final year = isBirth ? (yy > nowYy ? 1900 + yy : 2000 + yy) : 2000 + yy;
  return '${yymmdd.substring(4, 6)}/${yymmdd.substring(2, 4)}/$year';
}

String? _firstNonEmptyString(List<String?> values) {
  for (final v in values) {
    if (v != null && v.trim().isNotEmpty) return v.trim();
  }
  return null;
}

bool _hasVietnameseDiacritics(String input) {
  return RegExp(r'[À-ỹĐđ]', unicode: true).hasMatch(input);
}
