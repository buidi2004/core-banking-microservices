import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';

/// Các phân loại mức độ cảnh báo đạt chuẩn ngân hàng số
enum AlertType { warning, error, success, info }

class _AlertStyle {
  final Color bgColor;
  final Color borderColor;
  final Color textColor;
  final IconData icon;

  const _AlertStyle({
    required this.bgColor,
    required this.borderColor,
    required this.textColor,
    required this.icon,
  });
}

_AlertStyle _resolveAlertStyle(
  AlertType type, {
  bool useShieldForWarning = false,
  SenThemeTokens? tokens,
}) {
  switch (type) {
    case AlertType.warning:
      return _AlertStyle(
        bgColor: AppColors.warningBg,
        borderColor: AppColors.warningBorder,
        textColor: AppColors.warningText,
        icon: useShieldForWarning
            ? CupertinoIcons.lock_fill
            : CupertinoIcons.exclamationmark_triangle_fill,
      );
    case AlertType.error:
      return const _AlertStyle(
        bgColor: AppColors.errorBg,
        borderColor: AppColors.errorBorder,
        textColor: AppColors.errorText,
        icon: CupertinoIcons.exclamationmark_circle_fill,
      );
    case AlertType.success:
      return const _AlertStyle(
        bgColor: AppColors.successBg,
        borderColor: AppColors.successBorder,
        textColor: AppColors.successText,
        icon: CupertinoIcons.checkmark_circle_fill,
      );
    case AlertType.info:
      return _AlertStyle(
        bgColor: tokens?.buttonSecondaryBg ?? AppColors.infoBg,
        borderColor: tokens != null
            ? tokens.buttonOutlinedBorder.withValues(alpha: 0.45)
            : AppColors.infoBorder,
        textColor: tokens?.brandPrimaryText ?? AppColors.infoText,
        icon: CupertinoIcons.info_circle_fill,
      );
  }
}

/// Nút đóng "X" nhỏ gọn đạt chuẩn vùng chạm Apple HIG
class _CompactCloseButton extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  const _CompactCloseButton({
    required this.color,
    required this.onTap,
    this.tooltip = 'Đóng',
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: tooltip,
      button: true,
      child: Tooltip(
        message: tooltip,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              child: Center(
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.09),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    CupertinoIcons.xmark,
                    color: color,
                    size: 12,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hệ thống thông báo & cảnh báo chuẩn UI/UX ngân hàng số cao cấp cho SenBank
class AppAlerts {
  /// Hiển thị Toast nổi (Floating Toast) nhỏ gọn chuẩn Apple HIG có nút X để tắt
  static void showToast(
    BuildContext context, {
    required String message,
    String? title,
    AlertType type = AlertType.warning,
    Duration duration = const Duration(seconds: 3),
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    // 1. Phản hồi xúc giác (Haptic) tương thích theo mức độ
    switch (type) {
      case AlertType.warning:
        HapticFeedback.vibrate();
        break;
      case AlertType.error:
        HapticFeedback.heavyImpact();
        break;
      case AlertType.success:
        HapticFeedback.lightImpact();
        break;
      case AlertType.info:
        HapticFeedback.selectionClick();
        break;
    }

    // 2. Phối màu chuẩn hệ thống
    final style = _resolveAlertStyle(type, tokens: SenThemeTokens.of(context));
    final messenger = ScaffoldMessenger.of(context);

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        behavior: SnackBarBehavior.floating,
        showCloseIcon: false,
        dismissDirection: DismissDirection.horizontal,
        margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        padding: EdgeInsets.zero,
        duration: duration,
        content: Container(
          padding: const EdgeInsets.fromLTRB(11, 5, 4, 5),
          decoration: BoxDecoration(
            color: style.bgColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: style.borderColor, width: 0.9),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: style.textColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(style.icon, color: style.textColor, size: 15),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null && title.isNotEmpty) ...[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: style.textColor,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 1.5),
                      ],
                      Text(
                        message,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textPrimaryLight,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(width: 6),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      messenger.hideCurrentSnackBar();
                      onAction();
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: style.textColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        actionLabel,
                        style: TextStyle(
                          color: style.textColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              _CompactCloseButton(
                color: style.textColor,
                tooltip: 'Đóng thông báo',
                onTap: messenger.hideCurrentSnackBar,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Cảnh báo chú ý (Warning Toast)
  static void showWarning(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showToast(
      context,
      message: message,
      title: title ?? 'Lưu ý',
      type: AlertType.warning,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Báo lỗi giao dịch (Error Toast)
  static void showError(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showToast(
      context,
      message: message,
      title: title ?? 'Đã xảy ra lỗi',
      type: AlertType.error,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Thông báo thành công (Success Toast)
  static void showSuccess(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showToast(
      context,
      message: message,
      title: title ?? 'Thành công',
      type: AlertType.success,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Thông báo thông tin (Info Toast)
  static void showInfo(
    BuildContext context,
    String message, {
    String? title,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    showToast(
      context,
      message: message,
      title: title,
      type: AlertType.info,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// Hộp thoại Cảnh Báo An Ninh / Xác Nhận Giao Dịch Chuẩn UI/UX Ngân Hàng
  static Future<bool> showSecurityConfirmDialog(
    BuildContext context, {
    required String title,
    required String message,
    String? subMessage,
    String confirmText = 'Xác nhận',
    String cancelText = 'Đóng',
    bool isDanger = false,
    IconData icon = CupertinoIcons.lock_fill,
  }) async {
    HapticFeedback.mediumImpact();
    final accentBg = isDanger ? AppColors.errorBg : AppColors.warningBg;
    final accentBorder =
        isDanger ? AppColors.errorBorder : AppColors.warningBorder;
    final accentText = isDanger ? AppColors.errorText : AppColors.warningText;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => PopScope(
        canPop: true,
        child: AlertDialog(
          backgroundColor: AppColors.surfaceLight,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          titlePadding: const EdgeInsets.fromLTRB(20, 16, 10, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: accentBorder, width: 0.8),
                ),
                child: Icon(icon, color: accentText, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    color: AppColors.textPrimaryLight,
                    height: 1.25,
                  ),
                ),
              ),
              _CompactCloseButton(
                color: AppColors.textSecondaryLight,
                tooltip: 'Đóng',
                onTap: () => Navigator.of(dialogCtx).pop(false),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondaryLight,
                  height: 1.4,
                ),
              ),
              if (subMessage != null && subMessage.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accentBorder, width: 0.8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isDanger
                            ? CupertinoIcons.exclamationmark_triangle_fill
                            : CupertinoIcons.lock_circle_fill,
                        color: accentText,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          subMessage,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: accentText,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          actions: [
            Row(
              children: [
                if (cancelText.isNotEmpty)
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        side: const BorderSide(color: AppColors.borderLight),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        cancelText,
                        style: const TextStyle(
                            color: AppColors.textSecondaryLight,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5),
                      ),
                    ),
                  ),
                if (cancelText.isNotEmpty) const SizedBox(width: 10),
                Expanded(
                  child: Builder(builder: (btnCtx) {
                    final tokens = SenThemeTokens.of(btnCtx);
                    return ElevatedButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDanger
                            ? AppColors.error
                            : tokens.resolvedElevatedBg,
                        foregroundColor: isDanger
                            ? Colors.white
                            : tokens.resolvedElevatedFg,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        confirmText,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }
}

/// Banner Cảnh Báo Trực Quan nhỏ gọn trong các biểu mẫu nhập liệu, hỗ trợ dấu X để tắt
class InlineWarningBanner extends StatefulWidget {
  final String message;
  final String? title;
  final AlertType type;
  final VoidCallback? onClose;
  final bool dismissible;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry margin;

  const InlineWarningBanner({
    super.key,
    required this.message,
    this.title,
    this.type = AlertType.warning,
    this.onClose,
    this.dismissible = true,
    this.actionLabel,
    this.onAction,
    this.margin = const EdgeInsets.only(bottom: 12),
  });

  @override
  State<InlineWarningBanner> createState() => _InlineWarningBannerState();
}

class _InlineWarningBannerState extends State<InlineWarningBanner> {
  bool _dismissed = false;

  @override
  void didUpdateWidget(covariant InlineWarningBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.message != widget.message ||
        oldWidget.title != widget.title ||
        oldWidget.type != widget.type) {
      _dismissed = false;
    }
  }

  void _handleClose() {
    setState(() => _dismissed = true);
    widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) {
    final style = _resolveAlertStyle(
      widget.type,
      useShieldForWarning: true,
      tokens: SenThemeTokens.of(context),
    );
    final showClose = widget.dismissible || widget.onClose != null;

    return AnimatedSize(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _dismissed
          ? const SizedBox.shrink()
          : Padding(
              padding: widget.margin,
              child: Container(
                padding: EdgeInsets.fromLTRB(11, 7, showClose ? 4 : 11, 7),
                decoration: BoxDecoration(
                  color: style.bgColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: style.borderColor, width: 0.9),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: style.textColor.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          style.icon,
                          color: style.textColor,
                          size: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.title != null &&
                                widget.title!.isNotEmpty) ...[
                              Text(
                                widget.title!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: style.textColor,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              widget.message,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textPrimaryLight,
                                height: 1.32,
                              ),
                            ),
                            if (widget.actionLabel != null &&
                                widget.onAction != null) ...[
                              const SizedBox(height: 4),
                              Material(
                                type: MaterialType.transparency,
                                child: InkWell(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    widget.onAction!();
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 2),
                                    child: Text(
                                      widget.actionLabel!,
                                      style: TextStyle(
                                        color: style.textColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 11.5,
                                        decoration: TextDecoration.underline,
                                        decorationColor: style.textColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (showClose)
                      _CompactCloseButton(
                        color: style.textColor,
                        tooltip: 'Đóng cảnh báo',
                        onTap: _handleClose,
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
