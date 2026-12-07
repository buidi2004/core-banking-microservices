import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';

/// Các kiểu chuyển động vi mô (micro-motion) theo ngữ nghĩa cho icon sẵn có
/// (PNG 3D hoặc vector `Icon`) — thuần lớp compositing (`Transform` / `ShaderMask`),
/// không làm relayout cây widget.
enum ServiceIconMotion {
  bounceLift,
  tiltRight,
  flightTakeoff,
  coinSpin,
  pulsePop,
  wiggleBell,
}

/// Gắn hiệu ứng tương tác & ánh sáng (specular gleam) vào bất kỳ icon sẵn có nào
/// (`Image.asset`, `Icon`, `Svg`/`Widget`) mà không cần vẽ lại asset.
///
/// - Nhấn xuống: nén nhẹ phản hồi xúc giác; nếu kéo cuộn (> 14px) tự hủy.
/// - Nhả tay / chạm: bật lò xo & chuyển động ngữ nghĩa theo [motion].
/// - [entranceGleam]: quét tia sáng chéo 1 nhịp theo đúng silhouette icon khi xuất hiện.
/// - [ambientPulse]: nhịp thở vi mô bằng `RepeatingAnimationBuilder` (tự tạm dừng khi
///   off-screen hoặc bật Reduce Motion).
class AnimatedServiceIcon extends StatefulWidget {
  const AnimatedServiceIcon({
    super.key,
    required this.child,
    this.motion = ServiceIconMotion.bounceLift,
    this.enabled = true,
    this.entranceGleam = false,
    this.entranceGleamDelayMs = 0,
    this.ambientPulse = false,
    this.ambientPulseScale = 1.045,
  });

  final Widget child;
  final ServiceIconMotion motion;
  final bool enabled;
  final bool entranceGleam;
  final int entranceGleamDelayMs;
  final bool ambientPulse;
  final double ambientPulseScale;

  @override
  State<AnimatedServiceIcon> createState() => _AnimatedServiceIconState();
}

class _AnimatedServiceIconState extends State<AnimatedServiceIcon>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static const double _dragCancelDistance = 14.0;
  static final Tween<double> _gleamTween = Tween<double>(begin: 0.0, end: 1.0);
  static final Matrix4 _identityMatrix = Matrix4.identity();

  final GlobalKey _childKey = GlobalKey();
  final ValueNotifier<int> _motionVersion = ValueNotifier<int>(0);
  AnimationController? _pressController;
  AnimationController? _burstController;
  Animation<double>? _burstScale;

  bool _gleamFinished = false;
  bool _lifecycleResumed = true;
  Offset? _pointerDownPos;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    if (widget.ambientPulse) {
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _lifecycleResumed) return;
    _lifecycleResumed = resumed;
    if (mounted && widget.ambientPulse) {
      setState(() {});
    }
  }

  void _onMotionTick() {
    _motionVersion.value++;
  }

  void _ensureControllers() {
    if (_pressController != null) return;
    final press = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 130),
      value: 0.0,
    )..addListener(_onMotionTick);
    final burst = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      value: 0.0,
    )..addListener(_onMotionTick);
    _pressController = press;
    _burstController = burst;
    _burstScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.95, end: 1.06)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 44,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 56,
      ),
    ]).animate(burst);
  }

  @override
  void didUpdateWidget(covariant AnimatedServiceIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled) {
      _isPressed = false;
      _pointerDownPos = null;
      _pressController?.stop();
      _burstController?.stop();
      _pressController?.value = 0.0;
      _burstController?.value = 0.0;
      _motionVersion.value = 0;
    }
  }

  @override
  void dispose() {
    if (widget.ambientPulse) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _pressController?.removeListener(_onMotionTick);
    _burstController?.removeListener(_onMotionTick);
    _pressController?.dispose();
    _burstController?.dispose();
    _motionVersion.dispose();
    super.dispose();
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!widget.enabled || !mounted) return;
    _pointerDownPos = event.position;
    _isPressed = true;
    if (AppMotion.isDisableAnimations(context)) return;
    _ensureControllers();
    _pressController!.animateTo(
      1.0,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_isPressed || _pointerDownPos == null) return;
    if ((event.position - _pointerDownPos!).distance > _dragCancelDistance) {
      _cancelPress();
    }
  }

  void _cancelPress() {
    if (!_isPressed) return;
    _isPressed = false;
    _pointerDownPos = null;
    final press = _pressController;
    if (press == null) return;
    if (!mounted || AppMotion.isDisableAnimations(context)) {
      press.value = 0.0;
      return;
    }
    press.animateTo(
      0.0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPointerUp(PointerUpEvent event) {
    if (!_isPressed) return;
    _isPressed = false;
    _pointerDownPos = null;
    if (!mounted) return;
    final press = _pressController;
    final burst = _burstController;
    if (AppMotion.isDisableAnimations(context) ||
        AppMotion.isReduceMotion(context)) {
      press?.value = 0.0;
      return;
    }
    if (press != null) press.value = 0.0;
    burst?.forward(from: 0.0);
  }

  Matrix4 _buildSemanticTransform(double t, double scale) {
    final hasScale = (scale - 1.0).abs() > 0.0005;
    final hasBurst = t > 0.0 && t < 1.0;
    if (!hasScale && !hasBurst) return _identityMatrix;

    double dx = 0.0;
    double dy = 0.0;
    double angle = 0.0;
    if (hasBurst) {
      final envelope = math.sin(t * math.pi);
      switch (widget.motion) {
        case ServiceIconMotion.bounceLift:
          dy = -2.5 * envelope;
        case ServiceIconMotion.tiltRight:
          angle = 0.08 * envelope;
        case ServiceIconMotion.flightTakeoff:
          dx = 2.0 * envelope;
          dy = -2.8 * envelope;
          angle = -0.07 * envelope;
        case ServiceIconMotion.coinSpin:
          dy = -2.0 * envelope;
          angle = 0.10 * math.sin(t * 2.0 * math.pi) * (1.0 - t * 0.35);
        case ServiceIconMotion.pulsePop:
          break;
        case ServiceIconMotion.wiggleBell:
          angle = 0.09 * math.sin(t * 2.5 * math.pi) * (1.0 - t * 0.4);
      }
    }

    final m = Matrix4.translationValues(dx, dy, 0.0);
    if (angle != 0.0) {
      m.rotateZ(angle);
    }
    if (hasScale) {
      m.scaleByDouble(scale, scale, 1.0, 1.0);
    }
    return m;
  }

  Widget _wrapAmbientPulse(BuildContext context, Widget child) {
    if (!widget.ambientPulse) return child;
    final shouldRun = widget.enabled &&
        _lifecycleResumed &&
        AppMotion.shouldAnimateAmbient(context);
    return RepaintBoundary(
      child: RepeatingAnimationBuilder<double>(
        animatable: Tween<double>(begin: 1.0, end: widget.ambientPulseScale),
        duration: AppMotion.ambientDuration,
        curve: Curves.easeInOutSine,
        repeatMode: RepeatMode.reverse,
        paused: !shouldRun,
        builder: (context, scale, staticChild) {
          return Transform.scale(scale: scale, child: staticChild);
        },
        child: child,
      ),
    );
  }

  Widget _wrapEntranceGleam(BuildContext context, Widget child) {
    if (_gleamFinished ||
        !widget.entranceGleam ||
        AppMotion.isReduceMotion(context) ||
        !TickerMode.of(context)) {
      return child;
    }
    final delayMs = widget.entranceGleamDelayMs.clamp(0, 600);
    final totalDuration = Duration(milliseconds: 720 + delayMs);
    final startFraction = delayMs == 0
        ? 0.0
        : (delayMs / totalDuration.inMilliseconds).clamp(0.0, 0.7);

    return TweenAnimationBuilder<double>(
      tween: _gleamTween,
      duration: totalDuration,
      curve: Interval(startFraction, 1.0, curve: Curves.easeInOutSine),
      onEnd: () {
        if (mounted && !_gleamFinished) {
          setState(() => _gleamFinished = true);
        }
      },
      child: child,
      builder: (context, t, staticChild) {
        if (t <= 0.02 || t >= 0.98) {
          return staticChild!;
        }
        final slide = -1.35 + (2.7 * t);
        return RepaintBoundary(
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (Rect bounds) {
              return LinearGradient(
                begin: Alignment(slide - 0.65, -0.8),
                end: Alignment(slide + 0.65, 0.8),
                colors: const [
                  Color(0x00FFFFFF),
                  Color(0x3EFFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: const [0.0, 0.5, 1.0],
              ).createShader(bounds);
            },
            child: staticChild,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final baseChild = KeyedSubtree(
      key: _childKey,
      child: _wrapEntranceGleam(
        context,
        _wrapAmbientPulse(context, widget.child),
      ),
    );

    if (!widget.enabled) return baseChild;

    final alignment = widget.motion == ServiceIconMotion.wiggleBell
        ? Alignment.topCenter
        : Alignment.center;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: (_) => _cancelPress(),
      child: ValueListenableBuilder<int>(
        valueListenable: _motionVersion,
        child: baseChild,
        builder: (context, _, staticChild) {
          final press = _pressController;
          final burst = _burstController;
          final burstScale = _burstScale;
          final pressScale = press == null ? 1.0 : 1.0 - (0.06 * press.value);
          final burstActive = burst != null && burst.isAnimating;
          final scale =
              burstActive && burstScale != null ? burstScale.value : pressScale;
          final burstT = burstActive ? burst.value : 0.0;
          return Transform(
            alignment: alignment,
            transform: _buildSemanticTransform(burstT, scale),
            child: staticChild,
          );
        },
      ),
    );
  }
}
