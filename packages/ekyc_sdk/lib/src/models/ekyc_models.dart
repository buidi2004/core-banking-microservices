import 'dart:typed_data';

enum LivenessChallenge {
  blink('blink', 'Vui lòng nháy mắt tự nhiên'),
  turnLeft('turn_left', 'Nghiêng đầu nhẹ sang trái'),
  turnRight('turn_right', 'Nghiêng đầu nhẹ sang phải'),
  smile('smile', 'Vui lòng mỉm cười nhẹ');

  final String wireName;
  final String instruction;
  const LivenessChallenge(this.wireName, this.instruction);

  static LivenessChallenge? fromWire(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'blink':
        return LivenessChallenge.blink;
      case 'turn_left':
      case 'turnleft':
        return LivenessChallenge.turnLeft;
      case 'turn_right':
      case 'turnright':
        return LivenessChallenge.turnRight;
      case 'smile':
        return LivenessChallenge.smile;
      default:
        return null;
    }
  }

  static List<LivenessChallenge> parseList(dynamic raw) {
    if (raw is! List) return const [];
    final parsed = raw
        .map((e) => fromWire(e.toString()))
        .whereType<LivenessChallenge>()
        .toList(growable: false);
    if (parsed.isEmpty && raw.isNotEmpty) {
      return const [LivenessChallenge.blink];
    }
    return parsed;
  }
}

enum EkycDecision {
  approved,
  rejected,
  manualReview;

  static EkycDecision fromString(String val) {
    switch (val.toUpperCase()) {
      case 'APPROVED':
        return EkycDecision.approved;
      case 'MANUAL_REVIEW':
        return EkycDecision.manualReview;
      default:
        return EkycDecision.rejected;
    }
  }
}

class EkycSession {
  final String sessionId;
  final String nonce;
  final int ttlSeconds;
  final String cryptoScheme;
  final List<LivenessChallenge> challenges;

  const EkycSession({
    required this.sessionId,
    required this.nonce,
    required this.ttlSeconds,
    required this.cryptoScheme,
    this.challenges = const [],
  });

  factory EkycSession.fromJson(Map<String, dynamic> json) {
    return EkycSession(
      sessionId: json['sessionId'] as String,
      nonce: json['nonce'] as String,
      ttlSeconds: json['ttlSeconds'] as int? ?? 240,
      cryptoScheme:
          json['cryptoScheme'] as String? ?? 'RSA-OAEP-SHA256 + AES-256-GCM',
      challenges: LivenessChallenge.parseList(json['challenges']),
    );
  }
}

class EkycVerificationResult {
  final String sessionId;
  final EkycDecision decision;
  final double? livenessScore;
  final double? similarity;
  final bool isLive;
  final bool isMatched;
  final int latencyMs;
  final String? reason;
  final String? errorCode;
  final String? errorMessage;
  final String? retryStep; // 'SELFIE', 'CARD_FRONT', 'EKYC', 'NONE'
  final String? biometricProof;

  const EkycVerificationResult({
    required this.sessionId,
    required this.decision,
    this.livenessScore,
    this.similarity,
    required this.isLive,
    required this.isMatched,
    required this.latencyMs,
    this.reason,
    this.errorCode,
    this.errorMessage,
    this.retryStep,
    this.biometricProof,
  });

  factory EkycVerificationResult.fromJson(Map<String, dynamic> json) {
    final liveness = json['liveness'] as Map<String, dynamic>? ?? {};
    final faceMatch = json['faceMatch'] as Map<String, dynamic>? ?? {};
    final decisionStr = json['decision'] as String? ?? 'REJECTED';

    return EkycVerificationResult(
      sessionId: json['sessionId'] as String? ?? '',
      decision: EkycDecision.fromString(decisionStr),
      livenessScore: (liveness['score'] as num?)?.toDouble(),
      similarity: (faceMatch['similarity'] as num?)?.toDouble(),
      isLive: liveness['is_live'] as bool? ?? false,
      isMatched: faceMatch['matched'] as bool? ?? false,
      latencyMs: json['latencyMs'] as int? ?? 0,
      reason: faceMatch['reason'] as String?,
      errorCode: json['errorCode'] as String?,
      errorMessage: json['errorMessage'] as String?,
      retryStep: json['retryStep'] as String?,
      biometricProof: json['biometricProof'] as String?,
    );
  }
}

class CccdChipData {
  /// Số định danh hiển thị chính (ưu tiên đủ 12 số CCCD khi đọc được từ DG13 / DG1 optionalData / OCR).
  final String documentNumber;

  /// Số CCCD 12 chữ số đầy đủ (nếu có).
  final String? cccdNumber;

  /// Số giấy tờ 9 ký tự chuẩn ICAO TD1 trên MRZ.
  final String? mrzDocumentNumber;

  /// Số CMND 9 số cũ (lưu trong EF.DG13 nếu từng đổi từ CMND).
  final String? oldDocumentNumber;

  final String fullName;
  final String dateOfBirth;
  final String gender;
  final String? nationality;
  final String? ethnicity; // Dân tộc (DG13)
  final String? religion; // Tôn giáo (DG13)
  final String? placeOfOrigin; // Quê quán (DG13 / OCR mặt trước)
  final String? placeOfResidence; // Nơi thường trú (DG13 / DG11 / OCR)
  final String? personalIdentification; // Đặc điểm nhận dạng (DG13 / OCR mặt sau)
  final String? issueDate; // Ngày cấp thẻ (DG13 / DG12 / OCR mặt sau)
  final String? issuingAuthority; // Nơi cấp (DG12 / OCR mặt sau)
  final String expiryDate;
  final String? fatherName;
  final String? motherName;
  final String? spouseName;
  final List<String> mrzRawLines; // Chuỗi MRZ 3 dòng mặt sau từ DG1 / OCR
  final String? readAt; // Thời điểm đọc/tạo hồ sơ chip (DD/MM/YYYY HH:mm)
  final String? chipAuthMethod; // 'PACE (CAN)' hoặc 'BAC (MRZ)'
  final bool dg1Present;
  final bool dg2Present;
  final bool dg11Present;
  final bool dg12Present;
  final bool dg13Present;
  final bool sodPresent;
  final bool sodVerifiedLocally;
  final List<String> dataGroupsRead;
  final Uint8List? facePhotoBytes;
  final String? facePhotoMime;
  final bool sodSignatureValid;
  final Map<String, dynamic>? paEvidence;

  const CccdChipData({
    required this.documentNumber,
    required this.fullName,
    required this.dateOfBirth,
    required this.gender,
    required this.expiryDate,
    this.facePhotoBytes,
    this.facePhotoMime,
    required this.sodSignatureValid,
    this.paEvidence,
    this.cccdNumber,
    this.mrzDocumentNumber,
    this.oldDocumentNumber,
    this.nationality,
    this.ethnicity,
    this.religion,
    this.placeOfOrigin,
    this.placeOfResidence,
    this.personalIdentification,
    this.issueDate,
    this.issuingAuthority,
    this.fatherName,
    this.motherName,
    this.spouseName,
    this.mrzRawLines = const [],
    this.readAt,
    this.chipAuthMethod,
    this.dg1Present = false,
    this.dg2Present = false,
    this.dg11Present = false,
    this.dg12Present = false,
    this.dg13Present = false,
    this.sodPresent = false,
    this.sodVerifiedLocally = false,
    this.dataGroupsRead = const [],
  });

  /// Trả về số CCCD 12 số nếu có, fallback về [documentNumber].
  String get displayDocumentNumber {
    final cccd = cccdNumber?.trim();
    if (cccd != null && cccd.length == 12) return cccd;
    return documentNumber;
  }

  CccdChipData copyWith({
    String? documentNumber,
    String? cccdNumber,
    String? mrzDocumentNumber,
    String? oldDocumentNumber,
    String? fullName,
    String? dateOfBirth,
    String? gender,
    String? nationality,
    String? ethnicity,
    String? religion,
    String? placeOfOrigin,
    String? placeOfResidence,
    String? personalIdentification,
    String? issueDate,
    String? issuingAuthority,
    String? expiryDate,
    String? fatherName,
    String? motherName,
    String? spouseName,
    List<String>? mrzRawLines,
    String? readAt,
    String? chipAuthMethod,
    bool? dg1Present,
    bool? dg2Present,
    bool? dg11Present,
    bool? dg12Present,
    bool? dg13Present,
    bool? sodPresent,
    bool? sodVerifiedLocally,
    List<String>? dataGroupsRead,
    Uint8List? facePhotoBytes,
    String? facePhotoMime,
    bool? sodSignatureValid,
    Map<String, dynamic>? paEvidence,
  }) {
    return CccdChipData(
      documentNumber: documentNumber ?? this.documentNumber,
      cccdNumber: cccdNumber ?? this.cccdNumber,
      mrzDocumentNumber: mrzDocumentNumber ?? this.mrzDocumentNumber,
      oldDocumentNumber: oldDocumentNumber ?? this.oldDocumentNumber,
      fullName: fullName ?? this.fullName,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      gender: gender ?? this.gender,
      nationality: nationality ?? this.nationality,
      ethnicity: ethnicity ?? this.ethnicity,
      religion: religion ?? this.religion,
      placeOfOrigin: placeOfOrigin ?? this.placeOfOrigin,
      placeOfResidence: placeOfResidence ?? this.placeOfResidence,
      personalIdentification:
          personalIdentification ?? this.personalIdentification,
      issueDate: issueDate ?? this.issueDate,
      issuingAuthority: issuingAuthority ?? this.issuingAuthority,
      expiryDate: expiryDate ?? this.expiryDate,
      fatherName: fatherName ?? this.fatherName,
      motherName: motherName ?? this.motherName,
      spouseName: spouseName ?? this.spouseName,
      mrzRawLines: mrzRawLines ?? this.mrzRawLines,
      readAt: readAt ?? this.readAt,
      chipAuthMethod: chipAuthMethod ?? this.chipAuthMethod,
      dg1Present: dg1Present ?? this.dg1Present,
      dg2Present: dg2Present ?? this.dg2Present,
      dg11Present: dg11Present ?? this.dg11Present,
      dg12Present: dg12Present ?? this.dg12Present,
      dg13Present: dg13Present ?? this.dg13Present,
      sodPresent: sodPresent ?? this.sodPresent,
      sodVerifiedLocally: sodVerifiedLocally ?? this.sodVerifiedLocally,
      dataGroupsRead: dataGroupsRead ?? this.dataGroupsRead,
      facePhotoBytes: facePhotoBytes ?? this.facePhotoBytes,
      facePhotoMime: facePhotoMime ?? this.facePhotoMime,
      sodSignatureValid: sodSignatureValid ?? this.sodSignatureValid,
      paEvidence: paEvidence ?? this.paEvidence,
    );
  }
}

class BACKey {
  final String documentNumber;
  final String dateOfBirth;
  final String dateOfExpiry;

  const BACKey(this.documentNumber, this.dateOfBirth, this.dateOfExpiry);
}
