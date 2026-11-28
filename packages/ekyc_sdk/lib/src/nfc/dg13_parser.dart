import 'dart:convert';
import 'dart:typed_data';

/// Kết quả bóc tách nhóm dữ liệu mở rộng EF.DG13 (và hỗ trợ DG1) trên chip CCCD / Căn cước Việt Nam.
class Dg13Data {
  final String? cccdNumber; // 12 chữ số định danh cá nhân
  final String? fullName; // Họ và tên có dấu Unicode
  final String? dateOfBirth; // DD/MM/YYYY
  final String? gender; // Nam / Nữ
  final String? nationality; // Việt Nam / ...
  final String? ethnicity; // Dân tộc
  final String? religion; // Tôn giáo
  final String? placeOfOrigin; // Quê quán
  final String? placeOfResidence; // Nơi thường trú / cư trú
  final String? personalIdentification; // Đặc điểm nhận dạng
  final String? issueDate; // Ngày cấp (DD/MM/YYYY)
  final String? expiryDate; // Có giá trị đến (DD/MM/YYYY)
  final String? fatherName; // Họ tên cha
  final String? motherName; // Họ tên mẹ
  final String? spouseName; // Họ tên vợ/chồng
  final String? oldDocumentNumber; // Số CMND 9 số cũ
  final Map<int, List<String>> taggedFields;
  final List<String> extractedTexts;

  const Dg13Data({
    this.cccdNumber,
    this.fullName,
    this.dateOfBirth,
    this.gender,
    this.nationality,
    this.ethnicity,
    this.religion,
    this.placeOfOrigin,
    this.placeOfResidence,
    this.personalIdentification,
    this.issueDate,
    this.expiryDate,
    this.fatherName,
    this.motherName,
    this.spouseName,
    this.oldDocumentNumber,
    this.taggedFields = const {},
    this.extractedTexts = const [],
  });

  bool get isEmpty =>
      cccdNumber == null &&
      fullName == null &&
      dateOfBirth == null &&
      gender == null &&
      nationality == null &&
      ethnicity == null &&
      religion == null &&
      placeOfOrigin == null &&
      placeOfResidence == null &&
      personalIdentification == null &&
      issueDate == null &&
      expiryDate == null &&
      fatherName == null &&
      motherName == null &&
      spouseName == null &&
      oldDocumentNumber == null;
}

class _BerTlvNode {
  final int tag;
  final Uint8List value;
  final bool isConstructed;
  final List<_BerTlvNode> children;

  const _BerTlvNode({
    required this.tag,
    required this.value,
    required this.isConstructed,
    required this.children,
  });
}

/// Bộ giải mã BER-TLV / ASN.1 cho EF.DG13 & chuỗi MRZ DG1 của CCCD gắn chip Việt Nam.
class Dg13Parser {
  Dg13Parser._();

  static final RegExp _cccd12Pattern = RegExp(r'^\d{12}$');
  static final RegExp _oldCmndPattern = RegExp(r'^\d{9}$');
  static final RegExp _ddmmyyyyPattern = RegExp(r'^\d{2}/\d{2}/\d{4}$');

  /// Trích xuất số CCCD 12 số từ trường Optional Data (pos 15..29) của MRZ TD1 dòng 1.
  /// Ví dụ dòng 1 trên CCCD VN: `IDVNM099000123<079099000123<<<` hoặc `IDVNM0990001232079099000123<<<`.
  static String? extractCccd12FromOptionalData(String? optionalData) {
    if (optionalData == null || optionalData.isEmpty) return null;
    final clean = optionalData.replaceAll(RegExp(r'[^0-9A-Za-z<]'), '');
    final match = RegExp(r'(0\d{11})').firstMatch(clean) ??
        RegExp(r'(\d{12})').firstMatch(clean);
    return match?.group(1);
  }

  /// Trích xuất số CCCD 12 số từ trọn dòng 1 TD1 (`IDVNM...` / `I<VNM...`).
  static String? extractCccd12FromTd1Line1(String? line1) {
    if (line1 == null || line1.length < 27) return null;
    final opt = line1.substring(15, line1.length >= 30 ? 30 : line1.length);
    return extractCccd12FromOptionalData(opt);
  }

  /// Định dạng chuỗi MRZ encoded (90 ký tự TD1) từ `EfDG1.mrz.toEncodedString()`
  /// thành 3 dòng 30 ký tự chuẩn.
  static List<String> formatTd1MrzLines(String? encodedMrz) {
    if (encodedMrz == null) return const [];
    final compact = encodedMrz.replaceAll(RegExp(r'[\r\n\s]+'), '').trim();
    if (compact.isEmpty) return const [];
    if (compact.length == 90) {
      return [
        compact.substring(0, 30),
        compact.substring(30, 60),
        compact.substring(60, 90),
      ];
    }
    if (compact.length >= 60) {
      final lines = <String>[];
      for (var i = 0; i < compact.length; i += 30) {
        final end = (i + 30 <= compact.length) ? i + 30 : compact.length;
        lines.add(compact.substring(i, end));
      }
      return lines;
    }
    return [compact];
  }

  /// Parse raw bytes của EF.DG13 (có hoặc không có outer tag `0x6D`).
  static Dg13Data parse(Uint8List rawBytes) {
    if (rawBytes.isEmpty) return const Dg13Data();

    final nodes = _parseBerTlvList(rawBytes);
    final tagged = <int, List<String>>{};
    final orderedTexts = <String>[];
    final seenOrdered = <String>{};

    void collectLeafTexts(_BerTlvNode node, List<String> out) {
      if (node.isConstructed && node.children.isNotEmpty) {
        for (final c in node.children) {
          collectLeafTexts(c, out);
        }
        return;
      }
      // Bỏ qua ASN.1 INTEGER / BOOLEAN / OID metadata ngắn
      if (node.tag == 0x02 || node.tag == 0x06 || node.tag == 0x01) {
        return;
      }
      final text = _cleanDecodedString(_decodeBytes(node.value));
      if (text != null) {
        out.add(text);
      }
    }

    void walkNode(_BerTlvNode node) {
      // Kiểm tra mẫu ASN.1 cặp `[INTEGER tagId, value...]` trong SEQUENCE/SET
      if ((node.tag == 0x30 || node.tag == 0x31) && node.children.length >= 2) {
        final first = node.children.first;
        if (first.tag == 0x02 &&
            first.value.isNotEmpty &&
            first.value.length <= 2) {
          final fieldId = _decodePositiveInt(first.value);
          if (fieldId != null && fieldId >= 1 && fieldId <= 30) {
            final vals = <String>[];
            for (var i = 1; i < node.children.length; i++) {
              collectLeafTexts(node.children[i], vals);
            }
            if (vals.isNotEmpty) {
              tagged.putIfAbsent(fieldId, () => <String>[]).addAll(vals);
            }
            for (final v in vals) {
              if (seenOrdered.add(v)) orderedTexts.add(v);
            }
            return;
          }
        }
      }

      if (node.isConstructed && node.children.isNotEmpty) {
        for (final child in node.children) {
          walkNode(child);
        }
        return;
      }

      if (node.tag == 0x02 || node.tag == 0x06 || node.tag == 0x01) {
        return;
      }
      final text = _cleanDecodedString(_decodeBytes(node.value));
      if (text != null && seenOrdered.add(text)) {
        orderedTexts.add(text);
      }
    }

    for (final node in nodes) {
      walkNode(node);
    }

    // Nếu không parse được BER-TLV hoàn chỉnh (dữ liệu bị cắt), fallback quét chuỗi UTF-8 đọc được
    if (tagged.isEmpty && orderedTexts.isEmpty) {
      final visible = _fallbackVisibleStrings(rawBytes);
      return _mapPositionalFields(visible, tagged);
    }

    if (_hasCanonicalC06TagMap(tagged)) {
      return _mapKeyedC06Fields(tagged, orderedTexts);
    }

    return _mapPositionalFields(orderedTexts, tagged);
  }

  /// Kiểm tra xem [tagged] có dùng chuẩn index C06: tag 1 = 12 số CCCD hoặc tag 2 = Họ tên & >= 5 tags.
  static bool _hasCanonicalC06TagMap(Map<int, List<String>> tagged) {
    if (tagged.isEmpty) return false;
    final tag1 = tagged[1]?.firstOrNull?.trim();
    if (tag1 != null && _cccd12Pattern.hasMatch(tag1)) {
      return true;
    }
    // Một số card có tag 2 (tên), tag 3 (ngày sinh DD/MM/YYYY), tag 8 (quê quán)
    final tag3 = tagged[3]?.firstOrNull?.trim();
    if (tagged.length >= 5 && tag3 != null && _ddmmyyyyPattern.hasMatch(tag3)) {
      return true;
    }
    return false;
  }

  static Dg13Data _mapKeyedC06Fields(
    Map<int, List<String>> tagged,
    List<String> orderedTexts,
  ) {
    String? firstVal(int id) {
      final list = tagged[id];
      if (list == null || list.isEmpty) return null;
      final joined =
          list.map((e) => e.trim()).where((e) => e.isNotEmpty).join(', ');
      return joined.isEmpty ? null : joined;
    }

    String? cccdNumber = firstVal(1);
    if (cccdNumber != null && !_cccd12Pattern.hasMatch(cccdNumber)) {
      // Nếu tag 1 không phải 12 số thì tìm 12 số trong toàn bộ tagged/ordered
      cccdNumber = _findFirstMatch(orderedTexts, _cccd12Pattern);
    }

    final dob = _normalizeDateString(firstVal(3));
    final gender = _normalizeGender(firstVal(4));

    // Xử lý phần ngày cấp (11), ngày hết hạn (12), đặc điểm nhận dạng (10)
    // phòng trường hợp batch thẻ đổi thứ tự 10/11/12.
    var personalId = firstVal(10);
    var issueDate = _normalizeDateString(firstVal(11));
    var expiryDate = _normalizeDateString(firstVal(12));

    final trio = [firstVal(10), firstVal(11), firstVal(12)];
    final trioDates = <String>[];
    final trioNonDates = <String>[];
    for (final v in trio) {
      if (v == null || v.isEmpty) continue;
      if (_ddmmyyyyPattern.hasMatch(v)) {
        trioDates.add(v);
      } else {
        trioNonDates.add(v);
      }
    }
    if (trioDates.length >= 2) {
      trioDates.sort(_compareDdMmYyyy);
      issueDate = trioDates.first;
      expiryDate = trioDates.last;
      if (trioNonDates.isNotEmpty) {
        personalId = trioNonDates.first;
      }
    } else if (trioDates.length == 1 &&
        issueDate == null &&
        expiryDate == null) {
      expiryDate = trioDates.first;
      if (trioNonDates.isNotEmpty && personalId == null) {
        personalId = trioNonDates.first;
      }
    }

    // Xử lý cha / mẹ / vợ-chồng / CMND cũ (tags 13..16)
    String? fatherName;
    String? motherName;
    String? spouseName;
    String? oldCmnd;

    final tailEntries = <(int, String)>[];
    for (final id in [13, 14, 15, 16]) {
      final list = tagged[id];
      if (list == null) continue;
      for (final item in list) {
        final v = item.trim();
        if (v.isEmpty) continue;
        if ((_oldCmndPattern.hasMatch(v) || _cccd12Pattern.hasMatch(v)) &&
            v != cccdNumber &&
            oldCmnd == null) {
          oldCmnd = v;
        } else {
          tailEntries.add((id, v));
        }
      }
    }

    for (final (id, val) in tailEntries) {
      if (id == 13 && fatherName == null) {
        fatherName = val;
      } else if (id == 14 && motherName == null) {
        motherName = val;
      } else if (spouseName == null) {
        spouseName = val;
      } else if (fatherName == null) {
        fatherName = val;
      } else if (motherName == null) {
        motherName = val;
      }
    }

    return Dg13Data(
      cccdNumber: cccdNumber,
      fullName: firstVal(2),
      dateOfBirth: dob,
      gender: gender,
      nationality: firstVal(5),
      ethnicity: firstVal(6),
      religion: firstVal(7),
      placeOfOrigin: firstVal(8),
      placeOfResidence: firstVal(9),
      personalIdentification: personalId,
      issueDate: issueDate,
      expiryDate: expiryDate,
      fatherName: fatherName,
      motherName: motherName,
      spouseName: spouseName,
      oldDocumentNumber: oldCmnd,
      taggedFields: tagged,
      extractedTexts: orderedTexts,
    );
  }

  static Dg13Data _mapPositionalFields(
    List<String> texts,
    Map<int, List<String>> tagged,
  ) {
    if (texts.isEmpty) return const Dg13Data();

    final items = List<String>.from(texts);
    String? cccdNumber;

    // Nếu phần tử đầu là 12 chữ số CCCD -> tách ra trước để căn chỉnh index chuẩn
    if (items.isNotEmpty && _cccd12Pattern.hasMatch(items.first)) {
      cccdNumber = items.removeAt(0);
    } else {
      cccdNumber = _findFirstMatch(items, _cccd12Pattern);
    }

    if (items.isEmpty) {
      return Dg13Data(
        cccdNumber: cccdNumber,
        taggedFields: tagged,
        extractedTexts: texts,
      );
    }

    // Mẫu Căn cước 2024 gọn (~6-8 trường: Họ tên, Ngày sinh, Giới tính, Quốc tịch, Quê quán, Hết hạn)
    final isCompactNewCard = items.length <= 6 ||
        (items.length <= 8 &&
            items.length > 5 &&
            _ddmmyyyyPattern.hasMatch(items[5]) &&
            !_looksLikeReligion(items[5]));

    if (isCompactNewCard) {
      String? fullName = items.isNotEmpty ? items[0] : null;
      String? dob = items.length > 1 ? _normalizeDateString(items[1]) : null;
      String? gender = items.length > 2 ? _normalizeGender(items[2]) : null;
      String? nationality = items.length > 3 ? items[3] : null;
      String? placeOfOrigin = items.length > 4 ? items[4] : null;
      String? expiryDate =
          items.length > 5 ? _normalizeDateString(items[5]) : null;
      String? placeOfResidence;
      String? issueDate;

      for (var i = 5; i < items.length; i++) {
        final v = items[i];
        if (_ddmmyyyyPattern.hasMatch(v)) {
          if (expiryDate == null) {
            expiryDate = v;
          } else if (_compareDdMmYyyy(v, expiryDate) < 0) {
            issueDate = v;
          } else {
            issueDate ??= expiryDate;
            expiryDate = v;
          }
        } else if (placeOfResidence == null && i > 4) {
          placeOfResidence = v;
        }
      }

      return Dg13Data(
        cccdNumber: cccdNumber,
        fullName: fullName,
        dateOfBirth: dob,
        gender: gender,
        nationality: nationality,
        placeOfOrigin: placeOfOrigin,
        placeOfResidence: placeOfResidence,
        issueDate: issueDate,
        expiryDate: expiryDate,
        taggedFields: tagged,
        extractedTexts: texts,
      );
    }

    // Mẫu CCCD 2021-2023 đầy đủ (~12-16 trường)
    final fullName = items.isNotEmpty ? items[0] : null;
    final dob = items.length > 1 ? _normalizeDateString(items[1]) : null;
    final gender = items.length > 2 ? _normalizeGender(items[2]) : null;
    final nationality = items.length > 3 ? items[3] : null;
    final ethnicity = items.length > 4 ? items[4] : null;
    final religion = items.length > 5 ? items[5] : null;
    final placeOfOrigin = items.length > 6 ? items[6] : null;
    final placeOfResidence = items.length > 7 ? items[7] : null;

    // Từ vị trí 8 trở đi: Đặc điểm nhận dạng, Ngày cấp, Hết hạn, Cha, Mẹ, Vợ/Chồng, CMND cũ
    String? personalIdentification;
    String? issueDate;
    String? expiryDate;
    String? oldCmnd;
    final trailingDates = <String>[];
    final trailingNonDates = <String>[];

    for (var i = 8; i < items.length; i++) {
      final val = items[i];
      if (_ddmmyyyyPattern.hasMatch(val)) {
        trailingDates.add(val);
      } else if ((_oldCmndPattern.hasMatch(val) ||
              _cccd12Pattern.hasMatch(val)) &&
          val != cccdNumber &&
          oldCmnd == null) {
        oldCmnd = val;
      } else {
        trailingNonDates.add(val);
      }
    }

    if (trailingDates.length >= 2) {
      trailingDates.sort(_compareDdMmYyyy);
      issueDate = trailingDates.first;
      expiryDate = trailingDates.last;
    } else if (trailingDates.length == 1) {
      expiryDate = trailingDates.first;
    }

    if (trailingNonDates.isNotEmpty) {
      personalIdentification = trailingNonDates.first;
    }
    final fatherName = trailingNonDates.length > 1 ? trailingNonDates[1] : null;
    final motherName = trailingNonDates.length > 2 ? trailingNonDates[2] : null;
    final spouseName = trailingNonDates.length > 3 ? trailingNonDates[3] : null;

    return Dg13Data(
      cccdNumber: cccdNumber,
      fullName: fullName,
      dateOfBirth: dob,
      gender: gender,
      nationality: nationality,
      ethnicity: ethnicity,
      religion: religion,
      placeOfOrigin: placeOfOrigin,
      placeOfResidence: placeOfResidence,
      personalIdentification: personalIdentification,
      issueDate: issueDate,
      expiryDate: expiryDate,
      fatherName: fatherName,
      motherName: motherName,
      spouseName: spouseName,
      oldDocumentNumber: oldCmnd,
      taggedFields: tagged,
      extractedTexts: texts,
    );
  }

  static List<_BerTlvNode> _parseBerTlvList(Uint8List bytes) {
    final result = <_BerTlvNode>[];
    var offset = 0;

    while (offset < bytes.length) {
      // Bỏ qua padding 0x00 / 0xFF giữa các TLV
      final b = bytes[offset];
      if (b == 0x00 || b == 0xFF) {
        offset++;
        continue;
      }

      final firstByte = bytes[offset++];
      final isConstructed = (firstByte & 0x20) != 0;
      var tag = firstByte;

      if ((firstByte & 0x1F) == 0x1F) {
        while (offset < bytes.length) {
          final next = bytes[offset++];
          tag = (tag << 8) | next;
          if ((next & 0x80) == 0) break;
        }
      }

      if (offset >= bytes.length) break;
      final lenByte = bytes[offset++];
      int length;

      if ((lenByte & 0x80) == 0) {
        length = lenByte;
      } else {
        final count = lenByte & 0x7F;
        if (count == 0 || count > 4 || offset + count > bytes.length) {
          break;
        }
        length = 0;
        for (var i = 0; i < count; i++) {
          length = (length << 8) | bytes[offset++];
        }
      }

      if (length < 0 || offset + length > bytes.length) {
        break;
      }

      final value = Uint8List.sublistView(bytes, offset, offset + length);
      offset += length;

      final children =
          isConstructed ? _parseBerTlvList(value) : const <_BerTlvNode>[];
      result.add(
        _BerTlvNode(
          tag: tag,
          value: value,
          isConstructed: isConstructed,
          children: children,
        ),
      );
    }

    return result;
  }

  static int? _decodePositiveInt(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > 3) return null;
    var val = 0;
    for (final b in bytes) {
      val = (val << 8) | b;
    }
    return val;
  }

  static String _decodeBytes(Uint8List bytes) {
    try {
      return utf8.decode(bytes, allowMalformed: true);
    } catch (_) {
      return latin1.decode(bytes, allowInvalid: true);
    }
  }

  static String? _cleanDecodedString(String raw) {
    final cleaned = raw
        .replaceAll('\u0000', ' ')
        .replaceAll(RegExp(r'[\x00-\x1F\x7F]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return null;
    // Loại bỏ chuỗi rác nhị phân không phải chữ/số đọc được
    final validChars = RegExp(r'[0-9A-Za-zÀ-ỹĐđ/,\.\-\s()]', unicode: true)
        .allMatches(cleaned)
        .length;
    if (validChars / cleaned.length < 0.7) return null;
    return cleaned;
  }

  static List<String> _fallbackVisibleStrings(Uint8List rawBytes) {
    final decoded = _decodeBytes(rawBytes);
    final matches =
        RegExp(r'[0-9A-Za-zÀ-ỹĐđ][0-9A-Za-zÀ-ỹĐđ\s,./\-()]{1,}', unicode: true)
            .allMatches(decoded);
    final out = <String>[];
    for (final m in matches) {
      final s = m.group(0)?.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (s != null && s.length >= 2) out.add(s);
    }
    return out;
  }

  static String? _normalizeDateString(String? raw) {
    if (raw == null) return null;
    final clean = raw.trim();
    final dmy =
        RegExp(r'^(\d{1,2})[/.\-](\d{1,2})[/.\-](\d{4})$').firstMatch(clean);
    if (dmy != null) {
      return _formatDateIfValid(
        int.parse(dmy.group(3)!),
        int.parse(dmy.group(2)!),
        int.parse(dmy.group(1)!),
      );
    }
    final ymd =
        RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})$').firstMatch(clean) ??
            RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(clean);
    if (ymd != null) {
      return _formatDateIfValid(
        int.parse(ymd.group(1)!),
        int.parse(ymd.group(2)!),
        int.parse(ymd.group(3)!),
      );
    }
    return null;
  }

  static String? _formatDateIfValid(int year, int month, int day) {
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return '${day.toString().padLeft(2, '0')}/'
        '${month.toString().padLeft(2, '0')}/$year';
  }

  static String? _normalizeGender(String? raw) {
    if (raw == null) return null;
    final lower = raw.trim().toLowerCase();
    if (lower == 'm' || lower == 'male' || lower == 'nam') return 'Nam';
    if (lower == 'f' || lower == 'female' || lower == 'nữ' || lower == 'nu') {
      return 'Nữ';
    }
    return raw.trim().isEmpty ? null : raw.trim();
  }

  static bool _looksLikeReligion(String value) {
    final lower = value.trim().toLowerCase();
    return lower == 'không' ||
        lower == 'khong' ||
        lower.contains('phật') ||
        lower.contains('công giáo') ||
        lower.contains('thiên chúa') ||
        lower.contains('tin lành') ||
        lower.contains('cao đài') ||
        lower.contains('hòa hảo');
  }

  static String? _findFirstMatch(List<String> items, RegExp pattern) {
    for (final item in items) {
      final trimmed = item.trim();
      if (pattern.hasMatch(trimmed)) return trimmed;
    }
    return null;
  }

  static int _compareDdMmYyyy(String a, String b) {
    final pa = a.split('/');
    final pb = b.split('/');
    if (pa.length != 3 || pb.length != 3) return a.compareTo(b);
    final ka = '${pa[2]}${pa[1]}${pa[0]}';
    final kb = '${pb[2]}${pb[1]}${pb[0]}';
    return ka.compareTo(kb);
  }
}

extension _IterableFirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
