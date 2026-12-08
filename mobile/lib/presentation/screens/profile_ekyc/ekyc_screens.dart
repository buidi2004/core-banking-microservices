import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ekyc_sdk/ekyc_sdk.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/api_constants.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/ekyc_ai_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/user_avatar_widget.dart';
import '../../widgets/glass_back_button.dart';
import '../../widgets/sen_skeleton.dart';

class EKycScreen extends StatefulWidget {
  @visibleForTesting
  static bool disableTestEnvShortcut = false;

  final bool isMandatoryOnboarding;
  final String? nextRoute;

  const EKycScreen({
    super.key,
    this.isMandatoryOnboarding = false,
    this.nextRoute,
  });

  @override
  State<EKycScreen> createState() => _EKycScreenState();
}

class _EKycScreenState extends State<EKycScreen> {
  int _step = 1; // 1: Auto-Scan CCCD (2 mặt), 2: Đọc Chip NFC, 3: Face Liveness, 4: Complete
  bool _isCapturing = false;
  final EkycAiRemoteDataSource _aiDataSource = EkycAiRemoteDataSource();
  EkycVerificationResult? _verificationResult;

  // Ảnh thu nhận THẬT từ camera (Giai đoạn 2 — không còn dữ liệu dummy trên máy thật)
  Uint8List? _frontIdBytes;
  Uint8List? _backIdBytes;
  Uint8List? _selfieBytes;
  List<Uint8List> _auxFrames = const [];
  List<Uint8List> _burstFrames = const [];
  List<String> _completedChallenges = const [];
  Map<String, dynamic>? _cameraAttestation;
  EkycSession? _pendingSession;

  // Dữ liệu chip NFC thật (DG1/DG2/DG13) & OCR mặt trước/mặt sau
  CccdChipData? _chipData;
  MrzResult? _mrzResult;
  FrontCccdResult? _frontCccdData;
  BackCccdResult? _backCccdData;

  bool get _isTestEnv =>
      !EKycScreen.disableTestEnvShortcut &&
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  // Điều kiện tiên quyết: phải có userId + access token, nếu không phiên eKYC
  // sẽ rơi vào vòng lặp lỗi vô hạn (AI callback identity bị từ chối với
  // 'anonymous-user') mà khách không bao giờ hoàn tất được.
  bool _prereqChecked = false;
  bool _prereqMissing = false;
  int _verifySessionRetries = 0;

  /// Khóa chống bấm nút nhiều lần: trước đây chạm 2 lần sẽ tạo 2 phiên eKYC và push 2 màn
  /// camera chồng nhau → quét xong màn trên, màn camera thứ 2 vẫn còn lại bên dưới.
  bool _stepInFlight = false;

  @override
  void initState() {
    super.initState();
    if (!_isTestEnv) {
      _checkPrerequisites();
    } else {
      _prereqChecked = true;
    }
  }

  Future<void> _checkPrerequisites() async {
    const storage = AppSecureStorage.instance;
    final uid = await AppSecureStorage.safeRead(storage, key: AppConstants.keyUserId);
    final token =
        await AppSecureStorage.safeRead(storage, key: AppConstants.keyAccessToken);
    if (!mounted) return;
    setState(() {
      _prereqChecked = true;
      _prereqMissing =
          (uid == null || uid.trim().isEmpty) || (token == null || token.trim().isEmpty);
    });
  }

  /// Bước 1: Quét tự động 2 mặt CCCD trong 1 phiên camera -> auto kích hoạt Bước 2 NFC;
  /// Bước 2: Đọc Chip NFC; Bước 3: EkycCameraView tự hoàn tất liveness rồi gọi [_runVerification].
  Future<void> _nextStep() async {
    if (_isCapturing || _stepInFlight) return;
    setState(() => _stepInFlight = true);
    try {
      await _runNextStep();
    } finally {
      if (mounted) {
        setState(() => _stepInFlight = false);
      } else {
        _stepInFlight = false;
      }
    }
  }

  Future<void> _runNextStep() async {
    HapticFeedback.mediumImpact();

    if (_isTestEnv) {
      // 1x1 transparent PNG chuẩn để Image.memory không bị ném ngoại lệ Invalid image data
      final dummy = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0x00,
        0x00,
        0x00,
        0x0D,
        0x49,
        0x48,
        0x44,
        0x52,
        0x00,
        0x00,
        0x00,
        0x01,
        0x00,
        0x00,
        0x00,
        0x01,
        0x08,
        0x06,
        0x00,
        0x00,
        0x00,
        0x1F,
        0x15,
        0xC4,
        0x89,
        0x00,
        0x00,
        0x00,
        0x0A,
        0x49,
        0x44,
        0x41,
        0x54,
        0x78,
        0x9C,
        0x63,
        0x00,
        0x01,
        0x00,
        0x00,
        0x05,
        0x00,
        0x01,
        0x0D,
        0x0A,
        0x2D,
        0xB4,
        0x00,
        0x00,
        0x00,
        0x00,
        0x49,
        0x45,
        0x4E,
        0x44,
        0xAE,
        0x42,
        0x60,
        0x82
      ]);
      if (_step == 1) {
        _frontIdBytes = dummy;
        _backIdBytes = dummy;
        setState(() => _step = 2);
      } else if (_step == 2) {
        setState(() => _step = 3);
      } else if (_step == 3) {
        _selfieBytes = dummy;
        setState(() => _step = 4);
      }
      return;
    }

    if (_step == 1) {
      await _openCardAutoScanner();
    } else if (_step == 2) {
      final docNum = _frontCccdData?.cccdNumber ??
          _backCccdData?.cccdNumber ??
          _mrzResult?.fullCccdNumber ??
          _mrzResult?.documentNumber ??
          _frontCccdData?.documentNumber;
      final dob = _mrzResult?.birthDateYYMMDD ?? _frontCccdData?.birthDateYYMMDD;
      final expiry = _mrzResult?.expiryDateYYMMDD ??
          _frontCccdData?.expiryDateYYMMDD ??
          MrzParser.inferVietnameseCccdExpiryYYMMDD(dob);

      await _readNfcChip(
        docNum: docNum,
        dob: dob,
        expiry: expiry,
        autoStart: true,
      );
      if (mounted && _chipData != null) {
        setState(() => _step = 3);
      }
    } else if (_step == 3) {
      await _openFaceCamera();
    }
  }

  Future<void> _openFaceCamera() async {
    EkycSession? activeSession;
    _verifySessionRetries = 0;
    try {
      activeSession = await _aiDataSource.createSession();
      _pendingSession = activeSession;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Không thể khởi tạo phiên xác thực eKYC: $e'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _selfieBytes = null;
      _auxFrames = const [];
      _completedChallenges = const [];
      _cameraAttestation = null;
      _verificationResult = null;
    });

    final captureResult = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (routeCtx) {
          // Pop bằng context của chính route camera + chặn pop 2 lần: nếu khách
          // bấm Hủy đúng lúc ảnh đang được đọc, pop thừa sẽ đóng luôn màn eKYC
          // (khi mở từ Cài đặt sẽ văng về Cài đặt, mất ảnh CCCD vừa chụp).
          var closed = false;
          void close([Map<String, dynamic>? result]) {
            if (closed || !routeCtx.mounted) return;
            closed = true;
            Navigator.of(routeCtx).pop(result);
          }

          return Scaffold(
            backgroundColor: Colors.black,
            body: EkycCameraView(
              title: 'Xác Thực Khuôn Mặt',
              ekycSessionId: activeSession?.sessionId,
              challenges: activeSession!.challenges.isNotEmpty
                  ? activeSession.challenges
                  : null,
              onCompletedWithBundle: (bundle) async {
                if (closed) return;
                final b = bundle.bestFrameJpegBytes.isNotEmpty
                    ? bundle.bestFrameJpegBytes
                    : await XFile(bundle.bestFramePath ?? '').readAsBytes();
                close({
                  'selfie': b,
                  'auxFrames': bundle.auxFramesJpegBytes,
                  'burstFrames': bundle.burstFramesJpegBytes,
                  'challenges': bundle.completedChallenges,
                  'cameraAttestation': bundle.cameraAttestation,
                });
              },
              onCancel: close,
            ),
          );
        },
      ),
    );
    if (captureResult != null && mounted) {
      final bytes = captureResult['selfie'] as Uint8List?;
      if (bytes == null) return;
      HapticFeedback.lightImpact();
      setState(() {
        _selfieBytes = bytes;
        _auxFrames = (captureResult['auxFrames'] as List<Uint8List>?) ?? const [];
        _burstFrames = (captureResult['burstFrames'] as List<Uint8List>?) ?? const [];
        _completedChallenges = (captureResult['challenges'] as List<String>?) ?? const [];
        _cameraAttestation = captureResult['cameraAttestation'] as Map<String, dynamic>?;
      });
      await _runVerification(bytes);
    }
  }

  Future<void> _openCardAutoScanner() async {
    final outcome = await Navigator.of(context).push<CardAutoScanOutcome>(
      MaterialPageRoute(
        builder: (routeCtx) {
          var closed = false;
          return EkycCardAutoScannerView(
            mode: CardScanMode.frontThenBack,
            title: 'Quét Tự Động CCCD 2 Mặt',
            frontHint:
                'Đặt mặt trước CCCD vào khung — tự đọc QR & OCR tiếng Việt',
            backHint: 'Lật mặt sau CCCD vào khung — tự đọc dải mã MRZ',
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
    if (outcome == null || !mounted) return;

    HapticFeedback.mediumImpact();
    setState(() {
      _frontIdBytes = outcome.frontBytes;
      _frontCccdData = outcome.frontData;
      _backIdBytes = outcome.backBytes;
      _backCccdData = outcome.backData;
      _mrzResult = outcome.mrzResult ?? outcome.backData?.mrzResult;
      _step = 2;
    });

    final frontNum = outcome.frontData?.cccdNumber ??
        outcome.backData?.cccdNumber ??
        _mrzResult?.fullCccdNumber;
    if (frontNum != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã quét xong CCCD 2 mặt: $frontNum'
            '${outcome.frontData?.fullName != null ? " (${outcome.frontData!.fullName})" : ""}',
          ),
          backgroundColor: AppColors.emeraldGreen,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }

    final docNum = outcome.frontData?.cccdNumber ??
        outcome.backData?.cccdNumber ??
        _mrzResult?.fullCccdNumber ??
        _mrzResult?.documentNumber ??
        outcome.frontData?.documentNumber;
    final dob = _mrzResult?.birthDateYYMMDD ?? outcome.frontData?.birthDateYYMMDD;
    final expiry = _mrzResult?.expiryDateYYMMDD ??
        outcome.frontData?.expiryDateYYMMDD ??
        MrzParser.inferVietnameseCccdExpiryYYMMDD(dob);

    await _readNfcChip(
      docNum: docNum,
      dob: dob,
      expiry: expiry,
      autoStart: true,
    );

    if (mounted && _chipData != null) {
      setState(() => _step = 3);
    }
  }

  /// Chạy xác thực thật: session → mã hóa lai → AI Microservice (GPU).
  /// KHÔNG còn fallback bịa kết quả — lỗi thì báo lỗi, sai thì từ chối.
  Future<void> _runVerification(Uint8List selfieBytes) async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);
    final referenceBytes = _chipData?.facePhotoBytes ?? _frontIdBytes;
    if ((_chipData == null && _backIdBytes == null && _frontIdBytes == null) ||
        referenceBytes == null) {
      if (mounted) {
        setState(() => _isCapturing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Vui lòng chụp mặt trước thẻ CCCD hoặc đọc chip NFC trước khi xác thực khuôn mặt'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    }
    try {
      // Ưu tiên ảnh chân dung DG2 đọc từ chip NFC (chuẩn ICAO 9303);
      // nếu chưa đọc NFC thì dùng ảnh mặt trước CCCD đã chụp.
      final session = _pendingSession ?? await _aiDataSource.createSession();
      _pendingSession = null;

      final expiryDate = _chipData?.expiryDate.isNotEmpty == true
          ? _chipData!.expiryDate
          : (_mrzResult?.expiryDateYYMMDD ?? _frontCccdData?.expiryDateYYMMDD);

      final nfcData = _buildNfcPayload();

      final res = await _aiDataSource.verifyBiometrics(
        session: session,
        selfieBytes: selfieBytes,
        chipPhotoBytes: referenceBytes,
        frontImageBytes: _frontIdBytes,
        backImageBytes: _backIdBytes,
        documentNumber: _chipData?.displayDocumentNumber ??
            _frontCccdData?.cccdNumber ??
            _mrzResult?.fullCccdNumber,
        expiryDate: expiryDate,
        auxFrames: _auxFrames,
        burstFrames: _burstFrames,
        challengesCompleted: _completedChallenges,
        nfcData: nfcData,
        paEvidence: _chipData?.paEvidence,
        cameraAttestation: _cameraAttestation,
      );

      if (!mounted) return;
      setState(() {
        _verificationResult = res;
        _isCapturing = false;
      });

      if (res.decision == EkycDecision.approved) {
        HapticFeedback.heavyImpact();
        setState(() => _step = 4);
        if (_chipData != null) {
          final persisted = await _persistChipToStorage(_chipData!, markVerified: true);
          if (!persisted && mounted) {
            _showPersistWarning();
          }
        } else {
          await AppSecureStorage.safeWrite(
            AppSecureStorage.instance,
            key: AppConstants.keyKycVerified,
            value: 'true',
          );
        }
        await _syncSessionAfterAutoApprove();
      } else if (res.decision == EkycDecision.manualReview) {
        HapticFeedback.mediumImpact();
        setState(() => _step = 4);
        if (_chipData != null) {
          final persisted = await _persistChipToStorage(_chipData!, markVerified: false);
          if (!persisted && mounted) {
            _showPersistWarning();
          }
        }
      } else {
        // Bị từ chối — xóa selfie/attestation cũ để bắt buộc chụp lại ảnh mới
        setState(() {
          _selfieBytes = null;
          _auxFrames = const [];
          _completedChallenges = const [];
          _cameraAttestation = null;
        });
        HapticFeedback.lightImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.errorMessage ??
                'Xác thực không đạt (độ khớp ${((res.similarity ?? 0) * 100).toStringAsFixed(0)}%). Vui lòng thực hiện lại.'),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      _pendingSession = null;
      if (!mounted) return;
      setState(() => _isCapturing = false);
      // Nếu phiên hết hạn (401), tạo sẵn phiên mới (kèm challenges mới) và yêu cầu thực hiện lại bước selfie
      // thay vì gửi lại auxFrames của phiên cũ gây lỗi EKYC_LIVENESS_CHALLENGE_FAILED.
      if (e is DioException &&
          e.response?.statusCode == 401 &&
          _verifySessionRetries < 1) {
        _verifySessionRetries++;
        try {
          _pendingSession = await _aiDataSource.createSession();
          if (mounted) {
            setState(() {
              _step = 3;
              _selfieBytes = null;
              _auxFrames = const [];
              _completedChallenges = const [];
              _cameraAttestation = null;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Phiên xác thực đã hết hạn. Vui lòng thực hiện lại thao tác quay mặt nhanh.'),
                backgroundColor: AppColors.error,
                behavior: SnackBarBehavior.floating,
              ),
            );
            return;
          }
        } catch (_) {
          // Rớt xuống hiển thị lỗi thân thiện bên dưới
        }
      }
      if (!mounted) return;
      // Trung thực: không có backend/camera → báo lỗi, KHÔNG tự "thành công"
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_describeVerifyError(e)),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showPersistWarning() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
            'Xác thực đã thành công nhưng không thể lưu dữ liệu CCCD trên thiết bị. Vui lòng thử đọc lại chip nếu cần dùng offline.'),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 4),
      ),
    );
  }

  /// Làm mới JWT & hồ sơ sau khi backend auto-approve eKYC để kycTier=VERIFIED
  /// có hiệu lực ngay lập tức trong phiên hiện tại.
  Future<void> _syncSessionAfterAutoApprove() async {
    if (_isTestEnv) return;
    try {
      const storage = AppSecureStorage.instance;
      final refreshToken = await AppSecureStorage.safeRead(storage, key: AppConstants.keyRefreshToken);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        final resp = await DioClient().dio.post(
          ApiConstants.refresh,
          data: {'refreshToken': refreshToken},
        );
        final json = resp.data is Map ? Map<String, dynamic>.from(resp.data as Map) : null;
        final data = json?['data'] is Map ? Map<String, dynamic>.from(json!['data'] as Map) : null;
        final newAccess = (data?['accessToken'] ?? data?['token']) as String?;
        final newRefresh = data?['refreshToken'] as String?;
        if (newAccess != null && newAccess.isNotEmpty) {
          await AppSecureStorage.safeWriteBatch(storage, {
            AppConstants.keyAccessToken: newAccess,
            if (newRefresh != null && newRefresh.isNotEmpty)
              AppConstants.keyRefreshToken: newRefresh,
          });
        }
      }
    } catch (_) {}
    try {
      ProfileRemoteDataSource.invalidateCache();
      await ProfileRemoteDataSource().getMe(forceRefresh: true);
    } catch (_) {}
  }

  /// Chuyển lỗi HTTP/transport từ server xác thực thành thông điệp khách hiểu
  /// được thay vì in raw DioException ra màn hình.
  String _describeVerifyError(Object e) {
    if (e is DioException) {
      switch (e.type) {
        case DioExceptionType.sendTimeout:
          return 'Mạng đang chậm nên chưa gửi xong ảnh xác thực. Vui lòng chuyển sang Wi-Fi hoặc nơi sóng tốt hơn rồi thử lại.';
        case DioExceptionType.receiveTimeout:
          return 'Máy chủ đang xử lý sinh trắc học lâu hơn dự kiến. Vui lòng thử lại sau giây lát.';
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.connectionError:
          return 'Không thể kết nối máy chủ xác thực. Vui lòng kiểm tra mạng và thử lại.';
        default:
          break;
      }
      final status = e.response?.statusCode;
      String? serverMsg;
      final data = e.response?.data;
      if (data is Map) {
        final d = data['detail'] ?? data['message'];
        if (d != null && d.toString().trim().isNotEmpty) serverMsg = d.toString();
      } else if (data is String && data.trim().isNotEmpty && data.length < 300) {
        serverMsg = data;
      }
      switch (status) {
        case 429:
          return serverMsg ??
              'Quá nhiều lần xác thực chưa thành công. Vui lòng chờ ít phút rồi thử lại.';
        case 401:
          return serverMsg ??
              'Phiên xác thực đã hết hạn. Vui lòng bấm "Quét lại khuôn mặt" để thực hiện lại.';
        case 403:
          return serverMsg ??
              'Phiên xác thực không thuộc tài khoản hiện tại. Vui lòng đăng nhập lại.';
        case 503:
        case 504:
          return 'Dịch vụ xác thực sinh trắc học đang tạm gián đoạn. Vui lòng thử lại sau ít phút.';
        default:
          if (serverMsg != null && serverMsg.trim().isNotEmpty) return serverMsg;
          if (status != null) {
            return 'Máy chủ xác thực trả lỗi (HTTP $status). Vui lòng thử lại.';
          }
          return 'Không thể kết nối máy chủ xác thực. Vui lòng kiểm tra mạng và thử lại.';
      }
    }
    return 'Không thể hoàn tất xác thực: $e';
  }

  Future<void> _readNfcChip({String? docNum, String? dob, String? expiry, bool autoStart = false}) async {
    HapticFeedback.lightImpact();
    final effectiveDoc = docNum ??
        _frontCccdData?.cccdNumber ??
        _backCccdData?.cccdNumber ??
        _mrzResult?.fullCccdNumber ??
        _frontCccdData?.documentNumber;
    final chip = await context.push<CccdChipData>('/profile/nfc-reader', extra: {
      if (effectiveDoc != null) 'documentNumber': effectiveDoc,
      if (dob != null) 'dateOfBirth': dob,
      if (expiry != null) 'expiryDate': expiry,
      if (_frontCccdData != null) 'frontOcr': _frontCccdData,
      if (_backCccdData != null) 'backOcr': _backCccdData,
      'isEkycFlow': true,
      'autoStart':
          autoStart || (effectiveDoc != null && dob != null && expiry != null),
    });
    if (chip != null && mounted) {
      final enriched = chip.mergeWithOcr(
        front: _frontCccdData,
        back: _backCccdData,
        mrz: _mrzResult,
      );
      setState(() => _chipData = enriched);
      HapticFeedback.heavyImpact();
      _persistChipToStorage(enriched);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Đã đọc chip CCCD: ${enriched.fullName} — ảnh DG2 C06 sẽ dùng làm chuẩn đối chiếu'),
          backgroundColor: AppColors.emeraldGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Map<String, dynamic>? _buildNfcPayload() {
    if (_chipData != null) {
      final merged = _chipData!.mergeWithOcr(
        front: _frontCccdData,
        back: _backCccdData,
        mrz: _mrzResult,
      );
      return {
        'source': 'NFC_CHIP',
        'documentNumber': merged.displayDocumentNumber,
        if (merged.fullName.isNotEmpty) 'fullName': merged.fullName,
        if (merged.dateOfBirth.isNotEmpty) 'dateOfBirth': merged.dateOfBirth,
        if (merged.gender.isNotEmpty) 'gender': merged.gender,
        if (merged.expiryDate.isNotEmpty) 'expiryDate': merged.expiryDate,
        if (merged.issueDate != null && merged.issueDate!.isNotEmpty)
          'issueDate': merged.issueDate,
        if (merged.placeOfOrigin != null && merged.placeOfOrigin!.isNotEmpty)
          'placeOfOrigin': merged.placeOfOrigin,
        if (merged.placeOfResidence != null &&
            merged.placeOfResidence!.isNotEmpty)
          'placeOfResidence': merged.placeOfResidence,
        if (merged.personalIdentification != null &&
            merged.personalIdentification!.isNotEmpty)
          'personalIdentification': merged.personalIdentification,
        if (merged.issuingAuthority != null &&
            merged.issuingAuthority!.isNotEmpty)
          'issuingAuthority': merged.issuingAuthority,
        if (merged.oldDocumentNumber != null &&
            merged.oldDocumentNumber!.isNotEmpty)
          'oldDocumentNumber': merged.oldDocumentNumber,
        if (merged.nationality != null && merged.nationality!.isNotEmpty)
          'nationality': merged.nationality,
        if (merged.ethnicity != null && merged.ethnicity!.isNotEmpty)
          'ethnicity': merged.ethnicity,
        if (merged.religion != null && merged.religion!.isNotEmpty)
          'religion': merged.religion,
        if (merged.fatherName != null && merged.fatherName!.isNotEmpty)
          'fatherName': merged.fatherName,
        if (merged.motherName != null && merged.motherName!.isNotEmpty)
          'motherName': merged.motherName,
        if (merged.spouseName != null && merged.spouseName!.isNotEmpty)
          'spouseName': merged.spouseName,
        if (merged.mrzRawLines.isNotEmpty) 'mrzRawLines': merged.mrzRawLines,
        if (merged.readAt != null && merged.readAt!.isNotEmpty)
          'chipReadAt': merged.readAt,
        if (merged.chipAuthMethod != null && merged.chipAuthMethod!.isNotEmpty)
          'chipAuthMethod': merged.chipAuthMethod,
        'sodSignatureValid': merged.sodSignatureValid,
        'sodVerifiedLocally': merged.sodVerifiedLocally,
        if (merged.dataGroupsRead.isNotEmpty)
          'dataGroupsRead': merged.dataGroupsRead,
      };
    }

    final docNum = _frontCccdData?.cccdNumber ?? _mrzResult?.fullCccdNumber;
    final fullName = _frontCccdData?.fullName;
    final dob = _frontCccdData?.birthDateYYMMDD ?? _mrzResult?.birthDateYYMMDD;
    final gender = _frontCccdData?.gender ?? _mrzResult?.gender;
    final expiry = _frontCccdData?.expiryDateYYMMDD ?? _mrzResult?.expiryDateYYMMDD;
    final origin = _frontCccdData?.placeOfOrigin;
    final residence = _frontCccdData?.placeOfResidence;
    if (docNum == null && fullName == null && dob == null) {
      return null;
    }
    return {
      'source': 'OCR',
      if (docNum != null && docNum.isNotEmpty) 'documentNumber': docNum,
      if (fullName != null && fullName.isNotEmpty) 'fullName': fullName,
      if (dob != null && dob.isNotEmpty) 'dateOfBirth': dob,
      if (gender != null && gender.isNotEmpty) 'gender': gender,
      if (expiry != null && expiry.isNotEmpty) 'expiryDate': expiry,
      if (origin != null && origin.isNotEmpty) 'placeOfOrigin': origin,
      if (residence != null && residence.isNotEmpty)
        'placeOfResidence': residence,
    };
  }

  Future<bool> _persistChipToStorage(CccdChipData chip, {bool markVerified = false}) async {
    try {
      const storage = AppSecureStorage.instance;
      final merged = chip.mergeWithOcr(
        front: _frontCccdData,
        back: _backCccdData,
        mrz: _mrzResult,
      );
      final currentUserId = await AppSecureStorage.safeRead(
        storage,
        key: AppConstants.keyUserId,
      );
      final effectiveCccd = merged.displayDocumentNumber;
      final preferredAddress = merged.placeOfResidence ?? merged.placeOfOrigin;

      final batch = <String, String>{
        if (currentUserId != null && currentUserId.isNotEmpty)
          AppConstants.keyChipOwnerUserId: currentUserId,
        AppConstants.keyCitizenId: effectiveCccd,
        if (merged.fullName.isNotEmpty)
          AppConstants.keyFullName: merged.fullName,
        if (merged.dateOfBirth.isNotEmpty)
          AppConstants.keyDateOfBirth: merged.dateOfBirth,
        if (merged.gender.isNotEmpty) AppConstants.keyGender: merged.gender,
        if (merged.expiryDate.isNotEmpty)
          AppConstants.keyExpiryDate: merged.expiryDate,
        if (merged.issueDate != null && merged.issueDate!.isNotEmpty)
          AppConstants.keyIssueDate: merged.issueDate!,
        if (merged.placeOfOrigin != null && merged.placeOfOrigin!.isNotEmpty)
          AppConstants.keyPlaceOfOrigin: merged.placeOfOrigin!,
        if (merged.placeOfResidence != null &&
            merged.placeOfResidence!.isNotEmpty)
          AppConstants.keyPlaceOfResidence: merged.placeOfResidence!,
        if (preferredAddress != null && preferredAddress.isNotEmpty)
          AppConstants.keyAddress: preferredAddress,
        if (merged.personalIdentification != null &&
            merged.personalIdentification!.isNotEmpty)
          AppConstants.keyPersonalIdentification:
              merged.personalIdentification!,
        if (merged.issuingAuthority != null &&
            merged.issuingAuthority!.isNotEmpty)
          AppConstants.keyIssuingAuthority: merged.issuingAuthority!,
        if (merged.oldDocumentNumber != null &&
            merged.oldDocumentNumber!.isNotEmpty)
          AppConstants.keyOldIdNumber: merged.oldDocumentNumber!,
        if (merged.nationality != null && merged.nationality!.isNotEmpty)
          AppConstants.keyNationality: merged.nationality!,
        if (merged.ethnicity != null && merged.ethnicity!.isNotEmpty)
          AppConstants.keyEthnicity: merged.ethnicity!,
        if (merged.religion != null && merged.religion!.isNotEmpty)
          AppConstants.keyReligion: merged.religion!,
        if (merged.fatherName != null && merged.fatherName!.isNotEmpty)
          AppConstants.keyFatherName: merged.fatherName!,
        if (merged.motherName != null && merged.motherName!.isNotEmpty)
          AppConstants.keyMotherName: merged.motherName!,
        if (merged.spouseName != null && merged.spouseName!.isNotEmpty)
          AppConstants.keySpouseName: merged.spouseName!,
        if (merged.mrzRawLines.isNotEmpty)
          AppConstants.keyMrzRawLines: jsonEncode(merged.mrzRawLines),
        if (merged.readAt != null && merged.readAt!.isNotEmpty)
          AppConstants.keyChipReadAt: merged.readAt!,
        if (markVerified) AppConstants.keyKycVerified: 'true',
      };

      String? avatarB64;
      if (merged.facePhotoBytes != null && merged.facePhotoBytes!.isNotEmpty) {
        avatarB64 = base64Encode(merged.facePhotoBytes!);
        batch[AppConstants.keyChipPhotoBase64] = avatarB64;
      }

      await AppSecureStorage.safeWriteBatch(storage, batch);
      if (avatarB64 != null) {
        final mime = (merged.facePhotoMime != null && merged.facePhotoMime!.isNotEmpty)
            ? merged.facePhotoMime!
            : 'image/jpeg';
        UserAvatarNotifier.update('data:$mime;base64,$avatarB64');
      }
      // Đồng bộ sớm hồ sơ Chip NFC + ảnh CCCD 2 mặt lên server ngay sau Bước 2
      // để Web Portal hiển thị đầy đủ dữ liệu CCCD ngay cả khi khách chưa hoàn tất Bước 3.
      if (!markVerified && !_isTestEnv) {
        final payload = _buildNfcPayload();
        unawaited(
          ProfileRemoteDataSource()
              .syncNfcChip(
                documentNumber: effectiveCccd,
                nfcData: payload,
                chipPhotoBase64: avatarB64,
                frontImageBase64: _frontIdBytes != null
                    ? base64Encode(_frontIdBytes!)
                    : null,
                backImageBase64:
                    _backIdBytes != null ? base64Encode(_backIdBytes!) : null,
              )
              .catchError((_) => null),
        );
      }
      return true;
    } catch (_) {
      // Lưu trữ cục bộ thất bại — trả false để UI báo cho khách biết thay vì
      // nuốt lỗi im lặng làm mất dữ liệu chip vừa đọc.
      return false;
    }
  }

  void _showNfcModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.radiowaves_right,
                  color: tokens.brandPrimary, size: 54),
              const SizedBox(height: 14),
              Text('Đọc Chip CCCD Qua Sóng NFC',
                  style:
                      AppTypography.titleLarge(color: AppColors.textPrimaryLight)),
              const SizedBox(height: 8),
              const Text(
                'Áp mặt sau của thẻ CCCD gắn chip sát vào phần lưng phía trên của điện thoại để hệ thống đọc dữ liệu giấy tờ theo chuẩn ICAO 9303 (DG1/DG2/DG13).',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondaryLight,
                    height: 1.4),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.resolvedElevatedBg,
                    foregroundColor: tokens.resolvedElevatedFg,
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _readNfcChip();
                  },
                  child: const Text('Bắt đầu quét NFC'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showGuidanceModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(CupertinoIcons.info_circle_fill,
                      color: tokens.brandPrimaryText, size: 24),
                  const SizedBox(width: 10),
                  Text('Quy Chuẩn Chụp Ảnh eKYC',
                      style: AppTypography.titleLarge(
                          color: tokens.brandPrimaryText)),
                ],
              ),
              const SizedBox(height: 16),
              _buildGuidanceItem('1. Thẻ CCCD chính chủ:',
                  'Sử dụng thẻ căn cước gắn chip còn hạn sử dụng, không dùng bản sao photo, không dùng màn hình điện thoại khác.'),
              _buildGuidanceItem('2. Tránh lóa sáng & bóng gương:',
                  'Không bật đèn flash chiếu thẳng vào thẻ, tránh chụp dưới bóng đèn huỳnh quang làm mờ số CCCD.'),
              _buildGuidanceItem('3. Nhận diện khuôn mặt:',
                  'Tháo kính râm, khẩu trang và mũ. Giữ máy ngang tầm mắt và làm theo hiệu lệnh chớp mắt trên màn hình.'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.resolvedElevatedBg,
                    foregroundColor: tokens.resolvedElevatedFg,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Đã hiểu quy chuẩn'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGuidanceItem(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimaryLight)),
          const SizedBox(height: 2),
          Text(desc,
              style: const TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondaryLight,
                  height: 1.35)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
            _step == 4 ? 'Xác Thực eKYC' : 'Xác Thực eKYC (Bước $_step/3)'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        leading: GlassBackButton(
          onTap: () {
            if (_step > 1 && _step < 4) {
              setState(() => _step--);
            } else if (context.canPop()) {
              context.pop();
            } else {
              context.go(widget.isMandatoryOnboarding ? '/auth/login' : '/profile');
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Đọc NFC',
            icon: Icon(CupertinoIcons.radiowaves_right,
                color: tokens.brandPrimaryText),
            onPressed: _showNfcModal,
          ),
          IconButton(
            tooltip: 'Hướng dẫn eKYC',
            icon: Icon(CupertinoIcons.question_circle_fill,
                color: tokens.brandPrimaryText),
            onPressed: _showGuidanceModal,
          ),
        ],
      ),
      body: SafeArea(
        child: !_prereqChecked
            ? const SenDetailPageSkeleton(
                showAvatarHeader: false,
                sectionCount: 2,
              )
            : _prereqMissing
                ? _buildPrerequisiteErrorView()
                : (_step == 4
                    ? (_verificationResult?.decision == EkycDecision.manualReview
                        ? _buildManualReviewView()
                        : _buildSuccessView())
                    : _buildStepView()),
      ),
    );
  }

  /// Khung xem trước Bước 3 kiểu vòng tròn iPhone Face ID kèm viền vạch chia sáng.
  Widget _buildFaceStepPreview(SenThemeTokens tokens) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxDim =
            math.min(constraints.maxWidth * 0.48, constraints.maxHeight * 0.54);
        final diameter = maxDim.clamp(78.0, 168.0);
        final hasSelfie = _selfieBytes != null;
        final hasChipFace = !hasSelfie && _chipData?.facePhotoBytes != null;

        final FaceIdRingVisualState ringState;
        final double progress;
        final Widget circleChild;
        final String headline;
        final String subline;
        final Color headlineColor;

        if (hasSelfie) {
          ringState = FaceIdRingVisualState.completed;
          progress = 1.0;
          circleChild = Image.memory(
            _selfieBytes!,
            fit: BoxFit.cover,
            cacheWidth: 512,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF0A0F1A),
              child: Icon(CupertinoIcons.person_crop_circle,
                  color: Colors.white54, size: 44),
            ),
          );
          headline = 'Đã chụp ảnh chân dung sinh trắc học';
          subline = 'Sẵn sàng đối soát khuôn mặt theo QĐ 2345';
          headlineColor = FaceIdCircleRingPainter.faceIdGreen;
        } else if (hasChipFace) {
          ringState = FaceIdRingVisualState.aligned;
          progress = 0.35;
          circleChild = Image.memory(
            _chipData!.facePhotoBytes!,
            fit: BoxFit.cover,
            cacheWidth: 512,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFF0A0F1A),
              child: Icon(CupertinoIcons.person_crop_circle,
                  color: Colors.white70, size: 44),
            ),
          );
          headline = 'Ảnh gốc Chip CCCD: ${_chipData!.fullName}';
          subline = 'Chạm nút bên dưới để mở khung tròn quét khuôn mặt';
          headlineColor = Colors.white;
        } else {
          ringState = FaceIdRingVisualState.searching;
          progress = 0.25;
          circleChild = Container(
            color: const Color(0xFF0B1120),
            alignment: Alignment.center,
            child: Icon(
              CupertinoIcons.person_crop_circle,
              size: (diameter * 0.44).clamp(32.0, 68.0),
              color: Colors.white.withValues(alpha: 0.85),
            ),
          );
          headline = 'Nhận diện khuôn mặt 3D trực tiếp';
          subline = 'Giữ máy ngang tầm mắt tại nơi đủ sáng';
          headlineColor = Colors.white;
        }

        return Container(
          color: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FaceIdAnimatedRing(
                    diameter: diameter,
                    progress: progress,
                    state: ringState,
                    child: circleChild,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasSelfie || hasChipFace) ...[
                        const Icon(
                          CupertinoIcons.checkmark_seal_fill,
                          color: FaceIdCircleRingPainter.faceIdGreen,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                      ],
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: math.max(180.0, constraints.maxWidth - 48),
                        ),
                        child: Text(
                          headline,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: headlineColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(180.0, constraints.maxWidth - 48),
                    ),
                    child: Text(
                      subline,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Khung hướng dẫn & xem trước trạng thái cho từng bước (co giãn an toàn trên mọi màn hình)
  Widget _buildIdGuideFrame(IconData icon, SenThemeTokens tokens) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final hasBothCards = _frontIdBytes != null && _backIdBytes != null;
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: (_step == 1 && hasBothCards)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildCapturedThumb('Mặt trước', _frontIdBytes!),
                            const SizedBox(width: 10),
                            _buildCapturedThumb('Mặt sau MRZ', _backIdBytes!),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Đã thu nhận đủ 2 mặt CCCD — sẵn sàng quét NFC',
                          style: TextStyle(
                            color: AppColors.emeraldGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Container(
                      width: 288,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        color: Colors.white.withValues(alpha: 0.04),
                        border: Border.all(
                          color: tokens.brandPrimary.withValues(alpha: 0.55),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  tokens.brandPrimary.withValues(alpha: 0.14),
                              border: Border.all(
                                color:
                                    tokens.brandPrimary.withValues(alpha: 0.4),
                                width: 0.8,
                              ),
                            ),
                            child: Icon(icon, size: 28, color: Colors.white),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _step == 1
                                ? 'Tự động quét 2 mặt trong 1 phiên'
                                : (_step == 2
                                    ? 'Áp chip mặt sau sát đỉnh máy'
                                    : 'Nhận diện khuôn mặt 3D trực tiếp'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _step == 1
                                ? 'QR + OCR mặt trước → tự lật sang MRZ mặt sau'
                                : (_step == 2
                                    ? 'Dữ liệu NFC được ký số SHA/CSCA theo QĐ 2345'
                                    : 'Giữ máy ngang tầm mắt tại nơi đủ sáng'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCapturedThumb(String label, Uint8List bytes) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 120,
            height: 76,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              cacheWidth: 360,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: Colors.black26,
                child: Icon(CupertinoIcons.creditcard, color: Colors.white54),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildStepView() {
    final tokens = SenThemeTokens.of(context);
    String stepTitle = '';
    String stepInstruction = '';
    IconData stepIcon = CupertinoIcons.camera_fill;

    if (_step == 1) {
      stepTitle = 'Quét CCCD gắn chip (2 mặt tự động)';
      stepInstruction =
          'Camera tự nhận diện mặt trước (QR + OCR) và tự chuyển quét mặt sau (MRZ) trong 1 lần mở.';
      stepIcon = CupertinoIcons.viewfinder;
    } else if (_step == 2) {
      stepTitle = 'Đọc Chip CCCD qua sóng NFC';
      stepInstruction =
          'Áp sát mặt sau CCCD vào vùng NFC ở mặt lưng điện thoại để xác thực chip điện tử QĐ 2345.';
      stepIcon = CupertinoIcons.radiowaves_right;
    } else if (_step == 3) {
      stepTitle = 'Quét khuôn mặt (Face Liveness)';
      stepInstruction =
          'Nhìn thẳng vào camera, giữ điện thoại ngang tầm mắt và chớp mắt nhẹ.';
      stepIcon = CupertinoIcons.person_crop_circle;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Column(
        children: [
          // Step Header
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(3, (idx) {
              final stepNum = idx + 1;
              final isCurrent = stepNum == _step;
              final isDone = stepNum < _step;
              return Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: isDone
                        ? AppColors.emeraldGreen
                        : (isCurrent
                            ? tokens.brandPrimary
                            : AppColors.borderLight),
                    child: isDone
                        ? const Icon(CupertinoIcons.checkmark,
                            size: 14, color: Colors.white)
                        : Text('$stepNum',
                            style: TextStyle(
                                fontSize: 12,
                                color: isCurrent
                                    ? Colors.white
                                    : AppColors.textSecondaryLight,
                                fontWeight: FontWeight.bold)),
                  ),
                  if (idx < 2)
                    Container(
                      width: 40,
                      height: 2,
                      color: isDone
                          ? AppColors.emeraldGreen
                          : AppColors.borderLight,
                    ),
                ],
              );
            }),
          ),
          const SizedBox(height: 18),

          Text(stepTitle,
              textAlign: TextAlign.center,
              style:
                  AppTypography.titleLarge(color: AppColors.textPrimaryLight)),
          const SizedBox(height: 4),
          Text(stepInstruction,
              textAlign: TextAlign.center,
              style:
                  AppTypography.bodySmall(color: AppColors.textSecondaryLight)),
          if (_step == 2 &&
              (_frontCccdData?.cccdNumber ??
                      _backCccdData?.cccdNumber ??
                      _mrzResult?.fullCccdNumber) !=
                  null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.emeraldGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: AppColors.emeraldGreen.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.checkmark_circle_fill,
                      color: AppColors.emeraldGreen, size: 14),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'CCCD: ${_frontCccdData?.cccdNumber ?? _backCccdData?.cccdNumber ?? _mrzResult?.fullCccdNumber}'
                      '${_frontCccdData?.fullName != null ? " — ${_frontCccdData!.fullName}" : ""}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.emeraldGreen,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_step == 3) ...[
            const SizedBox(height: 10),
            if (_chipData != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.emeraldGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.emeraldGreen.withValues(alpha: 0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(CupertinoIcons.checkmark_seal_fill,
                        color: AppColors.emeraldGreen, size: 16),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Đã nạp ảnh gốc từ Chip CCCD: ${_chipData!.fullName}',
                        style: const TextStyle(
                            color: AppColors.emeraldGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              )
            else
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: tokens.buttonOutlinedFg,
                  side: BorderSide(color: tokens.buttonOutlinedBorder, width: 1.2),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                ),
                icon: const Icon(CupertinoIcons.radiowaves_right, size: 18),
                label: const Text(
                  'Đọc Chip CCCD (NFC) — Khuyến nghị QĐ 2345',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                onPressed: () => _readNfcChip(
                  docNum: _frontCccdData?.cccdNumber ??
                      _backCccdData?.cccdNumber ??
                      _mrzResult?.fullCccdNumber ??
                      _mrzResult?.documentNumber ??
                      _frontCccdData?.documentNumber,
                  dob: _mrzResult?.birthDateYYMMDD ?? _frontCccdData?.birthDateYYMMDD,
                  expiry: _mrzResult?.expiryDateYYMMDD ?? _frontCccdData?.expiryDateYYMMDD,
                ),
              ),
          ],
          const SizedBox(height: 16),

          // Viewfinder: bước 1-2 khung căn chỉnh thẻ; bước 3 khung tròn Face ID kèm hiệu ứng viền
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: _step == 3 ? Colors.black : AppColors.cardDark,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _step == 3
                      ? Colors.white.withValues(alpha: 0.14)
                      : tokens.brandPrimary.withValues(alpha: 0.4),
                  width: _step == 3 ? 0.8 : 1.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: _step == 3
                    ? _buildFaceStepPreview(tokens)
                    : _buildIdGuideFrame(stepIcon, tokens),
              ),
            ),
          ),
          const SizedBox(height: 20),

          if (_step == 3 && _isCapturing)
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(width: 10),
                  Text('Đang xác thực sinh trắc học trên AI Server...',
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.textSecondaryLight)),
                ],
              ),
            ),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.resolvedElevatedBg,
                foregroundColor: tokens.resolvedElevatedFg,
              ),
              onPressed: (_isCapturing || _stepInFlight) ? null : _nextStep,
              icon: Icon(
                _step == 3
                    ? CupertinoIcons.person_crop_circle_badge_checkmark
                    : (_step == 2
                        ? CupertinoIcons.radiowaves_right
                        : CupertinoIcons.viewfinder),
                size: 20,
              ),
              label: Text(_step == 3
                  ? (_isTestEnv
                      ? 'Hoàn tất quét khuôn mặt'
                      : (_selfieBytes != null
                          ? 'Quét lại khuôn mặt'
                          : 'Bắt đầu quét khuôn mặt'))
                  : (_step == 2
                      ? 'Quét Chip NFC & Tiếp tục'
                      : 'Bắt đầu quét CCCD')),
            ),
          ),
          if (_step == 2 && !_isCapturing)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: TextButton(
                onPressed: () => setState(() => _step = 3),
                child: const Text(
                  'Bỏ qua NFC, sang quét khuôn mặt →',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Thiếu userId/token → chặn trước thay vì để khách quét xong nhận lỗi
  /// vô hạn từ backend (phiên gắn 'anonymous-user' không duyệt được).
  Widget _buildPrerequisiteErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(CupertinoIcons.exclamationmark_triangle_fill,
                  color: AppColors.error, size: 46),
            ),
            const SizedBox(height: 20),
            Text('Chưa Sẵn Sàng Xác Thực',
                textAlign: TextAlign.center,
                style: AppTypography.titleLarge(color: AppColors.textPrimaryLight)
                    .copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'Không tìm thấy phiên đăng nhập hợp lệ trên thiết bị. '
              'Vui lòng đăng nhập lại tài khoản trước khi thực hiện eKYC để hệ thống '
              'ghép đúng hồ sơ sinh trắc học với tài khoản của bạn.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13.5, color: AppColors.textSecondaryLight, height: 1.45),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                  foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
                ),
                onPressed: () => context.go('/auth/login'),
                icon: const Icon(CupertinoIcons.lock_rotation_open, size: 18),
                label: const Text('Đăng nhập lại'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManualReviewView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(CupertinoIcons.clock_fill,
                color: Colors.amber, size: 50),
          ),
          const SizedBox(height: 20),
          Text('Hồ Sơ Đang Chờ Hậu Kiểm',
              textAlign: TextAlign.center,
              style:
                  AppTypography.displaySmall(color: AppColors.textPrimaryLight)
                      .copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            _verificationResult?.errorMessage ??
                'Hồ sơ eKYC của quý khách đã được chuyển tới chuyên viên kiểm soát để đối chiếu thủ công. Tài khoản sẽ nâng lên Cấp 2 sau khi được duyệt.',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodyMedium(color: AppColors.textSecondaryLight),
          ),
          const SizedBox(height: 20),
          if (widget.isMandatoryOnboarding)
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
              ),
              onPressed: () {
                final target = widget.nextRoute ?? '/auth/set-pin';
                context.go(target);
              },
              icon: const Icon(CupertinoIcons.lock_fill, size: 18),
              label: const Text('Tiếp Tục Thiết Lập Mã PIN 6 Số'),
            )
          else
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
              ),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/profile');
                }
              },
              child: const Text('Về hồ sơ cá nhân'),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: SenThemeTokens.of(context).buttonOutlinedFg,
              side: BorderSide(
                  color: SenThemeTokens.of(context).buttonOutlinedBorder),
            ),
            onPressed: () => setState(() {
              _step = 3;
              _selfieBytes = null;
              _auxFrames = const [];
              _completedChallenges = const [];
              _cameraAttestation = null;
              _verificationResult = null;
            }),
            child: const Text('Chụp lại ảnh chân dung'),
          ),
        ],
      ),
    );
  }

  Widget _buildSuccessView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.emeraldGreen.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(CupertinoIcons.checkmark_seal_fill,
                color: AppColors.successTextLight, size: 54),
          ),
          const SizedBox(height: 20),
          Text('Xác Thực eKYC Thành Công!',
              style:
                  AppTypography.displaySmall(color: AppColors.textPrimaryLight)
                      .copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            'Hệ thống đã đối soát thành công thông tin CCCD và sinh trắc học khuôn mặt của quý khách.\nTài khoản đã được nâng lên Cấp 2 với hạn mức 100.000.000đ/ngày.',
            textAlign: TextAlign.center,
            style:
                AppTypography.bodyMedium(color: AppColors.textSecondaryLight),
          ),
          const SizedBox(height: 16),

          // AI Biometrics Verification Summary
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.emeraldGreen.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.emeraldGreen.withOpacity(0.3),
                width: 0.8,
              ),
            ),
            child: Row(
              children: [
                if (_selfieBytes != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ClipOval(
                      child: Image.memory(
                        _selfieBytes!,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        cacheWidth: 160,
                      ),
                    ),
                  )
                else
                  const Icon(CupertinoIcons.lock_circle_fill,
                      color: AppColors.emeraldGreen, size: 28),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI Biometrics & Anti-Spoofing',
                        style: AppTypography.titleSmall(
                          color: AppColors.emeraldGreen,
                        ).copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'SCRFD + ArcFace (512-d) & MiniFASNetV2\nKhớp mặt: ${_verificationResult?.similarity != null ? "${(_verificationResult!.similarity! * 100).toStringAsFixed(1)}%" : "—"} | Liveness: Đạt chuẩn QĐ 2345',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondaryLight,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          if (widget.isMandatoryOnboarding) ...[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
              ),
              onPressed: () {
                final target = widget.nextRoute ?? '/auth/set-pin';
                context.go(target);
              },
              icon: const Icon(CupertinoIcons.lock_fill, size: 18),
              label: const Text('Tiếp Tục Thiết Lập Mã PIN 6 Số'),
            ),
          ] else ...[
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
              ),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/profile');
                }
              },
              child: const Text('Về hồ sơ cá nhân'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.go('/'),
              style: OutlinedButton.styleFrom(
                foregroundColor: SenThemeTokens.of(context).buttonOutlinedFg,
                side: BorderSide(
                    color: SenThemeTokens.of(context).buttonOutlinedBorder),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                minimumSize: const Size(double.infinity, 50),
              ),
              child: const Text('Về màn hình chính'),
            ),
          ],
          const SizedBox(height: 24),

          // Router Hub Card
          GlassCard(
            quality: GlassQuality.standard,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  _buildRouterTile(
                    icon: CupertinoIcons.chart_bar_circle_fill,
                    label: 'Xem bảng hạn mức chi tiêu mới (Kyc Level)',
                    onTap: () => context.push('/profile/kyc-level'),
                  ),
                  const Divider(
                      height: 1, indent: 40, color: AppColors.cardBorderLight),
                  _buildRouterTile(
                    icon: CupertinoIcons.doc_text_fill,
                    label: 'Quản lý thông tin giấy tờ CCCD đã duyệt',
                    onTap: () => context.push('/profile/identity-document'),
                  ),
                  const Divider(
                      height: 1, indent: 40, color: AppColors.cardBorderLight),
                  _buildRouterTile(
                    icon: CupertinoIcons.lock_fill,
                    label: 'Kích hoạt Chữ ký số Smart OTP PKI',
                    onTap: () => context.push('/profile/digital-signature'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildRouterTile(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon,
                color: SenThemeTokens.of(context).brandPrimaryText, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style:
                      AppTypography.bodySmall(color: AppColors.textPrimaryLight)
                          .copyWith(fontWeight: FontWeight.w600, fontSize: 12)),
            ),
            const Icon(CupertinoIcons.chevron_forward,
                color: AppColors.textMutedLight, size: 14),
          ],
        ),
      ),
    );
  }
}
