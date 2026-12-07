import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Vẽ nền OLED đen tuyền kết hợp vầng hào quang đỏ rực tỏa từ góc dưới-phải
/// (tương đồng ảnh mẫu Đêm Đỏ Huyền Bí) bằng Flutter CustomPainter thuần:
/// - 0 KB dung lượng asset
/// - Sắc nét ở mọi độ phân giải / DPI
/// - Tách RepaintBoundary, hỗ trợ cả chế độ tĩnh (preview/hero) lẫn nhịp thở nhẹ 30fps.
class CrimsonAuraBackground extends StatelessWidget {
  const CrimsonAuraBackground({
    super.key,
    this.glowColor = const Color(0xFFFB0208),
    this.deepGlowColor = const Color(0xFF800002),
    this.showOrb = false,
    this.orbAlignment = const Alignment(0.0, -0.06),
    this.animate = false,
  });

  /// Khóa nguồn nội bộ khi chọn làm hình nền Màn Đăng nhập hoặc Hero Banner.
  static const String sourceKey = 'senbank://bg/crimson_aura';

  final Color glowColor;
  final Color deepGlowColor;
  final bool showOrb;
  final Alignment orbAlignment;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    if (!animate) {
      return RepaintBoundary(
        child: CustomPaint(
          key: const ValueKey('crimson_aura_static_canvas'),
          painter: _CrimsonAuraPainter(
            glowColor: glowColor,
            deepGlowColor: deepGlowColor,
            showOrb: showOrb,
            orbAlignment: orbAlignment,
            pulse: 0.0,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }
    return _AnimatedCrimsonAura(
      glowColor: glowColor,
      deepGlowColor: deepGlowColor,
      showOrb: showOrb,
      orbAlignment: orbAlignment,
    );
  }
}

class _AnimatedCrimsonAura extends StatefulWidget {
  const _AnimatedCrimsonAura({
    required this.glowColor,
    required this.deepGlowColor,
    required this.showOrb,
    required this.orbAlignment,
  });

  final Color glowColor;
  final Color deepGlowColor;
  final bool showOrb;
  final Alignment orbAlignment;

  @override
  State<_AnimatedCrimsonAura> createState() => _AnimatedCrimsonAuraState();
}

class _AnimatedCrimsonAuraState extends State<_AnimatedCrimsonAura>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _CrimsonAuraPainter(
              glowColor: widget.glowColor,
              deepGlowColor: widget.deepGlowColor,
              showOrb: widget.showOrb,
              orbAlignment: widget.orbAlignment,
              pulse: Curves.easeInOutSine.transform(_controller.value),
            ),
            child: const SizedBox.expand(),
          );
        },
      ),
    );
  }
}

class _CrimsonAuraPainter extends CustomPainter {
  const _CrimsonAuraPainter({
    required this.glowColor,
    required this.deepGlowColor,
    required this.showOrb,
    required this.orbAlignment,
    required this.pulse,
  });

  final Color glowColor;
  final Color deepGlowColor;
  final bool showOrb;
  final Alignment orbAlignment;
  final double pulse;

  static const Color _pitchBlack = Color(0xFF000000);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (size.isEmpty) return;

    // 1. Nền OLED đen tuyền #000000 khớp vùng tối 1/3 trên ảnh mẫu
    canvas.drawRect(rect, Paint()..color = _pitchBlack);

    final shortest = math.min(size.width, size.height);

    // 2. Ánh đỏ trầm rất nhẹ dọc mép đáy (#140000 góc dưới-trái, không ám xám)
    final bottomWashColor = Color.lerp(deepGlowColor, _pitchBlack, 0.80)!;
    final bottomWashPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _pitchBlack.withValues(alpha: 0.0),
          bottomWashColor.withValues(alpha: 0.65),
          bottomWashColor,
        ],
        stops: const [0.46, 0.76, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, bottomWashPaint);

    // 3. Vầng hào quang elip tỏa dọc theo cạnh dưới-phải đúng dãy màu ảnh mẫu:
    // #FB0208 -> #EE0106 -> #A80003 -> #5C0001 -> #2A0000 -> #140000 -> #000000
    final cx = size.width * (1.02 - 0.02 * pulse);
    final cy = size.height * (0.87 - 0.015 * pulse);
    final rx = math.max(size.width * (0.84 + 0.03 * pulse), 1.0);
    final ry = math.max(size.height * (0.70 + 0.025 * pulse), 1.0);

    final cHigh = Color.lerp(glowColor, deepGlowColor, 0.14)!;
    final cMid = Color.lerp(glowColor, deepGlowColor, 0.62)!;
    final cDeep = Color.lerp(deepGlowColor, _pitchBlack, 0.28)!;
    final cShadow = Color.lerp(deepGlowColor, _pitchBlack, 0.67)!;
    final cEdge = Color.lerp(deepGlowColor, _pitchBlack, 0.84)!;

    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor,
          cHigh,
          cMid,
          cDeep,
          cShadow,
          cEdge,
          _pitchBlack.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.16, 0.32, 0.50, 0.68, 0.84, 1.0],
      ).createShader(const Rect.fromLTRB(-1.0, -1.0, 1.0, 1.0));

    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(cx, cy);
    canvas.scale(rx, ry);
    canvas.drawCircle(Offset.zero, 1.0, auraPaint);
    canvas.restore();

    // 4. Gia cường viền sáng đỏ thuần #FB0208 sát cạnh phải-dưới (y ~ 0.75..0.95)
    final rimCenter = Offset(size.width * 1.04, size.height * 0.84);
    final rimRx = math.max(size.width * 0.28, 1.0);
    final rimRy = math.max(size.height * 0.24, 1.0);
    final edgeBoostPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor,
          cHigh.withValues(alpha: 0.70),
          _pitchBlack.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(const Rect.fromLTRB(-1.0, -1.0, 1.0, 1.0));

    canvas.save();
    canvas.clipRect(rect);
    canvas.translate(rimCenter.dx, rimCenter.dy);
    canvas.scale(rimRx, rimRy);
    canvas.drawCircle(Offset.zero, 1.0, edgeBoostPaint);
    canvas.restore();

    // 5. Vòng cầu ánh sáng đỏ tinh tế (dùng trên Login / preview / Hero)
    if (showOrb) {
      final orbCenter = Offset(
        size.width * ((orbAlignment.x + 1.0) * 0.5),
        size.height * ((orbAlignment.y + 1.0) * 0.5),
      );
      final orbRadius = (shortest * 0.16).clamp(32.0, 74.0);

      // Hào quang khuếch tán đỏ đậm quanh cầu (#170202)
      final haloPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            deepGlowColor.withValues(alpha: 0.34 + 0.08 * pulse),
            deepGlowColor.withValues(alpha: 0.10),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(
          Rect.fromCircle(center: orbCenter, radius: orbRadius * 2.3),
        );
      canvas.drawCircle(orbCenter, orbRadius * 2.3, haloPaint);

      // Lõi cầu đen tuyền ánh đỏ rất sâu
      canvas.drawCircle(
        orbCenter,
        orbRadius,
        Paint()..color = const Color(0xFF060000).withValues(alpha: 0.88),
      );

      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..shader = SweepGradient(
          transform: GradientRotation(pulse * 0.45),
          colors: [
            Color.lerp(glowColor, Colors.white, 0.48)!,
            glowColor,
            deepGlowColor.withValues(alpha: 0.90),
            Color.lerp(glowColor, Colors.white, 0.52)!,
          ],
        ).createShader(Rect.fromCircle(center: orbCenter, radius: orbRadius));
      canvas.drawCircle(orbCenter, orbRadius, rimPaint);

      // Dải sóng lụa năng lượng cong bên trong vòng cầu
      final wavePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(glowColor, Colors.white, 0.62)!,
            glowColor.withValues(alpha: 0.85),
            deepGlowColor.withValues(alpha: 0.45),
          ],
        ).createShader(Rect.fromCircle(center: orbCenter, radius: orbRadius));

      final wavePath1 = Path()
        ..moveTo(orbCenter.dx - orbRadius * 0.92, orbCenter.dy + orbRadius * 0.18)
        ..cubicTo(
          orbCenter.dx - orbRadius * 0.25,
          orbCenter.dy - orbRadius * 0.68,
          orbCenter.dx + orbRadius * 0.35,
          orbCenter.dy + orbRadius * 0.72,
          orbCenter.dx + orbRadius * 0.92,
          orbCenter.dy - orbRadius * 0.12,
        );
      final wavePath2 = Path()
        ..moveTo(orbCenter.dx - orbRadius * 0.78, orbCenter.dy + orbRadius * 0.45)
        ..cubicTo(
          orbCenter.dx - orbRadius * 0.10,
          orbCenter.dy + orbRadius * 0.10,
          orbCenter.dx + orbRadius * 0.15,
          orbCenter.dy + orbRadius * 0.62,
          orbCenter.dx + orbRadius * 0.84,
          orbCenter.dy + orbRadius * 0.24,
        );
      canvas.save();
      canvas.clipPath(
        Path()..addOval(Rect.fromCircle(center: orbCenter, radius: orbRadius)),
      );
      canvas.drawPath(wavePath1, wavePaint);
      canvas.drawPath(wavePath2, wavePaint..strokeWidth = 1.2);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _CrimsonAuraPainter oldDelegate) =>
      oldDelegate.glowColor != glowColor ||
      oldDelegate.deepGlowColor != deepGlowColor ||
      oldDelegate.showOrb != showOrb ||
      oldDelegate.orbAlignment != orbAlignment ||
      oldDelegate.pulse != pulse;
}
