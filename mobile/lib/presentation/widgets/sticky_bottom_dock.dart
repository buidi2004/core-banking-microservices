import 'dart:ui';

import 'package:flutter/material.dart';

/// Dock đáy kính mờ với viền hairline 0.5dp phía trên, giúp nút CTA / bàn phím
/// PIN neo đáy tách bạch mượt mà, tránh hiện tượng nội dung cuộn bị cắt ngang
/// đột ngột phía trên vùng trong suốt.
class StickyBottomDock extends StatelessWidget {
  const StickyBottomDock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 12),
    this.blurSigma = 12.0,
    this.backgroundAlpha = 0.90,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double blurSigma;
  final double backgroundAlpha;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = padding.resolve(Directionality.of(context));
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return RepaintBoundary(
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: Container(
            padding: EdgeInsets.fromLTRB(
              resolvedPadding.left,
              resolvedPadding.top,
              resolvedPadding.right,
              resolvedPadding.bottom + bottomInset,
            ),
            decoration: BoxDecoration(
              color: (backgroundColor ?? Colors.white)
                  .withValues(alpha: backgroundAlpha),
              border: Border(
                top: BorderSide(
                  color: Colors.black.withValues(alpha: 0.08),
                  width: 0.5,
                ),
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
