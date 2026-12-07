import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'user_avatar_widget.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:morphnext/morphnext.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_presets.dart';
import 'package:sen_hong_bank/core/theme/hero_banner_notifier.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/display_name_sanitizer.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_skeleton.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Header Lễ hội SenBank:
/// - Toàn bộ thông tin tài khoản (Lời chào, STK, Chip EMV, Số dư 12.580.000 VND) hiển thị trên banner
/// - Tòa nhà SenBank, hoa sen vàng và quảng trường thông thoáng, trọn vẹn không bị che khuất
class VietnamHeroHeader extends StatelessWidget {
  final double balance;
  final bool isHidden;
  final VoidCallback onToggleVisibility;

  /// Hạn mức thấu chi cấp cho ví (tính năng 4.1). 0 = không thấu chi.
  final double overdraftLimit;

  final VoidCallback? onDeposit;
  final VoidCallback? onWithdraw;
  final VoidCallback? onTransfer;
  final VoidCallback? onQr;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onSearchTap;
  final VoidCallback? onProfileTap;
  final String displayName;
  final String accountNumber;
  final int unreadCount;
  final bool isBalanceLoading;

  /// Cho phép truyền nguồn ảnh banner tường minh (mặc định đồng bộ theo [HeroBannerNotifier]).
  final String? bannerSource;

  const VietnamHeroHeader({
    super.key,
    required this.balance,
    required this.isHidden,
    required this.onToggleVisibility,
    this.overdraftLimit = 0,
    this.unreadCount = 0,
    this.onDeposit,
    this.onWithdraw,
    this.onTransfer,
    this.onQr,
    this.onNotificationTap,
    this.onSearchTap,
    this.onProfileTap,
    this.displayName = '',
    this.accountNumber = '',
    this.bannerSource,
    this.isBalanceLoading = false,
  });
  // Cache formatter — tạo một lần, dùng lại mọi lần build
  static final _currencyFormatter = NumberFormat('#,###', 'vi_VN');

  // Chất liệu Liquid Glass đồng bộ với GlassTabBar.bottom (Apple Glass.clear:
  // bỏ frost đục, giữ khúc xạ paraxial + viền Fresnel/rim của ios26Light).
  static final LiquidGlassSettings _actionGlassSettings =
      LiquidGlassSettings.ios26Light.copyWith(
    bodyMode: GlassBodyMode.clear,
    frost: 0,
    frostOpacity: 0,
    glassColor: const Color(0x4DFBFBFF),
  );

  Widget _buildGlassCircleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    double iconSize = 19,
  }) {
    return Tooltip(
      message: tooltip,
      child: GlassButton(
        icon: Icon(
          icon,
          color: Colors.white,
          size: iconSize,
          shadows: const [
            Shadow(
              color: Color(0x55000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        iconSize: iconSize,
        iconColor: Colors.white,
        label: tooltip,
        width: 44,
        height: 44,
        shape: const LiquidOval(),
        quality: GlassQuality.premium,
        useOwnLayer: true,
        isStationary: true,
        stretch: 0.25,
        settings: _actionGlassSettings,
        onTap: onTap,
      ),
    );
  }

  static double headerHeightFor(BuildContext context) =>
      300.0 + MediaQuery.paddingOf(context).top;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final cleanedName = DisplayNameSanitizer.clean(displayName);
    final totalAvailable = balance + overdraftLimit;
    final displayAmount = isHidden
        ? '••••••••'
        : _currencyFormatter
            .format(overdraftLimit > 0 ? totalAvailable : balance);
    final bannerHeight = headerHeightFor(context);
    final tokens = SenThemeTokens.of(context);
    final isDefaultTheme = tokens.presetId == AppThemePresets.defaultPresetId;
    final heroHighlight = Color.lerp(tokens.accentGlow, Colors.white, 0.56)!;
    // Giữ lớp tối trung tính pha nhẹ sắc độ chủ đề (18%) để ảnh phong cảnh luôn trung thực, không bị ám màu
    final scrimTop = Color.lerp(
      const Color(0xFF060C18),
      tokens.brandPrimaryDark,
      isDefaultTheme ? 0.34 : 0.18,
    )!
        .withValues(alpha: 0.54);
    final scrimMid = Color.lerp(
      const Color(0xFF060C18),
      tokens.brandPrimaryDark,
      isDefaultTheme ? 0.24 : 0.10,
    )!
        .withValues(alpha: 0.20);

    return SizedBox(
      height: bannerHeight,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: _HeroBannerBackdrop(
                bannerHeight: bannerHeight,
                bannerSource: bannerSource,
                tokens: tokens,
                isDefaultTheme: isDefaultTheme,
                scrimTop: scrimTop,
                scrimMid: scrimMid,
              ),
            ),
          ),

          // 3. NỘI DUNG TÀI KHOẢN Ở NỬA TRÊN (Không che tòa nhà hay quảng trường)
          Positioned(
            top: topPadding + 10,
            left: 14,
            right: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // HÀNG 1: THÔNG BÁO & TÌM KIẾM (TRÁI) & LỜI CHÀO + AVATAR (PHẢI)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Cụm Nút chuông thông báo & Tìm kiếm (bên trái)
                    // Dùng chung 1 GlassBackdropGroup để gộp backdrop pass của 2–3 nút kính liền kề
                    GlassBackdropGroup(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _buildGlassCircleButton(
                                icon: CupertinoIcons.bell_fill,
                                tooltip: 'Thông báo',
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onNotificationTap?.call();
                                },
                              ),
                              if (unreadCount > 0)
                                Positioned(
                                  right: 2,
                                  top: 2,
                                  child: IgnorePointer(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      constraints: const BoxConstraints(
                                          minWidth: 10, minHeight: 10),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                            color: Colors.white, width: 1),
                                      ),
                                      child: Text(
                                        unreadCount > 99
                                            ? '99+'
                                            : '$unreadCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 8),
                          _buildGlassCircleButton(
                            icon: CupertinoIcons.search,
                            tooltip: 'Tìm kiếm',
                            onTap: () {
                              HapticFeedback.selectionClick();
                              onSearchTap?.call();
                            },
                          ),
                          if (onQr != null) ...[
                            const SizedBox(width: 8),
                            _buildGlassCircleButton(
                              icon: CupertinoIcons.qrcode_viewfinder,
                              tooltip: 'Quét mã QR',
                              iconSize: 20,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onQr?.call();
                              },
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),
                    // Cụm Lời chào & Avatar (sát lề phải)
                    Expanded(
                      child: InkWell(
                        onTap: onProfileTap,
                        borderRadius: BorderRadius.circular(24),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 44),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Xin chào,',
                                    style: AppTheme.font(
                                      color: Colors.white70,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    cleanedName.isEmpty
                                        ? 'Chưa có thông tin'
                                        : cleanedName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      color: Colors.white,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.2,
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black45,
                                          blurRadius: 4,
                                          offset: Offset(0, 1),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            UserAvatarWidget(
                              radius: 19,
                              borderColor: heroHighlight,
                              borderWidth: 1.5,
                              showBorder: true,
                            ),
                          ],
                        ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // HÀNG 2: CHIP EMV + TK THANH TOÁN & HUY HIỆU SENBANK PREMIER
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.creditcard_fill,
                            size: 18,
                            color: heroHighlight,
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            CupertinoIcons.radiowaves_right,
                            size: 15,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'TK THANH TOÁN',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.font(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),

                    // Huy hiệu SenBank Premier
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 3.5),
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          Colors.black,
                          tokens.brandPrimaryDark,
                          0.45,
                        )!
                            .withValues(alpha: 0.48),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: heroHighlight.withValues(alpha: 0.55),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            'assets/icons/senbank_lotus_isolated.png',
                            width: 14,
                            height: 14,
                            cacheWidth: 48,
                            cacheHeight: 48,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'SenBank Premier',
                            style: AppTheme.font(
                              color: heroHighlight,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                // HÀNG 3: SỐ TÀI KHOẢN VỚI NÚT SAO CHÉP NHANH & MẮT ẨN/HIỆN
                Row(
                  children: [
                    Text(
                      'STK:',
                      style: AppTheme.font(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(child: _CopyStkChip(accountNumber: accountNumber)),
                    const Spacer(),
                    // Khả dụng + Icon Mắt
                    InkWell(
                      onTap: onToggleVisibility,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 6),
                        child: Row(
                          children: [
                            Text(
                              'Khả dụng',
                              style: AppTheme.font(
                                color: Colors.white70,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 6),
                            AppMorphIcon(
                              icon: isHidden
                                  ? CupertinoIcons.eye_slash_fill
                                  : CupertinoIcons.eye_fill,
                              size: 16,
                              color: Colors.white,
                              spring: MorphSprings.snappy,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 2),

                // HÀNG 4: SỐ TIỀN HIỂN THỊ CHUẨN TYPOGRAPHY TÀI CHÍNH
                Align(
                  alignment: Alignment.centerLeft,
                  child: (isBalanceLoading && !isHidden)
                      ? RepaintBoundary(
                          child: SenSkeleton.zone(
                            enabled: true,
                            effect: SenSkeletonTheme.resolveHeroEffect(context),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Bone(
                                  width: 148,
                                  height: 28,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                const SizedBox(width: 7),
                                Bone(
                                  width: 34,
                                  height: 15,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ],
                            ),
                          ),
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                displayAmount,
                                maxLines: 1,
                                style: AppTheme.font(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.6,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 8,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                'VND',
                                style: AppTheme.font(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: heroHighlight,
                                  letterSpacing: 0.8,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black45,
                                      blurRadius: 4,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),

                // HÀNG 5: CHIP HẠN MỨC THẤU CHI (tính năng 4.1)
                if (overdraftLimit > 0 && !isHidden) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Color.lerp(
                        Colors.black,
                        tokens.brandPrimaryDark,
                        0.55,
                      )!
                          .withValues(alpha: 0.42),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: balance < 0
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
                            : heroHighlight.withValues(alpha: 0.45),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          balance < 0
                              ? CupertinoIcons.exclamationmark_circle_fill
                              : CupertinoIcons.arrow_down_right_circle_fill,
                          size: 13,
                          color: balance < 0
                              ? const Color(0xFFF59E0B) // Amber — đang dư nợ
                              : heroHighlight,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            balance < 0
                                ? 'Dư nợ thấu chi ${_currencyFormatter.format(-balance)} VND — khả dụng ${_currencyFormatter.format(balance + overdraftLimit)} VND'
                                : 'Tiền ví: ${_currencyFormatter.format(balance)} VND • Thấu chi: ${_currencyFormatter.format(overdraftLimit)} VND',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.font(
                              color: Colors.white.withOpacity(0.88),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBannerBackdrop extends StatelessWidget {
  const _HeroBannerBackdrop({
    required this.bannerHeight,
    required this.bannerSource,
    required this.tokens,
    required this.isDefaultTheme,
    required this.scrimTop,
    required this.scrimMid,
  });

  final double bannerHeight;
  final String? bannerSource;
  final SenThemeTokens tokens;
  final bool isDefaultTheme;
  final Color scrimTop;
  final Color scrimMid;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HeroBannerState>(
      valueListenable: HeroBannerNotifier.bannerNotifier,
      builder: (context, heroState, _) {
        final effectiveSource = bannerSource ?? heroState.source;
        final activePreset = bannerSource == null
            ? heroState.activePreset
            : HeroBannerNotifier.presets.cast<HeroBannerPreset?>().firstWhere(
                  (p) => p?.assetPath == effectiveSource,
                  orElse: () => null,
                );
        final rawTop =
            activePreset?.fallbackTopColor ?? tokens.balanceCardColors.first;
        final rawBottom =
            activePreset?.fallbackBottomColor ?? tokens.balanceCardColors[2];
        final themeBlend = isDefaultTheme ? 0.0 : 0.18;
        final topColor = Color.lerp(
          rawTop,
          tokens.balanceCardColors.first,
          themeBlend,
        )!;
        final bottomColor = Color.lerp(
          rawBottom,
          tokens.balanceCardColors[2],
          themeBlend,
        )!;
        final midColor = Color.lerp(topColor, bottomColor, 0.45)!;
        final predecodedBytes =
            bannerSource == null ? heroState.decodedBytes : null;

        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                topColor,
                midColor,
                bottomColor,
                bottomColor.withOpacity(0.95),
                bottomColor.withOpacity(0.85),
                bottomColor.withOpacity(0.70),
                bottomColor.withOpacity(0.50),
                bottomColor.withOpacity(0.30),
                bottomColor.withOpacity(0.15),
                Colors.transparent,
              ],
              stops: const [
                0.0,
                0.35,
                0.50,
                0.60,
                0.68,
                0.76,
                0.84,
                0.90,
                0.95,
                1.0,
              ],
            ),
          ),
          child: SizedBox(
            height: bannerHeight,
            width: double.infinity,
            child: ShaderMask(
              shaderCallback: (Rect bounds) {
                return LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black,
                    Colors.black,
                    Colors.black.withOpacity(0.85),
                    Colors.black.withOpacity(0.70),
                    Colors.black.withOpacity(0.50),
                    Colors.black.withOpacity(0.30),
                    Colors.black.withOpacity(0.15),
                    Colors.black.withOpacity(0.08),
                    Colors.transparent,
                  ],
                  stops: const [
                    0.0,
                    0.35,
                    0.45,
                    0.55,
                    0.65,
                    0.75,
                    0.84,
                    0.92,
                    1.0,
                  ],
                ).createShader(bounds);
              },
              blendMode: BlendMode.dstIn,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    switchInCurve: Curves.easeOutCubic,
                    child: SizedBox.expand(
                      key: ValueKey(effectiveSource),
                      child: HeroBannerNotifier.buildHeroImage(
                        effectiveSource,
                        predecodedBytes: predecodedBytes,
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        cacheWidth: 1080,
                      ),
                    ),
                  ),
                  // Phủ chuyển sắc bảo vệ chữ trên cùng, trong suốt hoàn toàn ở nửa dưới để ảnh thật sắc nét
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          scrimTop,
                          scrimMid,
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.45, 0.85],
                      ),
                    ),
                  ),
                  if (!isDefaultTheme || tokens.isDark)
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            tokens.isDark
                                ? const Color(0xFF040203).withValues(alpha: 0.85)
                                : tokens.meshColors[1].withValues(alpha: 0.24),
                          ],
                          stops: const [0.76, 1.0],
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
}

/// Nút sao chép STK với hiệu ứng vector morphicon (sao chép <-> checkmark)
class _CopyStkChip extends StatefulWidget {
  final String accountNumber;
  const _CopyStkChip({required this.accountNumber});

  @override
  State<_CopyStkChip> createState() => _CopyStkChipState();
}

class _CopyStkChipState extends State<_CopyStkChip> {
  bool _copied = false;

  void _copy() {
    if (widget.accountNumber.isEmpty) return;
    Clipboard.setData(ClipboardData(text: widget.accountNumber));
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(CupertinoIcons.checkmark_circle_fill,
                color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Đã sao chép STK: ${widget.accountNumber}',
                style: AppTheme.font(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        backgroundColor: SenThemeTokens.of(context).brandPrimaryDark,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final heroHighlight = Color.lerp(tokens.accentGlow, Colors.white, 0.36)!;
    return InkWell(
      onTap: _copy,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _copied
              ? heroHighlight.withValues(alpha: 0.18)
              : Color.lerp(
                  Colors.black,
                  tokens.brandPrimaryDark,
                  0.55,
                )!
                  .withValues(alpha: 0.36),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _copied
                ? heroHighlight.withValues(alpha: 0.85)
                : Colors.white.withOpacity(0.2),
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                widget.accountNumber.isEmpty
                    ? 'Chưa có số tài khoản'
                    : widget.accountNumber,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 5),
            AppMorphIcon(
              icon: _copied
                  ? CupertinoIcons.checkmark_circle_fill
                  : CupertinoIcons.doc_on_doc_fill,
              color: _copied ? heroHighlight : Colors.white70,
              size: 13,
              spring: MorphSprings.snappy,
            ),
          ],
        ),
      ),
    );
  }
}
