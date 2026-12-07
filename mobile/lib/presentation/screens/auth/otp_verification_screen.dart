import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';
import 'package:sen_hong_bank/presentation/widgets/sticky_bottom_dock.dart';
import '../../widgets/glass_back_button.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String? phone;
  final String? email;

  /// Dữ liệu đăng ký (fullName, password, deviceId) — chỉ có trong luồng đăng ký.
  /// Tài khoản chỉ được tạo SAU KHI mã OTP được xác thực thành công.
  final Map<String, dynamic>? extra;

  const OtpVerificationScreen({super.key, this.phone, this.email, this.extra});

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const List<({String label, IconData icon})> _channels = [
    (label: 'Gmail', icon: CupertinoIcons.mail_solid),
    (label: 'SMS', icon: CupertinoIcons.chat_bubble_text_fill),
    (label: 'Smart OTP', icon: CupertinoIcons.lock_circle_fill),
  ];

  String _otp = '';
  int _selectedChannel = 0; // 0: Gmail, 1: SMS, 2: Smart OTP
  bool _isVerifying = false;
  bool _isResending = false;
  bool _otpVerified = false;

  bool get _hasEmail => widget.email != null && widget.email!.isNotEmpty;

  bool get _isRegistration {
    final extra = widget.extra;
    return extra != null && (extra['password'] as String?)?.isNotEmpty == true;
  }

  @override
  void initState() {
    super.initState();
    _selectedChannel = _hasEmail ? 0 : 1;
  }

  void _showNotice(String message, {required Color color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<void> _resendOtp() async {
    final phone = widget.phone ?? '';
    if (phone.isEmpty || _isResending || _isVerifying) return;
    setState(() => _isResending = true);
    HapticFeedback.selectionClick();
    try {
      await AuthRemoteDataSource().sendOtp(
        phone,
        purpose: _isRegistration ? 'REGISTER' : 'VERIFY',
        email: widget.email,
      );
      if (!mounted) return;
      setState(() {
        _otpVerified = false;
        _otp = '';
      });
      _showNotice(
        _hasEmail
            ? 'Đã gửi lại mã tới ${widget.email}'
            : 'Đã gửi lại mã OTP mới',
        color: AppColors.success,
      );
    } catch (e) {
      _showNotice(
        'Không gửi được OTP: ${extractErrorMessage(e)}',
        color: AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  Future<void> _onOtpChanged(String value) async {
    if (_isVerifying) return;
    setState(() => _otp = value);
    if (value.length != 6) return;

    setState(() => _isVerifying = true);
    try {
      final phone = widget.phone ?? '';
      final success = _otpVerified ||
          await AuthRemoteDataSource().verifyOtp(
            phoneNumber: phone,
            otp: value,
            purpose: 'REGISTER',
          );
      if (!mounted) return;

      if (!success) {
        HapticFeedback.vibrate();
        _showNotice('Mã OTP không đúng hoặc đã hết hạn',
            color: AppColors.error);
        setState(() => _otp = '');
        return;
      }

      _otpVerified = true;
      final extra = widget.extra;
      final isReg = _isRegistration;
      if (isReg && extra != null) {
        try {
          final prefs = await SharedPreferences.getInstance();
          await AuthRemoteDataSource(
            local: AuthLocalDataSourceImpl(prefs: prefs),
          ).register(
            phoneNumber: phone,
            fullName: (extra['fullName'] as String?) ?? '',
            password: extra['password'] as String,
            deviceId: (extra['deviceId'] as String?) ??
                'flutter-${DateTime.now().millisecondsSinceEpoch}',
            email: widget.email,
          );
          if (!mounted) return;
          AppSession.unlocked = true;
        } catch (e) {
          if (!mounted) return;
          HapticFeedback.vibrate();
          _showNotice(
            'Tạo tài khoản thất bại: ${extractErrorMessage(e)}',
            color: AppColors.error,
          );
          setState(() => _otp = '');
          return;
        }
      }

      HapticFeedback.mediumImpact();
      if (isReg) {
        // Theo Thông tư 17/2024/TT-NHNN & QĐ 2345/QĐ-NHNN: eKYC CCCD gắn chip
        context.go('/profile/ekyc', extra: {
          'isMandatoryOnboarding': true,
          'next': '/auth/set-pin',
        });
      } else {
        context.go('/auth/set-pin');
      }
    } catch (e) {
      if (!mounted) return;
      HapticFeedback.vibrate();
      _showNotice(
        'Lỗi xác thực: ${extractErrorMessage(e)}',
        color: AppColors.error,
      );
      setState(() => _otp = '');
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  String _subtitleText(String displayPhone) {
    if (_selectedChannel == 0) {
      return _hasEmail
          ? 'Gửi tới ${widget.email}'
          : 'Kiểm tra mã OTP trong Gmail';
    }
    if (_selectedChannel == 2) {
      return 'Nhập mã từ Smart OTP trên thiết bị';
    }
    return 'Gửi qua SMS tới $displayPhone';
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.phone;
    final displayPhone = (p != null && p.length >= 7)
        ? '${p.substring(0, 3)} ••• ${p.substring(p.length - 3)}'
        : (p != null && p.isNotEmpty ? p : 'số điện thoại đã đăng ký');

    final tokens = SenThemeTokens.of(context);
    final channelIcon = _channels[_selectedChannel].icon;
    final switchDuration = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Xác thực OTP'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  children: [
              if (_isRegistration) ...[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildStepIndicator(1, 'Thông tin',
                          isActive: false, isDone: true, tokens: tokens),
                      _buildStepConnector(isDone: true),
                      _buildStepIndicator(2, 'Xác thực',
                          isActive: true, isDone: false, tokens: tokens),
                      _buildStepConnector(isDone: false),
                      _buildStepIndicator(3, 'Tạo PIN',
                          isActive: false, isDone: false, tokens: tokens),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Chọn kênh nhận OTP (chuyển trạng thái mềm mại)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.dividerLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: List.generate(_channels.length, (idx) {
                    final selected = _selectedChannel == idx;
                    final channel = _channels[idx];
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (_selectedChannel == idx) return;
                          HapticFeedback.selectionClick();
                          setState(() => _selectedChannel = idx);
                        },
                        child: AnimatedContainer(
                          duration: switchDuration,
                          curve: AppMotion.silkCurve,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: selected ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.06),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  channel.icon,
                                  size: 15,
                                  color: selected
                                      ? tokens.brandPrimaryText
                                      : AppColors.textSecondaryLight,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  channel.label,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                    color: selected
                                        ? tokens.brandPrimaryText
                                        : AppColors.textSecondaryLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 22),

              RepaintBoundary(
                child: AnimatedServiceIcon(
                  motion: ServiceIconMotion.pulsePop,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: tokens.buttonSecondaryBg,
                      shape: BoxShape.circle,
                    ),
                    child: AnimatedSwitcher(
                      duration: AppMotion.durationFor(
                        context,
                        AppMotion.fadeDuration,
                      ),
                      switchInCurve: AppMotion.silkCurve,
                      switchOutCurve: Curves.easeInCubic,
                      child: Icon(
                        channelIcon,
                        key: ValueKey<int>(_selectedChannel),
                        color: tokens.brandPrimaryText,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Nhập mã OTP',
                style: AppTypography.displaySmall(
                  color: AppColors.textPrimaryLight,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                _subtitleText(displayPhone),
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(
                  color: AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 20),

              PinDotsIndicator(
                length: _otp.length,
                maxDigits: 6,
              ),
              if (_isVerifying) ...[
                const SizedBox(height: 12),
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ],
              const SizedBox(height: 14),

              SoftPressScale(
                child: TextButton.icon(
                  onPressed: _isResending || _isVerifying ? null : _resendOtp,
                  icon: const Icon(CupertinoIcons.arrow_2_circlepath, size: 16),
                  label: Text(
                    _isResending ? 'Đang gửi lại...' : 'Gửi lại mã',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: tokens.brandPrimaryText,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: () => context.push('/support/help-center'),
                child: Text(
                  'Cần hỗ trợ?',
                  style: AppTypography.bodySmall(
                    color: AppColors.textSecondaryLight,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
            ),
            StickyBottomDock(
              backgroundColor: const Color(0xFFFFFDF9),
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
              child: CustomPinNumpad(
                pin: _otp,
                maxDigits: 6,
                showDots: false,
                onPinChanged: _onOtpChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator(
    int step,
    String label, {
    required bool isActive,
    required bool isDone,
    required SenThemeTokens tokens,
  }) {
    final color = isDone
        ? AppColors.successTextLight
        : (isActive ? tokens.brandPrimaryText : AppColors.textSecondaryLight);
    return Row(
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: color,
          child: Text(
            '$step',
            style: const TextStyle(
              fontSize: 10,
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildStepConnector({required bool isDone}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 5),
      width: 18,
      height: 2,
      color: isDone ? AppColors.emeraldGreen : AppColors.borderSubtle,
    );
  }
}
