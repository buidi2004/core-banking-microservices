import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';

/// Hiển thị modal xác thực PIN trượt từ dưới lên (chuẩn UX SmartSearchModalSheet),
/// giữ nguyên màn hình xác nhận giao dịch mờ nhẹ phía sau và đặt bàn phím số ở
/// vùng ngón cái dưới đáy sheet.
Future<void> showPinAuthBottomSheet({
  required BuildContext context,
  required ValueListenable<String> pinListenable,
  required ValueListenable<bool> isSubmittingListenable,
  required ValueChanged<String> onPinChanged,
  ValueListenable<String?>? errorListenable,
  VoidCallback? onBiometricPressed,
  VoidCallback? onForgotPin,
  String title = 'Xác Thực PIN',
  String prompt = 'Nhập mã PIN 6 số để duyệt giao dịch',
  String subtitle = 'Bảo mật 2 lớp PCI-DSS • Ký số giao dịch',
  String? summaryText,
  IconData summaryIcon = CupertinoIcons.paperplane_fill,
  String submittingTitle = 'Đang kết nối hệ thống & ký số giao dịch...',
  String submittingSubtitle = 'Vui lòng không tắt ứng dụng trong lúc xử lý',
  bool showBiometric = true,
  String? errorActionLabel,
  VoidCallback? onErrorAction,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (sheetCtx) => PinAuthBottomSheet(
      pinListenable: pinListenable,
      isSubmittingListenable: isSubmittingListenable,
      errorListenable: errorListenable,
      onPinChanged: onPinChanged,
      onBiometricPressed: onBiometricPressed,
      onForgotPin: onForgotPin,
      onClose: () => Navigator.of(sheetCtx).maybePop(),
      title: title,
      prompt: prompt,
      subtitle: subtitle,
      summaryText: summaryText,
      summaryIcon: summaryIcon,
      submittingTitle: submittingTitle,
      submittingSubtitle: submittingSubtitle,
      showBiometric: showBiometric,
      errorActionLabel: errorActionLabel,
      onErrorAction: onErrorAction,
    ),
  );
}

class PinAuthBottomSheet extends StatelessWidget {
  const PinAuthBottomSheet({
    super.key,
    required this.pinListenable,
    required this.isSubmittingListenable,
    required this.onPinChanged,
    required this.onClose,
    this.errorListenable,
    this.onBiometricPressed,
    this.onForgotPin,
    this.title = 'Xác Thực PIN',
    this.prompt = 'Nhập mã PIN 6 số để duyệt giao dịch',
    this.subtitle = 'Bảo mật 2 lớp PCI-DSS • Ký số giao dịch',
    this.summaryText,
    this.summaryIcon = CupertinoIcons.paperplane_fill,
    this.submittingTitle = 'Đang kết nối hệ thống & ký số giao dịch...',
    this.submittingSubtitle = 'Vui lòng không tắt ứng dụng trong lúc xử lý',
    this.showBiometric = true,
    this.errorActionLabel,
    this.onErrorAction,
  });

  final ValueListenable<String> pinListenable;
  final ValueListenable<bool> isSubmittingListenable;
  final ValueListenable<String?>? errorListenable;
  final ValueChanged<String> onPinChanged;
  final VoidCallback onClose;
  final VoidCallback? onBiometricPressed;
  final VoidCallback? onForgotPin;
  final String title;
  final String prompt;
  final String subtitle;
  final String? summaryText;
  final IconData summaryIcon;
  final String submittingTitle;
  final String submittingSubtitle;
  final bool showBiometric;
  final String? errorActionLabel;
  final VoidCallback? onErrorAction;

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final maxSheetHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ValueListenableBuilder<bool>(
      valueListenable: isSubmittingListenable,
      builder: (context, isSubmitting, _) {
        return PopScope(
          canPop: !isSubmitting,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxSheetHeight),
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFDF9),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, -6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Drag handle đồng bộ SmartSearchModalSheet
                    Padding(
                      padding: const EdgeInsets.only(top: 12, bottom: 6),
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD0C5B4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Header với nút đóng 44x44dp chuẩn Apple HIG
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 10, 4),
                      child: Row(
                        children: [
                          const SizedBox(width: 44),
                          Expanded(
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppTypography.titleMedium(
                                color: AppColors.textPrimaryLight,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          SizedBox(
                            width: 44,
                            height: 44,
                            child: IconButton(
                              tooltip: 'Đóng',
                              onPressed: isSubmitting ? null : onClose,
                              icon: Icon(
                                CupertinoIcons.xmark,
                                size: 18,
                                color: isSubmitting
                                    ? AppColors.textMutedLight
                                    : AppColors.textSecondaryLight,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          4,
                          12,
                          14 + bottomPadding,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (summaryText != null &&
                                summaryText!.isNotEmpty) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 9),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF6EFE6),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFE8E2D8),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        summaryIcon,
                                        size: 15,
                                        color: tokens.brandPrimaryText,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          summaryText!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodyMedium(
                                            color: AppColors.textPrimaryLight,
                                          ).copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],

                            Text(
                              isSubmitting ? submittingTitle : prompt,
                              textAlign: TextAlign.center,
                              style: AppTypography.titleSmall(
                                color: AppColors.textPrimaryLight,
                              ).copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isSubmitting ? submittingSubtitle : subtitle,
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySmall(
                                color: AppColors.textSecondaryLight,
                              ),
                            ),

                            if (errorListenable != null)
                              ValueListenableBuilder<String?>(
                                valueListenable: errorListenable!,
                                builder: (context, errorMsg, _) {
                                  if (errorMsg == null || errorMsg.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        12, 10, 12, 0),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 9),
                                      decoration: BoxDecoration(
                                        color: AppColors.errorBg,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                            color: AppColors.errorBorder),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            CupertinoIcons
                                                .exclamationmark_circle_fill,
                                            color: AppColors.errorText,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              errorMsg,
                                              style: const TextStyle(
                                                color: AppColors.errorText,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          if (errorActionLabel != null &&
                                              onErrorAction != null)
                                            TextButton(
                                              onPressed: onErrorAction,
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.errorText,
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8),
                                                minimumSize: const Size(0, 34),
                                              ),
                                              child: Text(
                                                errorActionLabel!,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),

                            const SizedBox(height: 16),

                            if (isSubmitting)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 44),
                                child: CupertinoActivityIndicator(radius: 15),
                              )
                            else ...[
                              RepaintBoundary(
                                child: ValueListenableBuilder<String>(
                                  valueListenable: pinListenable,
                                  builder: (context, pin, _) =>
                                      PinDotsIndicator(
                                    length: pin.length,
                                    maxDigits: 6,
                                  ),
                                ),
                              ),
                              if (onForgotPin != null) ...[
                                const SizedBox(height: 8),
                                TextButton.icon(
                                  onPressed: onForgotPin,
                                  icon: Icon(
                                    CupertinoIcons.lock_fill,
                                    size: 14,
                                    color: tokens.brandPrimaryText,
                                  ),
                                  label: Text(
                                    'Quên mã PIN giao dịch? Cấp lại mã PIN',
                                    style: TextStyle(
                                      color: tokens.brandPrimaryText,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ] else
                                const SizedBox(height: 14),
                              ValueListenableBuilder<String>(
                                valueListenable: pinListenable,
                                builder: (context, pin, _) => CustomPinNumpad(
                                  pin: pin,
                                  maxDigits: 6,
                                  showDots: false,
                                  showBiometric: showBiometric,
                                  onPinChanged: onPinChanged,
                                  onBiometricPressed: onBiometricPressed,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
