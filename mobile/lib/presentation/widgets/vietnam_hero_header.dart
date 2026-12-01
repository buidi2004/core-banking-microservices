import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'user_avatar_widget.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:morphnext/morphnext.dart';
import '../../core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/hero_banner_notifier.dart';
import 'package:sen_hong_bank/core/utils/display_name_sanitizer.dart';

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

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    final cleanedName = DisplayNameSanitizer.clean(displayName);
    final totalAvailable = balance + overdraftLimit;
    final displayAmount = isHidden
        ? '••••••••'
        : _currencyFormatter
            .format(overdraftLimit > 0 ? totalAvailable : balance);
    final bannerHeight = 300.0 + topPadding;

    return ValueListenableBuilder<HeroBannerState>(
      valueListenable: HeroBannerNotifier.bannerNotifier,
      builder: (context, heroState, _) {
        final effectiveSource = bannerSource ?? heroState.source;
        final activePreset = bannerSource == null
            ? heroState.activePreset
            : HeroBannerNotifier.presets
                .cast<HeroBannerPreset?>()
                .firstWhere(
                  (p) => p?.assetPath == effectiveSource,
                  orElse: () => null,
                );
        final topColor =
            activePreset?.fallbackTopColor ?? const Color(0xFF041E3A);
        final midColor = Color.lerp(
          topColor,
          activePreset?.fallbackBottomColor ?? const Color(0xFF0E4D7A),
          0.45,
        )!;
        final bottomColor =
            activePreset?.fallbackBottomColor ?? const Color(0xFF0E4D7A);
        final predecodedBytes =
            bannerSource == null ? heroState.decodedBytes : null;

        return Container(
          height: bannerHeight,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                topColor,
                midColor,
                bottomColor,
                bottomColor.withOpacity(0.95), // 85% opacity
                bottomColor.withOpacity(0.85), // 70% opacity
                bottomColor.withOpacity(0.70), // 50% opacity
                bottomColor.withOpacity(0.50), // 30% opacity
                bottomColor.withOpacity(0.30), // 15% opacity
                bottomColor.withOpacity(0.15), // 8% opacity
                Colors.transparent, // Hoàn toàn trong suốt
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
                1.0
              ],
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 1. PHÔNG NỀN LÀM MỜ TỐI ƯU TUYỆT ĐỐI (ẢNH BANNER + LỚP PHỦ CHỮ ĐỀU FADE OUT MỊN MÀNG)
              // TỐI ƯU: Gradient hoà trộn mượt hơn với nền trắng, không bị đứt đoạn
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: bannerHeight,
                child: RepaintBoundary(
                  child: ShaderMask(
                  shaderCallback: (Rect bounds) {
                    return LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black, // 0% - 45%: Giữ nguyên độ rõ
                        Colors.black, // 45%: Vẫn giữ 100%
                        Colors.black.withOpacity(
                            0.85), // 55%: 85% opacity - chuyển tiếp mượt
                        Colors.black.withOpacity(0.70), // 65%: 70% opacity
                        Colors.black.withOpacity(0.50), // 75%: 50% opacity
                        Colors.black.withOpacity(0.30), // 85%: 30% opacity
                        Colors.black.withOpacity(0.15), // 92%: 15% opacity
                        Colors.black.withOpacity(0.08), // 96%: 8% opacity
                        Colors.transparent, // 100%: Hoàn toàn trong suốt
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
                        1.0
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
                            alignment: Alignment.topCenter,
                            cacheWidth: 1080,
                          ),
                        ),
                      ),
                      // Lớp phủ tối bảo vệ độ tương phản chữ trắng trên mọi ảnh mẫu & ảnh tải lên
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.56),
                              Colors.black.withOpacity(0.28),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.42, 0.72],
                          ),
                        ),
                      ),
                    ],
                  ),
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
                    Row(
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
                                      unreadCount > 99 ? '99+' : '$unreadCount',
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

                    const SizedBox(width: 8),
                    // Cụm Lời chào & Avatar (sát lề phải)
                    Expanded(
                      child: InkWell(
                        onTap: onProfileTap,
                        borderRadius: BorderRadius.circular(24),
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
                            const UserAvatarWidget(
                              radius: 19,
                              borderColor: AppColors.bottomBarCyan,
                              borderWidth: 1.5,
                              showBorder: true,
                            ),
                          ],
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
                          const Icon(
                            CupertinoIcons.creditcard_fill,
                            size: 18,
                            color: AppColors.bottomBarCyan,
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
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.bottomBarCyan.withOpacity(0.5),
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
                              color: AppColors.bottomBarCyan,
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

                const SizedBox(height: 10),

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
                            horizontal: 4, vertical: 2),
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

                const SizedBox(height: 6),

                // HÀNG 4: SỐ TIỀN HIỂN THỊ CHUẨN TYPOGRAPHY TÀI CHÍNH
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      displayAmount,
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
                        color: AppColors.bottomBarCyan, // Cyan highlight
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

                // HÀNG 5: CHIP HẠN MỨC THẤU CHI (tính năng 4.1)
                if (overdraftLimit > 0 && !isHidden) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.30),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: balance < 0
                            ? const Color(0xFFF59E0B).withOpacity(0.55)
                            : AppColors.bottomBarCyan.withOpacity(0.4),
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
                              : AppColors.bottomBarCyan,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          balance < 0
                              ? 'Dư nợ thấu chi ${_currencyFormatter.format(-balance)} VND — khả dụng ${_currencyFormatter.format(balance + overdraftLimit)} VND'
                              : 'Tiền ví: ${_currencyFormatter.format(balance)} VND • Thấu chi: ${_currencyFormatter.format(overdraftLimit)} VND',
                          style: AppTheme.font(
                            color: Colors.white.withOpacity(0.88),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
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
        backgroundColor: AppColors.brandNavy,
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
    return InkWell(
      onTap: _copy,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: _copied
              ? AppColors.bottomBarCyan.withOpacity(0.18)
              : Colors.black.withOpacity(0.25),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _copied
                ? AppColors.bottomBarCyan.withOpacity(0.8)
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
              color: _copied ? AppColors.bottomBarCyan : Colors.white70,
              size: 13,
              spring: MorphSprings.snappy,
            ),
          ],
        ),
      ),
    );
  }
}
