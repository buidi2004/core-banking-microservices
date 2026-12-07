import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/apple_hig_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';

/// Asset popup quảng bá Du lịch Việt Nam hiển thị giữa màn hình Trang chủ.
const String kHomePromoPopupAssetPath =
    'assets/images/banners/du_lich_viet_nam_popup.webp';

/// Tỉ lệ khung hình gốc (1024×571) của ảnh popup Du lịch Việt Nam.
const double kHomePromoPopupAspectRatio = 1024 / 571;

/// Hiển thị thông báo popup ở chính giữa màn hình Trang chủ kèm nút đóng X.
Future<void> showHomePromoPopup(
  BuildContext context, {
  VoidCallback? onActionTap,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Đóng thông báo',
    barrierColor: Colors.black.withValues(alpha: 0.56),
    transitionDuration: AppMotion.durationFor(
      context,
      AppMotion.emphasizedDuration,
      reduced: AppMotion.fadeDuration,
    ),
    pageBuilder: (dialogContext, _, __) {
      return HomePromoPopup(
        onClose: () => Navigator.of(dialogContext).pop(),
        onActionTap: () {
          Navigator.of(dialogContext).pop();
          onActionTap?.call();
        },
      );
    },
    transitionBuilder: (dialogContext, animation, _, child) {
      if (AppMotion.isDisableAnimations(dialogContext)) {
        return child;
      }
      final opacity = animation.drive(CurveTween(curve: AppMotion.silkCurve));
      if (AppMotion.isReduceMotion(dialogContext)) {
        return FadeTransition(opacity: opacity, child: child);
      }
      final scale = animation.drive(
        Tween<double>(begin: 0.88, end: 1.0)
            .chain(CurveTween(curve: AppMotion.silkCurve)),
      );
      return FadeTransition(
        opacity: opacity,
        child: ScaleTransition(
          scale: scale,
          child: child,
        ),
      );
    },
  );
}

/// Widget popup thông báo giữa màn hình với ảnh PNG nền trong suốt và nút đóng X.
class HomePromoPopup extends StatelessWidget {
  const HomePromoPopup({
    super.key,
    required this.onClose,
    this.onActionTap,
  });

  final VoidCallback onClose;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxWidth = math.min(constraints.maxWidth, 420.0);
                final maxHeight = constraints.maxHeight * 0.78;
                final popupWidth = math.max(
                  120.0,
                  math.min(maxWidth, maxHeight * kHomePromoPopupAspectRatio),
                );
                final popupHeight = popupWidth / kHomePromoPopupAspectRatio;

                return SizedBox(
                  key: const Key('home_promo_popup'),
                  width: popupWidth,
                  height: popupHeight,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: 'Du lịch Việt Nam - Đặt tour ngay',
                          child: SoftPressScale(
                            pressedScale: 0.975,
                            child: GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                (onActionTap ?? onClose)();
                              },
                              child: Image.asset(
                                kHomePromoPopupAssetPath,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                gaplessPlayback: true,
                                cacheWidth: 1024,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: _PopupCloseButton(onTap: onClose),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PopupCloseButton extends StatelessWidget {
  const _PopupCloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Đóng thông báo',
      button: true,
      child: Tooltip(
        message: 'Đóng',
        child: SizedBox(
          width: AppleHigSpacing.minTouchTarget,
          height: AppleHigSpacing.minTouchTarget,
          child: SoftPressScale(
            pressedScale: 0.9,
            child: InkWell(
              key: const Key('home_promo_popup_close'),
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                onTap();
              },
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xD90F172A),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Icon(
                    CupertinoIcons.xmark,
                    color: Colors.white,
                    size: 15.5,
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
