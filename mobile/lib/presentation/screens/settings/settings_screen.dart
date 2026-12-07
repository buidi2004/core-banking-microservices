import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/presentation/widgets/appearance_settings_studio.dart';
import '../../widgets/glass_back_button.dart';

class SettingsScreen extends StatefulWidget {
  final Future<Uint8List?> Function(ImageSource source)? heroImagePicker;
  final Future<Uint8List?> Function(ImageSource source)? loginBgImagePicker;
  final int initialAppearanceTab;

  const SettingsScreen({
    super.key,
    this.heroImagePicker,
    this.loginBgImagePicker,
    this.initialAppearanceTab = 0,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _kHeaderGap = SizedBox(height: 10);
  static const _kDivider = Divider(
    height: 1,
    indent: 16,
    endIndent: 16,
    color: AppColors.borderLight,
  );
  static const List<DropdownMenuItem<String>> _kLanguageItems = [
    DropdownMenuItem(value: 'Tiếng Việt', child: Text('Tiếng Việt')),
    DropdownMenuItem(value: 'English', child: Text('English')),
    DropdownMenuItem(value: '日本語', child: Text('日本語')),
  ];

  late int _selectedAppearanceTab;
  final ValueNotifier<String> _selectedLanguageNotifier =
      ValueNotifier<String>('Tiếng Việt');
  final ValueNotifier<bool> _notificationSoundNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _hapticFeedbackNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<double> _cacheSizeMbNotifier =
      ValueNotifier<double>(48.6);
  final ValueNotifier<bool> _isClearingCacheNotifier =
      ValueNotifier<bool>(false);

  // New Banking Settings
  final ValueNotifier<bool> _hideBalanceOnHomeNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _maskSensitiveDataOnShareNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _blockScreenCaptureNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _receivePromoMessagesNotifier =
      ValueNotifier<bool>(true);

  final ValueNotifier<double> _transferLimitNotifier =
      ValueNotifier<double>(50000000);
  final ValueNotifier<double> _ecomLimitNotifier =
      ValueNotifier<double>(20000000);
  final ValueNotifier<double> _atmLimitNotifier =
      ValueNotifier<double>(30000000);
  final double _maxAllowedDailyLimit =
      500000000; // Tối đa 500 triệu/ngày (> 100tr chuẩn VERIFIED)

  @override
  void initState() {
    super.initState();
    _selectedAppearanceTab = widget.initialAppearanceTab.clamp(0, 2);
    _loadWalletLimits();
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialAppearanceTab != widget.initialAppearanceTab) {
      _selectedAppearanceTab = widget.initialAppearanceTab.clamp(0, 2);
    }
  }

  @override
  void dispose() {
    _selectedLanguageNotifier.dispose();
    _notificationSoundNotifier.dispose();
    _hapticFeedbackNotifier.dispose();
    _cacheSizeMbNotifier.dispose();
    _isClearingCacheNotifier.dispose();
    _hideBalanceOnHomeNotifier.dispose();
    _maskSensitiveDataOnShareNotifier.dispose();
    _blockScreenCaptureNotifier.dispose();
    _receivePromoMessagesNotifier.dispose();
    _transferLimitNotifier.dispose();
    _ecomLimitNotifier.dispose();
    _atmLimitNotifier.dispose();
    super.dispose();
  }

  Future<void> _loadWalletLimits() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (!mounted) return;
      final nextDaily = wallet.dailyLimit > 0 ? wallet.dailyLimit : 50000000.0;
      final nextEcom =
          wallet.ecomDailyLimit > 0 ? wallet.ecomDailyLimit : 50000000.0;
      final nextAtm =
          wallet.atmDailyLimit > 0 ? wallet.atmDailyLimit : 50000000.0;
      if (_transferLimitNotifier.value != nextDaily) {
        _transferLimitNotifier.value = nextDaily;
      }
      if (_ecomLimitNotifier.value != nextEcom) {
        _ecomLimitNotifier.value = nextEcom;
      }
      if (_atmLimitNotifier.value != nextAtm) {
        _atmLimitNotifier.value = nextAtm;
      }
    } catch (_) {}
  }

  void _clearCache() {
    _isClearingCacheNotifier.value = true;
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      _isClearingCacheNotifier.value = false;
      _cacheSizeMbNotifier.value = 0.0;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text('Đã dọn dẹp toàn bộ bộ nhớ đệm cache ứng dụng (0 MB)!'),
        ),
      );
    });
  }

  void _showRatingModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(CupertinoIcons.hand_thumbsup_fill,
                  color: tokens.brandPrimary, size: 44),
              const SizedBox(height: 12),
              const Text(
                'Đánh Giá Trải Nghiệm Sen Hồng',
                style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Ý kiến đóng góp của quý khách giúp chúng tôi không ngừng hoàn thiện dịch vụ.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 12, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  return IconButton(
                    tooltip: 'Đánh giá ${idx + 1} điểm',
                    icon: Icon(CupertinoIcons.heart_fill,
                        color: tokens.brandPrimary, size: 30),
                    onPressed: () {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: AppColors.emeraldGreen,
                          content: Text(
                              'Cảm ơn bạn đã đánh giá ${idx + 1}/5 cho Sen Hồng!'),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAliasModal() {
    final aliasCtrl = TextEditingController(text: 'SEN.NGUYENVANA');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) {
        final tokens = SenThemeTokens.of(ctx);
        return Padding(
          padding: EdgeInsets.fromLTRB(
              24, 20, 24, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(CupertinoIcons.at,
                          color: tokens.brandPrimaryText, size: 22),
                      const SizedBox(width: 8),
                      const Text(
                        'Tài Khoản Biệt Danh (Alias)',
                        style: TextStyle(
                          color: AppColors.textPrimaryLight,
                          fontWeight: FontWeight.bold,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(CupertinoIcons.xmark_circle_fill,
                        color: AppColors.textMutedLight),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Đặt biệt danh ngắn gọn thay thế số tài khoản ngân hàng để người khác chuyển tiền cho bạn nhanh chóng và phong cách hơn.',
                style: TextStyle(
                    color: AppColors.textSecondaryLight,
                    fontSize: 12,
                    height: 1.35),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: aliasCtrl,
                style: TextStyle(
                    color: tokens.brandPrimaryText,
                    fontWeight: FontWeight.bold,
                    fontSize: 16),
                decoration: InputDecoration(
                  labelText: 'Biệt danh tài khoản (Alias)',
                  labelStyle:
                      const TextStyle(color: AppColors.textSecondaryLight),
                  prefixIcon: Icon(CupertinoIcons.person_badge_plus_fill,
                      color: tokens.brandPrimary),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        BorderSide(color: tokens.brandPrimary, width: 1.5),
                  ),
                ),
              ),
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
                  onPressed: () {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.emeraldGreen,
                        content: Text(
                            'Đăng ký Alias "${aliasCtrl.text}" thành công!'),
                      ),
                    );
                  },
                  child: const Text('Lưu Biệt Danh Alias',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static const int _sectionCount = 8;

  Widget _buildSectionAt(BuildContext context, int index) {
    return switch (index) {
      0 => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: _buildAppVersionCard(),
        ),
      1 => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('GIAO DIỆN, CHỦ ĐỀ & HÌNH NỀN'),
            _kHeaderGap,
            AppearanceSettingsStudio(
              initialTab: _selectedAppearanceTab,
              onTabChanged: (tab) => _selectedAppearanceTab = tab,
              heroImagePicker: widget.heroImagePicker,
              loginBgImagePicker: widget.loginBgImagePicker,
            ),
            const SizedBox(height: 20),
          ],
        ),
      2 => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('BẢO MẬT & THIẾT BỊ'),
            _kHeaderGap,
            _buildSecurityLinksCard(),
            const SizedBox(height: 20),
          ],
        ),
      3 => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('HẠN MỨC & QUYỀN RIÊNG TƯ'),
            _kHeaderGap,
            _buildTransactionLimitsCard(),
            const SizedBox(height: 12),
          ],
        ),
      4 => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: _buildPrivacySettingsCard(),
        ),
      5 => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader('TRẢI NGHIỆM & HỆ THỐNG'),
            _kHeaderGap,
            _buildExperiencePreferencesCard(),
            const SizedBox(height: 12),
          ],
        ),
      6 => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildCacheAndRatingCard(),
        ),
      _ => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: _buildLegalAndDevCard(),
        ),
    };
  }

  /// Vỏ card ngọc trai bán trong suốt tĩnh (0 BackdropFilter / 0 fragment shader /
  /// 0 blurred shadow) bọc RepaintBoundary để cuộn mượt 60-120fps.
  Widget _buildSettingsCardSurface({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xDCFBFBFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.6,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: padding,
            child: child,
          ),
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
        title: const Text('Cài Đặt Ứng Dụng'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          cacheExtent: 240,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                20,
                10,
                20,
                MediaQuery.paddingOf(context).bottom + 32,
              ),
              sliver: SliverList.builder(
                itemCount: _sectionCount,
                addAutomaticKeepAlives: false,
                itemBuilder: _buildSectionAt,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Typography chuẩn theo design system:
  /// - Header nhóm: fontSize: 16, fontWeight: w700, màu #1A1A1A
  /// - Tiêu đề dòng: fontSize: 14.5, fontWeight: w600, màu #222222
  /// - Phụ đề: fontSize: 12.5, fontWeight: w400, màu #757575
  /// - Icon: Lucide outline stroke 1.5-1.75px, màu #6B6E70
  /// - Chevron phải: size 18, màu #8E8E93

  Widget _buildSectionHeader(String title) {
    final tokens = SenThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title,
        style: AppTheme.font(
          color: tokens.brandPrimaryText,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildAppVersionCard() {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0.96),
              tokens.buttonSecondaryBg,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
            width: 1.0,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => context.push('/splash'),
            child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: tokens.brandPrimary, width: 1.5),
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/icons/senbank_logo.png',
                    fit: BoxFit.contain,
                    cacheWidth: 150,
                    cacheHeight: 150,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SENBANK DIGITAL BANK',
                      style: TextStyle(
                        color: AppColors.textPrimaryLight,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Phiên bản 2.4.0 • Build 20260906 (Ổn định)',
                      style: TextStyle(
                          color: AppColors.textSecondaryLight, fontSize: 11),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.successBorder),
                ),
                child: const Text(
                  'STABLE',
                  style: TextStyle(
                    color: AppColors.successText,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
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

  Widget _buildTransactionLimitsCard() {
    return _buildSettingsCardSurface(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ValueListenableBuilder<double>(
            valueListenable: _transferLimitNotifier,
            builder: (context, transferLimit, _) {
              return _buildLimitRow(
                title: 'Hạn mức chuyển khoản / ngày',
                sub: 'Áp dụng cho Chuyển khoản trong & ngoài hệ thống NAPAS',
                val: transferLimit,
                onTapEdit: () => _showLimitDialog(
                  'Hạn Mức Chuyển Khoản / Ngày',
                  transferLimit,
                  (newVal) async {
                    final updated =
                        await WalletRemoteDataSource().updateMyLimits(
                      dailyLimit: newVal,
                      maxPerTransaction: newVal,
                    );
                    if (mounted) {
                      _transferLimitNotifier.value = updated.dailyLimit;
                    }
                  },
                ),
              );
            },
          ),
          _kDivider,
          ValueListenableBuilder<double>(
            valueListenable: _ecomLimitNotifier,
            builder: (context, ecomLimit, _) {
              return _buildLimitRow(
                title: 'Hạn mức thanh toán thẻ trực tuyến',
                sub:
                    'Giao dịch thương mại điện tử e-Commerce (Shopee, Grab, Booking...)',
                val: ecomLimit,
                onTapEdit: () => _showLimitDialog(
                  'Hạn Mức Thanh Toán Trực Tuyến',
                  ecomLimit,
                  (newVal) async {
                    final updated = await WalletRemoteDataSource()
                        .updateMyLimits(ecomDailyLimit: newVal);
                    if (mounted) {
                      _ecomLimitNotifier.value = updated.ecomDailyLimit;
                    }
                  },
                ),
              );
            },
          ),
          _kDivider,
          ValueListenableBuilder<double>(
            valueListenable: _atmLimitNotifier,
            builder: (context, atmLimit, _) {
              return _buildLimitRow(
                title: 'Hạn mức rút tiền mặt tại CDM/ATM',
                sub:
                    'Giới hạn rút tiền mặt bằng mã QR hoặc thẻ vật lý trong 24h',
                val: atmLimit,
                onTapEdit: () => _showLimitDialog(
                  'Hạn Mức Rút Tiền Mặt / Ngày',
                  atmLimit,
                  (newVal) async {
                    final updated = await WalletRemoteDataSource()
                        .updateMyLimits(atmDailyLimit: newVal);
                    if (mounted) {
                      _atmLimitNotifier.value = updated.atmDailyLimit;
                    }
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLimitRow({
    required String title,
    required String sub,
    required double val,
    required VoidCallback onTapEdit,
  }) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.font(
                  color: const Color(0xFF222222),
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: AppTheme.font(
                  color: AppColors.textSecondaryLight,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          onTap: onTapEdit,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: tokens.buttonSecondaryBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: tokens.buttonOutlinedBorder.withValues(alpha: 0.30),
                width: 0.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  CurrencyFormatter.formatVND(val),
                  style: AppTheme.font(
                    color: tokens.brandPrimaryText,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(CupertinoIcons.pencil,
                    color: tokens.brandPrimaryText, size: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showLimitDialog(
      String title, double currentVal, Future<void> Function(double) onSaved) {
    double tempVal = currentVal.clamp(5000000.0, _maxAllowedDailyLimit);
    bool isSaving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDlgState) {
          final tokens = SenThemeTokens.of(ctx);
          return AlertDialog(
            backgroundColor: Color.lerp(
                const Color(0xFF0D1B2A), tokens.brandPrimaryDark, 0.22)!,
            title: Text(title,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  CurrencyFormatter.formatVND(tempVal),
                  style: TextStyle(
                    color: tokens.accentGlow,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Slider(
                  value: tempVal,
                  min: 5000000,
                  max: _maxAllowedDailyLimit,
                  divisions: 99,
                  activeColor: tokens.accentGlow,
                  inactiveColor: Colors.white12,
                  onChanged:
                      isSaving ? null : (v) => setDlgState(() => tempVal = v),
                ),
                const Text(
                  'Hỗ trợ tối đa 500 triệu/ngày (> 100 triệu cho tài khoản đã eKYC). Giao dịch >= 10 triệu bắt buộc quét khuôn mặt QĐ 2345.',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.pop(ctx),
                child:
                    const Text('Hủy', style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.resolvedElevatedBg,
                  foregroundColor: tokens.resolvedElevatedFg,
                ),
                onPressed: isSaving
                    ? null
                    : () async {
                        setDlgState(() => isSaving = true);
                        try {
                          await onSaved(tempVal);
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                backgroundColor: AppColors.emeraldGreen,
                                content: Text(
                                    'Đã lưu hạn mức giao dịch mới thành công!'),
                              ),
                            );
                          }
                        } catch (e) {
                          setDlgState(() => isSaving = false);
                          if (mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.error,
                                content: Text(extractErrorMessage(e)),
                              ),
                            );
                          }
                        }
                      },
                child: isSaving
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: tokens.resolvedElevatedFg),
                      )
                    : const Text('Lưu Hạn Mức'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPrivacySettingsCard() {
    return _buildSettingsCardSurface(
      child: Column(
        children: [
          _buildSwitchRow(
            title: 'Tự động ẩn số dư trên Trang chủ',
            subtitle:
                'Bảo vệ số dư khỏi ánh nhìn của người xung quanh ở nơi công cộng',
            valueListenable: _hideBalanceOnHomeNotifier,
          ),
          _kDivider,
          _buildSwitchRow(
            title: 'Che bớt số tài khoản khi chia sẻ',
            subtitle:
                'Tự động ẩn 4 số giữa của STK khi xuất ảnh biên lai chuyển tiền',
            valueListenable: _maskSensitiveDataOnShareNotifier,
          ),
          _kDivider,
          _buildSwitchRow(
            title: 'Chống chụp màn hình & quay lén',
            subtitle:
                'Ngăn chặn ứng dụng độc hại chụp trộm màn hình nhập mã PIN',
            valueListenable: _blockScreenCaptureNotifier,
          ),
          _kDivider,
          ListTile(
            onTap: _showAliasModal,
            leading: Icon(CupertinoIcons.at,
                color: SenThemeTokens.of(context).brandPrimaryText, size: 22),
            title: const Text(
              'Tài khoản Biệt danh (Alias / Nickname)',
              style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w600,
                  fontSize: 13),
            ),
            subtitle: const Text(
              'Đang dùng: SEN.NGUYENVANA • Đổi biệt danh',
              style: TextStyle(
                  color: AppColors.textSecondaryLight, fontSize: 12),
            ),
            trailing: const Icon(CupertinoIcons.chevron_forward,
                color: AppColors.textSecondaryLight, size: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildExperiencePreferencesCard() {
    final tokens = SenThemeTokens.of(context);
    return _buildSettingsCardSurface(
      child: Column(
        children: [
          _buildSwitchRow(
            title: 'Âm thanh biến động số dư (Ting Ting)',
            subtitle: 'Phát âm thanh chuông ngân chuẩn ngân hàng khi nhận tiền',
            valueListenable: _notificationSoundNotifier,
          ),
          _kDivider,
          _buildSwitchRow(
            title: 'Rung phản hồi xúc giác (Haptic Touch)',
            subtitle:
                'Rung nhẹ tinh tế khi bấm bàn phím số PIN và quét vân tay',
            valueListenable: _hapticFeedbackNotifier,
          ),
          _kDivider,
          ListTile(
            leading: Icon(CupertinoIcons.globe,
                color: tokens.brandPrimaryText, size: 22),
            title: const Text(
              'Ngôn ngữ ứng dụng (Language)',
              style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w600,
                  fontSize: 16),
            ),
            trailing: ValueListenableBuilder<String>(
              valueListenable: _selectedLanguageNotifier,
              builder: (context, selectedLanguage, _) {
                return DropdownButton<String>(
                  value: selectedLanguage,
                  dropdownColor: AppColors.surfaceLight,
                  iconEnabledColor: tokens.brandPrimaryText,
                  underline: const SizedBox(),
                  style: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontWeight: FontWeight.bold),
                  items: _kLanguageItems,
                  onChanged: (val) {
                    if (val != null) _selectedLanguageNotifier.value = val;
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityLinksCard() {
    final tokens = SenThemeTokens.of(context);
    return _buildSettingsCardSurface(
      child: Column(
        children: [
          _buildNavTile(
            icon: CupertinoIcons.lock_circle_fill,
            iconColor: tokens.brandPrimaryText,
            title: 'Cài đặt bảo mật & Smart OTP',
            subtitle: 'Đổi mật khẩu, PIN 6 số, sinh trắc học QĐ 2345',
            onTap: () => context.push('/settings/security'),
          ),
          _kDivider,
          _buildNavTile(
            icon: CupertinoIcons.device_phone_portrait,
            iconColor: tokens.brandPrimaryText,
            title: 'Quản lý thiết bị & Phiên đăng nhập',
            subtitle: 'Kiểm soát các máy đang truy cập, khóa từ xa',
            onTap: () => context.push('/settings/devices'),
          ),
          _kDivider,
          _buildNavTile(
            icon: CupertinoIcons.bell_fill,
            iconColor: tokens.brandPrimaryText,
            title: 'Cài đặt thông báo biến động số dư',
            subtitle: 'Tùy chỉnh thông báo OTT, biến động nạp rút',
            onTap: () => context.push('/notifications/settings'),
          ),
          _kDivider,
          _buildNavTile(
            icon: CupertinoIcons.doc_plaintext,
            iconColor: tokens.brandPrimaryText,
            title: 'Điều khoản dịch vụ & Bảo vệ dữ liệu',
            subtitle: 'Chính sách bảo mật theo Nghị định 13/2023/NĐ-CP',
            onTap: () => context.push('/auth/terms'),
          ),
        ],
      ),
    );
  }

  Widget _buildCacheAndRatingCard() {
    final tokens = SenThemeTokens.of(context);
    return _buildSettingsCardSurface(
      child: Column(
        children: [
          ValueListenableBuilder<double>(
            valueListenable: _cacheSizeMbNotifier,
            builder: (context, cacheSizeMb, _) {
              return ListTile(
                leading: Icon(CupertinoIcons.trash_circle_fill,
                    color: tokens.brandPrimaryText, size: 24),
                title: const Text(
                  'Dọn dẹp bộ nhớ đệm (Cache)',
                  style: TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                ),
                subtitle: Text(
                  'Dung lượng tạm thời: ${cacheSizeMb.toStringAsFixed(1)} MB',
                  style: const TextStyle(
                      color: AppColors.textSecondaryLight, fontSize: 12),
                ),
                trailing: ValueListenableBuilder<bool>(
                  valueListenable: _isClearingCacheNotifier,
                  builder: (context, isClearingCache, _) {
                    if (isClearingCache) {
                      return SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: tokens.brandPrimary),
                      );
                    }
                    return OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tokens.buttonOutlinedFg,
                        minimumSize: const Size(76, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide(
                            color: tokens.buttonOutlinedBorder
                                .withValues(alpha: 0.45)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                      ),
                      onPressed: cacheSizeMb > 0 ? _clearCache : null,
                      child: Text(cacheSizeMb > 0 ? 'Xóa cache' : 'Đã sạch',
                          style: const TextStyle(fontSize: 11)),
                    );
                  },
                ),
              );
            },
          ),
          _kDivider,
          _buildNavTile(
            icon: CupertinoIcons.hand_thumbsup_fill,
            iconColor: tokens.brandPrimaryText,
            title: 'Đánh giá ứng dụng SenBank',
            subtitle:
                'Gửi nhận xét trải nghiệm trên chợ ứng dụng App Store / Google Play',
            onTap: _showRatingModal,
          ),
          _kDivider,
          _buildSwitchRow(
            title: 'Nhận bản tin ưu đãi & hoàn tiền',
            subtitle:
                'Nhận thông báo mã giảm giá tiền điện nước và lãi suất tiết kiệm',
            valueListenable: _receivePromoMessagesNotifier,
          ),
        ],
      ),
    );
  }

  Widget _buildLegalAndDevCard() {
    final tokens = SenThemeTokens.of(context);
    return Column(
      children: [
        _buildSettingsCardSurface(
          child: ListTile(
            onTap: () => context.push('/settings/config'),
            leading: Icon(CupertinoIcons.gear_alt_fill,
                color: tokens.brandPrimaryText, size: 22),
            title: const Text(
              'Cấu hình Mạng & API Core Banking',
              style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w600,
                  fontSize: 16),
            ),
            subtitle: const Text(
              'Đổi Gateway, kiểm tra Ping RTT, nhật ký gói tin Live',
              style: TextStyle(
                  color: AppColors.textSecondaryLight, fontSize: 13),
            ),
            trailing: const Icon(CupertinoIcons.chevron_forward,
                color: AppColors.textSecondaryLight, size: 18),
          ),
        ),
        const SizedBox(height: 14),
        RepaintBoundary(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(CupertinoIcons.building_2_fill,
                        color: tokens.brandPrimaryText, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'NGÂN HÀNG SỐ SEN HỒNG (SENBANK VIỆT NAM)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.textPrimaryLight,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '• Giấy phép thành lập và hoạt động số: 128/GP-NHNN do Thống đốc Ngân hàng Nhà nước cấp.\n• Hội sở chính: Tòa nhà Sen Hồng Tower, 54 Liễu Giai, P. Cống Vị, Q. Ba Đình, Hà Nội.\n• Tổng đài chăm sóc khách hàng VIP 24/7: 1900 6688\n• Email hỗ trợ kỹ thuật: support@senbank.vn',
                  style: TextStyle(
                    color: AppColors.textSecondaryLight,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSwitchRow({
    required String title,
    required String subtitle,
    required ValueNotifier<bool> valueListenable,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                      color: AppColors.textSecondaryLight, fontSize: 12),
                ),
              ],
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: valueListenable,
            builder: (context, val, _) {
              return CupertinoSwitch(
                value: val,
                activeTrackColor: SenThemeTokens.of(context).brandPrimary,
                onChanged: (newVal) {
                  HapticFeedback.selectionClick();
                  valueListenable.value = newVal;
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: iconColor, size: 22),
      title: Text(
        title,
        style: const TextStyle(
          color: AppColors.textPrimaryLight,
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
            color: AppColors.textSecondaryLight, fontSize: 13),
      ),
      trailing: const Icon(CupertinoIcons.chevron_forward,
          color: AppColors.textSecondaryLight, size: 18),
    );
  }
}
