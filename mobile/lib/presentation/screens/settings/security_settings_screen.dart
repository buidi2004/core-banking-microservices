import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/biometric_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import '../../widgets/glass_back_button.dart';

class SecuritySettingsScreen extends StatefulWidget {
  const SecuritySettingsScreen({super.key});

  @override
  State<SecuritySettingsScreen> createState() => _SecuritySettingsScreenState();
}

class _SecuritySettingsScreenState extends State<SecuritySettingsScreen> {
  bool _biometricLogin = true;
  bool _faceMatchQd2345 = true;
  bool _twoFactorAuth = true;
  bool _pinLockApp = false;
  bool _geoFencingProtection = true;
  int _selectedBioThresholdIdx = 1; // 0: 5tr, 1: 10tr (QĐ 2345), 2: Mọi GD
  bool _isSavingBiometric = false;

  static const List<int> _thresholdValues = [5000000, 10000000, 0];

  final List<String> _thresholdLabels = [
    'Từ 5.000.000 đ',
    'Từ 10.000.000 đ (Chuẩn QĐ 2345)',
    'Mọi giao dịch bất kể số tiền',
  ];

  @override
  void initState() {
    super.initState();
    _loadBiometricSettings();
  }

  Future<void> _loadBiometricSettings() async {
    try {
      final data = await BiometricRemoteDataSource().getSettings();
      if (!mounted) return;
      final enabled = data['biometricPaymentEnabled'] as bool? ?? true;
      final threshold =
          (data['biometricThresholdAmount'] as num?)?.toInt() ?? 10000000;
      int idx = 1;
      if (threshold == 0) {
        idx = 2;
      } else if (threshold <= 5000000) {
        idx = 0;
      } else {
        idx = 1;
      }
      setState(() {
        _faceMatchQd2345 = enabled;
        _selectedBioThresholdIdx = idx;
      });
    } catch (_) {}
  }

  Future<void> _saveBiometricSettings(
      {bool? enabled, int? thresholdIdx}) async {
    if (_isSavingBiometric) return;
    setState(() => _isSavingBiometric = true);
    try {
      final nextEnabled = enabled ?? _faceMatchQd2345;
      final nextIdx = thresholdIdx ?? _selectedBioThresholdIdx;
      final nextThreshold = _thresholdValues[nextIdx];
      await BiometricRemoteDataSource().updateSettings(
        biometricPaymentEnabled: nextEnabled,
        biometricThresholdAmount: nextThreshold,
      );
      if (!mounted) return;
      setState(() {
        _faceMatchQd2345 = nextEnabled;
        _selectedBioThresholdIdx = nextIdx;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text(
            nextEnabled
                ? 'Đã lưu cấu hình quét khuôn mặt: ${_thresholdLabels[nextIdx]}'
                : 'Đã tắt quét khuôn mặt cho GD < 10 triệu. GD >= 10 triệu vẫn bắt buộc theo QĐ 2345.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text(extractErrorMessage(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingBiometric = false);
    }
  }

  void _showChangePasswordModal() {
    final oldPassCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    final confirmPassCtrl = TextEditingController();
    final otpCtrl = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);

    // Trạng thái của bottom sheet: OTP Gmail bắt buộc trước khi đổi mật khẩu.
    bool sheetOpen = true;
    bool otpSent = false;
    String maskedEmail = '';
    bool isSendingOtp = false;
    bool isSubmitting = false;

    final sheetTokens = SenThemeTokens.of(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Color.lerp(
          const Color(0xFF0D1B2A), sheetTokens.brandPrimaryDark, 0.20)!,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final tokens = SenThemeTokens.of(ctx);
          Future<void> sendOtp() async {
            setSheetState(() => isSendingOtp = true);
            try {
              final data =
                  await AuthRemoteDataSource().requestChangePasswordOtp();
              if (!sheetOpen || !mounted) return;
              setSheetState(() {
                otpSent = true;
                maskedEmail = (data['maskedEmail'] as String?) ?? '';
              });
            } catch (e) {
              if (!sheetOpen || !mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.error,
                  content: Text('Không thể gửi mã OTP: $e'),
                ),
              );
            } finally {
              if (sheetOpen && mounted) {
                setSheetState(() => isSendingOtp = false);
              }
            }
          }

          Future<void> submit() async {
            if (oldPassCtrl.text.isEmpty) {
              messenger.showSnackBar(const SnackBar(
                backgroundColor: AppColors.error,
                content: Text('Vui lòng nhập mật khẩu hiện tại'),
              ));
              return;
            }
            if (newPassCtrl.text.length < 6) {
              messenger.showSnackBar(const SnackBar(
                backgroundColor: AppColors.error,
                content: Text('Mật khẩu mới phải có tối thiểu 6 ký tự'),
              ));
              return;
            }
            if (newPassCtrl.text != confirmPassCtrl.text) {
              messenger.showSnackBar(const SnackBar(
                backgroundColor: AppColors.error,
                content: Text('Mật khẩu mới xác nhận không khớp'),
              ));
              return;
            }
            if (!otpSent) {
              messenger.showSnackBar(const SnackBar(
                backgroundColor: AppColors.error,
                content: Text(
                    'Vui lòng nhấn "Gửi mã OTP qua Gmail" để xác thực trước khi lưu'),
              ));
              return;
            }
            if (otpCtrl.text.trim().length < 6) {
              messenger.showSnackBar(const SnackBar(
                backgroundColor: AppColors.error,
                content: Text('Vui lòng nhập đủ 6 chữ số mã OTP'),
              ));
              return;
            }

            setSheetState(() => isSubmitting = true);
            try {
              // Đổi mã OTP 6 số thành otpToken JWT trước khi gửi lên backend.
              String otpToken = otpCtrl.text.trim();
              final phone = await AppSecureStorage.safeRead(
                  AppSecureStorage.instance,
                  key: AppConstants.keyPhoneNumber);
              if (phone != null && phone.isNotEmpty) {
                final verifyRes = await AuthRemoteDataSource().verifyOtpFull(
                  phoneNumber: phone,
                  otp: otpToken,
                  purpose: 'CHANGE_PASSWORD',
                );
                otpToken = (verifyRes['otpToken'] ??
                    verifyRes['tempToken'] ??
                    otpToken) as String;
              }

              await AuthRemoteDataSource().changePassword(
                oldPassword: oldPassCtrl.text,
                newPassword: newPassCtrl.text,
                otp: otpToken,
              );
              if (!mounted) return;
              sheetOpen = false;
              if (ctx.mounted) Navigator.pop(ctx);
              messenger.showSnackBar(
                const SnackBar(
                  backgroundColor: AppColors.emeraldGreen,
                  content:
                      Text('Đổi mật khẩu thành công! Vui lòng đăng nhập lại.'),
                ),
              );
              router.go('/auth/login');
            } catch (e) {
              if (!mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AppColors.error,
                  content: Text('Lỗi: $e'),
                ),
              );
            } finally {
              if (sheetOpen && mounted) {
                setSheetState(() => isSubmitting = false);
              }
            }
          }

          return Padding(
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
                          'Đổi Mật Khẩu Đăng Nhập',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(CupertinoIcons.xmark_circle_fill,
                            color: Colors.white38),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Vì lý do bảo mật, chúng tôi sẽ gửi mã OTP 6 số tới Gmail chính chủ để xác thực trước khi đổi mật khẩu.',
                    style: TextStyle(
                        color: Colors.white54, fontSize: 12, height: 1.35),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: oldPassCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu hiện tại',
                      labelStyle: const TextStyle(color: Colors.white70),
                      prefixIcon: Icon(CupertinoIcons.lock_fill,
                          color: tokens.accentGlow),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: newPassCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu mới (tối thiểu 6 ký tự)',
                      labelStyle: const TextStyle(color: Colors.white70),
                      prefixIcon: Icon(CupertinoIcons.lock_fill,
                          color: tokens.accentGlow),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmPassCtrl,
                    obscureText: true,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Xác nhận mật khẩu mới',
                      labelStyle: const TextStyle(color: Colors.white70),
                      prefixIcon: Icon(
                          CupertinoIcons.checkmark_seal_fill,
                          color: tokens.accentGlow),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                            color: Colors.white.withValues(alpha: 0.1)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Bước 1: Gửi mã OTP tới Gmail chính chủ
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.accentGlow,
                        side: BorderSide(
                          color: tokens.accentGlow.withValues(alpha: 0.65),
                        ),
                      ),
                      onPressed: isSendingOtp ? null : sendOtp,
                      icon: isSendingOtp
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: tokens.accentGlow),
                            )
                          : const Icon(CupertinoIcons.mail_solid, size: 18),
                      label: Text(
                        otpSent
                            ? 'Gửi lại mã OTP qua Gmail'
                            : 'Gửi mã OTP qua Gmail',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  if (otpSent) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldGreen.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color:
                                AppColors.emeraldGreen.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(CupertinoIcons.checkmark_seal_fill,
                              color: AppColors.emeraldGreen, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              maskedEmail.isNotEmpty
                                  ? 'Mã OTP đã gửi tới Gmail $maskedEmail (hiệu lực 180s). Vui lòng kiểm tra Hộp thư đến / Thư rác.'
                                  : 'Mã OTP đã gửi tới Gmail chính chủ (hiệu lực 180s).',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: otpCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          letterSpacing: 8,
                          fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        counterText: '',
                        labelText: 'Mã OTP (6 số)',
                        labelStyle: const TextStyle(color: Colors.white70),
                        prefixIcon: Icon(
                            CupertinoIcons.number_circle_fill,
                            color: tokens.accentGlow),
                        filled: true,
                        fillColor: Colors.white.withValues(alpha: 0.05),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                              color: Colors.white.withValues(alpha: 0.1)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.resolvedElevatedBg,
                        foregroundColor: tokens.resolvedElevatedFg,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: isSubmitting ? null : submit,
                      child: isSubmitting
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: tokens.resolvedElevatedFg,
                                  strokeWidth: 2),
                            )
                          : const Text('Xác Nhận OTP & Lưu Mật Khẩu Mới',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.bold)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push('/auth/forgot-password');
                    },
                    icon: Icon(
                        CupertinoIcons.arrow_counterclockwise_circle_fill,
                        size: 16,
                        color: tokens.accentGlow),
                    label: Text(
                      'Quên mật khẩu? Khôi phục qua Gmail',
                      style: TextStyle(
                          color: tokens.accentGlow,
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showEmergencyLockDialog() {
    bool isLocking = false;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF0D1B2A),
          title: const Row(
            children: [
              Icon(CupertinoIcons.lock_slash_fill,
                  color: AppColors.error, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text('Khóa Khẩn Cấp Tài Khoản?',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: const Text(
            'Tất cả giao dịch trực tuyến, thẻ và phiên đăng nhập trên các thiết bị sẽ bị tạm khóa ngay lập tức để bảo vệ tài sản số dư. Bạn sẽ cần xác thực Face Match eKYC hoặc ra quầy giao dịch để mở khóa lại.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: isLocking ? null : () => Navigator.pop(ctx),
              child:
                  const Text('Hủy bỏ', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: isLocking
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final router = GoRouter.of(context);
                      setDialogState(() => isLocking = true);
                      try {
                        await AuthRemoteDataSource().emergencyLock(
                          reason:
                              'Người dùng kích hoạt Khóa khẩn cấp bảo vệ số dư tài khoản',
                        );
                        await AppSecureStorage.safeDeleteAll(
                            AppSecureStorage.instance);
                        if (!ctx.mounted || !messenger.mounted) return;
                        Navigator.pop(ctx);
                        messenger.showSnackBar(
                          const SnackBar(
                            backgroundColor: AppColors.error,
                            duration: Duration(seconds: 5),
                            content: Text(
                                'Tài khoản đã được KHÓA KHẨN CẤP thành công. Vui lòng liên hệ Hotline 1900 6688 khi cần hỗ trợ mở lại.'),
                          ),
                        );
                        router.go('/auth/login');
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() => isLocking = false);
                        }
                        if (!messenger.mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.error,
                            content: Text('Lỗi khi khóa khẩn cấp: $e'),
                          ),
                        );
                      }
                    },
              child: isLocking
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text('Xác nhận Khóa Ngay'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Cài Đặt Bảo Mật & An Ninh'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            MediaQuery.paddingOf(context).bottom + 32,
          ),
          children: [
            // 1. Security Health Score Card (95/100)
            _buildSecurityScoreCard(),
            const SizedBox(height: 20),

            // 2. Smart OTP PKI Hub Card
            _buildSmartOtpHubCard(),
            const SizedBox(height: 22),

            // 3. QĐ 2345/QĐ-NHNN & Biometrics Section
            _buildSectionHeader('SINH TRẮC HỌC & QUYẾT ĐỊNH 2345/QĐ-NHNN'),
            const SizedBox(height: 10),
            _buildBiometricsCard(),
            const SizedBox(height: 22),

            // 4. Biometric Threshold Selector
            _buildSectionHeader('NGƯỠNG XÁC THỰC KHUÔN MẶT FACEMATCH'),
            const SizedBox(height: 10),
            _buildThresholdSelectorCard(),
            const SizedBox(height: 22),

            // 5. Geo-Fencing Protection
            _buildSectionHeader('BẢO VỆ ĐỊA LÝ & CHỐNG HACKER NƯỚC NGOÀI'),
            const SizedBox(height: 10),
            _buildGeoFencingCard(),
            const SizedBox(height: 22),

            // 6. Access Control & 2FA
            _buildSectionHeader('KIỂM SOÁT ỨNG DỤNG & PHIÊN ĐĂNG NHẬP'),
            const SizedBox(height: 10),
            _buildAccessControlCard(),
            const SizedBox(height: 22),

            // 7. Passwords & PINs
            _buildSectionHeader('MẬT KHẨU & MÃ PIN GIAO DỊCH'),
            const SizedBox(height: 10),
            _buildCredentialsCard(),
            const SizedBox(height: 22),

            // 8. 30-Day Malware & Security Audit Log
            _buildSectionHeader('NHẬT KÝ KIỂM TRA MÃ ĐỘC 30 NGÀY'),
            const SizedBox(height: 10),
            _buildSecurityAuditLogCard(),
            const SizedBox(height: 24),

            // 9. Emergency Lock Button
            _buildEmergencyLockButton(),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    final tokens = SenThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: tokens.brandPrimaryText,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildSecurityScoreCard() {
    final tokens = SenThemeTokens.of(context);
    final isDark = tokens.isDark;
    final successColor =
        isDark ? const Color(0xFF34D399) : AppColors.successText;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF1A0E12), Color(0xFF0E1F19)]
              : [
                  Colors.white.withValues(alpha: 0.96),
                  AppColors.successBg,
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppColors.successBorder.withValues(alpha: isDark ? 0.45 : 1.0),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.emeraldGreen.withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xFF0C1814) : Colors.white,
              border: Border.all(color: AppColors.emeraldGreen, width: 2.5),
            ),
            child: Center(
              child: Text(
                '95',
                style: TextStyle(
                  color: successColor,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ĐIỂM AN TOÀN: XUẤT SẮC',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: successColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(CupertinoIcons.checkmark_seal_fill,
                        color: successColor, size: 14),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Tài khoản được bảo vệ bởi 4 lớp an ninh: Chip CCCD eKYC C06, Smart OTP PKI, FaceMatch 3D và Mã hóa phần cứng Keystore.',
                  style: TextStyle(
                      color: tokens.pageTextSecondary,
                      fontSize: 11,
                      height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmartOtpHubCard() {
    final tokens = SenThemeTokens.of(context);
    final isDark = tokens.isDark;
    final badgeFg = isDark ? const Color(0xFF34D399) : AppColors.successText;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            isDark
                ? const Color(0xFF1A0E12)
                : Colors.white.withValues(alpha: 0.96),
            tokens.buttonSecondaryBg,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.buttonShadow.withValues(alpha: 0.08),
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
              Expanded(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: tokens.buttonSecondaryBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: tokens.buttonOutlinedBorder
                              .withValues(alpha: 0.30),
                        ),
                      ),
                      child: Icon(CupertinoIcons.device_phone_portrait,
                          color: tokens.brandPrimary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'SMART OTP SEN HỒNG (PKI)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.pageTextPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              letterSpacing: 0.5,
                            ),
                          ),
                          Text(
                            'Thiết bị chính: Thiết bị này',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: tokens.pageTextSecondary,
                                fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0E2920) : AppColors.successBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDark
                        ? badgeFg.withValues(alpha: 0.45)
                        : AppColors.successBorder,
                  ),
                ),
                child: Text(
                  'ĐANG HOẠT ĐỘNG',
                  style: TextStyle(
                    color: badgeFg,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Khóa ký số bảo mật: 8F7D-42A1-998C-EE10\nChu kỳ sinh mã xác thực: 30 giây tự động, không phụ thuộc sóng di động SMS.',
            style: TextStyle(
                color: tokens.pageTextSecondary,
                fontSize: 11.5,
                height: 1.4),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        SenThemeTokens.of(context).buttonOutlinedFg,
                    side: BorderSide(
                        color: SenThemeTokens.of(context)
                            .buttonOutlinedBorder
                            .withValues(alpha: 0.45)),
                    backgroundColor:
                        isDark ? tokens.cardElevatedSurface : Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: () => context.push('/auth/set-pin'),
                  child: const Text('Đổi PIN Smart OTP',
                      style: TextStyle(fontSize: 12)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        SenThemeTokens.of(context).resolvedElevatedBg,
                    foregroundColor:
                        SenThemeTokens.of(context).resolvedElevatedFg,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: AppColors.emeraldGreen,
                        content: Text(
                            'Mã kích hoạt dự phòng đã được gửi vào Email chính chủ.'),
                      ),
                    );
                  },
                  child: const Text('Lấy mã kích hoạt',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBiometricsCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            value: _faceMatchQd2345,
            activeTrackColor: tokens.brandPrimary,
            title: Text(
              'Xác thực FaceMatch khi GD > 10 triệu',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary),
            ),
            subtitle: Text(
              'Bắt buộc theo QĐ 2345/QĐ-NHNN để đối soát khuôn mặt với chip CCCD',
              style:
                  TextStyle(fontSize: 13, color: tokens.pageTextSecondary),
            ),
            onChanged: (v) {
              HapticFeedback.selectionClick();
              _saveBiometricSettings(enabled: v);
            },
          ),
          _buildDivider(),
          SwitchListTile.adaptive(
            value: _biometricLogin,
            activeTrackColor: tokens.brandPrimary,
            title: Text(
              'Đăng nhập nhanh bằng FaceID / Vân tay',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary),
            ),
            subtitle: Text(
              'Sử dụng cảm biến sinh trắc học tích hợp trên thiết bị',
              style:
                  TextStyle(fontSize: 13, color: tokens.pageTextSecondary),
            ),
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _biometricLogin = v);
            },
          ),
          _buildDivider(),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              onTap: () => context.push('/profile/ekyc'),
              leading: Icon(CupertinoIcons.camera_viewfinder,
                  color: tokens.brandPrimaryText, size: 22),
              title: Text(
                'Cập nhật lại khuôn mặt & chip CCCD (eKYC)',
                style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: tokens.pageTextPrimary),
              ),
              subtitle: Text(
                'Quét lại chip NFC khi vừa được cấp thẻ CCCD gắn chip mới',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThresholdSelectorCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Column(
        children: List.generate(_thresholdLabels.length, (idx) {
          final isSelected = _selectedBioThresholdIdx == idx;
          return Column(
            children: [
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _saveBiometricSettings(thresholdIdx: idx);
                  },
                  title: Text(
                    _thresholdLabels[idx],
                    style: TextStyle(
                      color: isSelected
                          ? tokens.brandPrimaryText
                          : tokens.pageTextPrimary,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 16,
                    ),
                  ),
                  trailing: Icon(
                    isSelected
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.circle,
                    color: isSelected
                        ? tokens.brandPrimary
                        : tokens.pageTextSecondary,
                    size: 18,
                  ),
                ),
              ),
              if (idx < _thresholdLabels.length - 1) _buildDivider(),
            ],
          );
        }),
      ),
    );
  }

  Widget _buildGeoFencingCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Vùng An Toàn Địa Lý (Geo-Fencing)',
                        style: TextStyle(
                          color: tokens.pageTextPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _geoFencingProtection
                            ? 'Đang chặn các IP và giao dịch ngoài lãnh thổ Việt Nam'
                            : 'Đang cho phép giao dịch quốc tế toàn cầu',
                        style: TextStyle(
                            color: tokens.pageTextSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(
                  value: _geoFencingProtection,
                  activeTrackColor: tokens.brandPrimary,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _geoFencingProtection = v);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessControlCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Column(
        children: [
          SwitchListTile.adaptive(
            value: _twoFactorAuth,
            activeTrackColor: tokens.brandPrimary,
            title: Text(
              'Xác thực 2 lớp (2FA)',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: tokens.pageTextPrimary,
              ),
            ),
            subtitle: Text(
              'Yêu cầu Smart OTP khi đăng nhập từ thiết bị lạ',
              style:
                  TextStyle(fontSize: 16, color: tokens.pageTextSecondary),
            ),
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _twoFactorAuth = v);
            },
          ),
          _buildDivider(),
          SwitchListTile.adaptive(
            value: _pinLockApp,
            activeTrackColor: tokens.brandPrimary,
            title: Text(
              'Tự động khóa app khi rời màn hình',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: tokens.pageTextPrimary,
              ),
            ),
            subtitle: Text(
              'Yêu cầu FaceID hoặc PIN mỗi khi mở lại ứng dụng',
              style:
                  TextStyle(fontSize: 13, color: tokens.pageTextSecondary),
            ),
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _pinLockApp = v);
            },
          ),
          _buildDivider(),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              onTap: () => context.push('/settings/devices'),
              leading: Icon(CupertinoIcons.device_phone_portrait,
                  color: tokens.brandPrimaryText, size: 22),
              title: Text(
                'Quản lý thiết bị đăng nhập',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary,
                ),
              ),
              subtitle: Text(
                'Quản lý phiên đăng nhập và thiết bị tin cậy',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCredentialsCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              title: Text(
                'Đổi mật khẩu đăng nhập',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary,
                ),
              ),
              subtitle: Text(
                'Nên đổi mật khẩu định kỳ 90 ngày để an toàn tài khoản',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 16),
              onTap: _showChangePasswordModal,
            ),
          ),
          _buildDivider(),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              title: Text(
                'Đổi mã PIN giao dịch 6 số',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary,
                ),
              ),
              subtitle: Text(
                'Mã PIN bảo mật dùng để ký duyệt mọi lệnh chuyển và rút tiền',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 16),
              onTap: () => context.push('/settings/change-pin'),
            ),
          ),
          _buildDivider(),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              title: Text(
                'Quên mã PIN giao dịch?',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.brandPrimaryText,
                ),
              ),
              subtitle: Text(
                'Xác minh Face Match để cấp lại mã PIN trực tuyến tức thì',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 16),
              onTap: () => context.push('/auth/forgot-pin'),
            ),
          ),
          _buildDivider(),
          Material(
            type: MaterialType.transparency,
            child: ListTile(
              title: Text(
                'Xác thực Chip CCCD qua NFC',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                  color: tokens.pageTextPrimary,
                ),
              ),
              subtitle: Text(
                'Đọc chip bảo mật C06 BCA theo chuẩn Quyết định 2345',
                style: TextStyle(
                    fontSize: 13, color: tokens.pageTextSecondary),
              ),
              trailing: Icon(CupertinoIcons.chevron_forward,
                  color: tokens.pageTextSecondary, size: 16),
              onTap: () => context.push('/profile/nfc-reader'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityAuditLogCard() {
    final tokens = SenThemeTokens.of(context);
    final isDark = tokens.isDark;
    final badgeFg = isDark ? const Color(0xFF34D399) : AppColors.successText;
    final auditLogs = [
      {
        'title': 'Quét quyền trợ năng (Accessibility)',
        'status': 'AN TOÀN',
        'time': 'Hôm nay - 14:30'
      },
      {
        'title': 'Kiểm tra phần mềm quay lén màn hình',
        'status': 'KHÔNG CÓ',
        'time': 'Hôm qua - 09:15'
      },
      {
        'title': 'Kiểm tra Root / Magisk / Jailbreak',
        'status': 'CHUẨN GỐC',
        'time': '01/09/2026'
      },
    ];

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: List.generate(auditLogs.length, (idx) {
            final log = auditLogs[idx];
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              log['title']!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.pageTextPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              log['time']!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: tokens.pageTextSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E2920)
                              : AppColors.successBg,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: isDark
                                ? badgeFg.withValues(alpha: 0.45)
                                : AppColors.successBorder,
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          log['status']!,
                          style: TextStyle(
                            color: badgeFg,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (idx < auditLogs.length - 1) _buildDivider(),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _buildEmergencyLockButton() {
    final tokens = SenThemeTokens.of(context);
    final isDark = tokens.isDark;
    final errorFg = isDark ? const Color(0xFFFF858C) : AppColors.errorText;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF240B10) : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: ListTile(
        onTap: _showEmergencyLockDialog,
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(CupertinoIcons.lock_fill, color: errorFg, size: 22),
        ),
        title: Text(
          'Khóa Khẩn Cấp Toàn Bộ Tài Khoản & Thẻ',
          style: TextStyle(
            color: errorFg,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        subtitle: Text(
          'Kích hoạt trong 30 giây khi nghi ngờ bị lừa đảo hoặc thất lạc máy',
          style: TextStyle(fontSize: 13, color: tokens.pageTextSecondary),
        ),
        trailing: Icon(CupertinoIcons.chevron_forward, color: errorFg, size: 18),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 1,
      indent: 16,
      endIndent: 16,
      color: SenThemeTokens.of(context).subtleDivider,
    );
  }
}
