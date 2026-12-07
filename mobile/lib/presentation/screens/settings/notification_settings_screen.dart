import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../widgets/glass_back_button.dart';
import '../../widgets/sen_skeleton.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _isLoading = true;

  // Channels
  bool _pushOttEnabled = true;
  bool _smsEnabled = false;
  bool _emailEnabled = true;

  // Sound & Haptics
  bool _tingTingSound = true;
  bool _vibrationEnabled = true;

  // Types
  bool _balanceChangeNotif = true;
  bool _billReminderNotif = true;
  bool _securityAlertNotif = true; // Luôn bật
  bool _promoRewardNotif = true;
  bool _savingsMaturityNotif = true;

  // Threshold (VNĐ)
  double _minAmountThreshold = 0; // 0 = tất cả giao dịch

  // DND Mode
  bool _dndNightEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _pushOttEnabled = prefs.getBool('notif_push_ott') ?? true;
      _smsEnabled = prefs.getBool('notif_sms') ?? false;
      _emailEnabled = prefs.getBool('notif_email') ?? true;
      _tingTingSound = prefs.getBool('notif_sound_tingting') ?? true;
      _vibrationEnabled = prefs.getBool('notif_vibration') ?? true;
      _balanceChangeNotif = prefs.getBool('notif_balance_change') ?? true;
      _billReminderNotif = prefs.getBool('notif_bill_reminder') ?? true;
      _securityAlertNotif = true;
      _promoRewardNotif = prefs.getBool('notif_promo_reward') ?? true;
      _savingsMaturityNotif = prefs.getBool('notif_savings_maturity') ?? true;
      _minAmountThreshold = prefs.getDouble('notif_min_threshold') ?? 0;
      _dndNightEnabled = prefs.getBool('notif_dnd_night') ?? true;
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    HapticFeedback.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notif_push_ott', _pushOttEnabled);
    await prefs.setBool('notif_sms', _smsEnabled);
    await prefs.setBool('notif_email', _emailEnabled);
    await prefs.setBool('notif_sound_tingting', _tingTingSound);
    await prefs.setBool('notif_vibration', _vibrationEnabled);
    await prefs.setBool('notif_balance_change', _balanceChangeNotif);
    await prefs.setBool('notif_bill_reminder', _billReminderNotif);
    await prefs.setBool('notif_promo_reward', _promoRewardNotif);
    await prefs.setBool('notif_savings_maturity', _savingsMaturityNotif);
    await prefs.setDouble('notif_min_threshold', _minAmountThreshold);
    await prefs.setBool('notif_dnd_night', _dndNightEnabled);

    try {
      await NotificationRemoteDataSource().updateSettings(
        transactionEnabled: _balanceChangeNotif,
        promoEnabled: _promoRewardNotif,
      );
      if (!mounted) return;
      final tokens = SenThemeTokens.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(
                CupertinoIcons.checkmark_alt_circle_fill,
                color: Colors.white,
                size: 20,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Đã lưu và đồng bộ cài đặt thông báo thành công!',
                  style: TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: tokens.brandPrimaryDark,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                CupertinoIcons.exclamationmark_triangle_fill,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Lỗi đồng bộ máy chủ: $e',
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    }
  }

  void _testTingTingSound() {
    HapticFeedback.heavyImpact();
    final tokens = SenThemeTokens.of(context);
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(
              CupertinoIcons.speaker_2_fill,
              color: Colors.white,
              size: 18,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Ting Ting! Bạn vừa nhận được tiền từ SenBank',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
        duration: const Duration(milliseconds: 1600),
        backgroundColor: tokens.brandPrimaryDark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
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
        title: const Text('Cài Đặt Thông Báo'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          Builder(builder: (context) {
            final isDark = tokens.isDark;
            final badgeFg =
                isDark ? const Color(0xFF34D399) : AppColors.successText;
            return Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E2920) : AppColors.successBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? badgeFg.withValues(alpha: 0.45)
                      : AppColors.successBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.lock_circle_fill,
                    color: badgeFg,
                    size: 13,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '24/7',
                    style: TextStyle(
                      color: badgeFg,
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _isLoading
            ? const SenToggleListSkeleton(itemCount: 6)
            : ListView(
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
                  _buildInfoBanner(tokens),
                  const SizedBox(height: 20),
                  _buildSectionHeader('KÊNH NHẬN THÔNG BÁO', tokens),
                  const SizedBox(height: 10),
                  _buildChannelsCard(tokens),
                  const SizedBox(height: 20),
                  _buildSectionHeader('ÂM THANH & RUNG HIỆU ỨNG', tokens),
                  const SizedBox(height: 10),
                  _buildSoundCard(tokens),
                  const SizedBox(height: 20),
                  _buildSectionHeader('LOẠI NỘI DUNG NHẬN TIN', tokens),
                  const SizedBox(height: 10),
                  _buildTypesCard(tokens),
                  const SizedBox(height: 20),
                  _buildSectionHeader('NGƯỠNG GIAO DỊCH & YÊN LẶNG', tokens),
                  const SizedBox(height: 10),
                  _buildThresholdAndDndCard(tokens),
                  const SizedBox(height: 26),
                  SenPrimaryButton(
                    height: 52,
                    borderRadius: 16,
                    icon: CupertinoIcons.checkmark_seal_fill,
                    label: 'Lưu cấu hình thông báo',
                    textStyle: AppTheme.font(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                    onPressed: _saveSettings,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildInfoBanner(SenThemeTokens tokens) {
    final isDark = tokens.isDark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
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
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? tokens.cardElevatedSurface : Colors.white,
              shape: BoxShape.circle,
              border: Border.all(
                color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
              ),
            ),
            child: Icon(
              CupertinoIcons.bell_fill,
              color: tokens.brandPrimaryText,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thông báo OTT Siêu Tốc',
                  style: TextStyle(
                    color: tokens.pageTextPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Nhận biến động số dư và mã giao dịch tức thì qua Internet hoàn toàn miễn phí thay thế SMS Banking.',
                  style: TextStyle(
                    color: tokens.pageTextSecondary,
                    height: 1.35,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, SenThemeTokens tokens) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTheme.font(
          color: tokens.brandPrimaryText,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.0,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildChannelsCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            _buildSwitchTile(
              icon: CupertinoIcons.chat_bubble_2_fill,
              tokens: tokens,
              title: 'Thông báo trong App (OTT Push)',
              subtitle: 'Miễn phí 100%, bảo mật cao, tốc độ dưới 1 giây',
              value: _pushOttEnabled,
              onChanged: (val) => setState(() => _pushOttEnabled = val),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.phone_fill,
              tokens: tokens,
              title: 'SMS Banking',
              subtitle: 'Phí dịch vụ viễn thông 11.000đ/tháng/số điện thoại',
              value: _smsEnabled,
              onChanged: (val) => setState(() => _smsEnabled = val),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.mail_solid,
              tokens: tokens,
              title: 'Báo cáo sao kê qua Email',
              subtitle: 'Gửi sao kê có chữ ký số vào ngày 01 hàng tháng',
              value: _emailEnabled,
              onChanged: (val) => setState(() => _emailEnabled = val),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoundCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSwitchTile(
              icon: CupertinoIcons.music_note,
              tokens: tokens,
              title: 'Chuông "Ting Ting" độc quyền',
              subtitle: 'Âm báo nhận tiền đặc trưng của SenBank',
              value: _tingTingSound,
              onChanged: (val) => setState(() => _tingTingSound = val),
            ),
            if (_tingTingSound) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: _testTingTingSound,
                borderRadius: BorderRadius.circular(11),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.buttonSecondaryBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: tokens.buttonOutlinedBorder.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.play_arrow_solid,
                        color: tokens.brandPrimaryText,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Nghe thử âm báo Ting Ting',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.waveform,
              tokens: tokens,
              title: 'Rung phản hồi xúc giác',
              subtitle: 'Haptic feedback khi có biến động số dư',
              value: _vibrationEnabled,
              onChanged: (val) => setState(() => _vibrationEnabled = val),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypesCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            _buildSwitchTile(
              icon: CupertinoIcons.money_dollar_circle_fill,
              tokens: tokens,
              title: 'Biến động số dư tài khoản',
              subtitle: 'Tiền vào, chuyển khoản, nạp/rút (Đồng bộ máy chủ)',
              value: _balanceChangeNotif,
              onChanged: (val) => setState(() => _balanceChangeNotif = val),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.doc_text_fill,
              tokens: tokens,
              title: 'Nhắc hẹn hóa đơn điện & nước',
              subtitle: 'Thông báo trước 3 ngày khi có hóa đơn mới',
              value: _billReminderNotif,
              onChanged: (val) => setState(() => _billReminderNotif = val),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.lock_circle_fill,
              tokens: tokens,
              title: 'Cảnh báo bảo mật hệ thống',
              subtitle: 'Đăng nhập thiết bị lạ, đổi mật khẩu (Bắt buộc bật)',
              value: _securityAlertNotif,
              onChanged: null,
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.tag_fill,
              tokens: tokens,
              title: 'Ưu đãi & Điểm thưởng SenClub',
              subtitle: 'Voucher hoàn tiền, ưu đãi thành viên',
              value: _promoRewardNotif,
              onChanged: (val) => setState(() => _promoRewardNotif = val),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.archivebox_fill,
              tokens: tokens,
              title: 'Đáo hạn sổ tiết kiệm & Khoản vay',
              subtitle: 'Nhắc tái tục hoặc thanh toán kỳ hạn đúng hẹn',
              value: _savingsMaturityNotif,
              onChanged: (val) => setState(() => _savingsMaturityNotif = val),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThresholdAndDndCard(SenThemeTokens tokens) {
    final String thresholdText;
    if (_minAmountThreshold == 0) {
      thresholdText = 'Tất cả giao dịch (từ 1 VNĐ)';
    } else {
      final formatted = _minAmountThreshold.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
      thresholdText = 'Từ $formatted VNĐ';
    }

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: tokens.buttonSecondaryBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    CupertinoIcons.slider_horizontal_3,
                    color: tokens.brandPrimaryText,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ngưỡng số tiền thông báo',
                        style: TextStyle(
                          color: tokens.pageTextPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        thresholdText,
                        style: TextStyle(
                          color: tokens.brandPrimaryText,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: tokens.brandPrimary,
                inactiveTrackColor: tokens.subtleDivider,
                thumbColor: tokens.brandPrimary,
                overlayColor: tokens.brandPrimary.withValues(alpha: 0.16),
                trackHeight: 4,
              ),
              child: Slider(
                value: _minAmountThreshold,
                min: 0,
                max: 50000,
                divisions: 5,
                onChanged: (val) => setState(() => _minAmountThreshold = val),
              ),
            ),
            Text(
              'Các giao dịch nhỏ dưới ngưỡng chỉ lưu lịch sử ví, không phát chuông làm phiền.',
              style: TextStyle(
                color: tokens.pageTextSecondary,
                fontSize: 11.5,
              ),
            ),
            _buildDivider(),
            _buildSwitchTile(
              icon: CupertinoIcons.moon_fill,
              tokens: tokens,
              title: 'Chế độ Ban Đêm (22:00 - 07:00)',
              subtitle:
                  'Tắt chuông khuyến mại, giữ nguyên cảnh báo bảo mật khẩn.',
              value: _dndNightEnabled,
              onChanged: (val) => setState(() => _dndNightEnabled = val),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required IconData icon,
    required SenThemeTokens tokens,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool>? onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: tokens.buttonSecondaryBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: tokens.brandPrimaryText, size: 19),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: tokens.pageTextPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: tokens.pageTextSecondary,
                  height: 1.25,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        CupertinoSwitch(
          value: value,
          activeTrackColor: tokens.brandPrimary,
          onChanged: onChanged == null
              ? null
              : (next) {
                  HapticFeedback.selectionClick();
                  onChanged(next);
                },
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Divider(
        color: SenThemeTokens.of(context).subtleDivider,
        height: 1,
      ),
    );
  }
}
