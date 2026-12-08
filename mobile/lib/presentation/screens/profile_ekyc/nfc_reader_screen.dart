import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, debugPrint;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import '../../widgets/app_alerts.dart';
import '../../widgets/user_avatar_widget.dart';
import '../../widgets/glass_back_button.dart';

enum NfcScanState { idle, scanning, success, error }

enum NfcAuthMode { can, bac }

enum NfcDeviceGuide { samsungAndroid, iphone, xiaomiOppo }

class NfcReaderScreen extends StatefulWidget {
  final String? initialDocumentNumber;
  final String? initialDateOfBirth;
  final String? initialExpiryDate;
  final bool autoStart;
  final FrontCccdResult? initialFrontOcr;
  final BackCccdResult? initialBackOcr;
  final String? initialIssueDate;
  final String? initialPlaceOfOrigin;
  final String? initialPlaceOfResidence;
  final String? initialPersonalIdentification;
  final bool isEkycFlow;

  const NfcReaderScreen({
    super.key,
    this.initialDocumentNumber,
    this.initialDateOfBirth,
    this.initialExpiryDate,
    this.autoStart = false,
    this.initialFrontOcr,
    this.initialBackOcr,
    this.initialIssueDate,
    this.initialPlaceOfOrigin,
    this.initialPlaceOfResidence,
    this.initialPersonalIdentification,
    this.isEkycFlow = false,
  });

  /// Chuẩn hóa ngày sinh / hạn thẻ về `YYMMDD` (ICAO 9303).
  /// Hỗ trợ cả `YYYY-MM-DD` (backend ISO), `DD/MM/YYYY`, `DDMMYYYY` và `YYMMDD`.
  static String normalizeToYYMMDD(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';

    final isoMatch =
        RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(trimmed);
    if (isoMatch != null) {
      final yy = isoMatch.group(1)!.substring(2, 4);
      final mm = isoMatch.group(2)!.padLeft(2, '0');
      final dd = isoMatch.group(3)!.padLeft(2, '0');
      return '$yy$mm$dd';
    }

    final dmySlashMatch = RegExp(r'^(\d{1,2})[\/\-\.](\d{1,2})[\/\-\.](\d{4})$')
        .firstMatch(trimmed);
    if (dmySlashMatch != null) {
      final dd = dmySlashMatch.group(1)!.padLeft(2, '0');
      final mm = dmySlashMatch.group(2)!.padLeft(2, '0');
      final yy = dmySlashMatch.group(3)!.substring(2, 4);
      return '$yy$mm$dd';
    }

    final clean = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length == 8) {
      if (RegExp(r'^(?:19|20)\d{2}(?:0[1-9]|1[0-2])(?:0[1-9]|[12]\d|3[01])$')
          .hasMatch(clean)) {
        return clean.substring(2, 8);
      }
      final dd = clean.substring(0, 2);
      final mm = clean.substring(2, 4);
      final yy = clean.substring(6, 8);
      return '$yy$mm$dd';
    }
    return clean;
  }

  @override
  State<NfcReaderScreen> createState() => _NfcReaderScreenState();
}

class _NfcReaderScreenState extends State<NfcReaderScreen>
    with SingleTickerProviderStateMixin {
  NfcScanState _state = NfcScanState.idle;
  NfcAuthMode _authMode = NfcAuthMode.can;
  NfcDeviceGuide _deviceGuide = defaultTargetPlatform == TargetPlatform.iOS
      ? NfcDeviceGuide.iphone
      : NfcDeviceGuide.samsungAndroid;
  double _scanProgress = 0.0;
  Timer? _progressTimer;
  late AnimationController _pulseController;
  final ScrollController _scrollCtrl = ScrollController();
  final GlobalKey _placementGuideKey = GlobalKey();
  String _statusMessage = '';
  bool _isNfcAvailable = true;
  bool _showManualForm = false;
  bool _isCancelling = false;
  int _scanGeneration = 0;
  int _lastTagHapticGeneration = -1;

  // 1. Chế độ CAN (Khuyên dùng): chỉ cần 6 số in ở góc dưới thẻ CCCD
  final _canCtrl = TextEditingController();

  // 2. Chế độ BAC: Số định danh (12 số) + Ngày sinh + Ngày hết hạn
  final _docNumCtrl = TextEditingController();
  final _dobCtrl = TextEditingController(); // YYMMDD hoặc DD/MM/YYYY
  final _expiryCtrl = TextEditingController(); // YYMMDD hoặc DD/MM/YYYY
  CccdChipData? _chipData;
  CccdChipData? _persistedForData;
  Future<bool>? _persistFuture;
  FrontCccdResult? _frontOcr;
  BackCccdResult? _backOcr;
  Uint8List? _frontCardBytes;
  Uint8List? _backCardBytes;

  bool get _hasAutoCredentials {
    final doc = _docNumCtrl.text.replaceAll(RegExp(r'\s+'), '').trim();
    final dob = _normalizeToYYMMDD(_dobCtrl.text.trim());
    final exp = _normalizeToYYMMDD(_expiryCtrl.text.trim());
    return doc.length >= 9 && dob.length == 6 && exp.length == 6;
  }

  /// Tự động suy diễn 6 số CAN từ dữ liệu OCR mặt sau hoặc 6 số cuối của
  /// số CCCD 12 số (trên thẻ CCCD gắn chip VN, 6 số CAN trùng 6 số cuối CCCD),
  /// đồng thời tự suy diễn Ngày hết hạn chuẩn Luật CCCD (25/40/60 tuổi) nếu đã biết Ngày sinh.
  void _syncAutoCanFromDocNumber([String? explicitCan]) {
    final normDob = _normalizeToYYMMDD(_dobCtrl.text.trim());
    if (_expiryCtrl.text.trim().isEmpty && normDob.length == 6) {
      final inferredExp = MrzParser.inferVietnameseCccdExpiryYYMMDD(normDob);
      if (inferredExp != null) {
        _expiryCtrl.text = inferredExp;
      }
    }
    if (_canCtrl.text.replaceAll(RegExp(r'\D'), '').length == 6) return;
    final cleanExplicit = explicitCan?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (cleanExplicit.length == 6) {
      _canCtrl.text = cleanExplicit;
      return;
    }
    final cleanDoc = _docNumCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (cleanDoc.length == 12) {
      _canCtrl.text = cleanDoc.substring(6);
    }
  }

  static bool _isSameDocumentIdentity(String a, String b) {
    final cleanA = a.replaceAll(RegExp(r'\D'), '');
    final cleanB = b.replaceAll(RegExp(r'\D'), '');
    if (cleanA.length < 9 || cleanB.length < 9) return false;
    return cleanA == cleanB ||
        cleanA.endsWith(cleanB) ||
        cleanB.endsWith(cleanA);
  }

  @override
  void initState() {
    super.initState();
    _frontOcr = widget.initialFrontOcr;
    _backOcr = widget.initialBackOcr;

    final seedDoc = widget.initialDocumentNumber ??
        _frontOcr?.cccdNumber ??
        _backOcr?.cccdNumber;
    if (seedDoc != null && seedDoc.isNotEmpty) {
      _docNumCtrl.text = seedDoc;
    }
    final seedDob = widget.initialDateOfBirth ??
        _backOcr?.mrzResult?.birthDateYYMMDD ??
        _frontOcr?.birthDateYYMMDD;
    if (seedDob != null && seedDob.isNotEmpty) {
      _dobCtrl.text = seedDob;
    }
    final seedExp = widget.initialExpiryDate ??
        _backOcr?.mrzResult?.expiryDateYYMMDD ??
        _backOcr?.expiryDate ??
        _frontOcr?.expiryDateYYMMDD;
    if (seedExp != null && seedExp.isNotEmpty) {
      _expiryCtrl.text = seedExp;
    }
    _syncAutoCanFromDocNumber(_backOcr?.canNumber);
    if (_hasAutoCredentials ||
        (seedDoc != null && seedDoc.isNotEmpty && _canCtrl.text.length != 6)) {
      _authMode = NfcAuthMode.bac;
    }

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _checkNfcHardwareAndPopulate();
  }

  void _syncPulseController() {
    if (!mounted) return;
    final shouldPulse = _state == NfcScanState.scanning &&
        AppMotion.shouldAnimateAmbient(context);
    if (shouldPulse) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else {
      if (_pulseController.isAnimating) {
        _pulseController.stop();
      }
      _pulseController.value = 0.0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulseController();
  }

  Future<void> _checkNfcHardwareAndPopulate() async {
    final needLocalDoc = _docNumCtrl.text.isEmpty;
    final needLocalDob = _dobCtrl.text.isEmpty;
    final needLocalExp = _expiryCtrl.text.isEmpty;

    final availFuture = _chipReader.isNfcAvailable();
    final localFuture = (needLocalDoc || needLocalDob || needLocalExp)
        ? AppSecureStorage.safeReadMany(
            AppSecureStorage.instance,
            [
              AppConstants.keyCitizenId,
              AppConstants.keyDateOfBirth,
              AppConstants.keyExpiryDate,
            ],
          ).catchError((_) => <String, String?>{})
        : Future.value(<String, String?>{});

    final available = await availFuture;
    final local = await localFuture;
    if (!mounted) return;

    setState(() {
      _isNfcAvailable = available;
      if (!available) {
        _statusMessage =
            'Thiết bị chưa bật NFC hoặc không hỗ trợ NFC phần cứng. Vui lòng bật NFC trong Cài đặt máy!';
      }
      final localDoc = local[AppConstants.keyCitizenId]?.trim() ?? '';
      if (_docNumCtrl.text.isEmpty &&
          RegExp(r'^\d{9,12}$').hasMatch(localDoc)) {
        _docNumCtrl.text = localDoc;
      }
      // Chỉ lấy ngày sinh / ngày hết hạn từ bộ nhớ cục bộ nếu cùng một số thẻ CCCD
      // (tránh trộn ngày sinh của tài khoản cũ sang thẻ CCCD mới vừa chụp camera làm sai khóa BAC).
      final canUseLocalDates = _docNumCtrl.text.isEmpty ||
          localDoc.isEmpty ||
          _isSameDocumentIdentity(_docNumCtrl.text, localDoc);
      final localDob = local[AppConstants.keyDateOfBirth]?.trim() ?? '';
      if (canUseLocalDates && _dobCtrl.text.isEmpty && localDob.isNotEmpty) {
        _dobCtrl.text = localDob;
      }
      final localExp = local[AppConstants.keyExpiryDate]?.trim() ?? '';
      if (canUseLocalDates && _expiryCtrl.text.isEmpty && localExp.isNotEmpty) {
        _expiryCtrl.text = localExp;
      }
      _syncAutoCanFromDocNumber();
    });

    if (_docNumCtrl.text.isEmpty || _dobCtrl.text.isEmpty) {
      try {
        final profile = await ProfileRemoteDataSource().getMe();
        if (!mounted) return;
        setState(() {
          final profileDoc =
              profile['identityCardNumber']?.toString().trim() ?? '';
          if (_docNumCtrl.text.isEmpty && profileDoc.isNotEmpty) {
            _docNumCtrl.text = profileDoc;
          }
          final canUseProfileDates = _docNumCtrl.text.isEmpty ||
              profileDoc.isEmpty ||
              _isSameDocumentIdentity(_docNumCtrl.text, profileDoc);
          if (canUseProfileDates &&
              _dobCtrl.text.isEmpty &&
              profile['dateOfBirth'] != null) {
            _dobCtrl.text = profile['dateOfBirth'].toString();
          }
          _syncAutoCanFromDocNumber();
        });
      } catch (_) {
        // Tuân thủ nghiêm ngặt QĐ 2345: không sinh dữ liệu giả lập
      }
    }

    if (_isNfcAvailable && (widget.autoStart || _hasAutoCredentials)) {
      if (_hasAutoCredentials) {
        _authMode = NfcAuthMode.bac;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _state == NfcScanState.idle) _startNfcReading();
        });
      } else if (widget.autoStart &&
          _canCtrl.text.replaceAll(RegExp(r'\D'), '').length == 6) {
        _authMode = NfcAuthMode.can;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _state == NfcScanState.idle) _startNfcReading();
        });
      }
    }
  }

  final ChipReaderService _chipReader = ChipReaderService();

  @override
  void dispose() {
    _progressTimer?.cancel();
    _pulseController.dispose();
    _scrollCtrl.dispose();
    _canCtrl.dispose();
    _docNumCtrl.dispose();
    _dobCtrl.dispose();
    _expiryCtrl.dispose();
    unawaited(_chipReader.cancelSession());
    super.dispose();
  }

  void _scrollToPlacementGuide() {
    HapticFeedback.selectionClick();
    final ctx = _placementGuideKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    }
  }

  /// Quét nhanh mặt trước thẻ (Auto-Scan QR + OCR) để lấy đủ 12 số CCCD, Họ tên có dấu, Quê quán, Thường trú
  Future<void> _openFrontCamera() async {
    HapticFeedback.lightImpact();
    final outcome = await Navigator.of(context).push<CardAutoScanOutcome>(
      MaterialPageRoute(
        builder: (routeCtx) {
          var closed = false;
          return EkycCardAutoScannerView(
            mode: CardScanMode.frontOnly,
            title: 'Quét Mặt Trước CCCD',
            frontHint:
                'Đặt mặt trước thẻ nằm trọn khung, rõ mã QR & 12 số CCCD.',
            onCompleted: (result) {
              if (closed || !routeCtx.mounted) return;
              closed = true;
              Navigator.of(routeCtx).pop(result);
            },
            onCancel: () {
              if (closed || !routeCtx.mounted) return;
              closed = true;
              Navigator.of(routeCtx).pop();
            },
          );
        },
      ),
    );
    final bytes = outcome?.frontBytes;
    if (outcome != null && bytes != null && mounted) {
      _frontCardBytes = bytes;
      FrontCccdResult? front = outcome.frontData;
      if (front == null || front.cccdNumber == null) {
        setState(() => _statusMessage = 'Đang nhận diện mặt trước CCCD...');
        front = await MrzScanner.scanFrontCard(bytes);
      }
      if (!mounted) return;
      final resolvedFront = front;
      if (resolvedFront != null) {
        HapticFeedback.mediumImpact();
        setState(() {
          _frontOcr = resolvedFront;
          if (resolvedFront.cccdNumber != null &&
              resolvedFront.cccdNumber!.length == 12) {
            _docNumCtrl.text = resolvedFront.cccdNumber!;
          } else if (resolvedFront.documentNumber != null &&
              _docNumCtrl.text.isEmpty) {
            _docNumCtrl.text = resolvedFront.documentNumber!;
          }
          if (resolvedFront.birthDateYYMMDD != null && _dobCtrl.text.isEmpty) {
            _dobCtrl.text = resolvedFront.birthDateYYMMDD!;
          }
          if (resolvedFront.expiryDateYYMMDD != null &&
              _expiryCtrl.text.isEmpty) {
            _expiryCtrl.text = resolvedFront.expiryDateYYMMDD!;
          }
          _syncAutoCanFromDocNumber();
          if (_chipData != null) {
            _chipData =
                _chipData!.mergeWithOcr(front: resolvedFront, back: _backOcr);
          }
          _statusMessage =
              'Đã bóc tách thông tin mặt trước (12 số & Quê quán).';
        });
        if (_chipData != null) {
          _schedulePersistChipData(_chipData!);
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Không nhận diện được mặt trước CCCD. Vui lòng chụp rõ nét hơn.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Quét mặt sau thẻ (Auto-Scan MRZ + Ngày cấp + Đặc điểm nhận dạng + Nơi cấp)
  Future<void> _openMrzCamera() async {
    HapticFeedback.lightImpact();
    final outcome = await Navigator.of(context).push<CardAutoScanOutcome>(
      MaterialPageRoute(
        builder: (routeCtx) {
          var closed = false;
          return EkycCardAutoScannerView(
            mode: CardScanMode.backOnly,
            title: 'Quét Mặt Sau CCCD (MRZ)',
            backHint:
                'Đặt mặt sau thẻ rõ Đặc điểm nhận dạng, Ngày cấp và 3 dòng MRZ.',
            initialFrontData: _frontOcr,
            onCompleted: (result) {
              if (closed || !routeCtx.mounted) return;
              closed = true;
              Navigator.of(routeCtx).pop(result);
            },
            onCancel: () {
              if (closed || !routeCtx.mounted) return;
              closed = true;
              Navigator.of(routeCtx).pop();
            },
          );
        },
      ),
    );
    final bytes = outcome?.backBytes;
    if (outcome != null && bytes != null && mounted) {
      _backCardBytes = bytes;
      final cleanDoc = _docNumCtrl.text.replaceAll(RegExp(r'\D'), '');
      final known12 = cleanDoc.length == 12 ? cleanDoc : _frontOcr?.cccdNumber;
      BackCccdResult? back = outcome.backData;
      if (back == null || back.mrzResult == null) {
        setState(() {
          _statusMessage = 'Đang phân tích mặt sau & dải mã MRZ...';
        });
        back = await MrzScanner.scanBackCard(
          bytes,
          frontData: _frontOcr,
          knownCccd12: known12,
        );
      }
      if (!mounted) return;
      final resolvedBack = back;
      final mrz = resolvedBack?.mrzResult ?? outcome.mrzResult;
      if (resolvedBack != null &&
          (mrz != null ||
              resolvedBack.issueDate != null ||
              resolvedBack.personalIdentification != null)) {
        HapticFeedback.mediumImpact();
        final resolvedDoc = known12 ??
            resolvedBack.cccdNumber ??
            mrz?.fullCccdNumber ??
            mrz?.documentNumber;
        setState(() {
          _backOcr = resolvedBack;
          if (resolvedDoc != null && resolvedDoc.isNotEmpty) {
            _docNumCtrl.text = resolvedDoc;
          }
          if (mrz != null) {
            _dobCtrl.text = mrz.birthDateYYMMDD;
            _expiryCtrl.text = mrz.expiryDateYYMMDD;
          }
          if (resolvedBack.canNumber != null && _canCtrl.text.isEmpty) {
            _canCtrl.text = resolvedBack.canNumber!;
          }
          if (_chipData != null) {
            _chipData = _chipData!.mergeWithOcr(
              front: _frontOcr,
              back: resolvedBack,
              mrz: mrz,
            );
          } else if (mrz != null) {
            _authMode = NfcAuthMode.bac;
          }
          _statusMessage =
              'Đã quét mặt sau (Ngày cấp, Đặc điểm nhận dạng & MRZ)!';
        });
        if (_chipData != null) {
          _schedulePersistChipData(_chipData!);
        } else if (mrz != null) {
          _startNfcReading();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Không đọc được dải MRZ do lóa sáng hoặc mờ. Bạn có thể nhập 6 số CAN ở mặt trước để đọc nhanh hơn.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  /// Chuẩn hóa chuỗi ngày sinh / ngày hết hạn về định dạng YYMMDD của chuẩn ICAO 9303.
  String _normalizeToYYMMDD(String input) =>
      NfcReaderScreen.normalizeToYYMMDD(input);

  CccdChipData _mergeWithInitialAndOcr(CccdChipData raw) {
    final effFront = _frontOcr ??
        ((widget.initialPlaceOfOrigin != null ||
                widget.initialPlaceOfResidence != null ||
                (widget.initialDocumentNumber?.length == 12))
            ? FrontCccdResult(
                cccdNumber: widget.initialDocumentNumber?.length == 12
                    ? widget.initialDocumentNumber
                    : null,
                placeOfOrigin: widget.initialPlaceOfOrigin,
                placeOfResidence: widget.initialPlaceOfResidence,
              )
            : null);

    final effBack = _backOcr ??
        ((widget.initialIssueDate != null ||
                widget.initialPersonalIdentification != null)
            ? BackCccdResult(
                issueDate: widget.initialIssueDate,
                personalIdentification: widget.initialPersonalIdentification,
              )
            : null);

    var merged = raw.mergeWithOcr(
      front: effFront,
      back: effBack,
      mrz: _backOcr?.mrzResult,
    );

    final typedDoc = _docNumCtrl.text.replaceAll(RegExp(r'\D'), '');
    if (typedDoc.length == 12 &&
        (merged.cccdNumber == null || merged.cccdNumber!.length != 12)) {
      final short9 = merged.mrzDocumentNumber ?? merged.documentNumber;
      if (short9.isEmpty || typedDoc.endsWith(short9)) {
        merged = merged.copyWith(
          documentNumber: typedDoc,
          cccdNumber: typedDoc,
        );
      }
    }
    return merged;
  }

  void _schedulePersistChipData(CccdChipData data) {
    _persistedForData = data;
    _persistFuture = _persistChipData(data);
    unawaited(_persistFuture!);
  }

  Future<bool> _ensureChipPersisted(CccdChipData data) async {
    if (identical(_persistedForData, data) && _persistFuture != null) {
      final ok = await _persistFuture!;
      if (ok) return true;
    }
    final f = _persistChipData(data);
    _persistedForData = data;
    _persistFuture = f;
    return f;
  }

  void _completeChipRead(CccdChipData raw) {
    final merged = _mergeWithInitialAndOcr(raw);
    setState(() {
      _chipData = merged;
      _state = NfcScanState.success;
      _scanProgress = 1.0;
    });
    _syncPulseController();
    HapticFeedback.heavyImpact();
    _schedulePersistChipData(merged);
  }

  Future<void> _startNfcReading() async {
    if (!mounted || _isCancelling || _state == NfcScanState.scanning) return;
    final generation = ++_scanGeneration;
    HapticFeedback.mediumImpact();

    // Kiểm tra lại tại thời điểm bấm (khách có thể vừa bật/tắt NFC) — tránh
    // nhảy thẳng vào state lỗi mà không hướng dẫn mở Cài đặt.
    final nfcReady = await _chipReader.isNfcAvailable();
    if (!mounted) return;
    if (!nfcReady) {
      setState(() {
        _isNfcAvailable = false;
        _state = NfcScanState.error;
        _statusMessage =
            'Thiết bị chưa bật NFC hoặc không hỗ trợ NFC phần cứng. Vui lòng bật NFC trong Cài đặt máy rồi quét lại!';
      });
      _syncPulseController();
      return;
    }
    setState(() => _isNfcAvailable = true);
    debugPrint('[SEN HỒNG NFC] _startNfcReading() được gọi: mode=$_authMode');

    if (_authMode == NfcAuthMode.can) {
      _syncAutoCanFromDocNumber();
      final can = _canCtrl.text.replaceAll(RegExp(r'\D'), '').trim();
      if (can.length != 6) {
        debugPrint('[SEN HỒNG NFC] CAN chưa đủ 6 số');
        setState(() {
          _state = NfcScanState.error;
          _statusMessage =
              'Vui lòng nhập đúng 6 chữ số CAN in ở góc dưới thẻ CCCD (hoặc chuyển sang tab Thông tin thẻ BAC).';
        });
        _syncPulseController();
        return;
      }

      debugPrint('[SEN HỒNG NFC] Bắt đầu đọc PACE với CAN');
      setState(() {
        _state = NfcScanState.scanning;
        _scanProgress = 0.05;
        _statusMessage =
            'Đang bật sóng NFC... Áp sát thẻ vào giữa lưng điện thoại';
      });
      _syncPulseController();

      final docNum = _docNumCtrl.text.replaceAll(RegExp(r'\s+'), '').trim();
      final dob = _normalizeToYYMMDD(_dobCtrl.text.trim());
      final expiry = _normalizeToYYMMDD(_expiryCtrl.text.trim());

      try {
        final data = await _chipReader.readCccdChipWithCan(
          can: can,
          documentNumber: docNum.isNotEmpty ? docNum : null,
          fallbackBirthDateYYMMDD: dob.length == 6 ? dob : null,
          fallbackExpiryDateYYMMDD: expiry.length == 6 ? expiry : null,
          skipAvailabilityCheck: true,
          onProgress: (progress, status) =>
              _onProgress(progress, status, generation),
        );
        if (!mounted || generation != _scanGeneration) return;
        _completeChipRead(data);
      } catch (e) {
        if (!mounted || generation != _scanGeneration) return;
        debugPrint('[SEN HỒNG NFC] Đọc bằng CAN/PACE thất bại: $e');

        final canAuthFailed = e is ChipReadException &&
            (e.code == ChipReadErrorCode.unsupportedCard ||
                e.code == ChipReadErrorCode.paceRequired ||
                e.code == ChipReadErrorCode.authFailedCan ||
                e.code == ChipReadErrorCode.authFailedBac);
        if (canAuthFailed &&
            docNum.length >= 9 &&
            dob.length == 6 &&
            expiry.length == 6) {
          debugPrint(
              '[SEN HỒNG NFC] Tự động chuyển tiếp sang giải mã chuẩn BAC...');
          setState(() {
            _authMode = NfcAuthMode.bac;
          });
          await _readWithBac(docNum, dob, expiry, generation: generation);
          return;
        }

        setState(() {
          _state = NfcScanState.error;
          _statusMessage = e is ChipReadException
              ? e.message
              : 'Không đọc được thẻ. Hãy giữ thẻ áp sát mặt lưng máy và thử lại.';
        });
        _syncPulseController();
      }
    } else {
      final docNum = _docNumCtrl.text.replaceAll(RegExp(r'\s+'), '').trim();
      final dob = _normalizeToYYMMDD(_dobCtrl.text.trim());
      final expiry = _normalizeToYYMMDD(_expiryCtrl.text.trim());
      _syncAutoCanFromDocNumber();
      final can = _canCtrl.text.replaceAll(RegExp(r'\D'), '').trim();

      if (docNum.length < 9 || dob.length != 6 || expiry.length != 6) {
        // Nếu thiếu ngày hạn thẻ BAC nhưng đã có đủ 6 số CAN (từ 12 số CCCD hoặc nhập tay),
        // tự động chuyển sang đọc ngay bằng PACE (CAN) không báo lỗi!
        if (can.length == 6) {
          setState(() => _authMode = NfcAuthMode.can);
          await _startNfcReading();
          return;
        }
        setState(() {
          _state = NfcScanState.error;
          _statusMessage =
              'Thiếu thông tin BAC (CCCD, Ngày sinh, Hạn thẻ). Vui lòng bấm "Quét mặt sau (MRZ)" để tự động điền hoặc nhập tay.';
        });
        _syncPulseController();
        return;
      }

      await _readWithBac(docNum, dob, expiry, generation: generation);
    }
  }

  Future<void> _readWithBac(
    String docNum,
    String dob,
    String expiry, {
    required int generation,
  }) async {
    _syncAutoCanFromDocNumber();
    final can = _canCtrl.text.replaceAll(RegExp(r'\D'), '').trim();
    setState(() {
      _state = NfcScanState.scanning;
      _scanProgress = 0.05;
      _statusMessage =
          'Đang bật sóng NFC (chuẩn BAC)... Áp sát thẻ vào giữa lưng điện thoại';
    });
    _syncPulseController();

    try {
      final data = await _chipReader.readCccdChip(
        documentNumber: docNum,
        birthDateYYMMDD: dob,
        expiryDateYYMMDD: expiry,
        fallbackCan: can.length == 6 ? can : null,
        skipAvailabilityCheck: true,
        onProgress: (progress, status) =>
            _onProgress(progress, status, generation),
      );
      if (!mounted || generation != _scanGeneration) return;
      _completeChipRead(data);
    } on ChipReadException catch (e) {
      if (!mounted || generation != _scanGeneration) return;
      if (e.code == ChipReadErrorCode.paceRequired) {
        setState(() {
          _authMode = NfcAuthMode.can;
        });
        await _promptCanAndRetry(docNum, generation: generation);
        return;
      }
      setState(() {
        _state = NfcScanState.error;
        _statusMessage = e.message;
      });
      _syncPulseController();
    } catch (e) {
      if (!mounted || generation != _scanGeneration) return;
      debugPrint('[SEN HỒNG NFC] Lỗi khi đọc BAC: $e');
      setState(() {
        _state = NfcScanState.error;
        _statusMessage = 'Lỗi đọc chip qua BAC: $e';
      });
      _syncPulseController();
    }
  }

  Future<bool> _persistChipData(CccdChipData data) async {
    try {
      const storage = AppSecureStorage.instance;
      final cleanInput = _docNumCtrl.text.replaceAll(RegExp(r'\D'), '');
      final effectiveCccd = (data.cccdNumber != null &&
              data.cccdNumber!.length == 12)
          ? data.cccdNumber!
          : (cleanInput.length == 12 ? cleanInput : data.displayDocumentNumber);

      final currentUserId = await AppSecureStorage.safeRead(
        storage,
        key: AppConstants.keyUserId,
      );
      final preferredAddress = data.placeOfResidence ?? data.placeOfOrigin;
      final batch = <String, String>{
        if (currentUserId != null && currentUserId.isNotEmpty)
          AppConstants.keyChipOwnerUserId: currentUserId,
        AppConstants.keyCitizenId: effectiveCccd,
        if (data.fullName.isNotEmpty) AppConstants.keyFullName: data.fullName,
        if (data.dateOfBirth.isNotEmpty)
          AppConstants.keyDateOfBirth: data.dateOfBirth,
        if (data.gender.isNotEmpty) AppConstants.keyGender: data.gender,
        if (data.expiryDate.isNotEmpty)
          AppConstants.keyExpiryDate: data.expiryDate,
        if (data.issueDate != null && data.issueDate!.isNotEmpty)
          AppConstants.keyIssueDate: data.issueDate!,
        if (data.placeOfOrigin != null && data.placeOfOrigin!.isNotEmpty)
          AppConstants.keyPlaceOfOrigin: data.placeOfOrigin!,
        if (data.placeOfResidence != null && data.placeOfResidence!.isNotEmpty)
          AppConstants.keyPlaceOfResidence: data.placeOfResidence!,
        if (preferredAddress != null && preferredAddress.isNotEmpty)
          AppConstants.keyAddress: preferredAddress,
        if (data.personalIdentification != null &&
            data.personalIdentification!.isNotEmpty)
          AppConstants.keyPersonalIdentification: data.personalIdentification!,
        if (data.issuingAuthority != null && data.issuingAuthority!.isNotEmpty)
          AppConstants.keyIssuingAuthority: data.issuingAuthority!,
        if (data.oldDocumentNumber != null &&
            data.oldDocumentNumber!.isNotEmpty)
          AppConstants.keyOldIdNumber: data.oldDocumentNumber!,
        if (data.nationality != null && data.nationality!.isNotEmpty)
          AppConstants.keyNationality: data.nationality!,
        if (data.ethnicity != null && data.ethnicity!.isNotEmpty)
          AppConstants.keyEthnicity: data.ethnicity!,
        if (data.religion != null && data.religion!.isNotEmpty)
          AppConstants.keyReligion: data.religion!,
        if (data.fatherName != null && data.fatherName!.isNotEmpty)
          AppConstants.keyFatherName: data.fatherName!,
        if (data.motherName != null && data.motherName!.isNotEmpty)
          AppConstants.keyMotherName: data.motherName!,
        if (data.spouseName != null && data.spouseName!.isNotEmpty)
          AppConstants.keySpouseName: data.spouseName!,
        if (data.mrzRawLines.isNotEmpty)
          AppConstants.keyMrzRawLines: jsonEncode(data.mrzRawLines),
        if (data.readAt != null && data.readAt!.isNotEmpty)
          AppConstants.keyChipReadAt: data.readAt!,
        if (data.chipAuthMethod != null && data.chipAuthMethod!.isNotEmpty)
          AppConstants.keyChipAuthMethod: data.chipAuthMethod!,
        if (data.dataGroupsRead.isNotEmpty)
          AppConstants.keyDataGroupsRead: data.dataGroupsRead.join(', '),
      };

      String? avatarB64;
      if (data.facePhotoBytes != null && data.facePhotoBytes!.isNotEmpty) {
        avatarB64 = base64Encode(data.facePhotoBytes!);
        batch[AppConstants.keyChipPhotoBase64] = avatarB64;
      }

      await AppSecureStorage.safeWriteBatch(storage, batch);
      if (avatarB64 != null) {
        final mime = (data.facePhotoMime != null && data.facePhotoMime!.isNotEmpty)
            ? data.facePhotoMime!
            : 'image/jpeg';
        UserAvatarNotifier.update('data:$mime;base64,$avatarB64');
      }

      // Đồng bộ toàn bộ thông tin chip CCCD + ảnh DG2 (+ mặt trước/sau nếu có) sang ekyc-service & identity-service.
      final nfcPayload = <String, dynamic>{
        'source': 'NFC_CHIP',
        if (effectiveCccd.isNotEmpty) 'documentNumber': effectiveCccd,
        if (data.fullName.isNotEmpty) 'fullName': data.fullName,
        if (data.dateOfBirth.isNotEmpty) 'dateOfBirth': data.dateOfBirth,
        if (data.gender.isNotEmpty) 'gender': data.gender,
        if (data.expiryDate.isNotEmpty) 'expiryDate': data.expiryDate,
        if (data.issueDate != null && data.issueDate!.isNotEmpty)
          'issueDate': data.issueDate,
        if (data.placeOfOrigin != null && data.placeOfOrigin!.isNotEmpty)
          'placeOfOrigin': data.placeOfOrigin,
        if (data.placeOfResidence != null && data.placeOfResidence!.isNotEmpty)
          'placeOfResidence': data.placeOfResidence,
        if (data.personalIdentification != null &&
            data.personalIdentification!.isNotEmpty)
          'personalIdentification': data.personalIdentification,
        if (data.issuingAuthority != null && data.issuingAuthority!.isNotEmpty)
          'issuingAuthority': data.issuingAuthority,
        if (data.oldDocumentNumber != null &&
            data.oldDocumentNumber!.isNotEmpty)
          'oldDocumentNumber': data.oldDocumentNumber,
        if (data.nationality != null && data.nationality!.isNotEmpty)
          'nationality': data.nationality,
        if (data.ethnicity != null && data.ethnicity!.isNotEmpty)
          'ethnicity': data.ethnicity,
        if (data.religion != null && data.religion!.isNotEmpty)
          'religion': data.religion,
        if (data.fatherName != null && data.fatherName!.isNotEmpty)
          'fatherName': data.fatherName,
        if (data.motherName != null && data.motherName!.isNotEmpty)
          'motherName': data.motherName,
        if (data.spouseName != null && data.spouseName!.isNotEmpty)
          'spouseName': data.spouseName,
        if (data.mrzRawLines.isNotEmpty) 'mrzRawLines': data.mrzRawLines,
        if (data.readAt != null && data.readAt!.isNotEmpty)
          'chipReadAt': data.readAt,
        if (data.chipAuthMethod != null && data.chipAuthMethod!.isNotEmpty)
          'chipAuthMethod': data.chipAuthMethod,
        if (data.dataGroupsRead.isNotEmpty)
          'dataGroupsRead': data.dataGroupsRead,
      };

      String backendDob = '';
      if (data.dateOfBirth.contains('/')) {
        final p = data.dateOfBirth.split('/');
        if (p.length == 3) {
          backendDob =
              '${p[2]}-${p[1].padLeft(2, '0')}-${p[0].padLeft(2, '0')}';
        }
      }
      ProfileRemoteDataSource.invalidateCache();
      final profileDs = ProfileRemoteDataSource();
      unawaited(
        profileDs
            .syncNfcChip(
              documentNumber: effectiveCccd,
              nfcData: nfcPayload,
              chipPhotoBase64: avatarB64,
              frontImageBase64: _frontCardBytes != null
                  ? base64Encode(_frontCardBytes!)
                  : null,
              backImageBase64: _backCardBytes != null
                  ? base64Encode(_backCardBytes!)
                  : null,
            )
            .catchError((_) async {
          // Fallback cập nhật các trường cơ bản nếu ekyc-service tạm thời không khả dụng.
          await profileDs
              .updateMe(
                fullName: data.fullName,
                dob: backendDob,
                address: preferredAddress,
                gender: data.gender,
              )
              .catchError((_) => <String, dynamic>{});
          return null;
        }),
      );
      return true;
    } catch (e) {
      debugPrint('[SEN HỒNG NFC] Lỗi lưu trữ dữ liệu chip: $e');
      return false;
    }
  }

  Future<void> _promptCanAndRetry(
    String docNum, {
    required int generation,
  }) async {
    final canCtrl = TextEditingController(text: _canCtrl.text);
    String? can;
    try {
      can = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Thẻ yêu cầu xác thực PACE'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Thẻ yêu cầu xác thực bằng CAN. Nhập 6 số in ở '
                    'mặt trước hoặc mặt sau thẻ để tiếp tục.'),
                const SizedBox(height: 12),
                TextField(
                  controller: canCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  autofocus: true,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Số CAN',
                    border: OutlineInputBorder(),
                    counterText: '',
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: SenThemeTokens.of(ctx).brandPrimaryText),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                  foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                ),
                onPressed: RegExp(r'^\d{6}$').hasMatch(canCtrl.text.trim())
                    ? () => Navigator.of(ctx).pop(canCtrl.text.trim())
                    : null,
                child: const Text('Đọc chip bằng PACE'),
              ),
            ],
          ),
        ),
      );
    } finally {
      canCtrl.dispose();
    }
    if (!mounted || generation != _scanGeneration) return;
    if (can == null || can.length != 6) {
      setState(() {
        _state = NfcScanState.error;
        _statusMessage = 'Đã hủy — cần số CAN để đọc thẻ mới (PACE)';
      });
      _syncPulseController();
      return;
    }
    _canCtrl.text = can;
    setState(() {
      _state = NfcScanState.scanning;
      _scanProgress = 0.0;
    });
    _syncPulseController();
    try {
      final data = await _chipReader.readCccdChipWithCan(
        can: can,
        documentNumber: docNum,
        skipAvailabilityCheck: true,
        onProgress: (progress, status) =>
            _onProgress(progress, status, generation),
      );
      if (!mounted || generation != _scanGeneration) return;
      _completeChipRead(data);
    } on ChipReadException catch (e) {
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _state = NfcScanState.error;
        _statusMessage = e.message;
      });
      _syncPulseController();
    } catch (e) {
      if (!mounted || generation != _scanGeneration) return;
      setState(() {
        _state = NfcScanState.error;
        _statusMessage = 'Đọc chip bằng PACE thất bại: $e';
      });
      _syncPulseController();
    }
  }

  void _onProgress(double progress, String status, int generation) {
    if (!mounted || generation != _scanGeneration) return;
    if (progress >= 0.20 && _lastTagHapticGeneration != generation) {
      _lastTagHapticGeneration = generation;
      HapticFeedback.heavyImpact();
    }
    setState(() {
      final boundedProgress = progress.clamp(0.0, 1.0).toDouble();
      _scanProgress = math.max(_scanProgress, boundedProgress);
      _statusMessage = status;
    });
  }

  Future<void> _resetReading() async {
    HapticFeedback.lightImpact();
    final generation = ++_scanGeneration;
    setState(() {
      _state = NfcScanState.idle;
      _scanProgress = 0.0;
      _isCancelling = true;
      _statusMessage = 'Đã hủy. Bạn có thể áp thẻ và quét lại.';
    });
    _syncPulseController();
    await _chipReader.cancelSession();
    if (!mounted || generation != _scanGeneration) return;
    setState(() => _isCancelling = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Đã hủy quét NFC. Bạn có thể thử lại bất cứ lúc nào.'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isScanning = _state == NfcScanState.scanning;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isScanning ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.surfaceLight,
        body: SizedBox.expand(
          child: Stack(
            fit: StackFit.expand,
            children: [
            Visibility(
              visible: !isScanning,
              maintainState: true,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    _buildAppBar(context),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _scrollCtrl,
                        physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics()),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildNfcRadarArea(),
                            const SizedBox(height: 16),
                          if (_state == NfcScanState.success) ...[
                            _buildExtractedDataCard(),
                            const SizedBox(height: 16),
                            _buildActionBottom(),
                          ] else ...[
                            if (!_hasAutoCredentials ||
                                _showManualForm ||
                                _state == NfcScanState.error) ...[
                              _buildCardInfoForm(),
                              const SizedBox(height: 16),
                            ],
                            _buildActionBottom(),
                            const SizedBox(height: 16),
                            _buildPlacementGuideCard(),
                            if (_hasAutoCredentials &&
                                !_showManualForm &&
                                _state != NfcScanState.error) ...[
                              const SizedBox(height: 12),
                              Center(
                                child: TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: SenThemeTokens.of(context)
                                        .brandPrimaryText,
                                    minimumSize: const Size(44, 44),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                  ),
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    setState(() => _showManualForm = true);
                                  },
                                  icon: Icon(CupertinoIcons.pencil,
                                      size: 14,
                                      color: SenThemeTokens.of(context)
                                          .brandPrimaryText),
                                  label: Text(
                                    'Không quét được tự động? Nhập thủ công',
                                    style: TextStyle(
                                      color: SenThemeTokens.of(context)
                                          .brandPrimaryText,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                          SizedBox(
                            height: 110 + MediaQuery.paddingOf(context).bottom,
                          ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isScanning)
              Positioned.fill(
                child: _buildNfcScanningSheetOverlay(context),
              ),
          ],
          ),
        ),
      ),
    );
  }

  /// Lớp phủ quét NFC phong cách CoreNFC iOS:
  /// nền tối dịu với tiêu đề "NFC / Đang quét" + minh họa áp thẻ và
  /// thẻ trắng bo tròn phía dưới chứa vòng tròn tiến độ %, tiến trình 4 bước & nút Hủy.
  Widget _buildNfcScanningSheetOverlay(BuildContext context) {
    final mq = MediaQuery.of(context);
    final bottomInset = mq.padding.bottom;
    final screenHeight = mq.size.height;
    final progress = _scanProgress.clamp(0.0, 1.0).toDouble();
    final isCompactHeight = screenHeight < 660;
    const appleBlue = Color(0xFF007AFF);

    final String sheetHeadline = progress >= 0.96
        ? 'Đọc chip hoàn tất'
        : progress > 0.12
            ? 'Đang đọc chip CCCD'
            : 'Sẵn sàng quét chip';

    final String sheetSubtitle = _statusMessage.isNotEmpty
        ? _statusMessage
        : (_deviceGuide == NfcDeviceGuide.iphone
            ? 'Áp đỉnh iPhone sát mặt sau thẻ CCCD gắn chip.'
            : 'Đặt mặt sau thẻ CCCD sát vào lưng điện thoại và giữ yên.');

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xEB3B4A62),
            Color(0xF5263245),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  isCompactHeight ? 12 : 26,
                  24,
                  isCompactHeight ? 8 : 16,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'NFC',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      progress > 0.12
                          ? 'Đang kết nối với chip CCCD'
                          : 'Đang quét thẻ',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (!isCompactHeight) ...[
                      const SizedBox(height: 22),
                      AnimatedBuilder(
                        animation: _pulseController,
                        builder: (context, _) {
                          return CustomPaint(
                            size: const Size(148, 86),
                            painter: _NfcBackdropHintPainter(
                              pulse: AppMotion.isReduceMotion(context)
                                  ? 0.0
                                  : _pulseController.value,
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: screenHeight * (isCompactHeight ? 0.78 : 0.72),
              ),
              margin: EdgeInsets.fromLTRB(
                10,
                0,
                10,
                math.max(10.0, bottomInset + 6),
              ),
              padding: EdgeInsets.fromLTRB(
                22,
                isCompactHeight ? 16 : 24,
                22,
                isCompactHeight ? 14 : 20,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: Colors.black.withValues(alpha: 0.06),
                  width: 0.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 24,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            sheetHeadline,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color(0xFF0F172A),
                              fontSize: isCompactHeight ? 19 : 21,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                          SizedBox(height: isCompactHeight ? 12 : 20),
                          TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: progress),
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            builder: (context, animProgress, _) {
                              final pct =
                                  (animProgress * 100).round().clamp(0, 100);
                              final ringSize = isCompactHeight ? 94.0 : 118.0;
                              return AnimatedBuilder(
                                animation: _pulseController,
                                builder: (context, _) {
                                  return SizedBox(
                                    width: ringSize,
                                    height: ringSize,
                                    child: CustomPaint(
                                      painter: _NfcCircularProgressPainter(
                                        progress: animProgress,
                                        pulseValue:
                                            AppMotion.isReduceMotion(context)
                                                ? 0.0
                                                : _pulseController.value,
                                        isWaitingForTag: progress <= 0.12,
                                        ringColor: appleBlue,
                                        trackColor: const Color(0xFFE5EEFF),
                                      ),
                                      child: Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              progress >= 0.96
                                                  ? CupertinoIcons.checkmark_alt
                                                  : CupertinoIcons
                                                      .device_phone_portrait,
                                              color: appleBlue,
                                              size: isCompactHeight ? 22 : 26,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$pct%',
                                              style: TextStyle(
                                                color: appleBlue,
                                                fontSize:
                                                    isCompactHeight ? 17 : 20,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.4,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                          SizedBox(height: isCompactHeight ? 10 : 16),
                          Text(
                            sheetSubtitle,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: const Color(0xFF334155),
                              fontSize: isCompactHeight ? 12.5 : 13.5,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                          SizedBox(height: isCompactHeight ? 10 : 16),
                          _buildNfcStageStepper(progress, appleBlue),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: isCompactHeight ? 12 : 18),
                  SizedBox(
                    width: double.infinity,
                    height: isCompactHeight ? 46 : 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE5E7EB),
                        foregroundColor: const Color(0xFF0F172A),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _resetReading,
                      child: const Text(
                        'Hủy bỏ quá trình đọc',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                        ),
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

  Widget _buildNfcStageStepper(double progress, Color activeBlue) {
    const stages = [
      (label: 'Kết nối', threshold: 0.12),
      (label: 'Mở khóa', threshold: 0.30),
      (label: 'Dữ liệu', threshold: 0.90),
      (label: 'Chữ ký', threshold: 0.98),
    ];

    int activeIdx = 0;
    for (int i = 0; i < stages.length; i++) {
      if (progress < stages[i].threshold) {
        activeIdx = i;
        break;
      }
      if (i == stages.length - 1) {
        activeIdx = stages.length;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 0.7,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: List.generate(stages.length, (i) {
          final isDone = progress >= stages[i].threshold;
          final isCurrent = !isDone && i == activeIdx;
          final Color dotBg = isDone
              ? AppColors.emeraldGreen
              : isCurrent
                  ? activeBlue
                  : const Color(0xFFE2E8F0);
          final Color labelColor = isDone
              ? const Color(0xFF0F172A)
              : isCurrent
                  ? activeBlue
                  : const Color(0xFF94A3B8);

          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: i > 0
                          ? Container(
                              height: 1.5,
                              color: progress >= stages[i - 1].threshold
                                  ? activeBlue.withValues(alpha: 0.45)
                                  : const Color(0xFFE2E8F0),
                            )
                          : const SizedBox.shrink(),
                    ),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dotBg,
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(
                                CupertinoIcons.checkmark_alt,
                                size: 13,
                                color: Colors.white,
                              )
                            : Text(
                                '${i + 1}',
                                style: TextStyle(
                                  color: isCurrent
                                      ? Colors.white
                                      : const Color(0xFF64748B),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                      ),
                    ),
                    Expanded(
                      child: i < stages.length - 1
                          ? Container(
                              height: 1.5,
                              color: isDone
                                  ? activeBlue.withValues(alpha: 0.45)
                                  : const Color(0xFFE2E8F0),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      stages[i].label,
                      maxLines: 1,
                      style: TextStyle(
                        color: labelColor,
                        fontSize: 10.5,
                        fontWeight: (isCurrent || isDone)
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(
            color: AppColors.borderLight,
            width: 0.8,
          ),
        ),
      ),
      child: Row(
        children: [
          GlassBackButton(
            onTap: () {
              HapticFeedback.selectionClick();
              if (GoRouter.maybeOf(context) != null && context.canPop()) {
                context.pop();
              } else {
                Navigator.of(context).maybePop();
              }
            },
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Xác thực Chip CCCD (NFC)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w700,
                    fontSize: 17.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Quyết định 2345/QĐ-NHNN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SenThemeTokens.of(context).brandPrimaryText,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.successBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.successBorder, width: 0.8),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.checkmark_seal_fill,
                    color: AppColors.successText, size: 14),
                SizedBox(width: 4),
                Text(
                  'C06 BCA',
                  style: TextStyle(
                    color: AppColors.successText,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _quickPlacementSummary {
    switch (_deviceGuide) {
      case NfcDeviceGuide.samsungAndroid:
        return 'Samsung / Android: Áp thẻ vào GIỮA LƯNG MÁY';
      case NfcDeviceGuide.iphone:
        return 'iPhone: Chạm mép thẻ vào ĐỈNH LƯNG MÁY';
      case NfcDeviceGuide.xiaomiOppo:
        return 'Xiaomi / OPPO: Đặt thẻ ngay DƯỚI CỤM CAMERA';
    }
  }

  Widget _buildNfcRadarArea() {
    final tokens = SenThemeTokens.of(context);
    final Color accentColor = _state == NfcScanState.success
        ? AppColors.successText
        : _state == NfcScanState.error
            ? AppColors.errorText
            : tokens.brandPrimaryText;

    final Color borderColor = _state == NfcScanState.success
        ? AppColors.successBorder
        : _state == NfcScanState.error
            ? AppColors.errorBorder
            : _state == NfcScanState.scanning
                ? tokens.brandPrimary.withValues(alpha: 0.35)
                : AppColors.borderLight;

    final Color pillBg = _state == NfcScanState.success
        ? AppColors.successBg
        : _state == NfcScanState.error
            ? AppColors.errorBg
            : _state == NfcScanState.scanning
                ? tokens.buttonSecondaryBg
                : AppColors.surfaceLight;

    final Color pillBorder = _state == NfcScanState.success
        ? AppColors.successBorder
        : _state == NfcScanState.error
            ? AppColors.errorBorder
            : _state == NfcScanState.scanning
                ? tokens.brandPrimary.withValues(alpha: 0.35)
                : AppColors.borderSubtle;

    final Color pillText = _state == NfcScanState.success
        ? AppColors.successText
        : _state == NfcScanState.error
            ? AppColors.errorText
            : _state == NfcScanState.scanning
                ? tokens.brandPrimaryText
                : AppColors.textPrimaryLight;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
      decoration: _whiteCardDecoration(radius: 24, borderColor: borderColor),
      child: Column(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              if (_state == NfcScanState.idle || _state == NfcScanState.error) {
                _startNfcReading();
              } else if (_state == NfcScanState.scanning) {
                _resetReading();
              }
            },
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = _state == NfcScanState.scanning &&
                        !AppMotion.isReduceMotion(context)
                    ? 1.0 + (_pulseController.value * 0.1)
                    : 1.0;
                return Transform.scale(
                  scale: scale,
                  child: child,
                );
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(alpha: 0.04),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.16),
                        width: 1.5,
                      ),
                    ),
                  ),
                  Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor.withValues(alpha: 0.07),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.30),
                        width: 1.5,
                      ),
                    ),
                  ),
                  Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: _state == NfcScanState.success
                            ? const [
                                AppColors.emeraldGreen,
                                AppColors.successText
                              ]
                            : _state == NfcScanState.error
                                ? const [AppColors.error, AppColors.errorText]
                                : [
                                    tokens.brandPrimary,
                                    tokens.brandPrimaryDark,
                                  ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.24),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      _state == NfcScanState.success
                          ? CupertinoIcons.checkmark_alt
                          : _state == NfcScanState.error
                              ? CupertinoIcons.exclamationmark
                              : CupertinoIcons.radiowaves_right,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: pillBorder, width: 0.8),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _state == NfcScanState.scanning
                        ? CupertinoIcons.radiowaves_right
                        : _state == NfcScanState.success
                            ? CupertinoIcons.checkmark_alt
                            : _state == NfcScanState.error
                                ? CupertinoIcons.exclamationmark_triangle
                                : CupertinoIcons.hand_point_right_fill,
                    size: 13,
                    color: pillText,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _state == NfcScanState.scanning
                        ? 'SÓNG NFC ĐANG BẬT — ÁP THẺ VÀO LƯNG'
                        : _state == NfcScanState.success
                            ? 'ĐỌC CHIP CCCD THÀNH CÔNG'
                            : _state == NfcScanState.error
                                ? 'LỖI ĐỌC — BẤM ĐỂ THỬ LẠI'
                                : (_hasAutoCredentials
                                    ? 'SẴN SÀNG QUÉT — ÁP THẺ VÀO LƯNG'
                                    : 'CHƯA BẬT SÓNG — BẤM ĐỂ BẬT QUÉT'),
                    style: TextStyle(
                      color: pillText,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _state == NfcScanState.idle
                ? (_hasAutoCredentials
                    ? 'Sẵn sàng đọc thẻ CCCD'
                    : (_authMode == NfcAuthMode.can
                        ? 'Nhập 6 số CAN để kích hoạt NFC'
                        : 'Nhập thông tin thẻ để kích hoạt NFC'))
                : _state == NfcScanState.scanning
                    ? 'Đang đọc thẻ CCCD... Giữ yên thiết bị'
                    : _state == NfcScanState.error
                        ? 'Chưa đọc được chip CCCD'
                        : 'Đã đọc chip CCCD thành công!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimaryLight,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _state == NfcScanState.idle
                ? (_hasAutoCredentials
                    ? 'Đã nạp khóa bảo mật từ camera • Hãy áp thẻ vào đúng vùng NFC bên dưới'
                    : (_authMode == NfcAuthMode.can
                        ? 'Nhập 6 số CAN in trên thẻ — đầu đọc NFC sẽ tự động bật ngay lập tức.'
                        : 'Bấm nút "Bắt đầu đọc thẻ NFC" bên dưới hoặc quét nhanh dải MRZ.'))
                : _state == NfcScanState.scanning
                    ? 'Giữ thẻ cố định 3 - 5 giây, không xê dịch khỏi vùng ăng-ten'
                    : _state == NfcScanState.error
                        ? (_statusMessage.isNotEmpty
                            ? _statusMessage
                            : 'Vui lòng kiểm tra lại vị trí đặt thẻ và thông tin khóa')
                        : 'Thông tin được đọc trực tiếp từ chip CCCD.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _state == NfcScanState.error
                  ? AppColors.errorText
                  : AppColors.textSecondaryLight,
              fontSize: 12.5,
              height: 1.38,
            ),
          ),
          if (!_isNfcAvailable) ...[
            const SizedBox(height: 12),
            const InlineWarningBanner(
              message:
                  'Cảnh báo: NFC phần cứng chưa được bật trong Cài đặt máy!',
              type: AlertType.error,
              margin: EdgeInsets.zero,
            ),
          ],
          if (_state != NfcScanState.success) ...[
            const SizedBox(height: 12),
            Material(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                onTap: _scrollToPlacementGuide,
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: AppColors.borderLight, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.device_phone_portrait,
                          size: 16,
                          color: tokens.brandPrimaryText,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _quickPlacementSummary,
                            style: const TextStyle(
                              color: AppColors.textPrimaryLight,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Xem sơ đồ',
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          CupertinoIcons.chevron_down,
                          size: 13,
                          color: tokens.brandPrimaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (_state == NfcScanState.scanning) ...[
            const SizedBox(height: 16),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: _scanProgress,
                backgroundColor: AppColors.borderLight,
                valueColor:
                    AlwaysStoppedAnimation<Color>(tokens.brandPrimaryText),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${(_scanProgress * 100).toInt()}%',
              style: TextStyle(
                color: tokens.brandPrimaryText,
                fontWeight: FontWeight.w700,
                fontSize: 13,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlacementGuideCard() {
    return NfcPlacementGuideCard(
      key: _placementGuideKey,
      selectedDevice: _deviceGuide,
      isScanning: _state == NfcScanState.scanning,
      pulseAnimation: _pulseController,
      onDeviceChanged: (device) {
        HapticFeedback.selectionClick();
        setState(() => _deviceGuide = device);
      },
    );
  }

  Widget _buildExtractedDataCard() {
    final data = _chipData;
    if (data == null) return const SizedBox.shrink();
    return CccdExtractedDataCard(
      chipData: data,
      onScanFrontOcr: _openFrontCamera,
      onScanBackOcr: _openMrzCamera,
    );
  }

  /// Form nhập thông tin thẻ thật — Hỗ trợ 2 phương thức: Mã CAN (nhanh nhất) hoặc Thông tin BAC
  Widget _buildCardInfoForm() {
    final tokens = SenThemeTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _whiteCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Segmented auth mode selector
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight, width: 0.8),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _authMode = NfcAuthMode.can);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _authMode == NfcAuthMode.can
                              ? tokens.brandPrimaryDark
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.number_square,
                              size: 14,
                              color: _authMode == NfcAuthMode.can
                                  ? Colors.white
                                  : AppColors.textSecondaryLight,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '6 số CAN (Khuyên dùng)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _authMode == NfcAuthMode.can
                                      ? Colors.white
                                      : AppColors.textSecondaryLight,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _authMode = NfcAuthMode.bac);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 6),
                        decoration: BoxDecoration(
                          color: _authMode == NfcAuthMode.bac
                              ? tokens.brandPrimaryDark
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              CupertinoIcons.creditcard,
                              size: 14,
                              color: _authMode == NfcAuthMode.bac
                                  ? Colors.white
                                  : AppColors.textSecondaryLight,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Thông tin thẻ (BAC)',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: _authMode == NfcAuthMode.bac
                                      ? Colors.white
                                      : AppColors.textSecondaryLight,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Thanh công cụ OCR nhanh: quét mặt trước (12 số & quê quán) + mặt sau (ngày cấp, đặc điểm, MRZ)
          Row(
            children: [
              Expanded(
                child: _buildOcrQuickAction(
                  icon: CupertinoIcons.doc_text_viewfinder,
                  label: _frontOcr != null
                      ? 'Đã quét mặt trước'
                      : 'Quét mặt trước (OCR)',
                  done: _frontOcr != null,
                  onTap: _openFrontCamera,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildOcrQuickAction(
                  icon: CupertinoIcons.camera_fill,
                  label: _backOcr != null
                      ? 'Đã quét mặt sau'
                      : 'Quét mặt sau (MRZ)',
                  done: _backOcr != null,
                  onTap: _openMrzCamera,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (_authMode == NfcAuthMode.can) ...[
            const Text(
              'Mã số CAN (Card Access Number)',
              style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5),
            ),
            const SizedBox(height: 4),
            const Text(
              'Nhập dãy 6 số in ở góc dưới bên phải mặt trước (hoặc sau) thẻ CCCD. Có thể quét thêm mặt trước/sau để lấy đủ Quê quán & Ngày cấp nếu chip khóa bảo mật mở rộng.',
              style: TextStyle(
                  color: AppColors.textSecondaryLight,
                  fontSize: 12,
                  height: 1.38),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _canCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              autofocus: false,
              textAlign: TextAlign.center,
              onChanged: (val) {
                final clean = val.replaceAll(RegExp(r'\D'), '').trim();
                if (clean.length == 6) {
                  FocusScope.of(context).unfocus();
                  _startNfcReading();
                }
              },
              style: TextStyle(
                color: tokens.brandPrimaryText,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: 8,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                hintText: '• • • • • •',
                hintStyle: const TextStyle(
                    color: AppColors.textMutedLight, letterSpacing: 8),
                filled: true,
                fillColor: AppColors.surfaceLight,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(
                      color: AppColors.borderSubtle, width: 0.9),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                      color: tokens.brandPrimary, width: 1.6),
                ),
                counterText: '',
              ),
            ),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Text('Thông tin khóa BAC',
                        style: TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5)),
                    if (_docNumCtrl.text.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.successBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color: AppColors.successBorder, width: 0.8),
                        ),
                        child: const Text('Tự động điền',
                            style: TextStyle(
                                color: AppColors.successText,
                                fontSize: 11,
                                fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _docNumCtrl,
              keyboardType: TextInputType.number,
              maxLength: 12,
              style: const TextStyle(
                color: AppColors.textPrimaryLight,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
              decoration: _lightInputDecoration('Số định danh CCCD (12 số)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _dobCtrl,
                    keyboardType: TextInputType.text,
                    maxLength: 10,
                    style: const TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: _lightInputDecoration('Ngày sinh (DD/MM/YYYY)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _expiryCtrl,
                    keyboardType: TextInputType.text,
                    maxLength: 10,
                    style: const TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                    decoration: _lightInputDecoration('Hạn thẻ (DD/MM/YYYY)'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _lightInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle:
          const TextStyle(color: AppColors.textSecondaryLight, fontSize: 13),
      filled: true,
      fillColor: AppColors.surfaceLight,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.borderSubtle, width: 0.9),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
            color: SenThemeTokens.of(context).brandPrimary, width: 1.5),
      ),
      counterText: '',
    );
  }

  Widget _buildOcrQuickAction({
    required IconData icon,
    required String label,
    required bool done,
    required VoidCallback onTap,
  }) {
    final tokens = SenThemeTokens.of(context);
    final bgColor = done ? AppColors.successBg : tokens.buttonSecondaryBg;
    final borderColor = done
        ? AppColors.successBorder
        : tokens.brandPrimary.withValues(alpha: 0.28);
    final fgColor = done ? AppColors.successText : tokens.brandPrimaryText;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  done ? CupertinoIcons.checkmark_circle_fill : icon,
                  size: 14,
                  color: fgColor,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionBottom() {
    if (_state == NfcScanState.idle || _state == NfcScanState.error) {
      return Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _isCancelling ? null : _startNfcReading,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _isCancelling
                          ? CupertinoIcons.hourglass
                          : CupertinoIcons.radiowaves_right,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isCancelling
                          ? 'Đang đóng phiên NFC...'
                          : 'Bắt đầu đọc thẻ NFC',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.isEkycFlow) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: TextButton.icon(
                onPressed: () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  } else {
                    context.pop();
                  }
                },
                icon: Icon(CupertinoIcons.arrow_right_circle,
                    size: 17,
                    color: SenThemeTokens.of(context).brandPrimaryText),
                label: Text(
                  'Bỏ qua NFC, tiếp tục Quét khuôn mặt (Bước 3)',
                  style: TextStyle(
                      color: SenThemeTokens.of(context).brandPrimaryText,
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5),
                ),
              ),
            ),
          ],
        ],
      );
    } else if (_state == NfcScanState.scanning) {
      return Column(
        children: [
          if (_statusMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondaryLight,
                    fontSize: 12.5,
                    height: 1.38),
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.textPrimaryLight,
                elevation: 0,
                side: const BorderSide(color: AppColors.borderSubtle, width: 1),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _resetReading,
              child: const Text('Hủy bỏ quá trình đọc',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      );
    } else {
      final ctaLabel = widget.isEkycFlow
          ? 'Tiếp tục: Quét khuôn mặt (Bước 3)'
          : 'Lưu thông tin CCCD & Hoàn tất';
      return Column(
        children: [
          if (_statusMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppColors.textSecondaryLight,
                    fontSize: 12.5,
                    height: 1.38),
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.successText,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: () async {
                HapticFeedback.mediumImpact();
                if (_chipData == null) return;
                final persisted = await _ensureChipPersisted(_chipData!);
                if (!mounted) return;
                if (!persisted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'Không thể lưu dữ liệu chip trên thiết bị. Vui lòng thử lại để tránh mất thông tin vừa đọc.'),
                      backgroundColor: AppColors.error,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }
                if (Navigator.of(context).canPop()) {
                  Navigator.of(context).pop(_chipData);
                } else {
                  context.pop(_chipData);
                }
              },
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.checkmark_seal_fill, size: 20),
                    const SizedBox(width: 8),
                    Text(ctaLabel,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: TextButton(
              onPressed: _resetReading,
              child: Text(
                'Quét lại thẻ khác',
                style: TextStyle(
                    color: SenThemeTokens.of(context).brandPrimaryText,
                    fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      );
    }
  }
}

/// Thẻ hiển thị trọn vẹn dữ liệu bóc tách từ Chip CCCD (DG1/DG2/DG11/DG12/DG13/SOD)
/// và thông tin mặt trước/mặt sau thẻ trên nền trắng chuẩn hệ thống.
class CccdExtractedDataCard extends StatelessWidget {
  final CccdChipData chipData;
  final VoidCallback? onScanFrontOcr;
  final VoidCallback? onScanBackOcr;

  const CccdExtractedDataCard({
    super.key,
    required this.chipData,
    this.onScanFrontOcr,
    this.onScanBackOcr,
  });

  String _valOrPlaceholder(String? raw, [String fallback = 'Chưa có dữ liệu']) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    return raw.trim();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final cccd12 = chipData.displayDocumentNumber;
    final hasFull12 = RegExp(r'^\d{12}$').hasMatch(cccd12);
    final docDisplay =
        cccd12.isEmpty ? '—' : (hasFull12 ? cccd12 : '$cccd12 (9 số MRZ)');
    final missingImportantFields =
        (chipData.placeOfOrigin == null || chipData.placeOfOrigin!.isEmpty) ||
            (chipData.issueDate == null || chipData.issueDate!.isEmpty) ||
            (chipData.personalIdentification == null ||
                chipData.personalIdentification!.isEmpty) ||
            !hasFull12;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _whiteCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                        (chipData.sodVerifiedLocally || chipData.sodSignatureValid)
                            ? CupertinoIcons.checkmark_seal_fill
                            : CupertinoIcons.doc_checkmark_fill,
                        color: AppColors.successText,
                        size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (chipData.sodVerifiedLocally || chipData.sodSignatureValid)
                            ? 'Dữ liệu Chip Đã Xác Thực'
                            : 'Dữ liệu Chip Đã Đọc',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: AppColors.successBorder, width: 0.8),
                ),
                child: Text(
                    (chipData.sodVerifiedLocally || chipData.sodSignatureValid)
                        ? 'HỢP LỆ'
                        : (chipData.sodPresent ? 'CHỜ XÁC THỰC' : 'ĐÃ ĐỌC'),
                    style: const TextStyle(
                        color: AppColors.successText,
                        fontSize: 11,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _sectionTitle('1. Thông tin định danh (Chip & CCCD)', tokens),
          _dataRow('Số CCCD (12 số):', docDisplay,
              tabular: true,
              highlight: true,
              highlightColor: tokens.brandPrimaryText),
          if (chipData.oldDocumentNumber != null &&
              chipData.oldDocumentNumber!.isNotEmpty)
            _dataRow('Số CMND cũ:', chipData.oldDocumentNumber!, tabular: true),
          _dataRow('Họ và tên:', _valOrPlaceholder(chipData.fullName, '—')),
          _dataRow('Ngày sinh:', _valOrPlaceholder(chipData.dateOfBirth, '—'),
              tabular: true),
          _dataRow('Giới tính:', _valOrPlaceholder(chipData.gender, '—')),
          _dataRow('Quốc tịch:',
              _valOrPlaceholder(chipData.nationality, 'Việt Nam')),
          if (chipData.ethnicity != null && chipData.ethnicity!.isNotEmpty)
            _dataRow('Dân tộc:', chipData.ethnicity!),
          if (chipData.religion != null && chipData.religion!.isNotEmpty)
            _dataRow('Tôn giáo:', chipData.religion!),
          const SizedBox(height: 12),
          _hairlineDivider(),
          const SizedBox(height: 12),
          _sectionTitle('2. Quê quán, Cư trú & Nhân thân (EF.DG13)', tokens),
          _dataRow(
            'Quê quán:',
            _valOrPlaceholder(chipData.placeOfOrigin,
                'Chưa đọc được từ chip / cần quét mặt trước'),
          ),
          _dataRow(
            'Nơi thường trú:',
            _valOrPlaceholder(chipData.placeOfResidence, '—'),
          ),
          if (chipData.fatherName != null && chipData.fatherName!.isNotEmpty)
            _dataRow('Họ tên cha:', chipData.fatherName!),
          if (chipData.motherName != null && chipData.motherName!.isNotEmpty)
            _dataRow('Họ tên mẹ:', chipData.motherName!),
          if (chipData.spouseName != null && chipData.spouseName!.isNotEmpty)
            _dataRow('Họ tên vợ/chồng:', chipData.spouseName!),
          const SizedBox(height: 12),
          _hairlineDivider(),
          const SizedBox(height: 12),
          _sectionTitle('3. Thông tin mặt sau & Ngày tạo/cấp', tokens),
          _dataRow(
            'Ngày cấp:',
            _valOrPlaceholder(
                chipData.issueDate, 'Chưa đọc được (chạm Quét mặt sau)'),
            tabular: true,
          ),
          _dataRow(
              'Có giá trị đến:', _valOrPlaceholder(chipData.expiryDate, '—'),
              tabular: true),
          _dataRow(
            'Nơi cấp:',
            _valOrPlaceholder(chipData.issuingAuthority,
                'Cục Cảnh sát QLHC về TTXH (C06 - BCA)'),
          ),
          _dataRow(
            'Đặc điểm nhận dạng:',
            _valOrPlaceholder(chipData.personalIdentification,
                'Chưa đọc được (chip/OCR mặt sau)'),
          ),
          _dataRow(
              'Ngày tạo / đọc chip:', _valOrPlaceholder(chipData.readAt, '—'),
              tabular: true),
          if (chipData.mrzRawLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Chuỗi MRZ mặt sau (ICAO TD1):',
              style: TextStyle(
                  color: AppColors.textSecondaryLight,
                  fontSize: 12,
                  fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight, width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: chipData.mrzRawLines
                    .map(
                      (line) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1),
                        child: Text(
                          line,
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontFamily: 'monospace',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                            height: 1.35,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
          ] else
            _dataRow('Chuỗi MRZ mặt sau:', 'Chưa có dữ liệu MRZ'),
          const SizedBox(height: 12),
          _hairlineDivider(),
          const SizedBox(height: 12),
          _sectionTitle('4. Phần cứng Chip & Bảo mật', tokens),
          _dataRow(
              'Ảnh chân dung chip (DG2):',
              chipData.facePhotoBytes != null
                  ? 'Đã trích xuất (${chipData.facePhotoBytes!.lengthInBytes} bytes)'
                  : 'Không có',
              tabular: true),
          if (chipData.facePhotoBytes != null) ...[
            const SizedBox(height: 10),
            Center(
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.successBorder, width: 1),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    chipData.facePhotoBytes!,
                    width: 90,
                    height: 120,
                    fit: BoxFit.cover,
                    cacheWidth: 270,
                    errorBuilder: (_, __, ___) => Container(
                      width: 90,
                      height: 120,
                      color: AppColors.surfaceLight,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(6),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.person_crop_rectangle,
                              color: AppColors.textSecondaryLight, size: 28),
                          SizedBox(height: 6),
                          Text(
                            'Ảnh DG2 (.jp2)\nchờ đối soát AI',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondaryLight,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (chipData.chipAuthMethod != null &&
              chipData.chipAuthMethod!.isNotEmpty)
            _dataRow('Kênh giải mã Chip:', chipData.chipAuthMethod!),
          _dataRow(
            'Nhóm dữ liệu đọc được:',
            chipData.dataGroupsRead.isNotEmpty
                ? chipData.dataGroupsRead.join(', ')
                : (chipData.dg13Present ? 'DG1, DG2, DG13' : 'DG1, DG2'),
          ),
          _dataRow(
            'Chữ ký số SOD:',
            chipData.sodVerifiedLocally
                ? 'Đã xác thực chữ ký số PKI'
                : (chipData.sodPresent
                    ? 'Có EF.SOD (chờ đối soát PKI)'
                    : (chipData.sodSignatureValid
                        ? 'Nguyên vẹn'
                        : 'Chưa xác thực')),
          ),
          if (chipData.paEvidence != null &&
              chipData.paEvidence!.isNotEmpty) ...[
            _dataRow(
              'Chứng cứ PA (PKI):',
              _formatPaEvidenceSummary(chipData.paEvidence!),
            ),
          ],
          if (missingImportantFields &&
              (onScanFrontOcr != null || onScanBackOcr != null)) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.buttonSecondaryBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: tokens.brandPrimary.withValues(alpha: 0.25),
                    width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Thẻ mới hoặc chip hạn chế EF.DG13? Chụp bổ sung mặt thẻ để điền đủ 12 số CCCD, Quê quán, Ngày cấp & Đặc điểm mặt sau:',
                    style: TextStyle(
                        color: tokens.brandPrimaryText,
                        fontSize: 12,
                        height: 1.38),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (onScanFrontOcr != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onScanFrontOcr,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: tokens.buttonOutlinedFg,
                              side: BorderSide(
                                  color: tokens.buttonOutlinedBorder,
                                  width: 1.0),
                              minimumSize: const Size(0, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(CupertinoIcons.doc_text_viewfinder,
                                size: 14),
                            label: const Text('Quét mặt trước',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                      if (onScanFrontOcr != null && onScanBackOcr != null)
                        const SizedBox(width: 8),
                      if (onScanBackOcr != null)
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onScanBackOcr,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: tokens.buttonOutlinedFg,
                              side: BorderSide(
                                  color: tokens.buttonOutlinedBorder,
                                  width: 1.0),
                              minimumSize: const Size(0, 44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(CupertinoIcons.camera_fill,
                                size: 14),
                            label: const Text('Quét mặt sau',
                                style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _formatPaEvidenceSummary(Map<String, dynamic> paEvidence) {
    final dgs = paEvidence['dataGroups'];
    final dgKeys = dgs is Map ? dgs.keys.map((e) => e.toString()).toList() : const <String>[];
    final hasSod = paEvidence['sodBytes'] != null;
    if (hasSod && dgKeys.isNotEmpty) {
      return 'Đủ EF.SOD + ${dgKeys.join(', ')} (sẵn sàng đối soát CSCA)';
    }
    if (hasSod) {
      return 'Có EF.SOD (chờ đối soát CSCA)';
    }
    return 'Thiếu EF.SOD';
  }

  Widget _sectionTitle(String title, SenThemeTokens tokens) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        title,
        style: TextStyle(
          color: tokens.brandPrimaryText,
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.15,
        ),
      ),
    );
  }

  Widget _hairlineDivider() {
    return const Divider(
      height: 1,
      thickness: 0.8,
      color: AppColors.dividerLight,
    );
  }

  Widget _dataRow(
    String label,
    String value, {
    bool tabular = false,
    bool highlight = false,
    Color? highlightColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondaryLight,
                fontSize: 12,
                height: 1.38,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.end,
              softWrap: true,
              style: TextStyle(
                color: highlight
                    ? (highlightColor ?? AppColors.textPrimaryLight)
                    : AppColors.textPrimaryLight,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12.5,
                height: 1.38,
                fontFeatures:
                    tabular ? const [FontFeature.tabularFigures()] : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration _whiteCardDecoration({
  double radius = 20,
  Color borderColor = AppColors.borderLight,
}) {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor, width: 0.8),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.035),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  );
}

/// Card hướng dẫn đặt thẻ CCCD đúng vùng ăng-ten NFC với sơ đồ trực quan
/// hỗ trợ Samsung / Android (giữa lưng), iPhone (đỉnh máy) và Xiaomi / OPPO (dưới camera).
class NfcPlacementGuideCard extends StatelessWidget {
  final NfcDeviceGuide selectedDevice;
  final bool isScanning;
  final Animation<double>? pulseAnimation;
  final ValueChanged<NfcDeviceGuide>? onDeviceChanged;

  const NfcPlacementGuideCard({
    super.key,
    required this.selectedDevice,
    this.isScanning = false,
    this.pulseAnimation,
    this.onDeviceChanged,
  });

  String get _zoneTag {
    switch (selectedDevice) {
      case NfcDeviceGuide.samsungAndroid:
        return 'VÙNG GIỮA LƯNG MÁY';
      case NfcDeviceGuide.iphone:
        return 'VÙNG ĐỈNH LƯNG MÁY';
      case NfcDeviceGuide.xiaomiOppo:
        return 'VÙNG DƯỚI CỤM CAMERA';
    }
  }

  String get _headline {
    switch (selectedDevice) {
      case NfcDeviceGuide.samsungAndroid:
        return 'Áp mặt chip CCCD vào giữa lưng điện thoại';
      case NfcDeviceGuide.iphone:
        return 'Chạm cạnh trên thẻ vào đỉnh lưng iPhone';
      case NfcDeviceGuide.xiaomiOppo:
        return 'Đặt thẻ áp sát ngay dưới cụm camera sau';
    }
  }

  String get _bulletPrimary {
    switch (selectedDevice) {
      case NfcDeviceGuide.samsungAndroid:
        return '• Phù hợp cho Samsung Galaxy, Google Pixel và đa số điện thoại Android.';
      case NfcDeviceGuide.iphone:
        return '• Đưa phần đầu mặt có chip CCCD chạm vào mép trên của iPhone cạnh camera.';
      case NfcDeviceGuide.xiaomiOppo:
        return '• Phù hợp cho Xiaomi, Redmi, OPPO, realme và vivo có cuộn NFC phía trên.';
    }
  }

  String get _bulletSecondary {
    switch (selectedDevice) {
      case NfcDeviceGuide.samsungAndroid:
        return '• Đặt ngang thẻ ở chính giữa mặt lưng, giữ cố định 3 - 5 giây.';
      case NfcDeviceGuide.iphone:
        return '• Giữ yên tại đỉnh máy cho tới khi iOS hiển thị dấu tích hoàn tất.';
      case NfcDeviceGuide.xiaomiOppo:
        return '• Nếu sau 3 giây chưa nhận, hãy nhích nhẹ thẻ lên sát viền dưới camera.';
    }
  }

  String get _step2Subtitle {
    switch (selectedDevice) {
      case NfcDeviceGuide.samsungAndroid:
        return 'Áp phẳng mặt có chip vàng của CCCD vào chính giữa lưng máy.';
      case NfcDeviceGuide.iphone:
        return 'Chạm cạnh trên thẻ CCCD vào đỉnh lưng iPhone ngay cạnh cụm camera.';
      case NfcDeviceGuide.xiaomiOppo:
        return 'Áp mặt gắn chip CCCD sát ngay phía dưới cụm camera sau.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final Animation<double> anim =
        pulseAnimation ?? const AlwaysStoppedAnimation<double>(0.0);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _whiteCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.buttonSecondaryBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: tokens.brandPrimary.withValues(alpha: 0.25),
                      width: 0.8),
                ),
                child: Icon(
                  CupertinoIcons.radiowaves_right,
                  color: tokens.brandPrimaryText,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hướng dẫn đặt thẻ đúng vị trí NFC',
                      style: TextStyle(
                        color: AppColors.textPrimaryLight,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Chọn dòng máy để xem đúng vùng đặt chip CCCD',
                      style: TextStyle(
                        color: AppColors.textSecondaryLight,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Bộ chọn dòng máy (Samsung/Android, iPhone, Xiaomi/OPPO)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight, width: 0.8),
            ),
            child: Row(
              children: [
                _buildDeviceTab(
                  label: 'Samsung',
                  guide: NfcDeviceGuide.samsungAndroid,
                  tokens: tokens,
                ),
                const SizedBox(width: 4),
                _buildDeviceTab(
                  label: 'iPhone',
                  guide: NfcDeviceGuide.iphone,
                  tokens: tokens,
                ),
                const SizedBox(width: 4),
                _buildDeviceTab(
                  label: 'Xiaomi / OPPO',
                  guide: NfcDeviceGuide.xiaomiOppo,
                  tokens: tokens,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Sơ đồ trực quan lưng máy + thẻ CCCD gắn chip
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight, width: 0.8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 108,
                  height: 154,
                  child: AnimatedBuilder(
                    animation: anim,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _NfcPlacementPainter(
                          device: selectedDevice,
                          isScanning: isScanning,
                          pulseValue: anim.value,
                          accentColor: tokens.brandPrimaryText,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: tokens.buttonSecondaryBg,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                              color:
                                  tokens.brandPrimary.withValues(alpha: 0.25),
                              width: 0.8),
                        ),
                        child: Text(
                          _zoneTag,
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _headline,
                        style: const TextStyle(
                          color: AppColors.textPrimaryLight,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          height: 1.32,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _bulletPrimary,
                        style: const TextStyle(
                          color: AppColors.textSecondaryLight,
                          fontSize: 11.5,
                          height: 1.38,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _bulletSecondary,
                        style: const TextStyle(
                          color: AppColors.textSecondaryLight,
                          fontSize: 11.5,
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),
          const Divider(
            height: 1,
            thickness: 0.8,
            color: AppColors.dividerLight,
          ),
          const SizedBox(height: 14),

          _buildStepRow(
            step: '1',
            title: 'Tháo ốp lưng dày hoặc vòng kim loại',
            subtitle:
                'Ốp chống sốc dày, ốp ví da hoặc vòng nam châm MagSafe có thể làm yếu tín hiệu sóng NFC.',
            tokens: tokens,
          ),
          const SizedBox(height: 12),
          _buildStepRow(
            step: '2',
            title: 'Áp sát mặt gắn chip CCCD đúng vị trí',
            subtitle: _step2Subtitle,
            tokens: tokens,
          ),
          const SizedBox(height: 12),
          _buildStepRow(
            step: '3',
            title: 'Giữ cố định trong 3 - 5 giây khi máy rung',
            subtitle:
                'Không nhấc hoặc trượt thẻ khi hệ thống đang đọc ảnh chân dung DG2 và dữ liệu trên chip.',
            tokens: tokens,
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceTab({
    required String label,
    required NfcDeviceGuide guide,
    required SenThemeTokens tokens,
  }) {
    final selected = selectedDevice == guide;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onDeviceChanged?.call(guide);
          },
          borderRadius: BorderRadius.circular(9),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                border: selected
                    ? Border.all(
                        color: tokens.brandPrimary.withValues(alpha: 0.35),
                        width: 0.9)
                    : null,
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected
                        ? tokens.brandPrimaryText
                        : AppColors.textSecondaryLight,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepRow({
    required String step,
    required String title,
    required String subtitle,
    required SenThemeTokens tokens,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: tokens.buttonSecondaryBg,
            shape: BoxShape.circle,
            border: Border.all(
                color: tokens.brandPrimary.withValues(alpha: 0.28), width: 0.9),
          ),
          child: Center(
            child: Text(
              step,
              style: TextStyle(
                color: tokens.brandPrimaryText,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondaryLight,
                  fontSize: 12,
                  height: 1.38,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NfcPlacementPainter extends CustomPainter {
  final NfcDeviceGuide device;
  final bool isScanning;
  final double pulseValue;
  final Color accentColor;

  const _NfcPlacementPainter({
    required this.device,
    required this.isScanning,
    required this.pulseValue,
    required this.accentColor,
  });

  static final Paint _phoneShadowPaint = Paint()
    ..color = Colors.black.withValues(alpha: 0.06);
  static final Paint _whitePaint = Paint()..color = Colors.white;
  static final Paint _phoneBorderPaint = Paint()
    ..color = AppColors.borderSubtle
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static final Paint _camBgPaint = Paint()..color = AppColors.textPrimaryLight;
  static final Paint _lensPaint = Paint()..color = AppColors.textSecondaryLight;
  static final Paint _pulsePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static final Paint _haloFillPaint = Paint();
  static final Paint _haloRingPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;
  static final Paint _waveArcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = 1.6;
  static final Paint _cardShadowPaint = Paint();
  static final Paint _cardFillPaint = Paint()
    ..color = Colors.white.withValues(alpha: 0.96);
  static final Paint _cardStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;
  static final Paint _chipFillPaint = Paint()..color = AppColors.warning;
  static final Paint _chipStrokePaint = Paint()
    ..color = const Color(0xFFB45309)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.7;
  static final Paint _mutedBarPaint = Paint()..color = AppColors.borderSubtle;
  static final Paint _primaryBarPaint = Paint();
  static final Paint _chipPinPaint = Paint()..color = const Color(0xFF78350F);

  @override
  void paint(Canvas canvas, Size size) {
    final bool isIphone = device == NfcDeviceGuide.iphone;
    final bool isXiaomi = device == NfcDeviceGuide.xiaomiOppo;

    const double phoneLeft = 20.0;
    final double phoneTop = isIphone ? 24.0 : 10.0;
    const double phoneWidth = 68.0;
    const double phoneHeight = 122.0;

    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(phoneLeft, phoneTop, phoneWidth, phoneHeight),
      const Radius.circular(13),
    );

    canvas.drawRRect(phoneRect.shift(const Offset(0, 3)), _phoneShadowPaint);

    canvas.drawRRect(phoneRect, _whitePaint);
    canvas.drawRRect(phoneRect, _phoneBorderPaint);

    // Cụm camera góc trên bên trái
    final camRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(phoneLeft + 7, phoneTop + 7, 19, 23),
      const Radius.circular(6),
    );
    canvas.drawRRect(camRect, _camBgPaint);
    canvas.drawCircle(
        Offset(phoneLeft + 13.5, phoneTop + 13.5), 3.0, _lensPaint);
    canvas.drawCircle(
        Offset(phoneLeft + 13.5, phoneTop + 23.0), 3.0, _lensPaint);

    final Offset nfcCenter = isIphone
        ? Offset(phoneLeft + phoneWidth * 0.56, phoneTop + 6)
        : isXiaomi
            ? Offset(phoneLeft + phoneWidth * 0.54, phoneTop + 42)
            : Offset(
                phoneLeft + phoneWidth * 0.5, phoneTop + phoneHeight * 0.54);

    if (isScanning) {
      final outerPulseRadius = 15.0 + (pulseValue * 11.0);
      _pulsePaint.color =
          accentColor.withValues(alpha: (1.0 - pulseValue) * 0.35);
      canvas.drawCircle(nfcCenter, outerPulseRadius, _pulsePaint);
    }

    _haloFillPaint.color = accentColor.withValues(alpha: 0.08);
    _haloRingPaint.color = accentColor.withValues(alpha: 0.32);
    _waveArcPaint.color = accentColor.withValues(alpha: 0.65);
    _cardShadowPaint.color = accentColor.withValues(alpha: 0.14);
    _cardStrokePaint.color = accentColor;
    _primaryBarPaint.color = accentColor.withValues(alpha: 0.72);

    canvas.drawCircle(nfcCenter, 20, _haloFillPaint);
    canvas.drawCircle(nfcCenter, 14, _haloRingPaint);
    canvas.drawArc(
      Rect.fromCircle(center: nfcCenter, radius: 9),
      -math.pi * 0.75,
      math.pi * 0.5,
      false,
      _waveArcPaint,
    );

    const cardWidth = 74.0;
    const cardHeight = 46.0;
    final Offset cardCenter = isIphone
        ? Offset(nfcCenter.dx, phoneTop + 8)
        : Offset(nfcCenter.dx, nfcCenter.dy + 6);
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: cardCenter, width: cardWidth, height: cardHeight),
      const Radius.circular(7),
    );

    canvas.drawRRect(cardRect.shift(const Offset(0, 2)), _cardShadowPaint);
    canvas.drawRRect(cardRect, _cardFillPaint);
    canvas.drawRRect(cardRect, _cardStrokePaint);

    // Chip vàng trên CCCD
    final chipLeft = cardRect.left + 10;
    final chipTop = cardRect.top + 16;
    final chipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(chipLeft, chipTop, 13, 10),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(chipRect, _chipFillPaint);
    canvas.drawRRect(chipRect, _chipStrokePaint);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cardRect.left + 29, cardRect.top + 14, 34, 3.5),
        const Radius.circular(2),
      ),
      _primaryBarPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cardRect.left + 29, cardRect.top + 22, 28, 3),
        const Radius.circular(2),
      ),
      _mutedBarPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cardRect.left + 29, cardRect.top + 29, 22, 3),
        const Radius.circular(2),
      ),
      _mutedBarPaint,
    );

    canvas.drawCircle(
      Offset(chipLeft + 6.5, chipTop + 5),
      2.1,
      _chipPinPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _NfcPlacementPainter oldDelegate) {
    return oldDelegate.device != device ||
        oldDelegate.isScanning != isScanning ||
        oldDelegate.pulseValue != pulseValue ||
        oldDelegate.accentColor != accentColor;
  }
}

class _NfcCircularProgressPainter extends CustomPainter {
  final double progress;
  final double pulseValue;
  final bool isWaitingForTag;
  final Color ringColor;
  final Color trackColor;

  const _NfcCircularProgressPainter({
    required this.progress,
    required this.pulseValue,
    required this.isWaitingForTag,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    const strokeWidth = 5.5;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final sweepPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(center: center, radius: radius);
    if (isWaitingForTag) {
      final startAngle = -math.pi / 2 + (pulseValue * math.pi * 0.6);
      const waitSweep = math.pi * 0.55;
      canvas.drawArc(
        rect,
        startAngle,
        waitSweep,
        false,
        sweepPaint
          ..color = ringColor.withValues(alpha: 0.72 + (pulseValue * 0.28)),
      );
      return;
    }

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * clamped,
        false,
        sweepPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NfcCircularProgressPainter old) =>
      old.progress != progress ||
      old.pulseValue != pulseValue ||
      old.isWaitingForTag != isWaitingForTag ||
      old.ringColor != ringColor ||
      old.trackColor != trackColor;
}

class _NfcBackdropHintPainter extends CustomPainter {
  final double pulse;

  const _NfcBackdropHintPainter({required this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeJoin = StrokeJoin.round;

    final phoneRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.14, size.height * 0.10, 44, 72),
      const Radius.circular(8),
    );
    canvas.drawRRect(phoneRect, stroke);

    final shift = (1.0 - pulse) * 4.0;
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.52 + shift, size.height * 0.28, 52, 34),
      const Radius.circular(5),
    );
    canvas.drawRRect(cardRect, stroke);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
            size.width * 0.52 + shift + 8, size.height * 0.28 + 11, 10, 8),
        const Radius.circular(2),
      ),
      stroke,
    );

    final wavePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25 + (pulse * 0.20))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    final waveOrigin = Offset(size.width * 0.44, size.height * 0.45);
    for (int i = 0; i < 2; i++) {
      final r = 7.0 + i * 6.0;
      canvas.drawArc(
        Rect.fromCircle(center: waveOrigin, radius: r),
        -math.pi * 0.35,
        math.pi * 0.70,
        false,
        wavePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _NfcBackdropHintPainter old) => old.pulse != pulse;
}
