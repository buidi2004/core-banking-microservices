import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/sen_theme_tokens.dart';

/// Nút CTA chính đồng bộ tức thì theo [SenThemeTokens] và kiểu hoàn thiện
/// (Đơn sắc / Gradient / Kính tint).
class SenPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? iconWidget;
  final bool isLoading;
  final double height;
  final double? width;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColorOverride;
  final TextStyle? textStyle;

  const SenPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.iconWidget,
    this.isLoading = false,
    this.height = 52,
    this.width = double.infinity,
    this.borderRadius = 16,
    this.padding,
    this.backgroundColorOverride,
    this.textStyle,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final isEnabled = onPressed != null && !isLoading;
    final radius = BorderRadius.circular(borderRadius);

    final BoxDecoration decoration;
    final Color foregroundColor;

    if (backgroundColorOverride != null) {
      decoration = BoxDecoration(
        color: isEnabled ? backgroundColorOverride : const Color(0xFFE2E8F0),
        borderRadius: radius,
        boxShadow: isEnabled
            ? [
                BoxShadow(
                  color: backgroundColorOverride!.withValues(alpha: 0.28),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      );
      foregroundColor = isEnabled ? Colors.white : const Color(0xFF55657A);
    } else {
      decoration = tokens.primaryButtonDecoration(
        enabled: isEnabled,
        borderRadius: radius,
      );
      foregroundColor = tokens.primaryButtonForeground(enabled: isEnabled);
    }

    final effectiveStyle = (textStyle ??
            AppTheme.font(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ))
        .copyWith(color: foregroundColor);

    return SizedBox(
      width: width,
      height: height,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        decoration: decoration,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          child: InkWell(
            onTap: isEnabled
                ? () {
                    HapticFeedback.mediumImpact();
                    onPressed!();
                  }
                : null,
            borderRadius: radius,
            splashColor: foregroundColor.withValues(alpha: 0.16),
            highlightColor: foregroundColor.withValues(alpha: 0.08),
            child: Padding(
              padding: padding ?? const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: foregroundColor,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (iconWidget != null) ...[
                            iconWidget!,
                            const SizedBox(width: 8),
                          ] else if (icon != null) ...[
                            Icon(icon, size: 19, color: foregroundColor),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: effectiveStyle,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Nút phụ (viền hoặc nền tint nhẹ) đồng bộ theo chủ đề hiện tại.
class SenSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filledTinted;
  final double height;
  final double? width;
  final double borderRadius;

  const SenSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.filledTinted = false,
    this.height = 48,
    this.width = double.infinity,
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final fg = filledTinted ? tokens.buttonSecondaryFg : tokens.buttonOutlinedFg;
    final bg = filledTinted
        ? tokens.buttonSecondaryBg
        : Colors.white.withValues(alpha: 0.85);
    final borderColor = tokens.buttonOutlinedBorder.withValues(alpha: 0.42);
    final radius = BorderRadius.circular(borderRadius);

    return SizedBox(
      width: width,
      height: height,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor, width: 1.0),
        ),
        child: InkWell(
          onTap: onPressed == null
              ? null
              : () {
                  HapticFeedback.lightImpact();
                  onPressed!();
                },
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 17, color: fg),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: fg,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Chip chọn mệnh giá / gói dịch vụ / bộ lọc đồng bộ màu chủ đề.
class SenTintedChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final IconData? icon;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const SenTintedChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.icon,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = 14,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final radius = BorderRadius.circular(borderRadius);
    final useGradient =
        isSelected && tokens.buttonFinish == AppButtonFinish.gradient;
    final useGlass =
        isSelected && tokens.buttonFinish == AppButtonFinish.tintedGlass;

    final fg = isSelected
        ? (useGlass ? tokens.brandPrimaryText : tokens.chipSelectedFg)
        : AppColors.textPrimaryLight;

    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: radius,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: padding,
          decoration: BoxDecoration(
            gradient: useGradient ? tokens.primaryGradient : null,
            color: useGradient
                ? null
                : (isSelected
                    ? (useGlass
                        ? tokens.buttonSecondaryBg
                        : tokens.chipSelectedBg)
                    : Colors.white.withValues(alpha: 0.90)),
            borderRadius: radius,
            border: Border.all(
              color: isSelected
                  ? tokens.chipSelectedBorder
                  : AppColors.borderLight,
              width: isSelected ? 1.4 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: tokens.buttonShadow.withValues(alpha: 0.22),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: AppTheme.font(
                  color: fg,
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
