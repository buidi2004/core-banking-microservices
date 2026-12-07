import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/sen_theme_tokens.dart';

/// Icon Quét mã QR trên Bottom Bar có 4 góc bo tròn và thanh quét ngang
/// di chuyển lên xuống mượt mà theo chu kỳ.
///
/// Tối ưu hiệu năng:
/// - Dùng [CustomPainter] lắng nghe trực tiếp `repaint: _controller`, không
///   gọi `setState` hay rebuild widget tree mỗi frame.
/// - Bọc [RepaintBoundary] đúng kích thước icon để cô lập vùng vẽ.
/// - Mặc định chỉ quét 1 nhịp khi xuất hiện và khi người dùng chạm (`repeat = false`)
///   để tránh ép lớp kính Liquid Glass của Bottom Bar phải repaint mỗi frame lúc đứng yên.
/// - Tự động dừng và đưa thanh quét về giữa khi tắt `TickerMode`, bật
///   Reduce Motion hoặc app xuống nền.
class AnimatedScanQrIcon extends StatefulWidget {
  const AnimatedScanQrIcon({
    super.key,
    this.size = 30.0,
    this.color,
    this.strokeWidth,
    this.animate = true,
    this.repeat = false,
  });

  final double size;
  final Color? color;
  final double? strokeWidth;
  final bool animate;
  final bool repeat;

  @override
  State<AnimatedScanQrIcon> createState() => _AnimatedScanQrIconState();
}

class _AnimatedScanQrIconState extends State<AnimatedScanQrIcon>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.ambientDuration,
    value: 0.5,
  );

  bool _lifecycleResumed = true;
  bool _hasPlayedInitialSweep = false;
  bool _returningToCenter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> _playSingleSweep() async {
    if (!mounted) return;
    _returningToCenter = false;
    try {
      await _controller.forward(from: 0.0);
      if (!mounted || widget.repeat) return;
      _returningToCenter = true;
      await _controller.animateTo(
        0.5,
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutCubic,
      );
    } catch (_) {
      // Controller bị dừng hoặc widget unmount giữa chừng.
    } finally {
      _returningToCenter = false;
    }
  }

  void _syncAnimation() {
    final shouldAnimate = widget.animate &&
        _lifecycleResumed &&
        AppMotion.shouldAnimateAmbient(context);
    if (!shouldAnimate) {
      if (_controller.isAnimating) {
        _controller.stop();
      }
      _controller.value = 0.5;
      return;
    }

    if (widget.repeat) {
      if (!_controller.isAnimating || _returningToCenter) {
        _returningToCenter = false;
        _controller.repeat(reverse: true);
      }
    } else if (!_hasPlayedInitialSweep) {
      _hasPlayedInitialSweep = true;
      _playSingleSweep();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AnimatedScanQrIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate ||
        oldWidget.repeat != widget.repeat) {
      _syncAnimation();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed != _lifecycleResumed) {
      _lifecycleResumed = resumed;
      _syncAnimation();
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
    final resolvedColor = widget.color ??
        IconTheme.of(context).color ??
        SenThemeTokens.of(context).brandPrimary;
    final resolvedStrokeWidth =
        widget.strokeWidth ?? (widget.size * 0.095).clamp(2.2, 3.4);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (!widget.repeat &&
            widget.animate &&
            _lifecycleResumed &&
            AppMotion.shouldAnimateAmbient(context)) {
          _playSingleSweep();
        }
      },
      child: RepaintBoundary(
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: CustomPaint(
            painter: _ScanQrIconPainter(
              progress: _controller,
              color: resolvedColor,
              strokeWidth: resolvedStrokeWidth,
            ),
          ),
        ),
      ),
    );
  }
}

class _ScanQrIconPainter extends CustomPainter {
  _ScanQrIconPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;
  final double strokeWidth;

  final Paint _cornerPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  final Paint _glowLinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  Size? _cachedSize;
  Path? _cachedCornersPath;
  double? _cachedStrokeWidth;

  Path _getCornersPath(Size size) {
    if (_cachedCornersPath != null &&
        _cachedSize == size &&
        _cachedStrokeWidth == strokeWidth) {
      return _cachedCornersPath!;
    }
    final inset = strokeWidth * 0.65;
    final left = inset;
    final top = inset;
    final right = size.width - inset;
    final bottom = size.height - inset;
    final span = right - left;
    final arm = span * 0.24;
    final r = span * 0.14;

    final path = Path()
      // Góc trên-trái
      ..moveTo(left, top + r + arm * 0.45)
      ..lineTo(left, top + r)
      ..quadraticBezierTo(left, top, left + r, top)
      ..lineTo(left + r + arm * 0.45, top)
      // Góc trên-phải
      ..moveTo(right - r - arm * 0.45, top)
      ..lineTo(right - r, top)
      ..quadraticBezierTo(right, top, right, top + r)
      ..lineTo(right, top + r + arm * 0.45)
      // Góc dưới-phải
      ..moveTo(right, bottom - r - arm * 0.45)
      ..lineTo(right, bottom - r)
      ..quadraticBezierTo(right, bottom, right - r, bottom)
      ..lineTo(right - r - arm * 0.45, bottom)
      // Góc dưới-trái
      ..moveTo(left + r + arm * 0.45, bottom)
      ..lineTo(left + r, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - r)
      ..lineTo(left, bottom - r - arm * 0.45);

    _cachedSize = size;
    _cachedStrokeWidth = strokeWidth;
    _cachedCornersPath = path;
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    _cornerPaint
      ..color = color
      ..strokeWidth = strokeWidth;

    canvas.drawPath(_getCornersPath(size), _cornerPaint);

    // Chuyển động hình sin mượt khi đảo chiều ở đỉnh và đáy khung quét
    final eased = 0.5 - 0.5 * math.cos(progress.value * math.pi);
    final minY = size.height * 0.30;
    final maxY = size.height * 0.70;
    final scanY = minY + (maxY - minY) * eased;

    final lineLeft = size.width * 0.25;
    final lineRight = size.width * 0.75;

    _glowLinePaint
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = strokeWidth * 1.9;
    canvas.drawLine(
      Offset(lineLeft, scanY),
      Offset(lineRight, scanY),
      _glowLinePaint,
    );

    _linePaint
      ..color = color
      ..strokeWidth = strokeWidth;
    canvas.drawLine(
      Offset(lineLeft, scanY),
      Offset(lineRight, scanY),
      _linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScanQrIconPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.progress != progress;
}
