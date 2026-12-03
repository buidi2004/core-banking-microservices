import 'dart:math' as math;
import 'package:flutter/material.dart';

/// ---------------------------------------------------------------------------
/// Bộ Vector Painters & Hiệu ứng Hạt Mềm Mại (Particle Burst) cho Vận Số & Phong Thủy.
/// Vẽ trực tiếp bằng Canvas/Path độ phân giải vector tuyệt đối, tối ưu 60fps.
/// ---------------------------------------------------------------------------

enum ParticleShape { coin, star, petal, diamond, orb }

class BurstParticle {
  const BurstParticle({
    required this.angle,
    required this.speed,
    required this.size,
    required this.color,
    required this.shape,
    required this.spinRate,
    required this.gravity,
    required this.swayFreq,
  });

  final double angle;
  final double speed;
  final double size;
  final Color color;
  final ParticleShape shape;
  final double spinRate;
  final double gravity;
  final double swayFreq;
}

/// Lớp phủ phát hạt lấp lánh mềm mại (ánh sáng tỏa, xu vàng, ngôi sao, cánh sen,
/// kim cương) dùng chuyển động easeOutCubic và alpha fade mượt mà.
class FortuneParticleBurst extends StatelessWidget {
  const FortuneParticleBurst({
    super.key,
    required this.progress,
    required this.particles,
    this.origin = const Offset(0.5, 0.45),
    this.haloColor = const Color(0xFFF59E0B),
  });

  final Animation<double> progress;
  final List<BurstParticle> particles;
  final Offset origin;
  final Color haloColor;

  static List<BurstParticle> generate({
    int seed = 0,
    int count = 32,
    List<Color> palette = const [
      Color(0xFFF59E0B),
      Color(0xFFFBBF24),
      Color(0xFF0066CC),
      Color(0xFF10B981),
      Color(0xFFFB7185),
    ],
  }) {
    final rng = math.Random(seed);
    return List.generate(count, (i) {
      final baseAngle = (i / count) * math.pi * 2;
      final jitter = (rng.nextDouble() - 0.5) * 0.42;
      return BurstParticle(
        angle: baseAngle + jitter,
        speed: 48 + rng.nextDouble() * 128,
        size: 4.5 + rng.nextDouble() * 6.0,
        color: palette[i % palette.length],
        shape: ParticleShape.values[i % ParticleShape.values.length],
        spinRate: (rng.nextDouble() - 0.5) * 8.5,
        gravity: 58 + rng.nextDouble() * 52,
        swayFreq: 2.0 + rng.nextDouble() * 3.0,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ParticleBurstPainter(
            progress: progress,
            particles: particles,
            origin: origin,
            haloColor: haloColor,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ParticleBurstPainter extends CustomPainter {
  _ParticleBurstPainter({
    required this.progress,
    required this.particles,
    required this.origin,
    required this.haloColor,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final List<BurstParticle> particles;
  final Offset origin;
  final Color haloColor;

  static final Paint _haloPaint = Paint();
  static final Paint _particlePaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t <= 0.0 || t >= 1.0) return;

    final moveT = Curves.easeOutCubic.transform(t);
    final cx = size.width * origin.dx;
    final cy = size.height * origin.dy;

    // Fade-in nhanh 10% đầu và fade-out êm ái 40% cuối
    final fadeIn = (t / 0.10).clamp(0.0, 1.0);
    final fadeOut = t < 0.60 ? 1.0 : (1.0 - (t - 0.60) / 0.40).clamp(0.0, 1.0);
    final alpha = fadeIn * Curves.easeInOut.transform(fadeOut);

    // Quầng sáng hào quang lan tỏa mềm tại tâm nổ
    final haloRadius = 20.0 + 115.0 * moveT;
    final haloAlpha = (0.24 * (1.0 - moveT) * fadeIn).clamp(0.0, 0.24);
    if (haloAlpha > 0.005) {
      _haloPaint.shader = RadialGradient(
        colors: [
          haloColor.withValues(alpha: haloAlpha),
          haloColor.withValues(alpha: 0.0),
        ],
      ).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: haloRadius));
      canvas.drawCircle(
        Offset(cx, cy),
        haloRadius,
        _haloPaint,
      );
    }

    final scaleFactor =
        (0.55 + 0.55 * math.sin((t * 0.85).clamp(0.0, 1.0) * math.pi))
            .clamp(0.35, 1.1);

    for (final p in particles) {
      final dist = p.speed * moveT;
      final sway = math.sin(t * math.pi * p.swayFreq) * 5.0 * moveT;
      final px = cx + math.cos(p.angle) * dist + sway;
      final py =
          cy + math.sin(p.angle) * dist + 0.55 * p.gravity * moveT * moveT;

      if (px < -28 ||
          px > size.width + 28 ||
          py < -28 ||
          py > size.height + 28) {
        continue;
      }

      final r = p.size * scaleFactor;
      _particlePaint.color = p.color.withValues(alpha: alpha * 0.90);
      canvas.save();
      canvas.translate(px, py);
      canvas.rotate(p.spinRate * moveT);

      switch (p.shape) {
        case ParticleShape.coin:
          canvas.drawCircle(Offset.zero, r * 0.55, _particlePaint);
          _particlePaint.color = Colors.white.withValues(alpha: alpha * 0.65);
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * 0.30,
              height: r * 0.30,
            ),
            _particlePaint,
          );
          break;
        case ParticleShape.star:
          _drawFourPointStar(canvas, r * 0.78, _particlePaint);
          break;
        case ParticleShape.petal:
          final oval = Rect.fromCenter(
            center: Offset.zero,
            width: r * 0.64,
            height: r * 1.18,
          );
          canvas.drawOval(oval, _particlePaint);
          break;
        case ParticleShape.diamond:
          final s = r * 0.68;
          final path = Path()
            ..moveTo(0, -s)
            ..lineTo(s * 0.72, 0)
            ..lineTo(0, s)
            ..lineTo(-s * 0.72, 0)
            ..close();
          canvas.drawPath(path, _particlePaint);
          break;
        case ParticleShape.orb:
          _particlePaint.color = p.color.withValues(alpha: alpha * 0.48);
          canvas.drawCircle(Offset.zero, r * 0.72, _particlePaint);
          _particlePaint.color = Colors.white.withValues(alpha: alpha * 0.75);
          canvas.drawCircle(
              Offset(-r * 0.16, -r * 0.16), r * 0.22, _particlePaint);
          break;
      }
      canvas.restore();
    }
  }

  void _drawFourPointStar(Canvas canvas, double r, Paint paint) {
    final inner = r * 0.34;
    final path = Path()
      ..moveTo(0, -r)
      ..lineTo(inner, -inner)
      ..lineTo(r, 0)
      ..lineTo(inner, inner)
      ..lineTo(0, r)
      ..lineTo(-inner, inner)
      ..lineTo(-r, 0)
      ..lineTo(-inner, -inner)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ParticleBurstPainter oldDelegate) =>
      oldDelegate.particles != particles ||
      oldDelegate.origin != origin ||
      oldDelegate.haloColor != haloColor;
}

/// Biểu tượng Vector Ngũ Hành (Kim, Mộc, Thủy, Hỏa, Thổ) siêu sắc nét.
class ElementEmblemPainter extends CustomPainter {
  const ElementEmblemPainter({required this.element});

  final String element;

  static final Paint _bgPaint = Paint();
  static final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  static final Paint _strokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 2;

    Color bg1;
    Color bg2;
    Color fg;
    switch (element) {
      case 'Mộc':
        bg1 = const Color(0xFFDCFCE7);
        bg2 = const Color(0xFFBBF7D0);
        fg = const Color(0xFF15803D);
        break;
      case 'Thủy':
        bg1 = const Color(0xFFE0F2FE);
        bg2 = const Color(0xFFBAE6FD);
        fg = const Color(0xFF0369A1);
        break;
      case 'Hỏa':
        bg1 = const Color(0xFFFEE2E2);
        bg2 = const Color(0xFFFECACA);
        fg = const Color(0xFFB91C1C);
        break;
      case 'Thổ':
        bg1 = const Color(0xFFFEF3C7);
        bg2 = const Color(0xFFFDE68A);
        fg = const Color(0xFF92400E);
        break;
      default: // Kim
        bg1 = const Color(0xFFF1F5F9);
        bg2 = const Color(0xFFE2E8F0);
        fg = const Color(0xFF334155);
        break;
    }

    _bgPaint.shader = RadialGradient(colors: [bg1, bg2])
        .createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, _bgPaint);
    _rimPaint.color = fg.withValues(alpha: 0.4);
    canvas.drawCircle(c, r, _rimPaint);

    _strokePaint.color = fg;

    switch (element) {
      case 'Mộc':
        final leaf = Path()
          ..moveTo(c.dx, c.dy - r * 0.55)
          ..quadraticBezierTo(
            c.dx + r * 0.55,
            c.dy - r * 0.05,
            c.dx,
            c.dy + r * 0.55,
          )
          ..quadraticBezierTo(
            c.dx - r * 0.55,
            c.dy - r * 0.05,
            c.dx,
            c.dy - r * 0.55,
          );
        canvas.drawPath(leaf, _strokePaint);
        canvas.drawLine(
          Offset(c.dx, c.dy - r * 0.3),
          Offset(c.dx, c.dy + r * 0.58),
          _strokePaint,
        );
        break;
      case 'Thủy':
        final drop = Path()
          ..moveTo(c.dx, c.dy - r * 0.55)
          ..quadraticBezierTo(
            c.dx + r * 0.52,
            c.dy + r * 0.1,
            c.dx,
            c.dy + r * 0.52,
          )
          ..quadraticBezierTo(
            c.dx - r * 0.52,
            c.dy + r * 0.1,
            c.dx,
            c.dy - r * 0.55,
          );
        canvas.drawPath(drop, _strokePaint);
        break;
      case 'Hỏa':
        final flame = Path()
          ..moveTo(c.dx, c.dy - r * 0.58)
          ..quadraticBezierTo(c.dx + r * 0.52, c.dy, c.dx, c.dy + r * 0.52)
          ..quadraticBezierTo(c.dx - r * 0.52, c.dy, c.dx, c.dy - r * 0.58);
        canvas.drawPath(flame, _strokePaint);
        _dotPaint.color = fg.withValues(alpha: 0.75);
        canvas.drawCircle(Offset(c.dx, c.dy + r * 0.15), r * 0.16, _dotPaint);
        break;
      case 'Thổ':
        final peak = Path()
          ..moveTo(c.dx, c.dy - r * 0.48)
          ..lineTo(c.dx + r * 0.54, c.dy + r * 0.42)
          ..lineTo(c.dx - r * 0.54, c.dy + r * 0.42)
          ..close();
        canvas.drawPath(peak, _strokePaint);
        break;
      default:
        final gem = Path()
          ..moveTo(c.dx, c.dy - r * 0.5)
          ..lineTo(c.dx + r * 0.48, c.dy)
          ..lineTo(c.dx, c.dy + r * 0.5)
          ..lineTo(c.dx - r * 0.48, c.dy)
          ..close();
        canvas.drawPath(gem, _strokePaint);
        _dotPaint.color = fg;
        canvas.drawCircle(c, r * 0.12, _dotPaint);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant ElementEmblemPainter oldDelegate) =>
      oldDelegate.element != element;
}

/// Vẽ Đồng xu cổ Ngũ Đế (Sấp / Ngửa) với ánh kim quét mềm mại & lỗ vuông giữa.
class AncientCoinPainter extends CustomPainter {
  const AncientCoinPainter({
    required this.isHeads,
    this.isAnimating = false,
    this.shimmerPhase = 0.0,
  });

  final bool isHeads;
  final bool isAnimating;
  final double shimmerPhase;

  static final Paint _headsShadowPaint = Paint()
    ..color = const Color(0xFFD97706).withValues(alpha: 0.22)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
  static final Paint _tailsShadowPaint = Paint()
    ..color = const Color(0xFF475569).withValues(alpha: 0.22)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
  static final Paint _gradFillPaint = Paint();
  static final Paint _reflectPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round
    ..color = Colors.white.withValues(alpha: 0.5);
  static final Paint _rimPaint = Paint()..style = PaintingStyle.stroke;
  static final Paint _holeStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  static final Paint _glyphPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.9
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;

    canvas.drawCircle(
      center + const Offset(0, 2),
      radius,
      isHeads ? _headsShadowPaint : _tailsShadowPaint,
    );

    final outerGrad = SweepGradient(
      transform: GradientRotation(shimmerPhase * math.pi * 2),
      colors: isHeads
          ? const [
              Color(0xFFFDE68A),
              Color(0xFFF59E0B),
              Color(0xFFD97706),
              Color(0xFFFCD34D),
              Color(0xFFFDE68A),
            ]
          : const [
              Color(0xFFE2E8F0),
              Color(0xFF94A3B8),
              Color(0xFF64748B),
              Color(0xFFCBD5E1),
              Color(0xFFE2E8F0),
            ],
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    final holeHalf = radius * 0.27;
    final coinBody = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..addRect(
        Rect.fromCenter(
          center: center,
          width: holeHalf * 2,
          height: holeHalf * 2,
        ),
      );

    _gradFillPaint.shader = outerGrad;
    canvas.drawPath(coinBody, _gradFillPaint);

    // Điểm phản chiếu mềm phía trên bên trái mặt xu
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 0.82),
      -math.pi * 0.85,
      math.pi * 0.45,
      false,
      _reflectPaint,
    );

    final rimColor =
        isHeads ? const Color(0xFF92400E) : const Color(0xFF334155);
    _rimPaint
      ..color = rimColor.withValues(alpha: 0.78)
      ..strokeWidth = 1.6;
    canvas.drawCircle(center, radius - 1.5, _rimPaint);
    canvas.drawCircle(center, radius * 0.80, _rimPaint..strokeWidth = 0.8);
    _holeStrokePaint.color = rimColor.withValues(alpha: 0.88);
    canvas.drawRect(
      Rect.fromCenter(
        center: center,
        width: holeHalf * 2,
        height: holeHalf * 2,
      ),
      _holeStrokePaint,
    );

    _glyphPaint.color = rimColor;

    final offsetDist = radius * 0.56;
    if (isHeads) {
      for (final dir in const [
        Offset(0, -1),
        Offset(0, 1),
        Offset(-1, 0),
        Offset(1, 0),
      ]) {
        final p = center + dir * offsetDist;
        if (dir.dx == 0) {
          canvas.drawLine(
            p + const Offset(-4.5, 0),
            p + const Offset(4.5, 0),
            _glyphPaint,
          );
        } else {
          canvas.drawLine(
            p + const Offset(0, -4.5),
            p + const Offset(0, 4.5),
            _glyphPaint,
          );
        }
      }
    } else {
      for (final dy in const [-1.0, 1.0]) {
        final p = center + Offset(0, dy * offsetDist);
        canvas.drawLine(
          p + const Offset(-5.5, 0),
          p + const Offset(-1.5, 0),
          _glyphPaint,
        );
        canvas.drawLine(
          p + const Offset(1.5, 0),
          p + const Offset(5.5, 0),
          _glyphPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant AncientCoinPainter oldDelegate) =>
      oldDelegate.isHeads != isHeads ||
      oldDelegate.isAnimating != isAnimating ||
      oldDelegate.shimmerPhase != shimmerPhase;
}

/// Vẽ Quẻ Kinh Dịch 6 hào với độ mềm mại mọc từ tâm ra hai bên.
class IChingHexagramPainter extends CustomPainter {
  const IChingHexagramPainter({
    required this.lines,
    this.revealProgress = 1.0,
    this.activeColor = const Color(0xFFB45309),
  });

  final List<bool> lines;
  final double revealProgress;
  final Color activeColor;

  static final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final count = lines.isEmpty ? 6 : lines.length;
    final stepY = size.height / (count + 1);

    for (var i = 0; i < count; i++) {
      final threshold = i * 0.11;
      final rawLocal = ((revealProgress - threshold) / 0.45).clamp(0.0, 1.0);
      final localT = Curves.easeOutCubic.transform(rawLocal);
      if (localT <= 0) continue;

      final y = size.height - stepY * (i + 1);
      final isYang = i < lines.length ? lines[i] : true;
      _linePaint.color = isYang
          ? activeColor.withValues(alpha: localT)
          : const Color(0xFF0052A3).withValues(alpha: localT);

      final halfSpan = (size.width * 0.42) * localT;
      final cx = size.width / 2;

      if (isYang) {
        canvas.drawLine(
          Offset(cx - halfSpan, y),
          Offset(cx + halfSpan, y),
          _linePaint,
        );
      } else {
        const gap = 5.0;
        if (halfSpan > gap + 2) {
          canvas.drawLine(
            Offset(cx - halfSpan, y),
            Offset(cx - gap, y),
            _linePaint,
          );
          canvas.drawLine(
            Offset(cx + gap, y),
            Offset(cx + halfSpan, y),
            _linePaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant IChingHexagramPainter oldDelegate) =>
      oldDelegate.lines != lines ||
      oldDelegate.revealProgress != revealProgress ||
      oldDelegate.activeColor != activeColor;
}

/// Vẽ La Bàn Bát Quái Phong Thủy với vòng bát giác & kim chỉ hướng Tài Thần xoay mượt.
class FengShuiCompassPainter extends CustomPainter {
  const FengShuiCompassPainter({
    required this.needleAngleRadians,
    this.accentColor = const Color(0xFFB45309),
  });

  final double needleAngleRadians;
  final Color accentColor;

  static final Paint _facePaint = Paint();
  static final Paint _octPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;
  static final Paint _innerCirclePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  static final Paint _tickPaint = Paint()
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF78350F).withValues(alpha: 0.55);
  static final Paint _northPaint = Paint()..color = const Color(0xFFDC2626);
  static final Paint _southPaint = Paint()..color = const Color(0xFF1E293B);
  static final Paint _centerWhitePaint = Paint()..color = Colors.white;
  static final Paint _centerBorderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) / 2 - 2;

    _facePaint.shader = const RadialGradient(
      colors: [Color(0xFFFFFBEB), Color(0xFFFDE68A)],
    ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawCircle(center, r, _facePaint);

    final octPath = Path();
    for (var i = 0; i < 8; i++) {
      final a = (i / 8) * math.pi * 2 + math.pi / 8;
      final pt = center + Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        octPath.moveTo(pt.dx, pt.dy);
      } else {
        octPath.lineTo(pt.dx, pt.dy);
      }
    }
    octPath.close();
    _octPaint.color = accentColor.withValues(alpha: 0.78);
    canvas.drawPath(octPath, _octPaint);

    _innerCirclePaint.color = accentColor.withValues(alpha: 0.4);
    canvas.drawCircle(center, r * 0.66, _innerCirclePaint);

    for (var i = 0; i < 16; i++) {
      final a = (i / 16) * math.pi * 2;
      final isMajor = i % 4 == 0;
      final inner = r * (isMajor ? 0.68 : 0.78);
      final outer = r * 0.90;
      _tickPaint.strokeWidth = isMajor ? 1.8 : 0.9;
      canvas.drawLine(
        center + Offset(math.cos(a) * inner, math.sin(a) * inner),
        center + Offset(math.cos(a) * outer, math.sin(a) * outer),
        _tickPaint,
      );
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(needleAngleRadians);

    final northPath = Path()
      ..moveTo(0, -r * 0.62)
      ..lineTo(r * 0.14, 0)
      ..lineTo(-r * 0.14, 0)
      ..close();
    canvas.drawPath(northPath, _northPaint);

    final southPath = Path()
      ..moveTo(0, r * 0.56)
      ..lineTo(r * 0.12, 0)
      ..lineTo(-r * 0.12, 0)
      ..close();
    canvas.drawPath(southPath, _southPaint);

    canvas.drawCircle(Offset.zero, r * 0.14, _centerWhitePaint);
    _centerBorderPaint.color = accentColor;
    canvas.drawCircle(Offset.zero, r * 0.14, _centerBorderPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant FengShuiCompassPainter oldDelegate) =>
      oldDelegate.needleAngleRadians != needleAngleRadians ||
      oldDelegate.accentColor != accentColor;
}

class WheelSliceData {
  const WheelSliceData({
    required this.label,
    required this.subtitle,
    required this.bgColor,
    required this.textColor,
    required this.points,
    required this.advice,
  });

  final String label;
  final String subtitle;
  final Color bgColor;
  final Color textColor;
  final int points;
  final String advice;
}

/// Vẽ Vòng Quay Tài Lộc 8 cung sắc nét, hoa văn viền vàng & đèn LED chạy mượt.
class LuckyWheelPainter extends CustomPainter {
  const LuckyWheelPainter({
    required this.slices,
    required this.rotationRadians,
    this.isSpinning = false,
    this.pulsePhase = 0.0,
  });

  final List<WheelSliceData> slices;
  final double rotationRadians;
  final bool isSpinning;
  final double pulsePhase;

  static final Paint _wheelShadowPaint = Paint()
    ..color = const Color(0xFF0F172A).withValues(alpha: 0.10)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
  static final Paint _rimGradPaint = Paint();
  static final Paint _dotPaint = Paint();
  static final Paint _sliceFillPaint = Paint();
  static final Paint _sliceStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1
    ..color = const Color(0xFFD97706).withValues(alpha: 0.38);
  static final Paint _starPaint = Paint();
  static final Paint _centerGradPaint = Paint();
  static final Paint _centerStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6
    ..color = const Color(0xFFD97706);

  // Cache TextPainter nhãn từng cung để quay 60/120fps không lặp lại layout chữ.
  static List<WheelSliceData>? _cachedSlices;
  static double _cachedRadius = -1;
  static List<TextPainter> _cachedSliceLabels = const [];

  static bool _sameSliceLabels(
      List<WheelSliceData>? a, List<WheelSliceData> b) {
    if (a == null || a.length != b.length) return false;
    if (identical(a, b)) return true;
    for (var i = 0; i < a.length; i++) {
      if (a[i].label != b[i].label || a[i].textColor != b[i].textColor) {
        return false;
      }
    }
    return true;
  }

  static List<TextPainter> _getSliceLabels(
      List<WheelSliceData> slices, double wheelRadius) {
    if (_sameSliceLabels(_cachedSlices, slices) &&
        (_cachedRadius - wheelRadius).abs() < 0.25 &&
        _cachedSliceLabels.length == slices.length) {
      return _cachedSliceLabels;
    }
    final maxWidth = wheelRadius * 0.56;
    final built = List<TextPainter>.generate(
      slices.length,
      (i) => TextPainter(
        text: TextSpan(
          text: slices[i].label,
          style: TextStyle(
            fontFamily: 'Be Vietnam Pro',
            fontSize: 10.2,
            fontWeight: FontWeight.w800,
            color: slices[i].textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: maxWidth),
      growable: false,
    );
    _cachedSlices = slices;
    _cachedRadius = wheelRadius;
    _cachedSliceLabels = built;
    return built;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2 - 4;
    final wheelRadius = outerRadius - 11;
    final sweep = (math.pi * 2) / slices.length;

    canvas.drawCircle(
      center + const Offset(0, 4),
      outerRadius,
      _wheelShadowPaint,
    );

    _rimGradPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFDE68A), Color(0xFFD97706), Color(0xFF92400E)],
    ).createShader(Rect.fromCircle(center: center, radius: outerRadius));
    canvas.drawCircle(center, outerRadius, _rimGradPaint);

    for (var i = 0; i < 16; i++) {
      final a = (i / 16) * math.pi * 2;
      final dotPos = center +
          Offset(
            math.cos(a) * (outerRadius - 5.5),
            math.sin(a) * (outerRadius - 5.5),
          );
      final wave = isSpinning
          ? (0.5 + 0.5 * math.sin(pulsePhase * math.pi * 16 - i * 0.8))
          : 0.25;
      _dotPaint.color = Color.lerp(
        const Color(0xFFFEF3C7),
        Colors.white,
        wave,
      )!;
      canvas.drawCircle(dotPos, 2.0 + 1.1 * wave, _dotPaint);
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotationRadians);

    final rect = Rect.fromCircle(center: Offset.zero, radius: wheelRadius);
    final labelPainters = _getSliceLabels(slices, wheelRadius);
    for (var i = 0; i < slices.length; i++) {
      final startAngle = -math.pi / 2 - sweep / 2 + i * sweep;
      final slice = slices[i];

      _sliceFillPaint.color = slice.bgColor;
      canvas.drawArc(rect, startAngle, sweep, true, _sliceFillPaint);
      canvas.drawArc(rect, startAngle, sweep, true, _sliceStrokePaint);

      final midAngle = startAngle + sweep / 2;
      final starPos = Offset(
        math.cos(midAngle) * (wheelRadius - 10),
        math.sin(midAngle) * (wheelRadius - 10),
      );
      _starPaint.color = slice.textColor.withValues(alpha: 0.58);
      canvas.drawCircle(starPos, 2.3, _starPaint);

      canvas.save();
      canvas.rotate(midAngle);
      final tp = labelPainters[i];
      tp.paint(canvas, Offset(wheelRadius * 0.31, -tp.height / 2));
      canvas.restore();
    }

    canvas.restore();

    _centerGradPaint.shader = const RadialGradient(
      colors: [Colors.white, Color(0xFFFFFBEB)],
    ).createShader(Rect.fromCircle(center: center, radius: 25));
    canvas.drawCircle(center, 25, _centerGradPaint);
    canvas.drawCircle(center, 25, _centerStrokePaint);
  }

  @override
  bool shouldRepaint(covariant LuckyWheelPainter oldDelegate) =>
      oldDelegate.rotationRadians != rotationRadians ||
      oldDelegate.isSpinning != isSpinning ||
      oldDelegate.pulsePhase != pulsePhase ||
      oldDelegate.slices != slices;
}

/// Kim chỉ vòng quay có độ nẩy mềm theo từng nan quạt.
class WheelPointerPainter extends CustomPainter {
  const WheelPointerPainter({this.tiltRadians = 0.0});

  final double tiltRadians;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(size.width / 2, 4);
    canvas.rotate(tiltRadians);

    final path = Path()
      ..moveTo(0, size.height - 4)
      ..lineTo(-9, 4)
      ..quadraticBezierTo(0, -2, 9, 4)
      ..close();

    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.25), 3, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
        ).createShader(Rect.fromLTWH(-9, 0, 18, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFFDE68A),
    );
    canvas.drawCircle(
      const Offset(0, 6),
      3,
      Paint()..color = const Color(0xFFFEF3C7),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WheelPointerPainter oldDelegate) =>
      oldDelegate.tiltRadians != tiltRadians;
}

/// Vẽ Viên Xúc Xắc 3D bo góc với chấm (pips) chuẩn Ngũ Hành 1–6.
class Dice3DPainter extends CustomPainter {
  const Dice3DPainter({
    required this.value,
    required this.accentColor,
    this.isPlaceholder = false,
  });

  final int value;
  final Color accentColor;
  final bool isPlaceholder;

  static final Paint _shadowPaint = Paint();
  static final Paint _bgGradPaint = Paint();
  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2;
  static final Paint _placeholderDotPaint = Paint()
    ..color = const Color(0xFF64748B);
  static final Paint _pipShadowPaint = Paint()
    ..color = Colors.black.withValues(alpha: 0.14);
  static final Paint _pipPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect =
        RRect.fromRectAndRadius(rect.deflate(2), const Radius.circular(14));

    _shadowPaint.color = accentColor.withValues(alpha: 0.16);
    canvas.drawRRect(rrect.shift(const Offset(0, 3)), _shadowPaint);

    _bgGradPaint.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFFFFF), Color(0xFFF1F5F9)],
    ).createShader(rect);
    canvas.drawRRect(rrect, _bgGradPaint);

    _borderPaint.color = isPlaceholder
        ? const Color(0xFFCBD5E1)
        : accentColor.withValues(alpha: 0.6);
    canvas.drawRRect(rrect, _borderPaint);

    if (isPlaceholder || value < 1 || value > 6) {
      canvas.drawCircle(rect.center, 4, _placeholderDotPaint);
      return;
    }

    const pipLayouts = <int, List<Offset>>{
      1: [Offset(0, 0)],
      2: [Offset(-0.52, -0.52), Offset(0.52, 0.52)],
      3: [Offset(-0.54, -0.54), Offset(0, 0), Offset(0.54, 0.54)],
      4: [
        Offset(-0.5, -0.5),
        Offset(0.5, -0.5),
        Offset(-0.5, 0.5),
        Offset(0.5, 0.5),
      ],
      5: [
        Offset(-0.52, -0.52),
        Offset(0.52, -0.52),
        Offset(0, 0),
        Offset(-0.52, 0.52),
        Offset(0.52, 0.52),
      ],
      6: [
        Offset(-0.48, -0.55),
        Offset(0.48, -0.55),
        Offset(-0.48, 0),
        Offset(0.48, 0),
        Offset(-0.48, 0.55),
        Offset(0.48, 0.55),
      ],
    };

    final pips = pipLayouts[value]!;
    final pipRadius = value == 1 ? 7.4 : 4.2;
    final span = size.width * 0.44;
    _pipPaint.color =
        (value == 1 || value == 4) ? const Color(0xFFB91C1C) : accentColor;

    for (final pt in pips) {
      final pos = rect.center + Offset(pt.dx * span, pt.dy * span);
      canvas.drawCircle(pos + const Offset(0, 0.7), pipRadius, _pipShadowPaint);
      canvas.drawCircle(pos, pipRadius, _pipPaint);
    }
  }

  @override
  bool shouldRepaint(covariant Dice3DPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isPlaceholder != isPlaceholder;
}

/// Vẽ Ống Xăm Tre truyền thống với 7 thẻ xăm nhô lên mượt mà khi lắc.
class BambooTubePainter extends CustomPainter {
  const BambooTubePainter({
    required this.stickEjectProgress,
    this.drawnNumber,
  });

  final double stickEjectProgress;
  final int? drawnNumber;

  static final Paint _stickActivePaint = Paint()
    ..color = const Color(0xFFF59E0B);
  static final Paint _stickIdlePaint = Paint()..color = const Color(0xFFFDE68A);
  static final Paint _stickStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0
    ..color = const Color(0xFF92400E);
  static final Paint _tipPaint = Paint()..color = const Color(0xFFB91C1C);
  static final Paint _mouthPaint = Paint()..color = const Color(0xFF451A03);
  static final Paint _bodyPaint = Paint();
  static final Paint _bandPaint = Paint()
    ..color = const Color(0xFFFDE68A).withValues(alpha: 0.8);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const tubeWidth = 68.0;
    final tubeTop = size.height * 0.36;
    final tubeBottom = size.height - 6;

    final stickRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4.0, -34, 8.0, 52),
      const Radius.circular(3),
    );
    final tipRect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-4.0, -34, 8.0, 9),
      const Radius.circular(2.5),
    );

    for (var i = -3; i <= 3; i++) {
      final isCenter = i == 0;
      final ejectOffset = isCenter ? stickEjectProgress * 40.0 : 0.0;
      final angle = i * 0.09;
      canvas.save();
      canvas.translate(cx + i * 6.2, tubeTop + 14 - ejectOffset);
      canvas.rotate(angle);

      canvas.drawRRect(
        stickRect,
        isCenter && stickEjectProgress > 0.1
            ? _stickActivePaint
            : _stickIdlePaint,
      );
      canvas.drawRRect(stickRect, _stickStrokePaint);
      canvas.drawRRect(tipRect, _tipPaint);
      canvas.restore();
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, tubeTop),
        width: tubeWidth,
        height: 14,
      ),
      _mouthPaint,
    );

    final bodyRect = RRect.fromRectAndCorners(
      Rect.fromLTRB(
        cx - tubeWidth / 2,
        tubeTop,
        cx + tubeWidth / 2,
        tubeBottom,
      ),
      bottomLeft: const Radius.circular(14),
      bottomRight: const Radius.circular(14),
    );
    _bodyPaint.shader = const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Color(0xFF92400E),
        Color(0xFFD97706),
        Color(0xFFF59E0B),
        Color(0xFF92400E),
      ],
    ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, _bodyPaint);

    canvas.drawRect(
      Rect.fromLTWH(cx - tubeWidth / 2 + 1, tubeTop + 10, tubeWidth - 2, 4),
      _bandPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(cx - tubeWidth / 2 + 1, tubeBottom - 16, tubeWidth - 2, 4),
      _bandPaint,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: drawnNumber != null && stickEjectProgress > 0.7
            ? '#${drawnNumber!.toString().padLeft(2, '0')}'
            : 'LỘC',
        style: const TextStyle(
          fontFamily: 'Be Vietnam Pro',
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: Color(0xFFFFFBEB),
          letterSpacing: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(cx - tp.width / 2, (tubeTop + tubeBottom) / 2 - tp.height / 2 + 2),
    );
  }

  @override
  bool shouldRepaint(covariant BambooTubePainter oldDelegate) =>
      oldDelegate.stickEjectProgress != stickEjectProgress ||
      oldDelegate.drawnNumber != drawnNumber;
}

/// Vẽ mặt lưng thẻ bài với hoa văn Sen Hồng & lưới hình học vector tinh tế.
class CardBackPatternPainter extends CustomPainter {
  const CardBackPatternPainter({
    this.primaryColor = const Color(0xFF0052A3),
    this.goldColor = const Color(0xFFF59E0B),
  });

  final Color primaryColor;
  final Color goldColor;

  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  static final Paint _petalPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  static final Paint _goldPaint = Paint();
  static final Paint _whiteDotPaint = Paint()..color = Colors.white;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset =
        RRect.fromRectAndRadius(rect.deflate(6), const Radius.circular(10));

    _borderPaint.color = goldColor.withValues(alpha: 0.7);
    canvas.drawRRect(inset, _borderPaint);

    final c = rect.center - const Offset(0, 6);
    _petalPaint.color = primaryColor.withValues(alpha: 0.35);

    for (var i = 0; i < 8; i++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate((i / 8) * math.pi * 2);
      canvas.drawOval(
        const Rect.fromLTWH(-4.5, -18, 9, 18),
        _petalPaint,
      );
      canvas.restore();
    }

    _goldPaint.color = goldColor.withValues(alpha: 0.88);
    canvas.drawCircle(c, 6, _goldPaint);
    canvas.drawCircle(c, 2.5, _whiteDotPaint);
  }

  @override
  bool shouldRepaint(covariant CardBackPatternPainter oldDelegate) =>
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.goldColor != goldColor;
}

/// Vẽ Bao Lì Xì đỏ thắm viền kim tuyến, nắp gập mềm & thẻ lộc vàng nhô lên.
class RedEnvelopePainter extends CustomPainter {
  const RedEnvelopePainter({
    required this.isOpened,
    required this.openProgress,
  });

  final bool isOpened;
  final double openProgress;

  static final Paint _bodyPaint = Paint();
  static final Paint _slipPaint = Paint()
    ..color = const Color(0xFFFEF3C7).withValues(alpha: 0.95);
  static final Paint _flapFillPaint = Paint()..color = const Color(0xFFB91C1C);
  static final Paint _flapStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5
    ..color = const Color(0xFFFDE68A);
  static final Paint _borderPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.2
    ..color = const Color(0xFFFDE68A).withValues(alpha: 0.78);
  static final Paint _sealFillPaint = Paint()..color = const Color(0xFFF59E0B);
  static final Paint _sealStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..color = const Color(0xFFFFFBEB);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    final easedOpen =
        Curves.easeOutBack.transform(openProgress.clamp(0.0, 1.0));

    _bodyPaint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isOpened
          ? const [Color(0xFF991B1B), Color(0xFF7F1D1D)]
          : const [Color(0xFFDC2626), Color(0xFF991B1B)],
    ).createShader(rect);
    canvas.drawRRect(rrect, _bodyPaint);

    // Thẻ vàng nhỏ hé mở từ khe bao khi đã bật nắp
    if (openProgress > 0.05) {
      final cardRise = 14.0 * easedOpen;
      final goldSlip = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(size.width / 2, 22 - cardRise * 0.45),
          width: size.width * 0.62,
          height: 22,
        ),
        const Radius.circular(6),
      );
      canvas.drawRRect(goldSlip, _slipPaint);
    }

    final flapDrop = size.height * (0.37 - 0.18 * easedOpen);
    final flapPath = Path()
      ..moveTo(0, 10)
      ..lineTo(size.width / 2, flapDrop)
      ..lineTo(size.width, 10)
      ..lineTo(size.width, 0)
      ..lineTo(0, 0)
      ..close();

    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawPath(flapPath, _flapFillPaint);
    canvas.drawPath(
      Path()
        ..moveTo(0, 10)
        ..lineTo(size.width / 2, flapDrop)
        ..lineTo(size.width, 10),
      _flapStrokePaint,
    );
    canvas.restore();

    canvas.drawRRect(rrect.deflate(1), _borderPaint);

    final sealCenter = Offset(size.width / 2, flapDrop + 2);
    canvas.drawCircle(sealCenter, 11, _sealFillPaint);
    canvas.drawCircle(sealCenter, 11, _sealStrokePaint);
  }

  @override
  bool shouldRepaint(covariant RedEnvelopePainter oldDelegate) =>
      oldDelegate.isOpened != isOpened ||
      oldDelegate.openProgress != openProgress;
}

/// Vẽ Cây Mai Kim Tiền Tài Lộc với tán hoa vàng, cánh hoa bay lượn mềm mại & quả lộc rơi.
class GoldenTreePainter extends CustomPainter {
  const GoldenTreePainter({
    required this.swayRadians,
    required this.dropProgress,
    required this.hasHarvested,
    this.petalDrift = 0.0,
  });

  final double swayRadians;
  final double dropProgress;
  final bool hasHarvested;
  final double petalDrift;

  static final Paint _potPaint = Paint();
  static final Paint _potRimPaint = Paint()..color = const Color(0xFFD97706);
  static final Paint _trunkPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF78350F);
  static final Paint _blossomPrimaryPaint = Paint()
    ..color = const Color(0xFFF59E0B).withValues(alpha: 0.92);
  static final Paint _blossomSecondaryPaint = Paint()
    ..color = const Color(0xFFFBBF24).withValues(alpha: 0.92);
  static final Paint _blossomCenterPaint = Paint()
    ..color = const Color(0xFFFEF3C7);
  static final Paint _petalPaint = Paint();
  static final Paint _tagPaint = Paint()..color = const Color(0xFFDC2626);
  static final Paint _tagDotPaint = Paint()..color = const Color(0xFFFDE68A);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final baseY = size.height - 10;

    final potPath = Path()
      ..moveTo(cx - 26, baseY - 22)
      ..lineTo(cx + 26, baseY - 22)
      ..lineTo(cx + 20, baseY)
      ..lineTo(cx - 20, baseY)
      ..close();
    _potPaint.shader = const LinearGradient(
      colors: [Color(0xFF0F766E), Color(0xFF115E59)],
    ).createShader(Rect.fromLTWH(cx - 26, baseY - 22, 52, 22));
    canvas.drawPath(potPath, _potPaint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 29, baseY - 26, 58, 6),
        const Radius.circular(3),
      ),
      _potRimPaint,
    );

    canvas.save();
    canvas.translate(cx, baseY - 25);
    canvas.rotate(swayRadians);

    _trunkPaint.strokeWidth = 6.5;

    final trunk = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(-8, -26, 3, -46)
      ..quadraticBezierTo(10, -64, -2, -82);
    canvas.drawPath(trunk, _trunkPaint);

    canvas.drawLine(
      const Offset(-2, -40),
      const Offset(-34, -62),
      _trunkPaint..strokeWidth = 4.0,
    );
    canvas.drawLine(
      const Offset(4, -54),
      const Offset(36, -72),
      _trunkPaint..strokeWidth = 3.8,
    );

    const blossoms = <Offset>[
      Offset(-38, -66),
      Offset(-22, -78),
      Offset(-4, -90),
      Offset(20, -84),
      Offset(40, -72),
      Offset(-16, -54),
      Offset(22, -56),
      Offset(2, -70),
    ];

    for (var i = 0; i < blossoms.length; i++) {
      final pos = blossoms[i];
      canvas.drawCircle(
        pos,
        11.5,
        i % 3 == 0 ? _blossomPrimaryPaint : _blossomSecondaryPaint,
      );
      canvas.drawCircle(pos, 4.2, _blossomCenterPaint);
    }

    // Các cánh hoa mai bay lượn dịu dàng khi rung cây
    if (petalDrift > 0.02 && petalDrift < 0.98) {
      final pAlpha = math.sin(petalDrift * math.pi).clamp(0.0, 1.0);
      _petalPaint.color =
          const Color(0xFFF59E0B).withValues(alpha: pAlpha * 0.85);
      for (var k = 0; k < 5; k++) {
        final px = -32 + k * 16 + math.sin(petalDrift * math.pi * 3 + k) * 9;
        final py = -68 + petalDrift * (56 + k * 5);
        canvas.save();
        canvas.translate(px, py);
        canvas.rotate(petalDrift * 4 + k);
        canvas.drawOval(const Rect.fromLTWH(-3, -2, 6, 4), _petalPaint);
        canvas.restore();
      }
    }

    // Bao lộc đỏ treo trên cành rơi mượt theo Curves.easeOutBounce
    final dropCurve =
        Curves.easeOutCubic.transform(dropProgress.clamp(0.0, 1.0));
    final tagOffset = Offset(28, -52 + dropCurve * 46);
    if (!hasHarvested || dropProgress < 1.0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: tagOffset, width: 12, height: 18),
          const Radius.circular(3),
        ),
        _tagPaint,
      );
      canvas.drawCircle(tagOffset + const Offset(0, -3), 2.5, _tagDotPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GoldenTreePainter oldDelegate) =>
      oldDelegate.swayRadians != swayRadians ||
      oldDelegate.dropProgress != dropProgress ||
      oldDelegate.hasHarvested != hasHarvested ||
      oldDelegate.petalDrift != petalDrift;
}
