import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Trạng thái trực quan của vòng quét khuôn mặt kiểu iPhone Face ID.
enum FaceIdRingVisualState {
  /// Chưa phát hiện khuôn mặt hoặc đang chờ căn khung.
  searching,

  /// Đã thấy mặt nhưng lệch tâm, nghiêng đầu, quá xa/gần hoặc bị che khuất.
  reposition,

  /// Khuôn mặt đã nằm gọn trong vòng tròn và đang thực hiện thử thách liveness.
  aligned,

  /// Đã hoàn tất các thử thách liveness / đang thu nhận hoặc đã xác thực xong.
  completed,
}

/// CustomPainter vẽ:
/// 1. Mặt nạ đen thuần OLED đục lỗ hình tròn chuẩn Face ID (`PathFillType.evenOdd`).
/// 2. Hiệu ứng viền sáng quét vòng quanh mép tròn camera (`SweepGradient` + ambient halo).
/// 3. Vòng 76 vạch chia độ phóng xạ (radial ticks) chuyển màu xanh ngọc bích khi hoàn tất từng bước.
/// 4. Sóng xung lan tỏa nhẹ khi vừa vượt qua một thử thách liveness.
class FaceIdCircleRingPainter extends CustomPainter {
  static const Color faceIdGreen = Color(0xFF30D158);
  static const Color faceIdGreenBright = Color(0xFF5CEB7F);
  static const Color faceIdCyan = Color(0xFF38BDF8);
  static const Color faceIdAmber = Color(0xFFF59E0B);
  static const Color faceIdAmberBright = Color(0xFFFBBF24);

  final Offset center;
  final double radius;
  final double progress;
  final double sweepPhase;
  final double pulsePhase;
  final double rippleProgress;
  final FaceIdRingVisualState state;
  final Color overlayColor;
  final bool drawCutout;
  final int tickCount;
  final bool reducedMotion;
  final bool isLightOverlay;

  const FaceIdCircleRingPainter({
    required this.center,
    required this.radius,
    this.progress = 0.0,
    this.sweepPhase = 0.0,
    this.pulsePhase = 0.0,
    this.rippleProgress = 0.0,
    this.state = FaceIdRingVisualState.searching,
    this.overlayColor = const Color(0xFF000000),
    this.drawCutout = true,
    this.tickCount = 76,
    this.reducedMotion = false,
    this.isLightOverlay = false,
  });

  /// Khoảng hở + chiều dài vạch chia ngoài mép tròn để các widget cha tính bố cục không bị đè chữ.
  static double outerExtentForRadius(double radius) {
    final gap = (radius * 0.07).clamp(5.5, 10.0);
    final baseLen = (radius * 0.125).clamp(10.0, 17.0);
    return radius + gap + baseLen * 1.30;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0) return;

    final clampedProgress = progress.clamp(0.0, 1.0);
    final clampedPulse = pulsePhase.clamp(0.0, 1.0);
    final circleRect = Rect.fromCircle(center: center, radius: radius);

    // 1. Lớp phủ tối đục lỗ tròn vector sắc nét trên cả Skia & Impeller.
    if (drawCutout) {
      final bgPath = Path()
        ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
        ..addOval(circleRect)
        ..fillType = PathFillType.evenOdd;
      canvas.drawPath(bgPath, Paint()..color = overlayColor);
    }

    // 2. Vầng hào quang nền nhẹ quanh viền tròn.
    final haloColor = switch (state) {
      FaceIdRingVisualState.searching =>
        faceIdCyan.withValues(alpha: 0.07 + 0.05 * clampedPulse),
      FaceIdRingVisualState.reposition =>
        faceIdAmber.withValues(alpha: 0.11 + 0.05 * clampedPulse),
      FaceIdRingVisualState.aligned =>
        faceIdGreen.withValues(alpha: 0.14 + 0.06 * clampedPulse),
      FaceIdRingVisualState.completed => faceIdGreen.withValues(alpha: 0.22),
    };
    canvas.drawCircle(
      center,
      radius + 3.0,
      Paint()
        ..color = haloColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0,
    );

    // 3. Viền tròn sát mép camera + hiệu ứng quét sáng xoay vòng (specular border sweep).
    final baseRimColor = switch (state) {
      FaceIdRingVisualState.searching => isLightOverlay
          ? const Color(0xFF0F172A).withValues(alpha: 0.24)
          : Colors.white.withValues(alpha: 0.22),
      FaceIdRingVisualState.reposition => isLightOverlay
          ? const Color(0xFFD97706).withValues(alpha: 0.65)
          : faceIdAmber.withValues(alpha: 0.50),
      FaceIdRingVisualState.aligned => faceIdGreen.withValues(alpha: 0.55),
      FaceIdRingVisualState.completed => faceIdGreen,
    };

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = baseRimColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = state == FaceIdRingVisualState.completed ? 2.4 : 1.6,
    );

    if (state == FaceIdRingVisualState.completed) {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = faceIdGreen.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0,
      );
    } else if (!reducedMotion) {
      final sweepColors = switch (state) {
        FaceIdRingVisualState.searching => <Color>[
            Colors.transparent,
            faceIdCyan.withValues(alpha: 0.35),
            const Color(0xFF7DD3FC),
            Colors.white.withValues(alpha: 0.92),
            Colors.transparent,
          ],
        FaceIdRingVisualState.reposition => <Color>[
            Colors.transparent,
            faceIdAmber.withValues(alpha: 0.35),
            faceIdAmberBright,
            const Color(0xFFFDE68A),
            Colors.transparent,
          ],
        FaceIdRingVisualState.aligned => <Color>[
            Colors.transparent,
            faceIdGreen.withValues(alpha: 0.40),
            faceIdGreenBright,
            const Color(0xFF5EEAD4),
            Colors.transparent,
          ],
        FaceIdRingVisualState.completed => <Color>[
            faceIdGreen,
            faceIdGreenBright,
          ],
      };

      final rotation = sweepPhase * 2 * math.pi - math.pi / 2;
      final sweepShader = SweepGradient(
        center: Alignment.center,
        colors: sweepColors,
        stops: const [0.0, 0.56, 0.78, 0.91, 1.0],
        transform: GradientRotation(rotation),
      ).createShader(circleRect);

      // Quầng bloom mềm quanh tia quét viền
      final bloomColors = sweepColors
          .map((c) => c == Colors.transparent ? c : c.withValues(alpha: 0.22))
          .toList(growable: false);
      final bloomShader = SweepGradient(
        center: Alignment.center,
        colors: bloomColors,
        stops: const [0.0, 0.56, 0.78, 0.91, 1.0],
        transform: GradientRotation(rotation),
      ).createShader(circleRect);

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = bloomShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = sweepShader
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round,
      );
    }

    // 4. Sóng xung lan tỏa khi hoàn tất một thử thách.
    if (rippleProgress > 0.0 && rippleProgress < 1.0 && !reducedMotion) {
      final eased =
          Curves.easeOutCubic.transform(rippleProgress.clamp(0.0, 1.0));
      final rippleRadius = radius + 5.0 + eased * (radius * 0.28);
      final rippleAlpha = (1.0 - eased) * 0.55;
      canvas.drawCircle(
        center,
        rippleRadius,
        Paint()
          ..color = faceIdGreen.withValues(alpha: rippleAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * (1.0 - 0.5 * eased),
      );
    }

    // 5. Vòng 76 vạch chia phóng xạ kiểu iPhone Face ID.
    if (tickCount <= 0) return;

    final gap = (radius * 0.07).clamp(5.5, 10.0);
    final innerR = radius + gap;
    final baseLen = (radius * 0.125).clamp(10.0, 17.0);
    final tickWidth = (radius * 0.022).clamp(1.8, 2.8);

    final baseUnlitColor = switch (state) {
      FaceIdRingVisualState.searching => isLightOverlay
          ? const Color(0xFF0F172A).withValues(alpha: 0.18)
          : Colors.white.withValues(alpha: 0.20),
      FaceIdRingVisualState.reposition => isLightOverlay
          ? const Color(0xFFD97706).withValues(alpha: 0.34)
          : faceIdAmber.withValues(alpha: 0.28),
      FaceIdRingVisualState.aligned => isLightOverlay
          ? const Color(0xFF0F172A).withValues(alpha: 0.20)
          : Colors.white.withValues(alpha: 0.22),
      FaceIdRingVisualState.completed => faceIdGreen,
    };

    final waveTargetColor = switch (state) {
      FaceIdRingVisualState.searching => faceIdCyan,
      FaceIdRingVisualState.reposition => faceIdAmberBright,
      FaceIdRingVisualState.aligned => faceIdGreenBright,
      FaceIdRingVisualState.completed => faceIdGreenBright,
    };

    final tickPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = tickWidth;

    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = tickWidth * 2.25;

    final effectiveProgress =
        state == FaceIdRingVisualState.completed ? 1.0 : clampedProgress;

    for (var i = 0; i < tickCount; i++) {
      final norm = i / tickCount;
      final angle = -math.pi / 2 + 2 * math.pi * norm;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      final lit = ((effectiveProgress * tickCount) - i).clamp(0.0, 1.0);

      double wave = 0.0;
      if (!reducedMotion && state != FaceIdRingVisualState.completed) {
        var dist = (norm - (sweepPhase % 1.0)).abs();
        if (dist > 0.5) dist = 1.0 - dist;
        wave = math.exp(-(dist * dist) / (2 * 0.052 * 0.052));
      }

      final breath = reducedMotion
          ? 0.0
          : 0.45 * math.sin(clampedPulse * 2 * math.pi + norm * 4 * math.pi);

      final unlitWithWave =
          Color.lerp(baseUnlitColor, waveTargetColor, wave * 0.85) ??
              baseUnlitColor;
      final litColor =
          Color.lerp(faceIdGreen, faceIdGreenBright, wave * 0.55) ??
              faceIdGreen;
      final color = lit > 0.0
          ? (Color.lerp(unlitWithWave, litColor, lit) ?? litColor)
          : unlitWithWave;

      final len = baseLen +
          lit * (baseLen * 0.24) +
          wave * (baseLen * 0.18) +
          (lit > 0.0 ? 0.0 : breath);

      final p1 = Offset(center.dx + innerR * cosA, center.dy + innerR * sinA);
      final p2 = Offset(
        center.dx + (innerR + len) * cosA,
        center.dy + (innerR + len) * sinA,
      );

      final glowStrength = math.max(lit, wave * 0.85);
      if (glowStrength > 0.35) {
        glowPaint.color = color.withValues(alpha: 0.18 * glowStrength);
        canvas.drawLine(p1, p2, glowPaint);
      }

      tickPaint.color = color;
      canvas.drawLine(p1, p2, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant FaceIdCircleRingPainter oldDelegate) {
    return oldDelegate.center != center ||
        oldDelegate.radius != radius ||
        oldDelegate.progress != progress ||
        oldDelegate.sweepPhase != sweepPhase ||
        oldDelegate.pulsePhase != pulsePhase ||
        oldDelegate.rippleProgress != rippleProgress ||
        oldDelegate.state != state ||
        oldDelegate.overlayColor != overlayColor ||
        oldDelegate.drawCutout != drawCutout ||
        oldDelegate.tickCount != tickCount ||
        oldDelegate.reducedMotion != reducedMotion ||
        oldDelegate.isLightOverlay != isLightOverlay;
  }
}

/// Kiểm tra tuỳ chọn giảm chuyển động của hệ thống (Android `disableAnimations` / iOS `reduceMotion`).
bool isFaceIdReduceMotionEnabled(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return true;
  if (MediaQuery.maybeReduceMotionOf(context) ?? false) return true;
  return ui.PlatformDispatcher.instance.accessibilityFeatures.reduceMotion;
}

/// Widget bao tròn tái sử dụng hiệu ứng vòng vạch chia Face ID và viền quét sáng
/// quanh một widget con hình tròn (dùng cho màn xem trước Step 3 hoặc avatar sinh trắc học).
class FaceIdAnimatedRing extends StatefulWidget {
  final double diameter;
  final double progress;
  final FaceIdRingVisualState state;
  final Widget child;
  final bool animate;

  const FaceIdAnimatedRing({
    super.key,
    required this.diameter,
    required this.child,
    this.progress = 0.0,
    this.state = FaceIdRingVisualState.searching,
    this.animate = true,
  });

  @override
  State<FaceIdAnimatedRing> createState() => _FaceIdAnimatedRingState();
}

class _FaceIdAnimatedRingState extends State<FaceIdAnimatedRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweepController;
  bool _reduceMotion = false;
  bool _tickerActive = true;

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = isFaceIdReduceMotionEnabled(context);
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant FaceIdAnimatedRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.state != widget.state) {
      _syncAnimation();
    }
  }

  void _syncAnimation() {
    final shouldRun = widget.animate &&
        !_reduceMotion &&
        _tickerActive &&
        widget.state != FaceIdRingVisualState.completed;
    if (shouldRun) {
      if (!_sweepController.isAnimating) {
        _sweepController.repeat();
      }
    } else {
      _sweepController.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _sweepController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = widget.diameter / 2.0;
    final outerSize =
        FaceIdCircleRingPainter.outerExtentForRadius(radius) * 2.0;
    final center = Offset(outerSize / 2.0, outerSize / 2.0);

    return SizedBox(
      width: outerSize,
      height: outerSize,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: widget.diameter,
            height: widget.diameter,
            child: ClipOval(child: widget.child),
          ),
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _sweepController,
              builder: (context, _) {
                final phase = _sweepController.value;
                final pulse = 0.5 - 0.5 * math.cos(phase * 2 * math.pi);
                return CustomPaint(
                  size: Size(outerSize, outerSize),
                  painter: FaceIdCircleRingPainter(
                    center: center,
                    radius: radius,
                    progress: widget.progress,
                    sweepPhase: phase,
                    pulsePhase: pulse,
                    state: widget.state,
                    drawCutout: false,
                    reducedMotion: _reduceMotion,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
