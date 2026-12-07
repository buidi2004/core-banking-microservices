import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';

/// Hiệu ứng "tia sáng" chạy quanh viền của một widget (port từ border-beam của React).
class BorderBeam extends StatefulWidget {
  const BorderBeam({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.strokeWidth = 1.5,
    this.duration = const Duration(seconds: 3),
    this.beamLength = 0.28, // phần chu vi được phủ sáng (0..1)
    this.glowSigma = 8,
    this.glowOpacity = 0.55,
    this.colors = const [
      Color(0xFF7C5CFF),
      Color(0xFF3BB2FF),
      Color(0xFFFF6BCB),
    ],
    this.baseBorderColor = const Color(0x142C2F36),
  });

  final Widget child;
  final double borderRadius;
  final double strokeWidth;
  final Duration duration;
  final double beamLength;
  final double glowSigma;
  final double glowOpacity;
  final List<Color> colors;
  final Color baseBorderColor;

  @override
  State<BorderBeam> createState() => _BorderBeamState();
}

class _BorderBeamState extends State<BorderBeam>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  bool _ambientEnabled = true;
  bool _lifecycleResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncAnimation() {
    final shouldAnimate =
        _lifecycleResumed && AppMotion.shouldAnimateAmbient(context);
    _ambientEnabled = shouldAnimate;
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.14;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _lifecycleResumed) return;
    _lifecycleResumed = resumed;
    if (mounted) _syncAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant BorderBeam oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      if (_ambientEnabled) {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        foregroundPainter: _BeamPainter(
          animation: _controller,
          radius: widget.borderRadius,
          strokeWidth: widget.strokeWidth,
          beamLength: widget.beamLength,
          glowSigma: widget.glowSigma,
          glowOpacity: widget.glowOpacity,
          colors: widget.colors,
          baseBorderColor: widget.baseBorderColor,
          staticMode: !_ambientEnabled,
        ),
        child: widget.child,
      ),
    );
  }
}

class _BeamPainter extends CustomPainter {
  _BeamPainter({
    required this.animation,
    required this.radius,
    required this.strokeWidth,
    required this.beamLength,
    required this.glowSigma,
    required this.glowOpacity,
    required this.colors,
    required this.baseBorderColor,
    required this.staticMode,
  }) : super(repaint: staticMode ? null : animation) {
    _basePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = baseBorderColor;
    _glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * 2.4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: (glowOpacity * 0.32).clamp(0.0, 1.0));
    _beamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final n = colors.length;
    _gradientColors = <Color>[
      Colors.transparent,
      ...colors,
      Colors.transparent,
      Colors.transparent,
    ];
    _stops = <double>[
      0.0,
      for (var i = 0; i < n; i++) beamLength * (i + 1) / (n + 1),
      beamLength,
      1.0,
    ];
  }

  final Animation<double> animation;
  final double radius;
  final double strokeWidth;
  final double beamLength;
  final double glowSigma;
  final double glowOpacity;
  final List<Color> colors;
  final Color baseBorderColor;
  final bool staticMode;

  late final Paint _basePaint;
  late final Paint _glowPaint;
  late final Paint _beamPaint;
  late final List<Color> _gradientColors;
  late final List<double> _stops;

  Size? _lastSize;
  Rect? _cachedRect;
  RRect? _cachedRRect;
  Offset _cachedCenter = Offset.zero;
  final Float64List _matrixStorage = Float64List(16);

  void _updateRotationMatrix(double angle, double cx, double cy) {
    final c = math.cos(angle);
    final s = math.sin(angle);
    // Ma trận 4x4 column-major cho xoay quanh tâm (cx, cy), tái sử dụng mỗi frame.
    _matrixStorage[0] = c;
    _matrixStorage[1] = s;
    _matrixStorage[2] = 0.0;
    _matrixStorage[3] = 0.0;
    _matrixStorage[4] = -s;
    _matrixStorage[5] = c;
    _matrixStorage[6] = 0.0;
    _matrixStorage[7] = 0.0;
    _matrixStorage[8] = 0.0;
    _matrixStorage[9] = 0.0;
    _matrixStorage[10] = 1.0;
    _matrixStorage[11] = 0.0;
    _matrixStorage[12] = cx - cx * c + cy * s;
    _matrixStorage[13] = cy - cx * s - cy * c;
    _matrixStorage[14] = 0.0;
    _matrixStorage[15] = 1.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_lastSize != size) {
      _lastSize = size;
      _cachedRect = Offset.zero & size;
      _cachedCenter = _cachedRect!.center;
      _cachedRRect = RRect.fromRectAndRadius(
        _cachedRect!.deflate(strokeWidth / 2),
        Radius.circular(radius),
      );
    }
    final rrect = _cachedRRect!;

    // Viền nền mờ
    canvas.drawRRect(rrect, _basePaint);

    if (staticMode) {
      return;
    }

    // Gradient quét: tái sử dụng buffer ma trận xoay thay vì cấp phát SweepGradient mỗi frame
    _updateRotationMatrix(
      animation.value * 2 * math.pi,
      _cachedCenter.dx,
      _cachedCenter.dy,
    );
    final shader = ui.Gradient.sweep(
      _cachedCenter,
      _gradientColors,
      _stops,
      TileMode.clamp,
      0.0,
      math.pi * 2,
      _matrixStorage,
    );

    // Glow (mờ, phía sau)
    _glowPaint.shader = shader;
    canvas.drawRRect(rrect, _glowPaint);

    // Tia sáng chính
    _beamPaint.shader = shader;
    canvas.drawRRect(rrect, _beamPaint);
  }

  @override
  bool shouldRepaint(covariant _BeamPainter old) =>
      old.radius != radius ||
      old.strokeWidth != strokeWidth ||
      old.beamLength != beamLength ||
      old.glowSigma != glowSigma ||
      old.glowOpacity != glowOpacity ||
      old.colors != colors ||
      old.baseBorderColor != baseBorderColor ||
      old.staticMode != staticMode;
}
