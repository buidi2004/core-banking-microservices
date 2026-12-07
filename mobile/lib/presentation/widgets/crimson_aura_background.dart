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
    this.glowColor = const Color(0xFFEA0D1B),
    this.deepGlowColor = const Color(0xFF99000A),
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

  static const Color _pitchBlack = Color(0xFF020203);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (size.isEmpty) return;

    // 1. Nền OLED đen tuyền
    canvas.drawRect(rect, Paint()..color = _pitchBlack);

    final shortest = math.min(size.width, size.height);
    final longest = math.max(size.width, size.height);

    // 2. Vầng hào quang chính tỏa từ góc dưới-phải lên trung tâm
    final mainCenter = Offset(
      size.width * (0.94 - 0.03 * pulse),
      size.height * (0.93 - 0.02 * pulse),
    );
    final mainRadius = longest * (0.86 + 0.04 * pulse);
    final mainAuraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(glowColor, Colors.white, 0.10)!,
          glowColor.withValues(alpha: 0.92),
          deepGlowColor.withValues(alpha: 0.72),
          deepGlowColor.withValues(alpha: 0.24),
          _pitchBlack.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.20, 0.44, 0.72, 1.0],
      ).createShader(Rect.fromCircle(center: mainCenter, radius: mainRadius));
    canvas.drawRect(rect, mainAuraPaint);

    // 3. Ánh viền đỏ dọc cạnh phải lan nhẹ tạo chiều sâu sang trọng như ảnh mẫu
    final sideCenter = Offset(size.width * 1.06, size.height * 0.56);
    final sideRadius = longest * 0.64;
    final sideAuraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          glowColor.withValues(alpha: 0.52),
          deepGlowColor.withValues(alpha: 0.24),
          _pitchBlack.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: sideCenter, radius: sideRadius));
    canvas.drawRect(rect, sideAuraPaint);

    // 4. Vòng cầu ánh sáng đỏ tinh tế (dùng trên Login / preview / Hero)
    if (showOrb) {
      final orbCenter = Offset(
        size.width * ((orbAlignment.x + 1.0) * 0.5),
        size.height * ((orbAlignment.y + 1.0) * 0.5),
      );
      final orbRadius = (shortest * 0.16).clamp(32.0, 74.0);

      // Hào quang khuếch tán quanh cầu
      final haloPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: 0.30 + 0.08 * pulse),
            deepGlowColor.withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(
          Rect.fromCircle(center: orbCenter, radius: orbRadius * 2.4),
        );
      canvas.drawCircle(orbCenter, orbRadius * 2.4, haloPaint);

      // Quả cầu tối sâu với viền phát sáng đỏ kép
      canvas.drawCircle(
        orbCenter,
        orbRadius,
        Paint()..color = const Color(0xFF0A0304).withValues(alpha: 0.72),
      );

      final rimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..shader = SweepGradient(
          transform: GradientRotation(pulse * 0.45),
          colors: [
            Color.lerp(glowColor, Colors.white, 0.55)!,
            glowColor.withValues(alpha: 0.28),
            deepGlowColor.withValues(alpha: 0.85),
            Color.lerp(glowColor, Colors.white, 0.60)!,
          ],
        ).createShader(Rect.fromCircle(center: orbCenter, radius: orbRadius));
      canvas.drawCircle(orbCenter, orbRadius, rimPaint);

      // Dải sóng năng lượng cong bên trong vòng cầu
      final wavePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(glowColor, Colors.white, 0.65)!,
            glowColor.withValues(alpha: 0.75),
            deepGlowColor.withValues(alpha: 0.40),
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
