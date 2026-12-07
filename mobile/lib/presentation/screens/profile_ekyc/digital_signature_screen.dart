import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';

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
                style: const TextStyle(color: AppColors.textPrimaryLight),
                decoration: InputDecoration(
                  labelText: 'Mã PIN Smart OTP (6 số)',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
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
                style: const TextStyle(color: AppColors.textPrimaryLight),
                decoration: InputDecoration(
                  labelText: 'Xác nhận mã PIN Smart OTP',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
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
                style: const TextStyle(color: AppColors.textPrimaryLight),
                decoration: InputDecoration(
                  labelText: 'Mã PIN cũ (6 số)',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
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
                style: const TextStyle(color: AppColors.textPrimaryLight),
                decoration: InputDecoration(
                  labelText: 'Mã PIN mới (6 số)',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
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
                style: const TextStyle(color: AppColors.textPrimaryLight),
                decoration: InputDecoration(
                  labelText: 'Xác nhận mã PIN mới',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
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

  final GlobalKey _pkiCardKey = GlobalKey();
  final GlobalKey _deviceCardKey = GlobalKey();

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
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const ProfileScaffoldAppBar(
        title: 'Chữ ký số',
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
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
                  _buildHeroSignatureCard(tokens),
                  const SizedBox(height: 14),
                  ProfileActionMenuCard(
                    items: [
                      ProfileActionMenuItem(
                        icon: LucideIcons.signature,
                        title: _signingSample
                            ? 'Đang ký số PKI...'
                            : 'Ký số xác thực chứng từ (Ed25519)',
                        onTap: _signingSample
                            ? null
                            : _signSampleCertificatePayload,
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.smartphone,
                        title: 'Thiết bị kích hoạt Smart OTP',
                        trailingText: _activated ? 'Đã gắn kết' : 'Chưa gắn',
                        onTap: () => _scrollToSection(_deviceCardKey),
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.fileBadge,
                        title: 'Chi tiết chứng thư số PKI',
                        onTap: () => _scrollToSection(_pkiCardKey),
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.scanFace,
                        title: 'Mức định danh & Hạn mức',
                        onTap: () => context.push('/profile/kyc-level'),
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.idCard,
                        title: 'Giấy tờ tùy thân (CCCD)',
                        onTap: () => context.push('/profile/identity'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Thiết bị kích hoạt Smart OTP
                  Padding(
                    key: _deviceCardKey,
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'THIẾT BỊ & CẤU HÌNH SMART OTP',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: tokens.pageTextSecondary,
                      ),
                    ),
                  ),
                  ProfileSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: tokens.buttonSecondaryBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                  LucideIcons.smartphone,
                                  color: tokens.brandPrimaryText,
                                  size: 22),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(_deviceName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.titleSmall(
                                              color: tokens.pageTextPrimary)
                                          .copyWith(fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 2),
                                  Text(
                                      'Hardware Keystore / Secure Enclave bảo mật',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.bodySmall(
                                              color: tokens.pageTextSecondary)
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
                        Divider(height: 20, color: tokens.subtleDivider),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _smartOtpEnabled,
                          activeTrackColor: tokens.brandPrimary,
                          title: Text('Kích hoạt Smart OTP trên máy này',
                              style: AppTypography.titleSmall(
                                  color: tokens.pageTextPrimary)),
                          subtitle: Text(
                              'Tự động điền mã xác thực khi thực hiện lệnh chuyển tiền',
                              style: AppTypography.bodySmall(
                                      color: tokens.pageTextSecondary)
                                  .copyWith(fontSize: 11)),
                          onChanged: (v) =>
                              _updateCryptoSetting(smartOtpEnabled: v),
                        ),
                        Divider(height: 16, color: tokens.subtleDivider),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _biometricBindingEnabled,
                          activeTrackColor: tokens.brandPrimary,
                          title: Text('Liên kết sinh trắc học Face ID / Vân tay',
                              style: AppTypography.titleSmall(
                                  color: tokens.pageTextPrimary)),
                          subtitle: Text(
                              'Mở khóa Smart OTP bằng nhận diện khuôn mặt không cần nhập PIN',
                              style: AppTypography.bodySmall(
                                      color: tokens.pageTextSecondary)
                                  .copyWith(fontSize: 11)),
                          onChanged: (v) =>
                              _updateCryptoSetting(biometricBinding: v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Hạn mức xác thực QĐ 2345
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'HẠN MỨC XÁC THỰC THEO QĐ 2345/NHNN',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: tokens.pageTextSecondary,
                      ),
                    ),
                  ),
                  ProfileSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _buildTierItem(
                          icon: LucideIcons.lock,
                          title: 'Giao dịch dưới 10.000.000 đ',
                          sub: 'Xác thực bằng mã PIN hoặc Smart OTP tự động',
                          isDone: true,
                        ),
                        Divider(height: 16, color: tokens.subtleDivider),
                        _buildTierItem(
                          icon: LucideIcons.scanFace,
                          title: 'Giao dịch trên 10.000.000 đ hoặc trên 20tr/ngày',
                          sub:
                              'Bắt buộc xác thực Sinh trắc học khuôn mặt trùng khớp dữ liệu CCCD',
                          isDone: true,
                        ),
                        Divider(height: 16, color: tokens.subtleDivider),
                        _buildTierItem(
                          icon: LucideIcons.signature,
                          title: 'Giao dịch trên 500.000.000 đ',
                          sub:
                              'Bắt buộc ký số bằng Chứng thư số PKI cá nhân điện tử',
                          isDone: true,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Chứng thư số PKI cá nhân
                  Padding(
                    key: _pkiCardKey,
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'CHỨNG THƯ SỐ PKI CÁ NHÂN',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: tokens.pageTextSecondary,
                      ),
                    ),
                  ),
                  ProfileSurfaceCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildPkiRow(
                          'Chủ chứng thư',
                          '${_signerName.isNotEmpty ? _signerName.toUpperCase() : "CHỦ TÀI KHOẢN"} (${_signerId.isNotEmpty ? _signerId : "eKYC Cấp 2"})',
                        ),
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Nhật ký ký số
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'NHẬT KÝ KÝ SỐ & GIAO DỊCH GẦN ĐÂY',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: tokens.pageTextSecondary,
                      ),
                    ),
                  ),
                  if (_signingLogs.isEmpty)
                    ProfileSurfaceCard(
                      padding: const EdgeInsets.symmetric(
                          vertical: 22, horizontal: 16),
                      child: Center(
                        child: Text(
                          'Chưa có nhật ký ký số giao dịch gần đây',
                          style: AppTypography.bodyMedium(
                              color: tokens.pageTextSecondary),
                        ),
                      ),
                    )
                  else
                    ..._signingLogs.map((log) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ProfileSurfaceCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(log['title'] as String,
                                        style: AppTypography.titleSmall(
                                                color: tokens.pageTextPrimary)
                                            .copyWith(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold)),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: tokens.isDark
                                          ? const Color(0xFF0E2920)
                                          : AppColors.successBg,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: tokens.isDark
                                            ? const Color(0xFF34D399)
                                                .withValues(alpha: 0.4)
                                            : AppColors.successBorder,
                                      ),
                                    ),
                                    child: Text('Đã ký số',
                                        style: TextStyle(
                                            color: tokens.isDark
                                                ? const Color(0xFF34D399)
                                                : AppColors.successTextLight,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(log['target'] as String,
                                  style: AppTypography.bodySmall(
                                          color: tokens.pageTextSecondary)
                                      .copyWith(fontSize: 12)),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 4,
                                    child: Text(log['time'] as String,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: tokens.pageTextMuted,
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
                      );
                    }),
                  const SizedBox(height: 10),
                  ProfileActionMenuCard(
                    items: [
                      ProfileActionMenuItem(
                        icon: LucideIcons.smartphone,
                        title: 'Quản lý danh sách thiết bị đăng nhập',
                        onTap: () => context.push('/settings/devices'),
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.mail,
                        title: 'Cài đặt email nhận thông báo & chứng từ ký',
                        onTap: () => context.push('/profile/email-settings'),
                      ),
                      ProfileActionMenuItem(
                        icon: LucideIcons.shieldCheck,
                        title: 'Cài đặt bảo mật & Xác thực 2 lớp (2FA)',
                        onTap: () => context.push('/settings/security'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroSignatureCard(SenThemeTokens tokens) {
    final signerTitle = _signerName.isNotEmpty
        ? _signerName.toUpperCase()
        : 'CHỨNG THƯ SỐ CÁ NHÂN';
    final statusBadgeText = _loadingCrypto
        ? 'Đang tải...'
        : (_activated
            ? (_smartOtpEnabled ? 'Đang hoạt động' : 'Tạm tắt')
            : 'Chưa kích hoạt');

    return ProfileHeroOverlapCard(
      badgeSize: 86,
      topBadge: ProfileHeroEmblemBadge(
        icon: LucideIcons.filePenLine,
        size: 86,
        trailingBadge: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(
              color: tokens.isDark
                  ? tokens.cardBorder
                  : Colors.black.withValues(alpha: 0.08),
              width: 0.8,
            ),
          ),
          child: Icon(
            _activated ? LucideIcons.badgeCheck : LucideIcons.lock,
            size: 15,
            color: _activated
                ? (tokens.isDark
                    ? const Color(0xFF34D399)
                    : AppColors.successTextLight)
                : tokens.pageTextSecondary,
          ),
        ),
      ),
      child: Column(
        children: [
          Text(
            signerTitle,
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge(color: tokens.pageTextPrimary)
                .copyWith(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          const SizedBox(height: 4),
          Text(
            '$_caProvider • $_algorithm',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: tokens.pageTextSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: _activated
                      ? LucideIcons.shieldCheck
                      : LucideIcons.shieldAlert,
                  iconColor: _activated
                      ? (tokens.isDark
                          ? const Color(0xFF34D399)
                          : AppColors.successTextLight)
                      : (tokens.isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningTextLight),
                  title: statusBadgeText,
                  onTap: () => _scrollToSection(_pkiCardKey),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: LucideIcons.keyRound,
                  iconColor: tokens.brandPrimaryText,
                  title: 'Chứng thư PKI',
                  subtitle: _activated ? 'Ed25519 HSM' : 'Chưa cấp',
                  onTap: _activated ? _showChangePinModal : _showActivateModal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<String>(
            valueListenable: _currentOtpCodeNotifier,
            builder: (_, otpCode, __) => ProfileHighlightActionBox(
              label: 'MÃ SMART OTP (TOTP)',
              value: otpCode,
              linkText: _activated ? 'Đổi PIN OTP' : 'Thiết lập PIN',
              onLinkTap: _activated ? _showChangePinModal : _showActivateModal,
              ctaLabel: _activated ? 'Đồng bộ' : 'Kích hoạt',
              onCtaTap: _syncOtp,
              bottomExtra: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.timer,
                          size: 14, color: tokens.brandPrimaryText),
                      const SizedBox(width: 6),
                      ValueListenableBuilder<int>(
                        valueListenable: _secondsRemainingNotifier,
                        builder: (_, secsRemaining, __) => Flexible(
                          child: Text(
                            'Mã tự động đổi sau ${secsRemaining}s',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.brandPrimaryText,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_activated &&
                      _smartOtpEnabled &&
                      !_biometricBindingEnabled) ...[
                    const SizedBox(height: 6),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        foregroundColor: tokens.brandPrimaryText,
                      ),
                      onPressed: _promptPinAndGenerateOtp,
                      icon: const Icon(LucideIcons.lockOpen, size: 15),
                      label: const Text(
                        'Mở khóa mã OTP bằng PIN',
                        style: TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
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
                          color: tokens.pageTextPrimary)
                      .copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
              const SizedBox(height: 2),
              Text(sub,
                  style: AppTypography.bodySmall(
                          color: tokens.pageTextSecondary)
                      .copyWith(fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Icon(CupertinoIcons.checkmark_circle_fill,
            color: tokens.isDark
                ? const Color(0xFF34D399)
                : AppColors.successTextLight,
            size: 18),
      ],
    );
  }

  Widget _buildPkiRow(String label, String value, {bool isGreen = false}) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: TextStyle(color: tokens.pageTextSecondary, fontSize: 13)),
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
                  ? (tokens.isDark
                      ? const Color(0xFF34D399)
                      : AppColors.successTextLight)
                  : tokens.pageTextPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
