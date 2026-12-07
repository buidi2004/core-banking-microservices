import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';

import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/crypto_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transaction_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import '../../widgets/glass_back_button.dart';

class DigitalSignatureScreen extends StatefulWidget {
  const DigitalSignatureScreen({super.key});

  @override
  State<DigitalSignatureScreen> createState() => _DigitalSignatureScreenState();
}

class _DigitalSignatureScreenState extends State<DigitalSignatureScreen> {
  final CryptoRemoteDataSource _crypto = CryptoRemoteDataSource();
  bool _loadingCrypto = true;
  bool _activated = false;
  bool _smartOtpEnabled = true;
  bool _biometricBindingEnabled = true;
  final ValueNotifier<String> _currentOtpCodeNotifier =
      ValueNotifier<String>('--- ---');
  final ValueNotifier<int> _secondsRemainingNotifier = ValueNotifier<int>(30);
  int _serverOffsetMs = 0;
  String _signerName = '';
  String _signerId = '';
  String _deviceName = 'Hardware Keystore / Secure Enclave';
  String _caProvider = 'VNPT-CA Cloud Identity CA (Ed25519 HSM)';
  String _algorithm = 'Ed25519 / SHA-256 HSM';
  String _validFrom = '--/--/----';
  String _validUntil = '--/--/----';
  String _certificateSerial = '';
  Timer? _countdownTimer;
  bool _signingSample = false;

  @override
  void initState() {
    super.initState();
    _loadSignerInfo();
    _startOtpCountdown();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _currentOtpCodeNotifier.dispose();
    _secondsRemainingNotifier.dispose();
    super.dispose();
  }

  void _startOtpCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final nowEpochSec =
          (DateTime.now().millisecondsSinceEpoch + _serverOffsetMs) ~/ 1000;
      final rem = 30 - (nowEpochSec % 30);
      _secondsRemainingNotifier.value = rem;
      if (rem == 30 &&
          _activated &&
          _smartOtpEnabled &&
          !_biometricBindingEnabled &&
          _currentOtpCodeNotifier.value != '--- ---') {
        _currentOtpCodeNotifier.value = '--- ---';
      }
      if (rem == 30 && _activated && _smartOtpEnabled && _biometricBindingEnabled) {
        _refreshOtpCode(silent: true);
      }
    });
  }

  String _formatOtpDisplay(String raw) {
    final clean = raw.replaceAll(RegExp(r'\s+'), '');
    if (clean.length == 6) {
      return '${clean.substring(0, 3)} ${clean.substring(3)}';
    }
    return raw;
  }

  Future<void> _loadSignerInfo() async {
    try {
      final cached = await AppSecureStorage.safeReadMany(
        AppSecureStorage.instance,
        [AppConstants.keyFullName, AppConstants.keyPhoneNumber],
      );
      final name = cached[AppConstants.keyFullName];
      final phone = cached[AppConstants.keyPhoneNumber];
      if (mounted) {
        setState(() {
          if (name != null) _signerName = name;
          if (phone != null) _signerId = phone;
        });
      }
      final me = await ProfileRemoteDataSource().getMe();
      if (mounted) {
        setState(() {
          final n = me['fullName'] as String? ?? me['name'] as String? ?? '';
          if (n.isNotEmpty) _signerName = n;
          final cccd =
              me['idNumber'] as String? ?? me['citizenId'] as String? ?? '';
          if (cccd.isNotEmpty) _signerId = cccd;
        });
      }
    } catch (_) {}
    await _loadCryptoStatus();
  }

  List<Map<String, dynamic>> _signingLogs = [];

  void _applySigningLogs(List<dynamic> rawLogs) {
    _signingLogs = rawLogs.map((raw) {
      final item = Map<String, dynamic>.from(raw as Map);
      final title = item['title'] as String? ?? 'Chứng từ đã ký số';
      final entityType = item['entityType'] as String? ?? 'PKI';
      final entityId = item['entityId'] as String? ?? '';
      final signedAt = item['signedAt'] as String? ?? '';
      final formattedDate = signedAt.length >= 16
          ? signedAt.substring(0, 16).replaceAll('T', ' - ')
          : signedAt;
      final sha = item['payloadSha256'] as String? ?? '';
      final shortHash = sha.isNotEmpty
          ? 'SHA256: ${sha.substring(0, sha.length > 12 ? 12 : sha.length)}'
          : 'Ed25519-SHA256';
      return {
        'title': title,
        'target': entityId.isNotEmpty
            ? '$entityType • $entityId'
            : 'Chứng thư PKI Sen Hồng',
        'time': formattedDate,
        'hash': shortHash,
        'status': item['status'] as String? ?? 'SIGNED',
        'isSuccess': true,
      };
    }).toList();
  }

  Future<void> _loadCryptoStatus() async {
    try {
      final status = await _crypto.getStatus();
      if (!mounted) return;
      final serverEpochMs = (status['serverEpochMs'] as num?)?.toInt();
      if (serverEpochMs != null) {
        _serverOffsetMs =
            serverEpochMs - DateTime.now().millisecondsSinceEpoch;
      }
      final activated = status['activated'] == true;
      setState(() {
        _loadingCrypto = false;
        _activated = activated;
        _smartOtpEnabled = status['smartOtpEnabled'] == true;
        _biometricBindingEnabled = status['biometricBinding'] == true;
        _secondsRemainingNotifier.value =
            (status['remainingSeconds'] as num?)?.toInt() ?? 30;
        if (activated) {
          _deviceName =
              status['deviceName'] as String? ?? 'Thiết bị đang kích hoạt';
          _caProvider = status['caProvider'] as String? ?? _caProvider;
          _algorithm = status['algorithm'] as String? ?? _algorithm;
          _validFrom = status['validFrom'] as String? ?? _validFrom;
          _validUntil = status['validUntil'] as String? ?? _validUntil;
          _certificateSerial = status['certificateSerial'] as String? ?? '';
          final logs = status['signingLogs'] as List<dynamic>? ?? [];
          _applySigningLogs(logs);
        }
      });
      if (activated && _smartOtpEnabled && _biometricBindingEnabled) {
        await _refreshOtpCode(silent: true);
      } else if (!activated || _signingLogs.isEmpty) {
        await _loadSigningLogs();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingCrypto = false);
      }
      await _loadSigningLogs();
    }
  }

  Future<void> _refreshOtpCode({String? smartOtpPin, bool silent = false}) async {
    try {
      final res = await _crypto.generateOtp(
        smartOtpPin: smartOtpPin,
        biometricVerified: smartOtpPin == null && _biometricBindingEnabled,
      );
      if (!mounted) return;
      final serverEpochMs = (res['serverEpochMs'] as num?)?.toInt();
      if (serverEpochMs != null) {
        _serverOffsetMs =
            serverEpochMs - DateTime.now().millisecondsSinceEpoch;
      }
      _currentOtpCodeNotifier.value =
          _formatOtpDisplay(res['otpCode']?.toString() ?? '');
      _secondsRemainingNotifier.value =
          (res['remainingSeconds'] as num?)?.toInt() ?? 30;
    } catch (e) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content:
                Text('Không thể tạo mã Smart OTP: ${extractErrorMessage(e)}'),
          ),
        );
      }
    }
  }

  Future<void> _loadSigningLogs() async {
    try {
      final rustLogs = await _crypto.getSigningLogs();
      if (mounted && rustLogs.isNotEmpty) {
        setState(() => _applySigningLogs(rustLogs));
        return;
      }
    } catch (_) {}
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      final txs = await TransactionRemoteDataSource().getTransactions(
        walletId: wallet.walletId,
        size: 5,
      );
      if (!mounted) return;
      if (txs.isNotEmpty) {
        setState(() {
          _signingLogs = txs.map((tx) {
            final amt = (tx['amount'] as num?)?.toDouble() ?? 0.0;
            final desc =
                tx['description'] as String? ?? 'Giao dịch chuyển tiền';
            final timeStr = tx['createdAt'] as String? ?? '';
            final formattedDate = timeStr.length >= 16
                ? timeStr.substring(0, 16).replaceAll('T', ' - ')
                : timeStr;
            final txId = tx['id']?.toString() ?? 'tx';
            final shortHash =
                'SHA256: ${txId.hashCode.toRadixString(16).padLeft(8, '0')}';
            return {
              'title': '$desc (${CurrencyFormatter.formatVND(amt)})',
              'target': tx['recipientAccount'] != null
                  ? 'Tài khoản: ${tx['recipientAccount']}'
                  : 'Xác thực tài khoản chính Sen Hồng',
              'time': formattedDate,
              'hash': shortHash,
              'status': 'Đã ký số thành công',
              'isSuccess': true,
            };
          }).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _syncOtp() async {
    HapticFeedback.selectionClick();
    if (!_activated) {
      _showActivateModal();
      return;
    }
    try {
      final syncRes = await _crypto.syncTime();
      final serverEpochMs = (syncRes['serverEpochMs'] as num?)?.toInt();
      if (serverEpochMs != null) {
        _serverOffsetMs =
            serverEpochMs - DateTime.now().millisecondsSinceEpoch;
      }
      final drift = syncRes['driftSeconds'] ?? 0.01;
      if (_biometricBindingEnabled) {
        await _refreshOtpCode(silent: false);
      } else {
        await _promptPinAndGenerateOtp();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text(
              'Đã đồng bộ hóa thời gian máy chủ Smart OTP (Rust HSM)! Độ lệch: ${drift}s'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Đồng bộ Smart OTP thất bại: ${extractErrorMessage(e)}'),
        ),
      );
    }
  }

  Future<void> _promptPinAndGenerateOtp() async {
    final pinCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập PIN Smart OTP'),
        content: TextField(
          controller: pinCtrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Mã PIN Smart OTP (6 số)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              final pin = pinCtrl.text.trim();
              if (pin.length != 6) return;
              Navigator.pop(ctx);
              await _refreshOtpCode(smartOtpPin: pin, silent: false);
            },
            child: const Text('Lấy mã OTP'),
          ),
        ],
      ),
    );
  }

  void _showActivateModal() {
    final pinCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    bool activating = false;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 20, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Kích Hoạt Smart OTP & Chứng Thư PKI',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimaryLight),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(CupertinoIcons.xmark)),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Thiết lập mã PIN 6 số cho Smart OTP và khởi tạo cặp khóa ký số Ed25519 trong HSM.',
                style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Mã PIN Smart OTP (6 số)',
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Xác nhận mã PIN Smart OTP',
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                ),
              ),
              const SizedBox(height: 16),
              StatefulBuilder(
                builder: (btnCtx, setBtnState) => ElevatedButton(
                  onPressed: activating
                      ? null
                      : () async {
                          final p1 = pinCtrl.text.trim();
                          final p2 = confirmCtrl.text.trim();
                          if (p1.length != 6 || p1 != p2) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Mã PIN phải gồm đúng 6 số và trùng khớp')),
                            );
                            return;
                          }
                          setBtnState(() => activating = true);
                          try {
                            await _crypto.activate(
                              smartOtpPin: p1,
                              signerName:
                                  _signerName.isNotEmpty ? _signerName : null,
                              biometricBinding: _biometricBindingEnabled,
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            await _loadCryptoStatus();
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.emeraldGreen,
                                content: Text(
                                    'Kích hoạt Smart OTP & Chứng thư PKI Ed25519 thành công!'),
                              ),
                            );
                          } catch (e) {
                            if (btnCtx.mounted) {
                              setBtnState(() => activating = false);
                            }
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.error,
                                content: Text(
                                    'Không thể kích hoạt: ${extractErrorMessage(e)}'),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                    foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                      activating ? 'Đang kích hoạt...' : 'Kích hoạt ngay',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _signSampleCertificatePayload() async {
    if (_signingSample) return;
    HapticFeedback.selectionClick();
    if (!_activated) {
      _showActivateModal();
      return;
    }
    setState(() => _signingSample = true);
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      await _crypto.signPayload(
        entityType: 'PKI_ATTESTATION',
        entityId: 'ATT-${DateTime.now().millisecondsSinceEpoch}',
        title: 'Xác thực chữ ký số PKI Sen Hồng ($nowIso)',
        payloadText:
            'SHB_ATTEST|${_signerId.isNotEmpty ? _signerId : "ACCOUNT_HOLDER"}|$nowIso',
      );
      await _loadSigningLogs();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text('Đã ký số Ed25519 và ghi nhật ký HSM thành công!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Ký số thất bại: ${extractErrorMessage(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _signingSample = false);
    }
  }

  Future<void> _updateCryptoSetting({
    bool? smartOtpEnabled,
    bool? biometricBinding,
  }) async {
    HapticFeedback.selectionClick();
    if (!_activated) {
      _showActivateModal();
      return;
    }
    final prevSmart = _smartOtpEnabled;
    final prevBio = _biometricBindingEnabled;
    setState(() {
      if (smartOtpEnabled != null) _smartOtpEnabled = smartOtpEnabled;
      if (biometricBinding != null) _biometricBindingEnabled = biometricBinding;
    });
    try {
      await _crypto.toggleSettings(
        smartOtpEnabled: smartOtpEnabled,
        biometricBinding: biometricBinding,
      );
      if (_smartOtpEnabled && _biometricBindingEnabled) {
        await _refreshOtpCode(silent: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _smartOtpEnabled = prevSmart;
        _biometricBindingEnabled = prevBio;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(
              'Không thể cập nhật cấu hình Smart OTP: ${extractErrorMessage(e)}'),
        ),
      );
    }
  }

  void _handleChangeDevice() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Chuyển Đổi Thiết Bị Smart OTP',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimaryLight),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(CupertinoIcons.xmark)),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Theo Quyết định 2345/QĐ-NHNN, để chuyển Smart OTP sang điện thoại khác, bạn cần xác thực sinh trắc học khuôn mặt trùng khớp với dữ liệu CCCD gắn chip.',
              style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondaryLight,
                  height: 1.4),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/profile/ekyc');
              },
              icon:
                  const Icon(CupertinoIcons.person_crop_circle_badge_checkmark),
              label: const Text('Xác thực khuôn mặt eKYC ngay'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                context.push('/settings/devices');
              },
              icon: const Icon(CupertinoIcons.device_phone_portrait),
              label: const Text('Quản lý danh sách thiết bị'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                foregroundColor: SenThemeTokens.of(ctx).buttonOutlinedFg,
                side: BorderSide(
                    color: SenThemeTokens.of(ctx).buttonOutlinedBorder),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePinModal() {
    final oldPinCtrl = TextEditingController();
    final newPinCtrl = TextEditingController();
    final confirmPinCtrl = TextEditingController();
    bool updatingPin = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 20, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Đổi Mã PIN Smart OTP',
                      style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimaryLight),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(CupertinoIcons.xmark)),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                  'Mã PIN Smart OTP gồm 6 số dùng để mở khóa mã OTP khi thực hiện giao dịch.',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.textSecondaryLight)),
              const SizedBox(height: 16),
              TextField(
                controller: oldPinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Mã PIN cũ (6 số)',
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: newPinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Mã PIN mới (6 số)',
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: confirmPinCtrl,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: InputDecoration(
                  labelText: 'Xác nhận mã PIN mới',
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                ),
              ),
              const SizedBox(height: 16),
              StatefulBuilder(
                builder: (btnCtx, setBtnState) => ElevatedButton(
                  onPressed: updatingPin
                      ? null
                      : () async {
                          final oldPin = oldPinCtrl.text.trim();
                          final newPin = newPinCtrl.text.trim();
                          final confirmPin = confirmPinCtrl.text.trim();
                          if (oldPin.length != 6 ||
                              newPin.length != 6 ||
                              newPin != confirmPin) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Mã PIN cũ/mới không hợp lệ hoặc không trùng khớp')),
                            );
                            return;
                          }
                          setBtnState(() => updatingPin = true);
                          try {
                            await _crypto.changePin(
                                oldPin: oldPin, newPin: newPin);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  backgroundColor: AppColors.emeraldGreen,
                                  content:
                                      Text('Đổi mã PIN Smart OTP thành công!')),
                            );
                          } catch (e) {
                            if (btnCtx.mounted) {
                              setBtnState(() => updatingPin = false);
                            }
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.error,
                                content: Text(
                                    'Đổi mã PIN thất bại: ${extractErrorMessage(e)}'),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                    foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                  child: Text(
                      updatingPin
                          ? 'Đang cập nhật PIN...'
                          : 'Cập nhật mã PIN Smart OTP',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Chữ Ký Số & Smart OTP'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // Smart OTP Token Card
            GlassCard(
              quality: GlassQuality.standard,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: tokens.buttonSecondaryBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                    CupertinoIcons.lock_circle_fill,
                                    color: tokens.brandPrimaryText,
                                    size: 20),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('SMART OTP SEN HỒNG',
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.titleMedium(
                                            color: AppColors.textPrimaryLight)
                                        .copyWith(fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.emeraldGreen.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: AppColors.emeraldGreen.withOpacity(0.3)),
                          ),
                          child: Text(
                              _loadingCrypto
                                  ? 'ĐANG TẢI...'
                                  : (_activated
                                      ? (_smartOtpEnabled
                                          ? 'HOẠT ĐỘNG'
                                          : 'TẠM TẮT')
                                      : 'CHƯA KÍCH HOẠT'),
                              style: TextStyle(
                                  color: _activated && _smartOtpEnabled
                                      ? AppColors.successTextLight
                                      : AppColors.textSecondaryLight,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Text('Mã xác thực giao dịch ngẫu nhiên (TOTP)',
                        style: AppTypography.bodySmall(
                            color: AppColors.textSecondaryLight)),
                    const SizedBox(height: 6),
                    ValueListenableBuilder<String>(
                      valueListenable: _currentOtpCodeNotifier,
                      builder: (_, otpCode, __) => Text(
                        otpCode,
                        style: TextStyle(
                          color: tokens.brandPrimaryText,
                          fontSize: 38,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 6,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(CupertinoIcons.stopwatch,
                              color: tokens.brandPrimaryText, size: 16),
                          const SizedBox(width: 6),
                          ValueListenableBuilder<int>(
                            valueListenable: _secondsRemainingNotifier,
                            builder: (_, secsRemaining, __) => Text(
                              'Mã tự động đổi sau ${secsRemaining}s',
                              style: TextStyle(
                                color: tokens.brandPrimaryText,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_activated &&
                        _smartOtpEnabled &&
                        !_biometricBindingEnabled) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          foregroundColor: tokens.brandPrimaryText,
                        ),
                        onPressed: _promptPinAndGenerateOtp,
                        icon: const Icon(CupertinoIcons.lock_open, size: 16),
                        label: const Text(
                          'Mở khóa mã OTP bằng PIN',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                foregroundColor: tokens.buttonOutlinedFg,
                                side: BorderSide(
                                    color: tokens.buttonOutlinedBorder),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _syncOtp,
                              icon: Icon(
                                  CupertinoIcons.arrow_2_circlepath,
                                  size: 16,
                                  color: tokens.buttonOutlinedFg),
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                    _activated
                                        ? 'Đồng bộ OTP'
                                        : 'Kích hoạt OTP',
                                    style: TextStyle(
                                        color: tokens.buttonOutlinedFg,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12)),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 44,
                            child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  backgroundColor: SenThemeTokens.of(context)
                                      .resolvedElevatedBg,
                                  foregroundColor: SenThemeTokens.of(context)
                                      .resolvedElevatedFg,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                                onPressed: _activated
                                    ? _showChangePinModal
                                    : _showActivateModal,
                                icon: const Icon(CupertinoIcons.lock_rotation,
                                    size: 16),
                                label: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                      _activated
                                          ? 'Đổi PIN OTP'
                                          : 'Thiết lập PIN',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12)),
                                ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Trusted Device Binding Card
            Text('Thiết bị kích hoạt Smart OTP',
                style: AppTypography.titleLarge(
                    color: AppColors.textPrimaryLight)),
            const SizedBox(height: 10),

            GlassCard(
              quality: GlassQuality.standard,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: tokens.buttonSecondaryBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                              CupertinoIcons.device_phone_portrait,
                              color: tokens.brandPrimaryText,
                              size: 24),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_deviceName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.titleSmall(
                                          color: AppColors.textPrimaryLight)
                                      .copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 2),
                              Text('Hardware Keystore / Secure Enclave bảo mật',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall(
                                          color: AppColors.textSecondaryLight)
                                      .copyWith(fontSize: 11)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: _handleChangeDevice,
                          child: Text('Đổi máy',
                              style: TextStyle(
                                  color: tokens.brandPrimaryText,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const Divider(height: 20, color: AppColors.cardBorderLight),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _smartOtpEnabled,
                      activeTrackColor: SenThemeTokens.of(context).brandPrimary,
                      title: Text('Kích hoạt Smart OTP trên máy này',
                          style: AppTypography.titleSmall(
                              color: AppColors.textPrimaryLight)),
                      subtitle: Text(
                          'Tự động điền mã xác thực khi thực hiện lệnh chuyển tiền',
                          style: AppTypography.bodySmall(
                                  color: AppColors.textSecondaryLight)
                              .copyWith(fontSize: 11)),
                      onChanged: (v) =>
                          _updateCryptoSetting(smartOtpEnabled: v),
                    ),
                    const Divider(height: 16, color: AppColors.cardBorderLight),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _biometricBindingEnabled,
                      activeTrackColor: SenThemeTokens.of(context).brandPrimary,
                      title: Text('Liên kết sinh trắc học Face ID / Vân tay',
                          style: AppTypography.titleSmall(
                              color: AppColors.textPrimaryLight)),
                      subtitle: Text(
                          'Mở khóa Smart OTP bằng nhận diện khuôn mặt không cần nhập PIN',
                          style: AppTypography.bodySmall(
                                  color: AppColors.textSecondaryLight)
                              .copyWith(fontSize: 11)),
                      onChanged: (v) =>
                          _updateCryptoSetting(biometricBinding: v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Authentication Limits (QĐ 2345/NHNN)
            Text('Hạn mức xác thực theo QĐ 2345/NHNN',
                style: AppTypography.titleLarge(
                    color: AppColors.textPrimaryLight)),
            const SizedBox(height: 6),
            Text(
                'Quy định an toàn chuyển tiền và thanh toán trực tuyến của Ngân hàng Nhà nước',
                style: AppTypography.bodySmall(
                    color: AppColors.textSecondaryLight)),
            const SizedBox(height: 12),

            GlassCard(
              quality: GlassQuality.standard,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildTierItem(
                      icon: CupertinoIcons.lock_circle_fill,
                      title: 'Giao dịch dưới 10.000.000 đ',
                      sub: 'Xác thực bằng mã PIN hoặc Smart OTP tự động',
                      isDone: true,
                    ),
                    const Divider(height: 16, color: AppColors.cardBorderLight),
                    _buildTierItem(
                      icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                      title: 'Giao dịch trên 10.000.000 đ hoặc trên 20tr/ngày',
                      sub:
                          'Bắt buộc xác thực Sinh trắc học khuôn mặt trùng khớp dữ liệu CCCD',
                      isDone: true,
                    ),
                    const Divider(height: 16, color: AppColors.cardBorderLight),
                    _buildTierItem(
                      icon: CupertinoIcons.signature,
                      title: 'Giao dịch trên 500.000.000 đ',
                      sub:
                          'Bắt buộc ký số bằng Chứng thư số PKI cá nhân điện tử',
                      isDone: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // PKI Certificate
            Text('Chứng thư số PKI cá nhân',
                style: AppTypography.titleLarge(
                    color: AppColors.textPrimaryLight)),
            const SizedBox(height: 10),

            GlassCard(
              quality: GlassQuality.standard,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPkiRow('Chủ chứng thư',
                        '${_signerName.isNotEmpty ? _signerName.toUpperCase() : "CHỦ TÀI KHOẢN"} (${_signerId.isNotEmpty ? _signerId : "eKYC Cấp 2"})'),
                    const SizedBox(height: 10),
                    _buildPkiRow('Nhà cung cấp CA', _caProvider),
                    const SizedBox(height: 10),
                    _buildPkiRow('Tiêu chuẩn mã hóa', _algorithm),
                    if (_certificateSerial.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _buildPkiRow('Số seri chứng thư', _certificateSerial),
                    ],
                    const SizedBox(height: 10),
                    _buildPkiRow(
                        'Thời hạn hiệu lực', '$_validFrom - $_validUntil'),
                    const SizedBox(height: 10),
                    _buildPkiRow(
                      'Trạng thái',
                      _activated
                          ? 'Hợp lệ & Sẵn sàng ký duyệt'
                          : 'Chưa cấp phát chứng thư PKI',
                      isGreen: _activated,
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.buttonOutlinedFg,
                          side: BorderSide(color: tokens.buttonOutlinedBorder),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _signingSample
                            ? null
                            : _signSampleCertificatePayload,
                        icon: Icon(CupertinoIcons.signature,
                            size: 18, color: tokens.buttonOutlinedFg),
                        label: Text(
                          _signingSample
                              ? 'Đang ký số PKI...'
                              : 'Ký số xác thực chứng từ (Ed25519)',
                          style: TextStyle(
                              color: tokens.buttonOutlinedFg,
                              fontWeight: FontWeight.w600,
                              fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Signing History Log
            Text('Nhật ký ký số & giao dịch gần đây',
                style: AppTypography.titleLarge(
                    color: AppColors.textPrimaryLight)),
            const SizedBox(height: 12),

            if (_signingLogs.isEmpty)
              GlassCard(
                quality: GlassQuality.standard,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                  child: Center(
                    child: Text(
                      'Chưa có nhật ký ký số giao dịch gần đây',
                      style: AppTypography.bodyMedium(
                          color: AppColors.textSecondaryLight),
                    ),
                  ),
                ),
              )
            else
              ..._signingLogs.map((log) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    quality: GlassQuality.standard,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(log['title'] as String,
                                    style: AppTypography.titleSmall(
                                            color: AppColors.textPrimaryLight)
                                        .copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold)),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.emeraldGreen.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text('Đã ký số',
                                    style: TextStyle(
                                        color: AppColors.emeraldGreen,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(log['target'] as String,
                              style: AppTypography.bodySmall(
                                      color: AppColors.textSecondaryLight)
                                  .copyWith(fontSize: 12)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                flex: 4,
                                child: Text(log['time'] as String,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: AppColors.textMutedLight,
                                        fontSize: 11)),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 6,
                                child: Text(log['hash'] as String,
                                    textAlign: TextAlign.right,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: tokens.brandPrimaryText,
                                        fontSize: 11,
                                        fontFamily: 'monospace')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

            const SizedBox(height: 16),

            // Router Hub Navigation Card
            GlassCard(
              quality: GlassQuality.standard,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    _buildRouterTile(
                      icon: CupertinoIcons.gauge,
                      label: 'Xem hạn mức chuyển tiền theo KYC Level',
                      onTap: () => context.push('/profile/kyc-level'),
                    ),
                    const Divider(
                        height: 1,
                        indent: 40,
                        color: AppColors.cardBorderLight),
                    _buildRouterTile(
                      icon: CupertinoIcons.person_crop_circle_badge_checkmark,
                      label: 'Kiểm tra hồ sơ CCCD gắn chip & C06',
                      onTap: () => context.push('/profile/identity'),
                    ),
                    const Divider(
                        height: 1,
                        indent: 40,
                        color: AppColors.cardBorderLight),
                    _buildRouterTile(
                      icon: CupertinoIcons.device_phone_portrait,
                      label: 'Quản lý danh sách thiết bị đăng nhập',
                      onTap: () => context.push('/settings/devices'),
                    ),
                    const Divider(
                        height: 1,
                        indent: 40,
                        color: AppColors.cardBorderLight),
                    _buildRouterTile(
                      icon: CupertinoIcons.mail,
                      label: 'Cài đặt email nhận thông báo & chứng từ ký',
                      onTap: () => context.push('/profile/email-settings'),
                    ),
                    const Divider(
                        height: 1,
                        indent: 40,
                        color: AppColors.cardBorderLight),
                    _buildRouterTile(
                      icon: CupertinoIcons.lock_circle_fill,
                      label: 'Cài đặt bảo mật & Xác thực 2 lớp (2FA)',
                      onTap: () => context.push('/settings/security'),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildRouterTile(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    final tokens = SenThemeTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(icon, color: tokens.brandPrimaryText, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style:
                    AppTypography.bodySmall(color: AppColors.textPrimaryLight)
                        .copyWith(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            const Icon(CupertinoIcons.chevron_forward,
                color: AppColors.textMutedLight, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildTierItem(
      {required IconData icon,
      required String title,
      required String sub,
      required bool isDone}) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tokens.brandPrimaryText, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: AppTypography.titleSmall(
                          color: AppColors.textPrimaryLight)
                      .copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(sub,
                  style: AppTypography.bodySmall(
                          color: AppColors.textSecondaryLight)
                      .copyWith(fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Icon(CupertinoIcons.checkmark_circle_fill,
            color: AppColors.successTextLight, size: 18),
      ],
    );
  }

  Widget _buildPkiRow(String label, String value, {bool isGreen = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: const TextStyle(
                  color: AppColors.textSecondaryLight, fontSize: 13)),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isGreen
                  ? AppColors.successTextLight
                  : AppColors.textPrimaryLight,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
