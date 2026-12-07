import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/network/permission_service.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sticky_bottom_dock.dart';
import '../../widgets/glass_back_button.dart';

class SetPinScreen extends StatefulWidget {
  const SetPinScreen({super.key});

  @override
  State<SetPinScreen> createState() => _SetPinScreenState();
}

class _SetPinScreenState extends State<SetPinScreen> {
  String _pin = '';
  String? _firstPin;
  bool _isConfirm = false;
  bool _isSubmitting = false;

  void _onPinChanged(String value) async {
    if (_isSubmitting) return;
    setState(() => _pin = value);
    if (value.length == 6) {
      if (!_isConfirm) {
        // Chuyển sang bước nhập lại PIN
        setState(() {
          _firstPin = value;
          _pin = '';
          _isConfirm = true;
        });
      } else {
        if (_pin == _firstPin) {
          setState(() => _isSubmitting = true);
          try {
            await AuthRemoteDataSource().setPin(_pin);
            if (!mounted) return;
            HapticFeedback.mediumImpact();
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Thiết lập mã PIN giao dịch thành công!'),
                backgroundColor: AppColors.success,
              ),
            );
            unawaited(PermissionService().requestAllAppPermissions());
            context.go('/');
          } catch (e) {
            if (!mounted) return;
            HapticFeedback.vibrate();
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Lỗi thiết lập mã PIN: ${extractErrorMessage(e)}'),
                backgroundColor: AppColors.error,
              ),
            );
            setState(() {
              _pin = '';
              _firstPin = null;
              _isConfirm = false;
              _isSubmitting = false;
            });
          }
        } else {
          // Không khớp -> Làm lại
          HapticFeedback.vibrate();
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Mã PIN xác nhận không khớp, vui lòng thử lại'),
              backgroundColor: AppColors.error,
            ),
          );
          setState(() {
            _pin = '';
            _firstPin = null;
            _isConfirm = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Thiết Lập Mã PIN'),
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
              // Registration Steps Tracker (3 Steps: 1 Thông tin -> 2 OTP Gmail -> 3 Tạo mã PIN)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildStepIndicator(1, 'Thông tin',
                        isActive: false, isDone: true),
                    _buildStepConnector(isDone: true),
                    _buildStepIndicator(2, 'OTP Gmail',
                        isActive: false, isDone: true),
                    _buildStepConnector(isDone: true),
                    _buildStepIndicator(3, 'Tạo mã PIN',
                        isActive: true, isDone: false),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: tokens.buttonSecondaryBg,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: tokens.buttonOutlinedBorder
                          .withValues(alpha: 0.30),
                    ),
                  ),
                  child: Icon(CupertinoIcons.lock_fill,
                      color: tokens.brandPrimary, size: 30),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _isConfirm ? 'Xác nhận lại mã PIN' : 'Tạo mã PIN giao dịch',
                style: AppTypography.displaySmall(
                        color: AppColors.textPrimaryLight)
                    .copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                _isConfirm
                    ? 'Nhập lại 6 chữ số vừa tạo để hoàn tất xác thực'
                    : 'Mã PIN gồm 6 số dùng để ký duyệt mọi giao dịch chuyển tiền & thanh toán',
                textAlign: TextAlign.center,
                style: AppTypography.bodyMedium(
                    color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 20),

              PinDotsIndicator(
                length: _pin.length,
                maxDigits: 6,
              ),
              const SizedBox(height: 20),

              // Bỏ qua và vào Trang Chủ
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () {
                    unawaited(PermissionService().requestAllAppPermissions());
                    context.go('/');
                  },
                  icon: const Icon(CupertinoIcons.arrow_right_circle, size: 18),
                  label: const Text('Bỏ qua và vào Trang Chủ'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.buttonOutlinedFg,
                    side: BorderSide(color: tokens.buttonOutlinedBorder),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Auth Navigation Router Hub
              GlassCard(
                quality: GlassQuality.standard,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      _buildRouterTile(
                        icon: CupertinoIcons.question_circle_fill,
                        label: 'Quên mã PIN cũ? Lấy lại mã PIN',
                        onTap: () => context.push('/auth/forgot-pin'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.arrow_counterclockwise_circle_fill,
                        label: 'Quên mật khẩu đăng nhập? Khôi phục',
                        onTap: () => context.push('/auth/forgot-password'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.arrow_left_circle_fill,
                        label: 'Quay lại thông tin đăng ký',
                        onTap: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/auth/register');
                          }
                        },
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.person_crop_circle_fill,
                        label: 'Về màn hình Đăng nhập',
                        onTap: () => context.go('/auth/login'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.person_badge_plus_fill,
                        label: 'Chưa có tài khoản? Đăng ký ví mới',
                        onTap: () => context.push('/auth/register'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.doc_text_fill,
                        label: 'Điều khoản dịch vụ & Quy định bảo mật',
                        onTap: () => context.push('/auth/terms'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.home,
                        label: 'Bỏ qua, thiết lập mã PIN sau (Vào trang chủ)',
                        onTap: () => context.go('/'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.phone_circle_fill,
                        label: 'Trung tâm trợ giúp bảo mật & CSKH 24/7',
                        onTap: () => context.push('/support/help-center'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
            ),
            StickyBottomDock(
              backgroundColor: const Color(0xFFFFFDF9),
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
              child: CustomPinNumpad(
                pin: _pin,
                maxDigits: 6,
                showDots: false,
                onPinChanged: _onPinChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepIndicator(int step, String label,
      {required bool isActive, required bool isDone}) {
    final tokens = SenThemeTokens.of(context);
    final circleColor = isDone
        ? AppColors.successTextLight
        : (isActive ? tokens.brandPrimary : AppColors.textMutedLight);
    final textColor = isDone
        ? AppColors.successTextLight
        : (isActive ? tokens.brandPrimaryText : AppColors.textMutedLight);
    return Row(
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: circleColor,
          child: isDone
              ? const Icon(CupertinoIcons.checkmark,
                  size: 12, color: Colors.white)
              : Text('$step',
                  style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                      fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 4),
        Text(label,
            style: TextStyle(
                fontSize: 10,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w500,
                color: textColor)),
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

  Widget _buildRouterTile(
      {required IconData icon,
      required String label,
      required VoidCallback onTap}) {
    final tokens = SenThemeTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: tokens.brandPrimaryText, size: 18),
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
