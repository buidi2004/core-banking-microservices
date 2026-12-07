import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/profile_layout_kit.dart';
import '../../widgets/sen_skeleton.dart';

class KycLevelScreen extends StatefulWidget {
  const KycLevelScreen({super.key});

  @override
  State<KycLevelScreen> createState() => _KycLevelScreenState();
}

class _KycLevelScreenState extends State<KycLevelScreen> {
  double _customDailyLimit = 0;
  double _usedToday = 0;
  double _maxDailyLimit = 500000000;
  String _kycStatus = 'NOT_SUBMITTED';
  bool _loading = true;
  bool _savingLimit = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadLimits();
  }

  Future<void> _loadLimits() async {
    try {
      final cachedKyc = ProfileRemoteDataSource.cachedKycStatusSync;
      if (cachedKyc != null && mounted) {
        final cachedStatus = cachedKyc['verificationStatus'] as String? ?? 'NOT_SUBMITTED';
        if (cachedStatus != _kycStatus) {
          setState(() => _kycStatus = cachedStatus);
        }
      }
      final results = await Future.wait<Object?>([
        WalletRemoteDataSource().getMyWallet(),
        ProfileRemoteDataSource()
            .getKycStatus()
            .then<Map<String, dynamic>?>((v) => v)
            .catchError((_) => null),
      ]);
      final wallet = results[0] as dynamic;
      final kycData = results[1] as Map<String, dynamic>?;

      if (!mounted) return;
      final kycStatus = kycData?['verificationStatus'] as String? ?? 'NOT_SUBMITTED';
      final isVerified = kycStatus == 'APPROVED' || kycStatus == 'VERIFIED';
      final tierCap = isVerified ? 500000000.0 : 50000000.0;
      final currentWalletLimit = wallet.dailyLimit > 0 ? wallet.dailyLimit : 50000000.0;
      setState(() {
        _maxDailyLimit = tierCap > currentWalletLimit ? tierCap : currentWalletLimit;
        _customDailyLimit = currentWalletLimit.clamp(5000000.0, _maxDailyLimit);
        _usedToday = wallet.dailySpent;
        _kycStatus = kycStatus;
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = extractErrorMessage(error);
          _loading = false;
        });
      }
    }
  }

  final GlobalKey _sliderCardKey = GlobalKey();
  final GlobalKey _breakdownCardKey = GlobalKey();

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
    final remainingToday = _customDailyLimit > 0
        ? (_customDailyLimit - _usedToday).clamp(0.0, _customDailyLimit)
        : 0.0;
    final usagePercent = _customDailyLimit > 0
        ? (_usedToday / _customDailyLimit).clamp(0.0, 1.0)
        : 0.0;
    final isTier2 = _kycStatus == 'APPROVED' || _kycStatus == 'VERIFIED';

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: ProfileScaffoldAppBar(
        title: 'Mức định danh',
        actions: [
          IconButton(
            tooltip: 'Quy định NHNN',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: Icon(LucideIcons.info,
                size: 20, color: SenThemeTokens.of(context).pageTextPrimary),
            onPressed: () {
              HapticFeedback.selectionClick();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text(
                        'Hạn mức tuân thủ Thông tư 17/2024/TT-NHNN và Quyết định 2345/QĐ-NHNN.')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const SenCardsSkeleton(cardCount: 3, heroCardHeight: 150)
            : _error != null
                ? Center(
                    child: Text(_error!,
                        style: const TextStyle(color: AppColors.errorText)))
                : CustomScrollView(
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
                            _buildHeroKycCard(
                              isTier2: isTier2,
                              usagePercent: usagePercent,
                              remainingToday: remainingToday,
                            ),
                            const SizedBox(height: 14),
                            _buildKycQuickMenuCard(isTier2: isTier2),
                            const SizedBox(height: 18),
                            Container(
                              key: _sliderCardKey,
                              child: _buildCustomLimitSliderCard(),
                            ),
                            const SizedBox(height: 18),
                            Padding(
                              key: _breakdownCardKey,
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                'CHI TIẾT HẠN MỨC TỪNG LOẠI GIAO DỊCH',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: SenThemeTokens.of(context)
                                      .pageTextSecondary,
                                ),
                              ),
                            ),
                            _buildLimitBreakdownCard(),
                            const SizedBox(height: 20),
                            Padding(
                              padding: const EdgeInsets.only(left: 4, bottom: 8),
                              child: Text(
                                'CÁC CẤP ĐỘ ĐỊNH DANH KHÁCH HÀNG',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: SenThemeTokens.of(context)
                                      .pageTextSecondary,
                                ),
                              ),
                            ),
                            _buildTierCard(
                              tier: 1,
                              title: 'Cấp 1: Cơ Bản (Đăng ký SĐT)',
                              limit: '5.000.000 đ / ngày',
                              desc:
                                  'Tài khoản đăng ký bằng SĐT, chưa hoàn tất chụp CCCD gắn chip.',
                              isCurrent: !isTier2,
                              isCompleted: true,
                              features: const [
                                'Chuyển tiền nội bộ Sen Hồng (tối đa 5tr/ngày)',
                                'Nạp tiền vào tài khoản tối đa 5.000.000 đ/ngày',
                                'Chưa thể rút tiền về tài khoản ngân hàng khác',
                              ],
                            ),
                            const SizedBox(height: 14),
                            _buildTierCard(
                              tier: 2,
                              title: 'Cấp 2: Tiêu Chuẩn (Đã eKYC CCCD Chip)',
                              limit: '100.000.000 đ / ngày',
                              desc:
                                  'Đã đối soát C06 thành công và xác thực sinh trắc học khuôn mặt theo QĐ 2345.',
                              isCurrent: isTier2,
                              isCompleted: isTier2,
                              features: const [
                                'Chuyển liên ngân hàng Napas 24/7 tới 100.000.000 đ/ngày',
                                'Thanh toán hóa đơn điện/nước/viễn thông tự động không giới hạn',
                                'Mở sổ tiết kiệm online lãi suất ưu đãi cao nhất',
                                'Phát hành thẻ ghi nợ phi vật lý & thẻ quốc tế',
                              ],
                              onUpgrade: isTier2
                                  ? null
                                  : () => context.push('/profile/ekyc'),
                            ),
                            const SizedBox(height: 14),
                            _buildTierCard(
                              tier: 3,
                              title: 'Cấp 3: Nâng Cao (Smart OTP & Ký Số PKI)',
                              limit: '500.000.000 đ / ngày',
                              desc:
                                  'Tích hợp chữ ký số cá nhân bảo mật cao và xác thực tài khoản ngân hàng chính chủ.',
                              isCurrent: false,
                              isCompleted: false,
                              features: const [
                                'Hạn mức giao dịch mở rộng lên đến 500.000.000 đ/ngày',
                                'Hạn mức tổng giao dịch tháng 2.000.000.000 đ',
                                'Cấp hạn mức thẻ tín dụng và vay tiêu dùng tức thì đến 100tr',
                                'Ký hợp đồng dịch vụ tài chính hoàn toàn online',
                              ],
                              onUpgrade: () =>
                                  context.push('/profile/digital-signature'),
                            ),
                            const SizedBox(height: 16),
                            _buildPremierVipBanner(),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildHeroKycCard({
    required bool isTier2,
    required double usagePercent,
    required double remainingToday,
  }) {
    final tokens = SenThemeTokens.of(context);
    return ProfileHeroOverlapCard(
      badgeSize: 86,
      topBadge: ProfileHeroEmblemBadge(
        icon: LucideIcons.scanFace,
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
            isTier2 ? LucideIcons.badgeCheck : LucideIcons.shieldAlert,
            size: 16,
            color: isTier2
                ? (tokens.isDark
                    ? const Color(0xFF34D399)
                    : AppColors.successTextLight)
                : (tokens.isDark
                    ? const Color(0xFFFBBF24)
                    : AppColors.warningTextLight),
          ),
        ),
      ),
      child: Column(
        children: [
          Text(
            isTier2 ? 'ĐỊNH DANH CẤP ĐỘ 2' : 'ĐỊNH DANH CẤP ĐỘ 1',
            textAlign: TextAlign.center,
            style: AppTypography.titleLarge(color: tokens.pageTextPrimary)
                .copyWith(fontWeight: FontWeight.w800, fontSize: 19),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Trạng thái: ',
                style: TextStyle(
                  fontSize: 13.5,
                  color: tokens.pageTextSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Flexible(
                child: Text(
                  isTier2 ? 'Đã xác thực eKYC C06' : 'Cơ bản (SĐT)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isTier2
                        ? tokens.brandPrimaryText
                        : (tokens.isDark
                            ? const Color(0xFFFBBF24)
                            : AppColors.warningTextLight),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: isTier2
                      ? LucideIcons.shieldCheck
                      : LucideIcons.shieldAlert,
                  iconColor: isTier2
                      ? (tokens.isDark
                          ? const Color(0xFF34D399)
                          : AppColors.successTextLight)
                      : (tokens.isDark
                          ? const Color(0xFFFBBF24)
                          : AppColors.warningTextLight),
                  title: isTier2 ? 'Đã đối soát C06' : 'Chưa đối soát chip',
                  onTap: () => context.push('/profile/identity-document'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ProfileStatusMiniTile(
                  icon: LucideIcons.gauge,
                  iconColor: tokens.brandPrimaryText,
                  title: 'Đã dùng hôm nay',
                  subtitle: CurrencyFormatter.formatVND(_usedToday),
                  onTap: () => _scrollToSection(_breakdownCardKey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ProfileHighlightActionBox(
            label: 'HẠN MỨC NGÀY HIỆN TẠI',
            value: CurrencyFormatter.formatVND(_customDailyLimit),
            linkText: 'Chi tiết hạn mức',
            onLinkTap: () => _scrollToSection(_breakdownCardKey),
            ctaLabel: isTier2 ? 'Điều chỉnh' : 'Nâng cấp',
            onCtaTap: isTier2
                ? () => _scrollToSection(_sliderCardKey)
                : () => context.push('/profile/ekyc'),
            bottomExtra: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: usagePercent,
                    backgroundColor: tokens.subtleDivider,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      usagePercent > 0.8
                          ? AppColors.error
                          : tokens.brandPrimary,
                    ),
                    minHeight: 7,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Còn lại: ${CurrencyFormatter.formatVND(remainingToday)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tokens.brandPrimaryText,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        '${(usagePercent * 100).round()}% đã dùng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: tokens.pageTextSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKycQuickMenuCard({required bool isTier2}) {
    return ProfileActionMenuCard(
      items: [
        ProfileActionMenuItem(
          icon: LucideIcons.slidersHorizontal,
          title: 'Điều chỉnh hạn mức an toàn',
          trailingText: CurrencyFormatter.formatVND(_customDailyLimit),
          onTap: () => _scrollToSection(_sliderCardKey),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.scanFace,
          title: 'Cập nhật eKYC & Khuôn mặt',
          trailingText: isTier2 ? 'Đã xác thực' : 'Xác thực',
          trailingColor: isTier2
              ? AppColors.successTextLight
              : AppColors.warningTextLight,
          onTap: () => context.push('/profile/ekyc'),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.filePenLine,
          title: 'Chữ ký số & Smart OTP',
          trailingText: 'Cấp 3 • 500tr',
          onTap: () => context.push('/profile/digital-signature'),
        ),
        ProfileActionMenuItem(
          icon: LucideIcons.idCard,
          title: 'Giấy tờ tùy thân (CCCD)',
          onTap: () => context.push('/profile/identity-document'),
        ),
      ],
    );
  }

  Widget _buildCustomLimitSliderCard() {
    return ProfileSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.slidersHorizontal,
                  color: SenThemeTokens.of(context).brandPrimaryText, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tự Điều Chỉnh Hạn Mức An Toàn',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.titleSmall(
                      color: SenThemeTokens.of(context).brandPrimaryText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Bạn có thể chủ động tăng hoặc giảm hạn mức giao dịch trong ngày (lên tới 500 triệu khi đã eKYC).',
            style: TextStyle(
                fontSize: 12,
                color: SenThemeTokens.of(context).pageTextSecondary),
          ),
          const SizedBox(height: 12),
          Slider(
            value: _customDailyLimit.clamp(
                5000000.0, _maxDailyLimit > 5000000.0 ? _maxDailyLimit : 50000000.0),
            min: 5000000,
            max: _maxDailyLimit > 5000000.0 ? _maxDailyLimit : 50000000.0,
            divisions: 99,
            inactiveColor: SenThemeTokens.of(context).subtleDivider,
            label: CurrencyFormatter.formatVND(_customDailyLimit),
            onChanged: (val) => setState(() => _customDailyLimit = val),
          ),
          Center(
            child: Text(
              'Hạn mức thiết lập: ${CurrencyFormatter.formatVND(_customDailyLimit)} / ngày',
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: SenThemeTokens.of(context).brandPrimaryText),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: SenThemeTokens.of(context).resolvedElevatedBg,
                foregroundColor: SenThemeTokens.of(context).resolvedElevatedFg,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _savingLimit ? null : _saveCustomDailyLimit,
              child: _savingLimit
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                              SenThemeTokens.of(context).resolvedElevatedFg),
                    )
                  : const Text('Lưu Hạn Mức Ngày',
                      style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveCustomDailyLimit() async {
    setState(() => _savingLimit = true);
    try {
      final updated = await WalletRemoteDataSource().updateMyLimits(
        dailyLimit: _customDailyLimit,
        maxPerTransaction: _customDailyLimit,
      );
      if (!mounted) return;
      setState(() {
        _customDailyLimit = updated.dailyLimit;
        _savingLimit = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content: Text('Đã lưu hạn mức giao dịch mới thành công!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _savingLimit = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text(extractErrorMessage(e)),
        ),
      );
    }
  }

  Widget _buildLimitBreakdownCard() {
    final tokens = SenThemeTokens.of(context);
    final div = Divider(height: 20, color: tokens.subtleDivider);
    return ProfileSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          _buildBreakdownRow(
              'Chuyển tiền Napas 24/7', '20.000.000 đ', '100.000.000 đ'),
          div,
          _buildBreakdownRow(
              'Chuyển nội bộ Sen Hồng', '50.000.000 đ', '100.000.000 đ'),
          div,
          _buildBreakdownRow(
              'Thanh toán hóa đơn & QR', '20.000.000 đ', '50.000.000 đ'),
          div,
          _buildBreakdownRow(
              'Nạp / Rút tài khoản liên kết', '50.000.000 đ', '100.000.000 đ'),
        ],
      ),
    );
  }

  Widget _buildBreakdownRow(String title, String perTx, String perDay) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: tokens.pageTextPrimary)),
              const SizedBox(height: 2),
              Text('Tối đa/giao dịch: $perTx',
                  style: TextStyle(
                      fontSize: 11, color: tokens.pageTextSecondary)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Hạn mức ngày',
                  style: TextStyle(
                      fontSize: 10, color: tokens.pageTextSecondary)),
              Text(perDay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: tokens.brandPrimaryText)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTierCard({
    required int tier,
    required String title,
    required String limit,
    required String desc,
    required bool isCurrent,
    required bool isCompleted,
    required List<String> features,
    VoidCallback? onUpgrade,
  }) {
    final tokens = SenThemeTokens.of(context);
    return ProfileSurfaceCard(
      borderColor: isCurrent
          ? tokens.brandPrimary.withValues(alpha: 0.65)
          : Colors.black.withValues(alpha: 0.065),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                  child: Text(
                    title,
                    style: AppTypography.titleMedium(
                      color: isCurrent
                          ? tokens.brandPrimaryText
                          : tokens.pageTextPrimary,
                    ),
                  ),
                ),
                if (isCurrent)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: tokens.isDark
                          ? const Color(0xFF0E2920)
                          : AppColors.successBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: tokens.isDark
                            ? const Color(0xFF34D399).withValues(alpha: 0.4)
                            : AppColors.successBorder,
                      ),
                    ),
                    child: Text('Hiện tại',
                        style: TextStyle(
                            color: tokens.isDark
                                ? const Color(0xFF34D399)
                                : AppColors.successTextLight,
                            fontSize: 11,
                            fontWeight: FontWeight.bold)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              limit,
              style: AppTypography.displaySmall(
                color: isCurrent
                    ? tokens.brandPrimaryText
                    : tokens.pageTextPrimary,
              ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
            const SizedBox(height: 4),
            Text(desc,
                style:
                    AppTypography.bodySmall(color: tokens.pageTextSecondary)),
            Divider(height: 22, color: tokens.subtleDivider),
            ...features.map((f) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          isCompleted
                              ? LucideIcons.circleCheck
                              : LucideIcons.circle,
                          size: 15,
                          color: isCompleted
                              ? (tokens.isDark
                                  ? const Color(0xFF34D399)
                                  : AppColors.successTextLight)
                              : tokens.pageTextMuted,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(f,
                              style: TextStyle(
                                  color: tokens.pageTextSecondary,
                                  fontSize: 12.5))),
                    ],
                  ),
                )),
          if (onUpgrade != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.resolvedElevatedBg,
                  foregroundColor: tokens.resolvedElevatedFg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: onUpgrade,
                child: Text(
                  tier == 2
                      ? 'Xác thực eKYC ngay'
                      : 'Nâng cấp lên Cấp 3 ngay',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPremierVipBanner() {
    final tokens = SenThemeTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [
            tokens.isDark
                ? tokens.cardSurface
                : Colors.white.withValues(alpha: 0.96),
            tokens.buttonSecondaryBg,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: tokens.brandPrimary.withValues(alpha: 0.25),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens.brandPrimary.withValues(alpha: 0.08),
            blurRadius: 14,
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tokens.brandPrimary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: tokens.brandPrimary.withValues(alpha: 0.35)),
                ),
                child: Text('SEN PREMIER BANKING',
                    style: TextStyle(
                        color: tokens.brandPrimaryText,
                        fontSize: 10,
                        fontWeight: FontWeight.bold)),
              ),
              Icon(CupertinoIcons.suit_diamond_fill,
                  color: tokens.brandPrimary, size: 22),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Hạn Mức Khách Hàng Ưu Tiên: 2.000.000.000 đ / ngày',
            style: TextStyle(
                color: tokens.pageTextPrimary,
                fontSize: 15,
                fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Đặc quyền Giám đốc quan hệ khách hàng riêng (Private Banker), miễn 100% phí giao dịch quốc tế và phòng chờ thương gia sân bay Lotus Lounge.',
            style: TextStyle(
                color: tokens.pageTextSecondary,
                fontSize: 11.5,
                height: 1.35),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: tokens.buttonOutlinedBorder),
              foregroundColor: tokens.buttonOutlinedFg,
              backgroundColor: tokens.isDark
                  ? tokens.cardElevatedSurface
                  : Colors.white.withValues(alpha: 0.8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text(
                        'Yêu cầu tư vấn Sen Premier Banking đã được tiếp nhận. Hotline VIP 1800 6886.')),
              );
            },
            child: const Text('Liên hệ chuyên viên Premier',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
