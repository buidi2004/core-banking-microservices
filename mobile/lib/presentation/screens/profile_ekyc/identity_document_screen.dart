import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/background_decoder.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';

import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';
import '../../widgets/sen_skeleton.dart';

class IdentityDocumentScreen extends StatefulWidget {
  const IdentityDocumentScreen({super.key});

  @override
  State<IdentityDocumentScreen> createState() => _IdentityDocumentScreenState();
}

class _IdentityDocumentScreenState extends State<IdentityDocumentScreen> {
  bool _showBackSide = false;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _kyc;

  String _fullName = '';
  String _idNumber = '';
  String _oldIdNumber = '';
  String _dob = '';
  String _gender = '';
  String _nationality = '';
  String _ethnicity = '';
  String _religion = '';
  String _placeOfOrigin = '';
  String _placeOfResidence = '';
  String _personalIdentification = '';
  String _expiryDate = '';
  String _issueDate = '';
  String _issuingAuthority = '';
  String _fatherName = '';
  String _motherName = '';
  String _spouseName = '';
  String _chipReadAt = '';
  String _createdAt = '';
  String _dataGroupsRead = '';
  List<String> _mrzRawLines = const [];
  Uint8List? _chipPhotoBytes;

  /// Tính số kiểm tra ICAO 9303 Part 5 (Modulo 10 với trọng số [7, 3, 1])
  static int calculateIcaoCheckDigit(String input) {
    const weights = [7, 3, 1];
    var total = 0;
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      int value;
      if (code >= 48 && code <= 57) {
        value = code - 48; // '0'-'9'
      } else if (code >= 65 && code <= 90) {
        value = code - 55; // 'A'-'Z'
      } else if (code >= 97 && code <= 122) {
        value = code - 87; // 'a'-'z'
      } else {
        value = 0; // '<' filler hoặc ký tự khác
      }
      total += value * weights[i % 3];
    }
    return total % 10;
  }

  /// Dòng 3 MRZ TD1: Tên chủ thẻ (Họ << Tên đệm < Tên)
  String get _mrzName {
    if (_fullName.isEmpty) return '<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<';
    final nonDiacritics = _removeDiacritics(_fullName.toUpperCase());
    final parts =
        nonDiacritics.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return '<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<';
    String mrzStr;
    if (parts.length == 1) {
      mrzStr = parts[0];
    } else {
      mrzStr = '${parts[0]}<<${parts.sublist(1).join('<')}';
    }
    return (mrzStr.padRight(30, '<')).substring(0, 30);
  }

  /// Dòng 1 MRZ TD1: IDVNM + 9 số giấy tờ + Số kiểm tra + 15 ký tự filler
  String get _mrzId {
    final cleanId = _idNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanId.isEmpty) return 'IDVNM<<<<<<<<<<<<<<<<<<<<<<<<<';
    final docNum = cleanId.length >= 9
        ? cleanId.substring(cleanId.length - 9)
        : cleanId.padRight(9, '<');
    final check = calculateIcaoCheckDigit(docNum);
    return ('IDVNM$docNum$check<<<<<<<<<<<<<<<'.padRight(30, '<'))
        .substring(0, 30);
  }

  /// Dòng 2 MRZ TD1: Ngày sinh(6) + check + Giới tính(1) + Hạn thẻ(6) + check + VNM + filler(11) + check composite(1)
  String get _mrzDobCode {
    if (_dob.isEmpty || !_dob.contains('/')) {
      return '<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<';
    }
    String dobCode = '000101';
    final p = _dob.split('/');
    if (p.length == 3) {
      dobCode =
          '${p[2].substring(p[2].length - 2)}${p[1].padLeft(2, '0')}${p[0].padLeft(2, '0')}';
    }
    String expCode = '991231';
    if (_expiryDate.contains('/')) {
      final p = _expiryDate.split('/');
      if (p.length == 3) {
        expCode =
            '${p[2].substring(p[2].length - 2)}${p[1].padLeft(2, '0')}${p[0].padLeft(2, '0')}';
      }
    }
    final dobCheck = calculateIcaoCheckDigit(dobCode);
    final expCheck = calculateIcaoCheckDigit(expCode);
    final sexChar = _gender.toUpperCase().startsWith('NỮ')
        ? 'F'
        : (_gender.toUpperCase().startsWith('N') ? 'M' : '<');

    final cleanId = _idNumber.replaceAll(RegExp(r'\D'), '');
    final docNum = cleanId.length >= 9
        ? cleanId.substring(cleanId.length - 9)
        : cleanId.padRight(9, '<');
    final docCheck = calculateIcaoCheckDigit(docNum);

    final compositeStr = '$docNum$docCheck$dobCode$dobCheck$expCode$expCheck<<<<<<<<<<<';
    final compositeCheck = calculateIcaoCheckDigit(compositeStr);

    return ('$dobCode$dobCheck$sexChar$expCode${expCheck}VNM<<<<<<<<<<<$compositeCheck')
        .padRight(30, '<')
        .substring(0, 30);
  }

  String _removeDiacritics(String str) {
    const withDia =
        'ÀÁÂÃÈÉÊÌÍÒÓÔÕÙÚÝàáâãèéêìíòóôõùúýĂăĐđĨĩŨũƠơƯưẠạẢảẤấẦầẨẩẪẫẬậẮắẰằẲẳẴẵẶặẸẹẺẻẼẽẾếỀềỂểỄễỆệỈỉỊịỌọỎỏỐốỒồỔổỖỗỘộỚớỜờỞởỠỡỢợỤụỦủỨứỪừỬửỮữỰựỲỳỴỵỶỷỸỹ';
    const withoutDia =
        'AAAAEEEIIOOOOUUYaaaaeeeiioooouuyAaDdIiUuOoUuAaAaAaAaAaAaAaAaAaAaAaAaEeEeEeEeEeEeEeEeIiIiOoOoOoOoOoOoOoOoOoOoOoOoUuUuUuUuUuUuUuYyYyYyYy';
    var result = str;
    for (int i = 0; i < withDia.length; i++) {
      result = result.replaceAll(withDia[i], withoutDia[i]);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    _loadKycAndProfile();
  }

  Future<void> _loadKycAndProfile() async {
    const storage = AppSecureStorage.instance;
    try {
      // 1. Đọc song song dữ liệu đã xác thực từ Chip NFC / OCR trong Local Secure Storage trước
      final local = await AppSecureStorage.safeReadMany(storage, const [
        AppConstants.keyUserId,
        AppConstants.keyChipOwnerUserId,
        AppConstants.keyFullName,
        AppConstants.keyCitizenId,
        AppConstants.keyOldIdNumber,
        AppConstants.keyDateOfBirth,
        AppConstants.keyGender,
        AppConstants.keyNationality,
        AppConstants.keyEthnicity,
        AppConstants.keyReligion,
        AppConstants.keyPlaceOfOrigin,
        AppConstants.keyPlaceOfResidence,
        AppConstants.keyPersonalIdentification,
        AppConstants.keyExpiryDate,
        AppConstants.keyIssueDate,
        AppConstants.keyIssuingAuthority,
        AppConstants.keyAddress,
        AppConstants.keyFatherName,
        AppConstants.keyMotherName,
        AppConstants.keySpouseName,
        AppConstants.keyMrzRawLines,
        AppConstants.keyChipReadAt,
        AppConstants.keyChipAuthMethod,
        AppConstants.keyDataGroupsRead,
        AppConstants.keyChipPhotoBase64,
      ]);
      final currentUserId = local[AppConstants.keyUserId]?.trim() ?? '';
      final savedChipOwner = local[AppConstants.keyChipOwnerUserId]?.trim() ?? '';
      final isDifferentChipOwner = currentUserId.isNotEmpty &&
          savedChipOwner.isNotEmpty &&
          savedChipOwner != currentUserId;

      final savedName = isDifferentChipOwner ? null : local[AppConstants.keyFullName];
      final savedCitizenId = isDifferentChipOwner ? null : local[AppConstants.keyCitizenId];
      final savedOldId = isDifferentChipOwner ? null : local[AppConstants.keyOldIdNumber];
      final savedDob = isDifferentChipOwner ? null : local[AppConstants.keyDateOfBirth];
      final savedGender = isDifferentChipOwner ? null : local[AppConstants.keyGender];
      final savedNationality = isDifferentChipOwner ? null : local[AppConstants.keyNationality];
      final savedEthnicity = isDifferentChipOwner ? null : local[AppConstants.keyEthnicity];
      final savedReligion = isDifferentChipOwner ? null : local[AppConstants.keyReligion];
      final savedOrigin = isDifferentChipOwner ? null : local[AppConstants.keyPlaceOfOrigin];
      final savedResidence = isDifferentChipOwner ? null : local[AppConstants.keyPlaceOfResidence];
      final savedPersonalId = isDifferentChipOwner ? null : local[AppConstants.keyPersonalIdentification];
      final savedExpiry = isDifferentChipOwner ? null : local[AppConstants.keyExpiryDate];
      final savedIssueDate = isDifferentChipOwner ? null : local[AppConstants.keyIssueDate];
      final savedAuthority = isDifferentChipOwner ? null : local[AppConstants.keyIssuingAuthority];
      final savedAddress = isDifferentChipOwner ? null : local[AppConstants.keyAddress];
      final savedFather = isDifferentChipOwner ? null : local[AppConstants.keyFatherName];
      final savedMother = isDifferentChipOwner ? null : local[AppConstants.keyMotherName];
      final savedSpouse = isDifferentChipOwner ? null : local[AppConstants.keySpouseName];
      final savedMrzJson = isDifferentChipOwner ? null : local[AppConstants.keyMrzRawLines];
      final savedChipReadAt = isDifferentChipOwner ? null : local[AppConstants.keyChipReadAt];
      final savedChipAuthMethod = isDifferentChipOwner ? null : local[AppConstants.keyChipAuthMethod];
      final savedDgs = isDifferentChipOwner ? null : local[AppConstants.keyDataGroupsRead];
      final savedPhotoB64 = isDifferentChipOwner ? null : local[AppConstants.keyChipPhotoBase64];

      Uint8List? localPhoto;
      if (savedPhotoB64 != null && savedPhotoB64.isNotEmpty) {
        final decoded = await BackgroundDecoder.decodeBase64(savedPhotoB64);
        localPhoto = decoded?.bytes;
      }

      var localMrzLines = const <String>[];
      if (savedMrzJson != null && savedMrzJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(savedMrzJson);
          if (decoded is List) {
            localMrzLines = decoded.map((e) => e.toString()).toList(growable: false);
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          if (savedName != null && savedName.isNotEmpty) _fullName = savedName;
          if (savedCitizenId != null && savedCitizenId.isNotEmpty) _idNumber = savedCitizenId;
          if (savedOldId != null && savedOldId.isNotEmpty) _oldIdNumber = savedOldId;
          if (savedDob != null && savedDob.isNotEmpty) _dob = savedDob;
          if (savedGender != null && savedGender.isNotEmpty) _gender = savedGender;
          if (savedNationality != null && savedNationality.isNotEmpty) _nationality = savedNationality;
          if (savedEthnicity != null && savedEthnicity.isNotEmpty) _ethnicity = savedEthnicity;
          if (savedReligion != null && savedReligion.isNotEmpty) _religion = savedReligion;
          if (savedOrigin != null && savedOrigin.isNotEmpty) {
            _placeOfOrigin = savedOrigin;
          }
          if (savedResidence != null && savedResidence.isNotEmpty) {
            _placeOfResidence = savedResidence;
          } else if (savedAddress != null && savedAddress.isNotEmpty && savedAddress != 'Việt Nam') {
            _placeOfResidence = savedAddress;
          }
          if (savedPersonalId != null && savedPersonalId.isNotEmpty) {
            _personalIdentification = savedPersonalId;
          }
          if (savedExpiry != null && savedExpiry.isNotEmpty) _expiryDate = savedExpiry;
          if (savedIssueDate != null && savedIssueDate.isNotEmpty) _issueDate = savedIssueDate;
          if (savedAuthority != null && savedAuthority.isNotEmpty) _issuingAuthority = savedAuthority;
          if (savedFather != null && savedFather.isNotEmpty) _fatherName = savedFather;
          if (savedMother != null && savedMother.isNotEmpty) _motherName = savedMother;
          if (savedSpouse != null && savedSpouse.isNotEmpty) _spouseName = savedSpouse;
          if (localMrzLines.isNotEmpty) _mrzRawLines = localMrzLines;
          if (savedChipReadAt != null && savedChipReadAt.isNotEmpty) _chipReadAt = savedChipReadAt;
          if (savedDgs != null && savedDgs.isNotEmpty) _dataGroupsRead = savedDgs;
          if (localPhoto != null) _chipPhotoBytes = localPhoto;
          if (_fullName.isNotEmpty || _idNumber.isNotEmpty || _chipPhotoBytes != null) {
            _loading = false;
          }
        });
      }

      // 2. Tải thông tin từ Backend Identity Service
      final profileDs = ProfileRemoteDataSource();
      final results = await Future.wait([
        profileDs
            .getKycStatus(includeChipPhoto: _chipPhotoBytes == null)
            .catchError((_) => <String, dynamic>{}),
        profileDs.getMe().catchError((_) => <String, dynamic>{}),
      ]);

      var kycData = (results[0] is Map)
          ? Map<String, dynamic>.from(results[0] as Map)
          : null;
      final meData = (results[1] is Map)
          ? Map<String, dynamic>.from(results[1] as Map)
          : null;

      // Tự động đồng bộ ngược (auto-backfill) dữ liệu chip NFC đã lưu cục bộ trên máy lên server
      // nếu server vẫn đang ở trạng thái NOT_SUBMITTED / thiếu số CCCD hoặc ảnh chip (vd: khách đã đọc NFC trước đó nhưng chưa hoàn tất Bước 3).
      final serverStatus = (kycData?['verificationStatus'] as String? ?? '').toUpperCase();
      final serverDocNum = (kycData?['documentNumber'] as String? ?? '').trim();
      final serverProfileDoc = (meData?['identityCardNumber'] as String? ?? '').trim();
      final hasLocalChipData =
          (savedCitizenId != null && savedCitizenId.trim().isNotEmpty) ||
              (savedPhotoB64 != null && savedPhotoB64.trim().isNotEmpty);
      final meFullNameNorm = (meData?['fullName'] as String? ?? '')
          .trim()
          .toUpperCase()
          .replaceAll(RegExp(r'\s+'), ' ');
      final localNameNorm = (savedName ?? '')
          .trim()
          .toUpperCase()
          .replaceAll(RegExp(r'\s+'), ' ');
      final ownerConfirmed = !isDifferentChipOwner &&
          (savedChipOwner.isNotEmpty ||
              (meFullNameNorm.isNotEmpty &&
                  localNameNorm.isNotEmpty &&
                  meFullNameNorm == localNameNorm));
      final needsServerBackfill = hasLocalChipData &&
          ownerConfirmed &&
          (serverStatus.isEmpty ||
              serverStatus == 'NOT_SUBMITTED' ||
              (serverDocNum.isEmpty && serverProfileDoc.isEmpty));

      if (needsServerBackfill) {
        try {
          final backfillNfc = <String, dynamic>{
            'source': 'NFC_CHIP',
            if (savedCitizenId != null && savedCitizenId.isNotEmpty)
              'documentNumber': savedCitizenId,
            if (savedName != null && savedName.isNotEmpty) 'fullName': savedName,
            if (savedDob != null && savedDob.isNotEmpty) 'dateOfBirth': savedDob,
            if (savedGender != null && savedGender.isNotEmpty) 'gender': savedGender,
            if (savedExpiry != null && savedExpiry.isNotEmpty) 'expiryDate': savedExpiry,
            if (savedIssueDate != null && savedIssueDate.isNotEmpty)
              'issueDate': savedIssueDate,
            if (savedOrigin != null && savedOrigin.isNotEmpty)
              'placeOfOrigin': savedOrigin,
            if (savedResidence != null && savedResidence.isNotEmpty)
              'placeOfResidence': savedResidence
            else if (savedAddress != null &&
                savedAddress.isNotEmpty &&
                savedAddress != 'Việt Nam')
              'placeOfResidence': savedAddress,
            if (savedPersonalId != null && savedPersonalId.isNotEmpty)
              'personalIdentification': savedPersonalId,
            if (savedAuthority != null && savedAuthority.isNotEmpty)
              'issuingAuthority': savedAuthority,
            if (savedOldId != null && savedOldId.isNotEmpty)
              'oldDocumentNumber': savedOldId,
            if (savedNationality != null && savedNationality.isNotEmpty)
              'nationality': savedNationality,
            if (savedEthnicity != null && savedEthnicity.isNotEmpty)
              'ethnicity': savedEthnicity,
            if (savedReligion != null && savedReligion.isNotEmpty)
              'religion': savedReligion,
            if (savedFather != null && savedFather.isNotEmpty)
              'fatherName': savedFather,
            if (savedMother != null && savedMother.isNotEmpty)
              'motherName': savedMother,
            if (savedSpouse != null && savedSpouse.isNotEmpty)
              'spouseName': savedSpouse,
            if (localMrzLines.isNotEmpty) 'mrzRawLines': localMrzLines,
            if (savedChipReadAt != null && savedChipReadAt.isNotEmpty)
              'chipReadAt': savedChipReadAt,
            if (savedChipAuthMethod != null && savedChipAuthMethod.isNotEmpty)
              'chipAuthMethod': savedChipAuthMethod,
            if (savedDgs != null && savedDgs.isNotEmpty)
              'dataGroupsRead': savedDgs
                  .split(',')
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList(),
          };
          final synced = await profileDs.syncNfcChip(
            documentNumber: savedCitizenId,
            nfcData: backfillNfc,
            chipPhotoBase64: savedPhotoB64,
          );
          if (synced != null && synced.isNotEmpty) {
            kycData = synced;
            if (currentUserId.isNotEmpty && savedChipOwner.isEmpty) {
              await AppSecureStorage.safeWrite(
                storage,
                key: AppConstants.keyChipOwnerUserId,
                value: currentUserId,
              );
            }
          }
        } catch (_) {
          // Không chặn màn hình nếu mất mạng tạm thời
        }
      }

      final ocrData = (kycData?['ocrExtractedData'] is Map)
          ? Map<String, dynamic>.from(kycData!['ocrExtractedData'] as Map)
          : null;
      final serverPhotoB64 = kycData?['chipPhotoBase64'] as String?;
      Uint8List? serverPhoto;
      if (_chipPhotoBytes == null &&
          serverPhotoB64 != null &&
          serverPhotoB64.isNotEmpty) {
        final decoded = await BackgroundDecoder.decodeBase64(serverPhotoB64);
        if (decoded != null) {
          serverPhoto = decoded.bytes;
          await AppSecureStorage.safeWrite(
            storage,
            key: AppConstants.keyChipPhotoBase64,
            value: decoded.cleanB64,
          );
        }
      }

      if (mounted) {
        setState(() {
          _kyc = (kycData != null && kycData.isNotEmpty) ? kycData : null;
          if (serverPhoto != null && _chipPhotoBytes == null) {
            _chipPhotoBytes = serverPhoto;
          }
          final name = ocrData?['fullName'] as String? ??
              meData?['fullName'] as String? ??
              meData?['name'] as String? ??
              (kycData?['fullName'] as String? ?? '');
          if (name.isNotEmpty && _fullName.isEmpty) _fullName = name;

          final cccd = ocrData?['documentNumber'] as String? ??
              meData?['identityCardNumber'] as String? ??
              meData?['documentNumber'] as String? ??
              meData?['idNumber'] as String? ??
              meData?['citizenId'] as String? ??
              (kycData?['documentNumber'] as String? ??
                  kycData?['identityCardNumber'] as String? ??
                  kycData?['idNumber'] as String? ??
                  '');
          if (cccd.length == 12 || (_idNumber.isEmpty && cccd.isNotEmpty)) {
            _idNumber = cccd;
          }

          final rawDob = ocrData?['dateOfBirth'] as String? ??
              meData?['dateOfBirth'] as String? ??
              meData?['dob'] as String? ??
              (kycData?['dateOfBirth'] as String? ?? '');
          if (rawDob.isNotEmpty && _dob.isEmpty) {
            _dob = _formatIsoOrDate(rawDob);
          }

          final g = ocrData?['gender'] as String? ??
              meData?['gender'] as String? ??
              (kycData?['gender'] as String? ?? '');
          if (g.isNotEmpty && _gender.isEmpty) _gender = g;

          final addr = ocrData?['placeOfResidence'] as String? ??
              meData?['address'] as String? ??
              (kycData?['address'] as String? ?? '');
          if (addr.isNotEmpty && addr != 'Việt Nam' && _placeOfResidence.isEmpty) {
            _placeOfResidence = addr;
          }

          final rawIssueDate = ocrData?['issueDate'] as String? ??
              meData?['identityCardIssuedDate'] as String? ??
              meData?['issuedDate'] as String? ??
              (kycData?['issuedDate'] as String? ?? '');
          if (rawIssueDate.isNotEmpty && _issueDate.isEmpty) {
            _issueDate = _formatIsoOrDate(rawIssueDate);
          }

          final issuedPlace = ocrData?['issuingAuthority'] as String? ??
              meData?['identityCardIssuedPlace'] as String? ??
              kycData?['issuedPlace'] as String? ??
              '';
          if (issuedPlace.isNotEmpty && _issuingAuthority.isEmpty) {
            _issuingAuthority = issuedPlace;
          }

          if (ocrData != null) {
            final oldId = ocrData['oldDocumentNumber'] as String? ?? '';
            if (oldId.isNotEmpty && _oldIdNumber.isEmpty) _oldIdNumber = oldId;
            final nat = ocrData['nationality'] as String? ?? '';
            if (nat.isNotEmpty && _nationality.isEmpty) _nationality = nat;
            final eth = ocrData['ethnicity'] as String? ?? '';
            if (eth.isNotEmpty && _ethnicity.isEmpty) _ethnicity = eth;
            final rel = ocrData['religion'] as String? ?? '';
            if (rel.isNotEmpty && _religion.isEmpty) _religion = rel;
            final orig = ocrData['placeOfOrigin'] as String? ?? '';
            if (orig.isNotEmpty && _placeOfOrigin.isEmpty) _placeOfOrigin = orig;
            final pid = ocrData['personalIdentification'] as String? ?? '';
            if (pid.isNotEmpty && _personalIdentification.isEmpty) {
              _personalIdentification = pid;
            }
            final exp = ocrData['expiryDate'] as String? ?? '';
            if (exp.isNotEmpty && _expiryDate.isEmpty) {
              _expiryDate = _formatIsoOrDate(exp);
            }
            final father = ocrData['fatherName'] as String? ?? '';
            if (father.isNotEmpty && _fatherName.isEmpty) _fatherName = father;
            final mother = ocrData['motherName'] as String? ?? '';
            if (mother.isNotEmpty && _motherName.isEmpty) _motherName = mother;
            final spouse = ocrData['spouseName'] as String? ?? '';
            if (spouse.isNotEmpty && _spouseName.isEmpty) _spouseName = spouse;
            final readAt = ocrData['chipReadAt'] as String? ?? '';
            if (readAt.isNotEmpty && _chipReadAt.isEmpty) _chipReadAt = readAt;
            final rawMrz = ocrData['mrzRawLines'];
            if (rawMrz is List && _mrzRawLines.isEmpty) {
              _mrzRawLines = rawMrz.map((e) => e.toString()).toList(growable: false);
            }
            final dgs = ocrData['dataGroupsRead'];
            if (dgs is List && _dataGroupsRead.isEmpty) {
              _dataGroupsRead = dgs.map((e) => e.toString()).join(', ');
            }
          }

          final rawCreated = kycData?['verifiedAt'] as String? ??
              kycData?['createdAt'] as String? ??
              meData?['createdAt'] as String? ??
              '';
          if (rawCreated.isNotEmpty) {
            _createdAt = _formatIsoDateTime(rawCreated);
          }

          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = extractErrorMessage(error);
          _loading = false;
        });
      }
    }
  }

  String _formatIsoOrDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.contains('-')) {
      final parts = trimmed.split('T')[0].split('-');
      if (parts.length == 3 && parts[0].length == 4) {
        return '${parts[2].padLeft(2, '0')}/${parts[1].padLeft(2, '0')}/${parts[0]}';
      }
    }
    return trimmed;
  }

  String _formatIsoDateTime(String raw) {
    final dt = DateTime.tryParse(raw.trim());
    if (dt != null) {
      final local = dt.toLocal();
      return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year} '
          '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    return _formatIsoOrDate(raw);
  }

  String get _verificationStatusLabel {
    final raw = (_kyc?['verificationStatus'] as String? ??
            _kyc?['status'] as String? ??
            '')
        .toUpperCase();
    if (raw == 'APPROVED' || raw == 'VERIFIED') return 'ĐÃ XÁC THỰC';
    if (raw == 'PENDING' || raw == 'MANUAL_REVIEW') return 'CHỜ DUYỆT';
    if (raw == 'REJECTED') return 'BỊ TỪ CHỐI';
    if (raw == 'CHIP_CAPTURED' || (_chipPhotoBytes != null && _idNumber.isNotEmpty)) {
      return 'CHỜ XÁC THỰC MẶT';
    }
    return 'CHƯA XÁC THỰC';
  }

  final GlobalKey _cccdCardKey = GlobalKey();
  final GlobalKey _detailsCardKey = GlobalKey();

  void _scrollToSection(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return;
    Scrollable.ensureVisible(
      targetContext,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      alignment: 0.08,
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusLabel = _verificationStatusLabel;
    final createdDisplay = _chipReadAt.isNotEmpty
        ? _chipReadAt
        : (_createdAt.isNotEmpty ? _createdAt : '—');
    final verified = statusLabel == 'ĐÃ XÁC THỰC';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ProfileScaffoldAppBar(
        title: 'Giấy tờ tùy thân',
        actions: [
          IconButton(
            tooltip: 'Lịch sử xác thực',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(LucideIcons.clock,
                size: 20, color: SenThemeTokens.of(context).pageTextPrimary),
            onPressed: () {
              HapticFeedback.selectionClick();
              final info = createdDisplay == '—'
                  ? 'Chưa có mốc thời gian đọc chip NFC hoặc đối soát KYC.'
                  : 'Thời điểm đọc/tạo hồ sơ gần nhất: $createdDisplay ($statusLabel)';
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(info)),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const SenDetailPageSkeleton(
                showAvatarHeader: false,
                sectionCount: 3,
              )
            : _error != null
                ? Center(
                    child: Text(_error!,
                        style: const TextStyle(color: AppColors.errorText)))
                : CustomScrollView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          6,
                          16,
                          110 + MediaQuery.paddingOf(context).bottom,
                        ),
                        sliver: SliverList.list(
                          children: [
                            _buildHeroIdentityCard(
                              statusLabel: statusLabel,
                              verified: verified,
                            ),
                            const SizedBox(height: 14),
                            ProfileActionMenuCard(
                              items: [
                                ProfileActionMenuItem(
                                  icon: LucideIcons.nfc,
                                  title: 'Quét lại chip NFC & Khuôn mặt',
                                  trailingText: verified
                                      ? 'C06 OK'
                                      : (statusLabel == 'CHỜ XÁC THỰC MẶT'
                                          ? 'Xác thực mặt'
                                          : 'Quét ngay'),
                                  trailingColor: verified
                                      ? (SenThemeTokens.of(context).isDark
                                          ? const Color(0xFF34D399)
                                          : AppColors.successTextLight)
                                      : (SenThemeTokens.of(context).isDark
                                          ? const Color(0xFFFBBF24)
                                          : AppColors.warningTextLight),
                                  onTap: () => context.push('/profile/ekyc'),
                                ),
                                ProfileActionMenuItem(
                                  icon: LucideIcons.creditCard,
                                  title: 'Xem bản mô phỏng CCCD gắn chip',
                                  trailingText:
                                      _showBackSide ? 'Mặt sau' : 'Mặt trước',
                                  onTap: () => _scrollToSection(_cccdCardKey),
                                ),
                                ProfileActionMenuItem(
                                  icon: LucideIcons.fileText,
                                  title: 'Thông tin nhân thân chi tiết',
                                  onTap: () => _scrollToSection(_detailsCardKey),
                                ),
                                ProfileActionMenuItem(
                                  icon: LucideIcons.scanFace,
                                  title: 'Mức định danh & Hạn mức giao dịch',
                                  onTap: () =>
                                      context.push('/profile/kyc-level'),
                                ),
                                ProfileActionMenuItem(
                                  icon: LucideIcons.filePenLine,
                                  title: 'Chữ ký số & Smart OTP',
                                  onTap: () =>
                                      context.push('/profile/digital-signature'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 20),

                            // Interactive CCCD Card View (Front / Back toggle)
                            Container(
                              key: _cccdCardKey,
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.only(left: 4),
                                      child: Text(
                                        'BẢN MÔ PHỎNG CCCD GẮN CHIP',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.8,
                                          color: SenThemeTokens.of(context)
                                              .pageTextSecondary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: SenThemeTokens.of(context)
                                          .brandPrimaryText,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                          () => _showBackSide = !_showBackSide);
                                    },
                                    icon: const Icon(
                                        LucideIcons.refreshCw,
                                        size: 15),
                                    label: Text(_showBackSide
                                        ? 'Xem mặt trước'
                                        : 'Xem mặt sau'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            _showBackSide
                                ? _buildCccdBackCard()
                                : _buildCccdFrontCard(),
                            const SizedBox(height: 20),

                            // Detailed Document Fields Card
                            Container(
                              key: _detailsCardKey,
                              child: ProfileSurfaceCard(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            'Thông Tin Định Danh Điện Tử',
                                            style: AppTypography.titleMedium(
                                              color: SenThemeTokens.of(context)
                                                  .brandPrimaryText,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: verified
                                                ? AppColors.successBg
                                                : AppColors.warningBg,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: verified
                                                  ? AppColors.successBorder
                                                  : AppColors.warningBorder,
                                            ),
                                          ),
                                          child: Text(
                                            statusLabel,
                                            style: TextStyle(
                                              color: verified
                                                  ? AppColors.successTextLight
                                                  : AppColors.warningTextLight,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Divider(
                                        height: 22,
                                        color: SenThemeTokens.of(context)
                                            .subtleDivider),
                                    _buildDetailRow(
                                        'Số Căn cước công dân',
                                        _idNumber.isNotEmpty
                                            ? _idNumber
                                            : 'Chưa cập nhật',
                                        isHighlight: true,
                                        tabular: true),
                                    if (_oldIdNumber.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Số CMND cũ', _oldIdNumber,
                                          tabular: true),
                                    ],
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Họ và tên khai sinh',
                                        _fullName.isNotEmpty
                                            ? _fullName.toUpperCase()
                                            : 'Chưa cập nhật',
                                        isBold: true),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Ngày, tháng, năm sinh',
                                        _dob.isNotEmpty ? _dob : '—',
                                        tabular: true),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Giới tính',
                                        _gender.isNotEmpty ? _gender : '—'),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Quốc tịch',
                                        _nationality.isNotEmpty
                                            ? _nationality
                                            : 'Việt Nam'),
                                    if (_ethnicity.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Dân tộc', _ethnicity),
                                    ],
                                    if (_religion.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Tôn giáo', _religion),
                                    ],
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Quê quán',
                                        _placeOfOrigin.isNotEmpty
                                            ? _placeOfOrigin
                                            : 'Chưa cập nhật (quét NFC/mặt trước)'),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Nơi thường trú',
                                        _placeOfResidence.isNotEmpty
                                            ? _placeOfResidence
                                            : '—'),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Ngày cấp',
                                        _issueDate.isNotEmpty
                                            ? _issueDate
                                            : 'Chưa cập nhật (quét NFC/mặt sau)',
                                        tabular: true),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Có giá trị đến',
                                        _expiryDate.isNotEmpty
                                            ? _expiryDate
                                            : '—',
                                        tabular: true),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Nơi cấp',
                                        _issuingAuthority.isNotEmpty
                                            ? _issuingAuthority
                                            : 'Cục Cảnh sát QLHC về TTXH (C06 - BCA)'),
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Đặc điểm nhận dạng',
                                        _personalIdentification.isNotEmpty
                                            ? _personalIdentification
                                            : 'Chưa có (quét NFC/mặt sau)'),
                                    if (_fatherName.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Họ tên cha', _fatherName),
                                    ],
                                    if (_motherName.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Họ tên mẹ', _motherName),
                                    ],
                                    if (_spouseName.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow(
                                          'Họ tên vợ/chồng', _spouseName),
                                    ],
                                    const SizedBox(height: 10),
                                    _buildDetailRow(
                                        'Ngày tạo / đọc chip',
                                        createdDisplay,
                                        tabular: true),
                                    if (_dataGroupsRead.isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _buildDetailRow('Nhóm dữ liệu chip',
                                          _dataGroupsRead),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildHeroIdentityCard({
    required String statusLabel,
    required bool verified,
  }) {
    final tokens = SenThemeTokens.of(context);
    final nameDisplay = _fullName.isNotEmpty
        ? _fullName.toUpperCase()
        : 'CHỦ TÀI KHOẢN SEN HỒNG';
    final idDisplay = _idNumber.isNotEmpty ? _idNumber : 'Chưa cập nhật CCCD';

    return ProfileHeroOverlapCard(
      badgeSize: 88,
      topBadge: _chipPhotoBytes != null
          ? SizedBox(
              width: 92,
              height: 88,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: tokens.isDark
                          ? tokens.cardElevatedSurface
                          : Colors.white,
                      border: Border.all(
                        color: tokens.isDark
                            ? tokens.cardElevatedSurface
                            : Colors.white,
                        width: 3.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.memory(
                        _chipPhotoBytes!,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 0,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: tokens.isDark
                            ? tokens.cardElevatedSurface
                            : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: tokens.isDark
                              ? tokens.cardBorder
                              : Colors.black.withValues(alpha: 0.08),
                          width: 0.8,
                        ),
                      ),
                      child: Icon(
                        verified
                            ? LucideIcons.badgeCheck
                            : LucideIcons.shieldAlert,
                        size: 16,
                        color: verified
                            ? (tokens.isDark
                                ? const Color(0xFF34D399)
                                : AppColors.successTextLight)
                            : (tokens.isDark
                                ? const Color(0xFFFBBF24)
                                : AppColors.warningTextLight),
                      ),
                    ),
                  ),
                ],
              ),
            )
          : ProfileHeroEmblemBadge(
              icon: LucideIcons.idCard,
              size: 88,
              trailingBadge: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: tokens.isDark
                      ? tokens.cardElevatedSurface
                      : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: tokens.isDark
                        ? tokens.cardBorder
                        : Colors.black.withValues(alpha: 0.08),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  verified ? LucideIcons.badgeCheck : LucideIcons.shieldAlert,
                  size: 16,
                  color: verified
                      ? (tokens.isDark
                          ? const Color(0xFF34D399)
                          : AppColors.successTextLight)
                      : (tokens.isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningTextLight),
                ),
              ),
            ),
      child: Column(
        children: [
          Text(
            nameDisplay,
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge(color: tokens.pageTextPrimary)
                .copyWith(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Số CCCD: ',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.pageTextSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Flexible(
                child: Text(
                  idDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: tokens.brandPrimaryText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: verified
                      ? LucideIcons.shieldCheck
                      : LucideIcons.shieldAlert,
                  iconColor: verified
                      ? (tokens.isDark
                          ? const Color(0xFF34D399)
                          : AppColors.successTextLight)
                      : (tokens.isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningTextLight),
                  title: verified ? 'Đã đối soát C06' : 'Chưa đọc chip NFC',
                  onTap: () => _scrollToSection(_detailsCardKey),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: LucideIcons.calendar,
                  iconColor: tokens.brandPrimaryText,
                  title: 'Hiệu lực đến',
                  subtitle:
                      _expiryDate.isNotEmpty ? _expiryDate : 'Vô thời hạn',
                  onTap: () => _scrollToSection(_cccdCardKey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProfileHighlightActionBox(
            label: 'ĐỐI SOÁT CHIP NFC & QĐ 2345',
            value: statusLabel,
            linkText: _showBackSide ? 'Xem mặt trước' : 'Xem mặt sau',
            onLinkTap: () {
              setState(() => _showBackSide = !_showBackSide);
              _scrollToSection(_cccdCardKey);
            },
            ctaLabel: 'Quét NFC',
            onCtaTap: _scanChipDirectly,
          ),
        ],
      ),
    );
  }

  Widget _buildCccdFrontCard() {
    final tokens = SenThemeTokens.of(context);
    final cardAccent = Color.lerp(tokens.accentGlow, Colors.white, 0.45)!;
    final originPreview = _placeOfOrigin.isNotEmpty
        ? _placeOfOrigin
        : (_placeOfResidence.isNotEmpty ? _placeOfResidence : 'Chưa cập nhật');
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 224),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [tokens.brandPrimaryDark, tokens.brandPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
            color: Colors.white.withValues(alpha: 0.14), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: 10,
            bottom: 10,
            child: Icon(
              CupertinoIcons.lock_circle_fill,
              size: 110,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    const Text(
                      'CỘNG HÒA XÃ HỘI CHỦ NGHĨA VIỆT NAM',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5),
                    ),
                    const Text(
                      'Độc lập - Tự do - Hạnh phúc',
                      style: TextStyle(color: Colors.white70, fontSize: 9.5),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'CĂN CƯỚC CÔNG DÂN / IDENTITY CARD',
                      style: TextStyle(
                          color: cardAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    GestureDetector(
                      onTap: () => _scanChipDirectly(),
                      child: Container(
                        width: 78,
                        height: 110,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _chipPhotoBytes != null
                                ? AppColors.emeraldGreen.withValues(alpha: 0.6)
                                : Colors.white38,
                            width: 0.8,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Stack(
                            fit: StackFit.expand,
                            alignment: Alignment.center,
                            children: [
                              if (_chipPhotoBytes != null)
                                Image.memory(
                                  _chipPhotoBytes!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 240,
                                  errorBuilder: (_, __, ___) =>
                                      _buildDefaultPhotoPlaceholder(),
                                )
                              else
                                _buildDefaultPhotoPlaceholder(),
                              Positioned(
                                bottom: 4,
                                right: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: _chipPhotoBytes != null
                                        ? AppColors.emeraldGreen
                                        : Colors.black54,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _chipPhotoBytes != null ? 'DG2' : 'NFC',
                                    style: const TextStyle(
                                      fontSize: 7.5,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 26,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: cardAccent,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.3),
                                    width: 0.5,
                                  ),
                                ),
                                child: Icon(
                                    CupertinoIcons.radiowaves_right,
                                    size: 13,
                                    color: tokens.brandPrimaryDark),
                              ),
                              const SizedBox(width: 6),
                              const Icon(CupertinoIcons.wifi,
                                  color: Colors.white70, size: 14),
                              const Spacer(),
                              Text(
                                _chipPhotoBytes != null
                                    ? 'CHIP DG2 + DG13'
                                    : 'C06 CHIP',
                                style: TextStyle(
                                  fontSize: 8.5,
                                  color: cardAccent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                              'Số / No.: ${_idNumber.isNotEmpty ? _idNumber : "Chưa xác thực"}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                  fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ])),
                          const SizedBox(height: 2),
                          Text(
                              'Họ và tên: ${_fullName.isNotEmpty ? _fullName.toUpperCase() : "CHƯA CẬP NHẬT"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                              'Ngày sinh: ${_dob.isNotEmpty ? _dob : "—"}  •  ${_gender.isNotEmpty ? _gender : "—"}',
                              style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 9.5,
                                  fontFeatures: [
                                    FontFeature.tabularFigures()
                                  ])),
                          const SizedBox(height: 2),
                          Text(
                              'Quốc tịch: ${_nationality.isNotEmpty ? _nationality : "Việt Nam"}',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 9.5)),
                          const SizedBox(height: 2),
                          Text('Quê quán: $originPreview',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 9.5)),
                          const SizedBox(height: 2),
                          Text(
                              'Có giá trị đến: ${_expiryDate.isNotEmpty ? _expiryDate : "—"}',
                              style: TextStyle(
                                  color: cardAccent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ])),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _scanChipDirectly() async {
    final cleanId = _idNumber.replaceAll(RegExp(r'\D'), '');
    final docNum = cleanId.isNotEmpty ? cleanId : null;
    String? dobCode;
    if (_dob.contains('/')) {
      final p = _dob.split('/');
      if (p.length == 3) {
        dobCode =
            '${p[2].substring(p[2].length - 2)}${p[1].padLeft(2, '0')}${p[0].padLeft(2, '0')}';
      }
    }
    String? expCode;
    if (_expiryDate.contains('/')) {
      final p = _expiryDate.split('/');
      if (p.length == 3) {
        expCode =
            '${p[2].substring(p[2].length - 2)}${p[1].padLeft(2, '0')}${p[0].padLeft(2, '0')}';
      }
    }

    final result = await context.push('/profile/nfc-reader', extra: {
      if (docNum != null) 'documentNumber': docNum,
      if (dobCode != null) 'dateOfBirth': dobCode,
      if (expCode != null) 'expiryDate': expCode,
      if (_issueDate.isNotEmpty) 'issueDate': _issueDate,
      if (_placeOfOrigin.isNotEmpty) 'placeOfOrigin': _placeOfOrigin,
      if (_placeOfResidence.isNotEmpty) 'placeOfResidence': _placeOfResidence,
      if (_personalIdentification.isNotEmpty)
        'personalIdentification': _personalIdentification,
      'autoStart': docNum != null && dobCode != null && expCode != null,
    });
    if (result is CccdChipData) {
      if (mounted) {
        setState(() {
          if (result.facePhotoBytes != null) {
            _chipPhotoBytes = result.facePhotoBytes;
          }
          if (result.displayDocumentNumber.isNotEmpty) {
            _idNumber = result.displayDocumentNumber;
          }
          if (result.fullName.isNotEmpty) _fullName = result.fullName;
          if (result.dateOfBirth.isNotEmpty) _dob = result.dateOfBirth;
          if (result.gender.isNotEmpty) _gender = result.gender;
          if (result.expiryDate.isNotEmpty) _expiryDate = result.expiryDate;
          if (result.issueDate != null && result.issueDate!.isNotEmpty) {
            _issueDate = result.issueDate!;
          }
          if (result.placeOfOrigin != null && result.placeOfOrigin!.isNotEmpty) {
            _placeOfOrigin = result.placeOfOrigin!;
          }
          if (result.placeOfResidence != null &&
              result.placeOfResidence!.isNotEmpty) {
            _placeOfResidence = result.placeOfResidence!;
          }
          if (result.personalIdentification != null &&
              result.personalIdentification!.isNotEmpty) {
            _personalIdentification = result.personalIdentification!;
          }
          if (result.issuingAuthority != null &&
              result.issuingAuthority!.isNotEmpty) {
            _issuingAuthority = result.issuingAuthority!;
          }
          if (result.mrzRawLines.isNotEmpty) {
            _mrzRawLines = result.mrzRawLines;
          }
          if (result.readAt != null && result.readAt!.isNotEmpty) {
            _chipReadAt = result.readAt!;
          }
        });
      }
      await _loadKycAndProfile();
    }
  }

  Widget _buildDefaultPhotoPlaceholder() {
    final cardAccent =
        Color.lerp(SenThemeTokens.of(context).accentGlow, Colors.white, 0.45)!;
    return Container(
      color: Colors.black.withValues(alpha: 0.25),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(CupertinoIcons.person_crop_square,
              size: 32, color: Colors.white70),
          const SizedBox(height: 3),
          Text(
            'CHẠM ĐỌC NFC',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 7.5,
              color: cardAccent,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCccdBackCard() {
    final line1 =
        _mrzRawLines.isNotEmpty ? _mrzRawLines[0] : _mrzId;
    final line2 =
        _mrzRawLines.length > 1 ? _mrzRawLines[1] : _mrzDobCode;
    final line3 =
        _mrzRawLines.length > 2 ? _mrzRawLines[2] : _mrzName;
    final personalDesc = _personalIdentification.isNotEmpty
        ? _personalIdentification
        : 'Chưa đọc được từ chip / OCR mặt sau';
    final authority = _issuingAuthority.isNotEmpty
        ? _issuingAuthority
        : 'CỤC TRƯỞNG C06 BỘ CÔNG AN';

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 224),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [AppColors.textPrimaryLight, AppColors.cardDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
            color: Colors.white.withValues(alpha: 0.14), width: 0.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text('Đặc điểm nhân dạng / Personal identification:',
                    style: TextStyle(color: Colors.white70, fontSize: 9.5)),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.white24,
                    width: 0.5,
                  ),
                ),
                child: Text(
                    _mrzRawLines.isNotEmpty ? 'DG1 MRZ THẬT' : 'ICAO 9303 CHIP',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            personalDesc,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 10.5),
          ),
          const SizedBox(height: 6),
          Text(
            'Ngày cấp: ${_issueDate.isNotEmpty ? _issueDate : "Chưa cập nhật"}  •  $authority',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 9.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12, width: 0.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line1,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      letterSpacing: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
                const SizedBox(height: 2),
                Text(
                  line2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      letterSpacing: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
                const SizedBox(height: 2),
                Text(
                  line3,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'monospace',
                      fontSize: 10.5,
                      letterSpacing: 1.5,
                      fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value,
      {bool isHighlight = false, bool isBold = false, bool tabular = false}) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: TextStyle(
                  fontSize: 13,
                  height: 1.35,
                  color: tokens.pageTextSecondary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.35,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
              fontWeight:
                  isBold || isHighlight ? FontWeight.bold : FontWeight.w500,
              color: isHighlight || isBold
                  ? tokens.brandPrimaryText
                  : tokens.pageTextPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
