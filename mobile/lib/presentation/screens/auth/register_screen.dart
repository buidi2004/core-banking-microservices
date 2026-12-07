import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';

class RegisterScreen extends StatefulWidget {
  final bool termsAccepted;

  const RegisterScreen({
    super.key,
    this.termsAccepted = false,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final TextEditingController _referralController = TextEditingController();
  late bool _agreeTerms;
  bool _obscurePass = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _agreeTerms = widget.termsAccepted;
    // Bắt buộc: nếu chưa chấp nhận điều khoản ở màn hình trước thì chuyển sang đọc điều khoản
    if (!widget.termsAccepted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.pushReplacement('/auth/terms?forRegistration=true');
      });
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passController.dispose();
    _referralController.dispose();
    super.dispose();
  }

  int _calculatePassStrength(String pass) {
    if (pass.isEmpty) return 0;
    int score = 0;
    if (pass.length >= 6) score++;
    if (pass.contains(RegExp(r'[0-9]'))) score++;
    if (pass.contains(RegExp(r'[a-zA-Z]'))) score++;
    if (pass.length >= 8 && pass.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>]'))) {
      score++;
    }
    return score;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final pass = _passController.text;
    final strength = _calculatePassStrength(pass);

    Color strengthColor = AppColors.textMutedLight;
    String strengthLabel = 'Chưa nhập';
    if (strength == 1) {
      strengthColor = AppColors.error;
      strengthLabel = 'Yếu';
    } else if (strength == 2) {
      strengthColor = AppColors.accentGold;
      strengthLabel = 'Trung bình';
    } else if (strength >= 3) {
      strengthColor = AppColors.emeraldGreen;
      strengthLabel = 'Mạnh';
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Đăng Ký Tài Khoản'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          child: GlassBackdropGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thẻ đăng ký nguyên khối chất liệu Liquid Glass đồng bộ bottom bar
                GlassContainer(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 24),
                  padding: const EdgeInsets.all(20),
                  settings: kGlassClearMaterial,
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Registration Steps Tracker (4 Steps: 1 Thông tin -> 2 Quét CCCD NFC -> 3 Khuôn mặt 3D -> 4 Tạo mã PIN)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _buildStepIndicator(1, 'Thông tin',
                                isActive: true, isDone: false),
                            _buildStepConnector(isDone: false),
                            _buildStepIndicator(2, 'Quét CCCD',
                                isActive: false, isDone: false),
                            _buildStepConnector(isDone: false),
                            _buildStepIndicator(3, 'Khuôn mặt',
                                isActive: false, isDone: false),
                            _buildStepConnector(isDone: false),
                            _buildStepIndicator(4, 'Tạo mã PIN',
                                isActive: false, isDone: false),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      Text('Mở ví Sen Hồng',
                          style: AppTypography.displayMedium(
                                  color: AppColors.textPrimaryLight)
                              .copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                          'Đăng ký tài khoản tài chính số miễn phí chỉ trong 2 phút',
                          style: AppTypography.bodyMedium(
                              color: AppColors.textSecondaryLight)),
                      const SizedBox(height: 20),

                      // Phone Number Field
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          labelText: 'Số điện thoại đăng ký (Chính chủ)',
                          labelStyle: const TextStyle(
                              color: AppColors.textSecondaryLight),
                          prefixIcon: Icon(CupertinoIcons.phone_fill,
                              color: tokens.brandPrimary),
                          filled: true,
                          fillColor: AppColors.surfaceLight,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: tokens.brandPrimary, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Full Name Field
                      TextField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          labelText: 'Họ và tên (như trên CCCD)',
                          labelStyle: const TextStyle(
                              color: AppColors.textSecondaryLight),
                          prefixIcon: Icon(CupertinoIcons.person_fill,
                              color: tokens.brandPrimary),
                          filled: true,
                          fillColor: AppColors.surfaceLight,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: tokens.brandPrimary, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Email / Gmail Field
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          labelText: 'Địa chỉ Gmail (nhận mã OTP & bảo mật)',
                          labelStyle: const TextStyle(
                              color: AppColors.textSecondaryLight),
                          hintText: 'vidu@gmail.com',
                          hintStyle:
                              const TextStyle(color: AppColors.textMutedLight),
                          prefixIcon: Icon(CupertinoIcons.mail_solid,
                              color: tokens.brandPrimary),
                          filled: true,
                          fillColor: AppColors.surfaceLight,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: tokens.brandPrimary, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Password Field
                      TextField(
                        controller: _passController,
                        obscureText: _obscurePass,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          labelText: 'Mật khẩu (tối thiểu 6 ký tự)',
                          labelStyle: const TextStyle(
                              color: AppColors.textSecondaryLight),
                          prefixIcon: Icon(CupertinoIcons.lock_fill,
                              color: tokens.brandPrimary),
                          suffixIcon: MorphEyeButton(
                            isHidden: _obscurePass,
                            color: AppColors.textSecondaryLight,
                            size: 20,
                            onTap: () =>
                                setState(() => _obscurePass = !_obscurePass),
                          ),
                          filled: true,
                          fillColor: AppColors.surfaceLight,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: tokens.brandPrimary, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Password Strength Indicator
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: strength / 4,
                                  backgroundColor: AppColors.borderLight,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      strengthColor),
                                  minHeight: 5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Độ bảo mật: $strengthLabel',
                              style: TextStyle(
                                  color: strengthColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Referral Code Field (Optional)
                      TextField(
                        controller: _referralController,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600),
                        decoration: InputDecoration(
                          labelText:
                              'Mã người giới thiệu (Tùy chọn nhận 50.000đ)',
                          labelStyle: const TextStyle(
                              color: AppColors.textSecondaryLight),
                          prefixIcon: Icon(CupertinoIcons.gift_fill,
                              color: tokens.brandPrimary),
                          filled: true,
                          fillColor: AppColors.surfaceLight,
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: AppColors.borderLight)),
                          focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                  color: tokens.brandPrimary, width: 1.5)),
                        ),
                      ),
                      const SizedBox(height: 14),

                      Row(
                        children: [
                          Checkbox(
                            value: _agreeTerms,
                            activeColor: tokens.buttonPrimaryBg,
                            checkColor: tokens.buttonPrimaryFg,
                            onChanged: (v) =>
                                setState(() => _agreeTerms = v ?? true),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => context
                                  .push('/auth/terms?forRegistration=true'),
                              child: Text.rich(
                                TextSpan(
                                  text: 'Đã chấp thuận ',
                                  style: AppTypography.bodySmall(
                                      color: AppColors.textSecondaryLight),
                                  children: [
                                    TextSpan(
                                      text:
                                          'Điều khoản dịch vụ & Chính sách bảo mật sinh trắc học',
                                      style: TextStyle(
                                          color: tokens.brandPrimaryText,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.underline),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tokens.resolvedElevatedBg,
                            foregroundColor: tokens.resolvedElevatedFg,
                          ),
                          onPressed: _agreeTerms
                              ? () async {
                                  final phone = _phoneController.text.trim();
                                  final name = _nameController.text.trim();
                                  final email = _emailController.text.trim();
                                  final pass = _passController.text;
                                  if (phone.isEmpty) {
                                    HapticFeedback.vibrate();
                                    ScaffoldMessenger.of(context)
                                        .hideCurrentSnackBar();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content:
                                            Text('Vui lòng nhập số điện thoại'),
                                        backgroundColor: AppColors.error,
                                      ),
                                    );
                                    return;
                                  }
                                  final phoneRegex =
                                      RegExp(r'^(0|\+84)[35789][0-9]{8}$');
                                  if (!phoneRegex.hasMatch(phone)) {
                                    HapticFeedback.vibrate();
                                    AppAlerts.showWarning(
                                      context,
                                      'Số điện thoại không đúng định dạng Việt Nam. Vui lòng nhập số gồm 10 chữ số bắt đầu bằng 03, 05, 07, 08, 09 (ví dụ: 0912345678).',
                                      title: 'Số điện thoại không hợp lệ',
                                    );
                                    return;
                                  }
                                  if (name.isEmpty) {
                                    HapticFeedback.vibrate();
                                    ScaffoldMessenger.of(context)
                                        .hideCurrentSnackBar();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content:
                                            Text('Vui lòng nhập họ và tên'),
                                        backgroundColor: AppColors.error,
                                      ),
                                    );
                                    return;
                                  }
                                  if (email.isEmpty) {
                                    HapticFeedback.vibrate();
                                    AppAlerts.showWarning(
                                      context,
                                      'Vui lòng nhập địa chỉ Gmail để nhận mã xác thực OTP kích hoạt ví và bảo mật.',
                                      title: 'Chưa nhập Gmail',
                                    );
                                    return;
                                  }
                                  final emailRegex = RegExp(
                                      r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
                                  if (!emailRegex.hasMatch(email)) {
                                    HapticFeedback.vibrate();
                                    AppAlerts.showWarning(
                                      context,
                                      'Địa chỉ Email không đúng định dạng. Vui lòng kiểm tra lại (ví dụ: tenban@gmail.com).',
                                      title: 'Email không hợp lệ',
                                    );
                                    return;
                                  }
                                  if (pass.length < 6) {
                                    HapticFeedback.vibrate();
                                    AppAlerts.showWarning(
                                      context,
                                      'Mật khẩu phải có tối thiểu 6 ký tự để đảm bảo an toàn.',
                                      title: 'Mật khẩu quá ngắn',
                                    );
                                    return;
                                  }
                                  setState(() => _isLoading = true);
                                  final router = GoRouter.of(context);
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  try {
                                    // Bước 1 -> 2: Gửi OTP xác thực Gmail TRƯỚC khi tạo tài khoản.
                                    // Tài khoản chỉ được tạo ở màn hình OTP sau khi xác thực thành công.
                                    await AuthRemoteDataSource().sendOtp(phone,
                                        purpose: 'REGISTER', email: email);
                                    if (!mounted) return;

                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            'Mã OTP đã gửi tới Gmail $email. Vui lòng nhập OTP để hoàn tất đăng ký và tạo mã PIN 6 số.'),
                                        backgroundColor: AppColors.success,
                                      ),
                                    );
                                    router.push(
                                      '/auth/otp?phone=${Uri.encodeComponent(phone)}&email=${Uri.encodeComponent(email)}',
                                      extra: {
                                        'fullName': name,
                                        'password': pass,
                                        'deviceId':
                                            'flutter-${DateTime.now().millisecondsSinceEpoch}',
                                      },
                                    );
                                  } catch (error) {
                                    if (!mounted || !context.mounted) return;
                                    AppAlerts.showError(
                                      context,
                                      extractErrorMessage(error),
                                      title: 'Đăng ký không thành công',
                                    );
                                  } finally {
                                    if (mounted)
                                      setState(() => _isLoading = false);
                                  }
                                }
                              : null,
                          child: _isLoading
                              ? CircularProgressIndicator(
                                  color: tokens.resolvedElevatedFg)
                              : const Text('Đăng ký tài khoản ví'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Login Router Button
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('Đã có tài khoản ví?',
                        style: AppTypography.bodyMedium(
                            color: AppColors.textSecondaryLight)),
                    TextButton(
                      onPressed: () => context.push('/auth/login'),
                      style: TextButton.styleFrom(
                        foregroundColor: tokens.brandPrimaryText,
                      ),
                      child: Text('Đăng nhập ngay',
                          style: TextStyle(
                              color: tokens.brandPrimaryText,
                              fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Auth Navigation Hub Card
                GlassContainer.card(
                  shape: const LiquidRoundedSuperellipse(borderRadius: 20),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  settings: kGlassClearMaterial,
                  useOwnLayer: true,
                  quality: GlassQuality.premium,
                  child: Column(
                    children: [
                      _buildRouterTile(
                        icon: CupertinoIcons.lock_fill,
                        label:
                            'Đã có tài khoản nhưng chưa tạo PIN? Thiết lập PIN',
                        onTap: () => context.push('/auth/set-pin'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.arrow_counterclockwise_circle_fill,
                        label: 'Quên mật khẩu đăng nhập? Khôi phục mật khẩu',
                        onTap: () => context.push('/auth/forgot-password'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.question_circle_fill,
                        label: 'Quên mã PIN thanh toán? Cấp lại mã PIN',
                        onTap: () => context.push('/auth/forgot-pin'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.doc_text_fill,
                        label:
                            'Xem Điều khoản dịch vụ & Chính sách quyền riêng tư',
                        onTap: () => context.push('/auth/terms'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      _buildRouterTile(
                        icon: CupertinoIcons.phone_circle_fill,
                        label: 'Cần hỗ trợ đăng ký? Hotline CSKH 1900 6868',
                        onTap: () => context.push('/support/help-center'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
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
          child: Text('$step',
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
