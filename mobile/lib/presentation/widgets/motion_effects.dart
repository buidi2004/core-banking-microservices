import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';

/// Hiệu ứng nhấn nhún vật lý `SpringSimulation` cho icon, nút và thẻ tương tác.
/// - Khi nhấn: thu nhẹ mượt về `pressedScale`.
/// - Khi thả: bung đàn hồi theo `SpringSimulation` thực.
/// - Tôn trọng `disableAnimations` / `reduceMotion`.
class SoftPressScale extends StatefulWidget {
  const SoftPressScale({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
    this.pressedScale = 0.964,
    this.spring = AppMotion.silkSpring,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final double pressedScale;
  final SpringDescription spring;
  final AlignmentGeometry alignment;

  @override
  State<SoftPressScale> createState() => _SoftPressScaleState();
}

class _SoftPressScaleState extends State<SoftPressScale>
    with SingleTickerProviderStateMixin {
  static const double _dragCancelDistance = 14.0;
  static final Matrix4 _identityMatrix = Matrix4.identity();

  final GlobalKey _childKey = GlobalKey();
  final ValueNotifier<double> _scaleNotifier = ValueNotifier<double>(1.0);
  AnimationController? _ctrl;
  Offset? _pointerDownPos;
  bool _isPressed = false;

  void _onControllerTick() {
    final ctrl = _ctrl;
    if (ctrl != null) {
      _scaleNotifier.value = ctrl.value;
    }
  }

  AnimationController _ensureController() {
    if (_ctrl != null) return _ctrl!;
    final controller = AnimationController.unbounded(
      vsync: this,
      value: _scaleNotifier.value,
    )..addListener(_onControllerTick);
    _ctrl = controller;
    return controller;
  }

  @override
  void didUpdateWidget(covariant SoftPressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      _isPressed = false;
      _pointerDownPos = null;
      _ctrl?.stop();
      _ctrl?.value = 1.0;
      _scaleNotifier.value = 1.0;
    }
  }

  @override
  void dispose() {
    _ctrl?.removeListener(_onControllerTick);
    _ctrl?.dispose();
    _scaleNotifier.dispose();
    super.dispose();
  }

  void _animateTo(double target, {required bool useSpring}) {
    if (!mounted) return;
    if (AppMotion.isDisableAnimations(context)) {
      _ctrl?.stop();
      _ctrl?.value = target;
      _scaleNotifier.value = target;
      return;
    }
    final ctrl = _ensureController();
    if (useSpring && !AppMotion.isReduceMotion(context)) {
      ctrl.animateWith(
        SpringSimulation(widget.spring, ctrl.value, target, 0.0),
      );
    } else {
      ctrl.animateTo(
        target,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _releaseIfPressed() {
    if (!_isPressed) return;
    _isPressed = false;
    _pointerDownPos = null;
    _animateTo(1.0, useSpring: true);
  }

  @override
  Widget build(BuildContext context) {
    final springActive = widget.enabled;
    final persistentChild = KeyedSubtree(key: _childKey, child: widget.child);
    final body = widget.onTap != null && springActive
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: persistentChild,
          )
        : persistentChild;

    // Giữ nguyên cấu trúc Element/GestureDetector bất biến khi chạm xuống (0 setState,
    // 0 đổi nhánh AnimatedBuilder/Transform) để InkWell/TapGestureRecognizer không bao
    // giờ bị dispose giữa chừng lúc nhấn — tránh nuốt cú chạm đầu tiên.
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: springActive
          ? (event) {
              _pointerDownPos = event.position;
              _isPressed = true;
              _animateTo(widget.pressedScale, useSpring: false);
            }
          : null,
      onPointerMove: springActive
          ? (event) {
              if (_isPressed &&
                  _pointerDownPos != null &&
                  (event.position - _pointerDownPos!).distance >
                      _dragCancelDistance) {
                _releaseIfPressed();
              }
            }
          : null,
      onPointerUp: springActive ? (_) => _releaseIfPressed() : null,
      onPointerCancel: springActive ? (_) => _releaseIfPressed() : null,
      child: ValueListenableBuilder<double>(
        valueListenable: _scaleNotifier,
        child: body,
        builder: (context, rawScale, child) {
          final scale = rawScale.clamp(0.85, 1.08);
          final isIdentity = (scale - 1.0).abs() < 0.0005;
          return Transform(
            alignment: widget.alignment,
            transform: isIdentity
                ? _identityMatrix
                : Matrix4.diagonal3Values(scale, scale, 1.0),
            child: child,
          );
        },
      ),
    );
  }
}

/// Khung hé lộ kết quả mềm mại dùng `AppMotion` M3 tokens và có fallback cho Reduce Motion.
class SoftRevealPanel extends StatelessWidget {
  const SoftRevealPanel({
    super.key,
    required this.visible,
    required this.child,
    this.contentKey,
  });

  final bool visible;
  final Widget child;
  final Key? contentKey;

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.isReduceMotion(context);
    final sizeDur = AppMotion.durationFor(
      context,
      AppMotion.emphasizedDuration,
      reduced: AppMotion.fadeDuration,
    );
    final switchDur = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return AnimatedSize(
      duration: sizeDur,
      curve: AppMotion.enterCurve,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: switchDur,
        switchInCurve: AppMotion.enterCurve,
        switchOutCurve: AppMotion.exitCurve,
        transitionBuilder: (widget, anim) {
          if (reduce) {
            return FadeTransition(opacity: anim, child: widget);
          }
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.08),
            end: Offset.zero,
          ).animate(anim);
          final scale = Tween<double>(begin: 0.96, end: 1.0).animate(anim);
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: slide,
              child: ScaleTransition(scale: scale, child: widget),
            ),
          );
        },
        child: visible
            ? KeyedSubtree(
                key: contentKey ?? const ValueKey('visible'),
                child: child,
              )
            : const SizedBox.shrink(key: ValueKey('hidden')),
      ),
    );
  }
}

/// Hiệu ứng trượt lên và hiện mờ mượt mà cho thẻ xuất hiện theo thứ tự:
/// - Dùng `FadeTransition` (layer opacity ở compositor) thay cho `Opacity` (`saveLayer`).
/// - Tái sử dụng `AnimationController` + `CurvedAnimation` một lần rồi gỡ wrapper
///   khi hoàn tất để không tốn chi phí layer lúc cuộn trang.
class SoftStaggerEntrance extends StatefulWidget {
  const SoftStaggerEntrance({
    super.key,
    required this.index,
    required this.child,
    this.slideOffset = 14.0,
    this.startScale = 0.975,
  });

  final int index;
  final Widget child;
  final double slideOffset;
  final double startScale;

  @override
  State<SoftStaggerEntrance> createState() => _SoftStaggerEntranceState();
}

class _SoftStaggerEntranceState extends State<SoftStaggerEntrance>
    with SingleTickerProviderStateMixin {
  static final Matrix4 _identityMatrix = Matrix4.identity();

  final GlobalKey _childKey = GlobalKey();
  AnimationController? _controller;
  CurvedAnimation? _curved;
  bool _started = false;
  bool _completed = false;
  bool _reduceOnly = false;

  void _onStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted && !_completed) {
      setState(() => _completed = true);
    }
  }

  void _ensureController(Duration duration, Curve curve) {
    _controller ??= AnimationController(vsync: this, duration: duration)
      ..addStatusListener(_onStatusChanged);
    _curved ??= CurvedAnimation(parent: _controller!, curve: curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (AppMotion.isDisableAnimations(context)) {
      _completed = true;
      return;
    }

    final reduce = AppMotion.isReduceMotion(context);
    _reduceOnly = reduce;
    final clampedIndex = widget.index.clamp(0, 7);
    final startDelay = (clampedIndex * 0.055).clamp(0.0, 0.42);
    final duration = reduce
        ? AppMotion.fadeDuration
        : Duration(milliseconds: 430 + (clampedIndex * 42));
    final curve = reduce
        ? Curves.easeInOutCubic
        : Interval(startDelay, 1.0, curve: AppMotion.silkCurve);

    _ensureController(duration, curve);
    _controller!.forward();
  }

  @override
  void dispose() {
    _controller?.removeStatusListener(_onStatusChanged);
    _curved?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final persistentChild = KeyedSubtree(key: _childKey, child: widget.child);
    if (_completed || AppMotion.isDisableAnimations(context)) {
      return persistentChild;
    }
    final curved = _curved;
    if (curved == null) {
      return persistentChild;
    }

    if (_reduceOnly) {
      return FadeTransition(opacity: curved, child: persistentChild);
    }

    return FadeTransition(
      opacity: curved,
      child: AnimatedBuilder(
        animation: curved,
        child: persistentChild,
        builder: (context, builtChild) {
          final clamped = curved.value.clamp(0.0, 1.0);
          final Matrix4 transform;
          if (clamped >= 0.999) {
            transform = _identityMatrix;
          } else {
            final scale =
                widget.startScale + ((1.0 - widget.startScale) * clamped);
            transform = Matrix4.translationValues(
              0.0,
              widget.slideOffset * (1.0 - clamped),
              0.0,
            )..scaleByDouble(scale, scale, 1.0, 1.0);
          }
          return Transform(
            alignment: Alignment.center,
            transform: transform,
            child: builtChild,
          );
        },
      ),
    );
  }
}

/// Bề mặt Kính Mờ Quang Học 3 lớp (Clip -> BackdropFilter -> Tint + Edge Highlight),
/// tự chuyển về bề mặt đục an toàn khi bật High Contrast hoặc tắt trong suốt.
class SoftFrostedGlassPanel extends StatelessWidget {
  const SoftFrostedGlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 22.0,
    this.blurSigma = 14.0,
    this.tintColor = const Color(0xEBFFFFFF),
    this.opaqueFallbackColor = Colors.white,
    this.borderColor = const Color(0xCCFFFFFF),
    this.padding = const EdgeInsets.all(20),
    this.shadows,
  });

  final Widget child;
  final double borderRadius;
  final double blurSigma;
  final Color tintColor;
  final Color opaqueFallbackColor;
  final Color borderColor;
  final EdgeInsetsGeometry padding;
  final List<BoxShadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final highContrast = AppMotion.isHighContrast(context);
    final radius = BorderRadius.circular(borderRadius);

    final decorated = DecoratedBox(
      decoration: BoxDecoration(
        color: highContrast ? opaqueFallbackColor : tintColor,
        borderRadius: radius,
        border: Border.all(
          color: highContrast ? const Color(0xFF94A3B8) : borderColor,
          width: highContrast ? 1.0 : 0.8,
        ),
        boxShadow: shadows ??
            [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.035),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
      ),
      child: Padding(
        padding: padding,
        child: child,
      ),
    );

    if (highContrast || blurSigma <= 0) {
      return ClipRRect(borderRadius: radius, child: decorated);
    }

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: decorated,
        ),
      ),
    );
  }
}
