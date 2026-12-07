import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'app_bar_seam_fade.dart';
import 'glass_back_button.dart';

/// Nút về Trang chủ chuẩn 44x44dp đặt bên phải AppBar trên cụm màn Hồ sơ.
class ProfileHomeIconButton extends StatelessWidget {
  final Color? iconColor;
  final VoidCallback? onTap;

  const ProfileHomeIconButton({
    super.key,
    this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? SenThemeTokens.of(context).pageTextPrimary;
    return IconButton(
      tooltip: 'Về trang chủ',
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Icon(LucideIcons.house, size: 21, color: color),
      onPressed: () {
        HapticFeedback.selectionClick();
        if (onTap != null) {
          onTap!();
          return;
        }
        context.go('/');
      },
    );
  }
}

/// AppBar đồng bộ theo ảnh mẫu: `<` bên trái, tiêu đề màu nhấn thương hiệu,
/// và icon Home bên phải.
class ProfileScaffoldAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final bool showHomeButton;
  final VoidCallback? onBackTap;

  const ProfileScaffoldAppBar({
    super.key,
    required this.title,
    this.actions,
    this.showHomeButton = true,
    this.onBackTap,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return AppBar(
      leading: GlassBackButton(onTap: onBackTap),
      centerTitle: false,
      titleSpacing: 4,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.titleLarge(color: tokens.brandPrimaryText).copyWith(
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
        ),
      ),
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      flexibleSpace: const AppBarSeamFade(),
      actions: [
        if (actions != null) ...actions!,
        if (showHomeButton) const ProfileHomeIconButton(),
        const SizedBox(width: 4),
      ],
    );
  }
}

/// Bề mặt card trắng ngọc trai viền mảnh chuẩn Anti-Slop (không dùng BackdropFilter
/// trong danh sách cuộn để giữ 60-120fps và tương thích audit hiệu năng).
class ProfileSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  const ProfileSurfaceCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = 20,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final resolvedBg = backgroundColor ??
        (tokens.isDark ? tokens.cardSurface : const Color(0xF7FFFFFF));
    final resolvedBorder = borderColor ??
        (tokens.isDark
            ? tokens.cardBorder
            : Colors.black.withValues(alpha: 0.065));
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: resolvedBg,
          borderRadius: BorderRadius.circular(borderRadius),
          border: Border.all(
            color: resolvedBorder,
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black
                  .withValues(alpha: tokens.isDark ? 0.24 : 0.035),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(borderRadius),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Hero Card có phần tử tròn (Avatar / Huy hiệu trạng thái) nổi tràn mép trên.
/// Dùng top margin thay vì negative Positioned để đảm bảo vùng chạm hoạt động trọn vẹn.
class ProfileHeroOverlapCard extends StatelessWidget {
  final Widget topBadge;
  final double badgeSize;
  final double overlapFactor;
  final Widget child;
  final EdgeInsetsGeometry contentPadding;

  const ProfileHeroOverlapCard({
    super.key,
    required this.topBadge,
    this.badgeSize = 88,
    this.overlapFactor = 0.5,
    required this.child,
    this.contentPadding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
  });

  @override
  Widget build(BuildContext context) {
    final topOverlap = badgeSize * overlapFactor;
    final innerTopSpacer = badgeSize - topOverlap + 12;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(
          padding: EdgeInsets.only(top: topOverlap),
          child: ProfileSurfaceCard(
            padding: contentPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: innerTopSpacer),
                child,
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          child: topBadge,
        ),
      ],
    );
  }
}

/// Huy hiệu tròn đồng nhất dùng cho phần nổi trên Hero Card của các màn con
/// (Mức định danh, Chữ ký số, Giấy tờ tùy thân).
class ProfileHeroEmblemBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? accentColor;
  final Widget? trailingBadge;

  const ProfileHeroEmblemBadge({
    super.key,
    required this.icon,
    this.size = 86,
    this.accentColor,
    this.trailingBadge,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final accent = accentColor ?? tokens.brandPrimary;

    return SizedBox(
      width: size + 8,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
              border: Border.all(
                color:
                    tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
                width: 3.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: tokens.isDark ? 0.28 : 0.16),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: tokens.isDark
                      ? [
                          Color.lerp(
                              tokens.cardElevatedSurface, accent, 0.22)!,
                          Color.lerp(
                              tokens.cardElevatedSurface, accent, 0.42)!,
                        ]
                      : [
                          Color.lerp(Colors.white, accent, 0.14)!,
                          Color.lerp(Colors.white, accent, 0.28)!,
                        ],
                ),
              ),
              child: Icon(
                icon,
                size: size * 0.42,
                color: tokens.brandPrimaryText,
              ),
            ),
          ),
          if (trailingBadge != null)
            Positioned(
              right: 2,
              bottom: 0,
              child: trailingBadge!,
            ),
        ],
      ),
    );
  }
}

/// Ô trạng thái mini dùng trong hàng 2 cột bên trong Hero Card.
class ProfileStatusMiniTile extends StatelessWidget {
  final IconData icon;
  final Color? iconColor;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  const ProfileStatusMiniTile({
    super.key,
    required this.icon,
    this.iconColor,
    required this.title,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final primaryTextColor =
        tokens.isDark ? tokens.pageTextPrimary : AppColors.textPrimaryLight;
    final secondaryTextColor = tokens.isDark
        ? tokens.pageTextSecondary
        : AppColors.textSecondaryLight;
    return Material(
      color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: tokens.isDark
              ? tokens.cardBorder
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: (iconColor ?? tokens.brandPrimary)
                      .withValues(alpha: tokens.isDark ? 0.18 : 0.10),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  icon,
                  size: 17,
                  color: iconColor ?? tokens.brandPrimaryText,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: subtitle == null ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(
                        color: subtitle == null
                            ? primaryTextColor
                            : secondaryTextColor,
                      ).copyWith(
                        fontSize: subtitle == null ? 12.5 : 11,
                        fontWeight: subtitle == null
                            ? FontWeight.w600
                            : FontWeight.w500,
                        height: 1.25,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.titleSmall(
                          color: primaryTextColor,
                        ).copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Khối nổi bật nội bộ trong Hero Card (ví dụ Điểm Loyalty, Hạn mức ngày,
/// Smart OTP, Chip CCCD NFC) kèm nút pill CTA bên phải.
class ProfileHighlightActionBox extends StatelessWidget {
  final String label;
  final String value;
  final Widget? valueIcon;
  final String? linkText;
  final VoidCallback? onLinkTap;
  final String ctaLabel;
  final VoidCallback? onCtaTap;
  final Widget? bottomExtra;

  const ProfileHighlightActionBox({
    super.key,
    required this.label,
    required this.value,
    this.valueIcon,
    this.linkText,
    this.onLinkTap,
    required this.ctaLabel,
    this.onCtaTap,
    this.bottomExtra,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final primaryTextColor =
        tokens.isDark ? tokens.pageTextPrimary : AppColors.textPrimaryLight;
    final secondaryTextColor = tokens.isDark
        ? tokens.pageTextSecondary
        : AppColors.textSecondaryLight;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tokens.isDark
              ? tokens.cardBorder
              : Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySmall(
                        color: secondaryTextColor,
                      ).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            value,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.displaySmall(
                              color: primaryTextColor,
                            ).copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (valueIcon != null) ...[
                          const SizedBox(width: 8),
                          valueIcon!,
                        ],
                      ],
                    ),
                    if (linkText != null) ...[
                      const SizedBox(height: 4),
                      InkWell(
                        onTap: onLinkTap == null
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                onLinkTap!();
                              },
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  linkText!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall(
                                    color: tokens.brandPrimaryText,
                                  ).copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                LucideIcons.chevronRight,
                                size: 14,
                                color: tokens.brandPrimaryText,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(84, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    backgroundColor: tokens.resolvedElevatedBg,
                    foregroundColor: tokens.resolvedElevatedFg,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: onCtaTap == null
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          onCtaTap!();
                        },
                  child: Text(
                    ctaLabel,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (bottomExtra != null) ...[
            const SizedBox(height: 10),
            bottomExtra!,
          ],
        ],
      ),
    );
  }
}

/// Dữ liệu cho một hàng chức năng trong [ProfileActionMenuCard].
class ProfileActionMenuItem {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Color? trailingColor;
  final VoidCallback? onTap;

  const ProfileActionMenuItem({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.trailingColor,
    this.onTap,
  });
}

/// Card danh sách chức năng chuẩn viền mảnh và đường ngăn giữa các dòng.
class ProfileActionMenuCard extends StatelessWidget {
  final List<ProfileActionMenuItem> items;

  const ProfileActionMenuCard({
    super.key,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final primaryTextColor =
        tokens.isDark ? tokens.pageTextPrimary : AppColors.textPrimaryLight;
    final secondaryTextColor = tokens.isDark
        ? tokens.pageTextSecondary
        : AppColors.textSecondaryLight;
    final dividerColor =
        tokens.isDark ? tokens.subtleDivider : AppColors.dividerLight;
    return ProfileSurfaceCard(
      child: Column(
        children: items.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final isLast = index == items.length - 1;
          return Column(
            children: [
              ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                minVerticalPadding: 10,
                onTap: item.onTap == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        item.onTap!();
                      },
                leading: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tokens.brandPrimary
                        .withValues(alpha: tokens.isDark ? 0.18 : 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item.icon,
                    size: 19,
                    color: tokens.brandPrimaryText,
                  ),
                ),
                title: Text(
                  item.title,
                  style: AppTypography.bodyMedium(
                    color: primaryTextColor,
                  ).copyWith(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: item.subtitle != null
                    ? Text(
                        item.subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: secondaryTextColor,
                        ),
                      )
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.trailingText != null) ...[
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 115),
                        child: Text(
                          item.trailingText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: item.trailingColor ?? secondaryTextColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: tokens.brandPrimaryText,
                    ),
                  ],
                ),
              ),
              if (!isLast)
                Divider(
                  height: 1,
                  indent: 62,
                  endIndent: 16,
                  color: dividerColor,
                ),
            ],
          );
        }).toList(growable: false),
      ),
    );
  }
}
