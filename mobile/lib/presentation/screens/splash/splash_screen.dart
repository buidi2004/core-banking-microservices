import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_mesh_background.dart';

/// Màn hình khởi động (Splash Screen) phong cách Luminous Pearl Lotus Dewdrop (2.8 giây):
/// - Nền Ngọc Trai Sáng & Sen Hồng Aurora GPU Shader (`#F4F8FF`) đồng bộ hoàn toàn
///   nền mở app Android/iOS (triệt tiêu hoàn toàn màn hình đen lúc khởi động).
/// - Quầng sáng sương hoa sen 8 cánh (`_SoftLotusMistPainter`) dùng gradient tản
///   mềm về 0 alpha, thở nhẹ nhàng quanh giọt kính tròn trong suốt `LiquidOval`.
/// - Đóa Sen 3D + chữ thương hiệu tối giản `SEN HỒNG BANK` rồi tan sương sáng
///   êm dịu vào màn hình kế tiếp.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// Biên dịch trước `shaders/splash_aura.frag` lúc khởi động để Splash dựng
  /// shader sáng ngay từ frame 0, không nháy đen hoặc fallback.
  static Future<ui.FragmentProgram?> prewarmShader() {
    return _SplashScreenState.ensureAuraProgram();
  }

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Curve _silkCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const int _totalDurationMs = 2800;

  static const Color _kPearlBg = Color(0xFFF4F8FF);
  static const Color _kSenRose = Color(0xFFF472B6);
  static const Color _kGlacierCyan = Color(0xFF38BDF8);

  static ui.FragmentProgram? _cachedAuraProgram;
  static Future<ui.FragmentProgram?>? _auraProgramFuture;

  static Future<ui.FragmentProgram?> ensureAuraProgram() {
    if (_cachedAuraProgram != null) {
      return SynchronousFuture<ui.FragmentProgram?>(_cachedAuraProgram);
    }
    return _auraProgramFuture ??=
        ui.FragmentProgram.fromAsset('shaders/splash_aura.frag')
            .then<ui.FragmentProgram?>((program) {
              _cachedAuraProgram = program;
              return program;
            })
            .catchError((_) => null)
            .whenComplete(() => _auraProgramFuture = null);
  }

  static final LiquidGlassSettings _dewdropGlassSettings =
      LiquidGlassSettings.ios26Light.copyWith(
    bodyMode: GlassBodyMode.clear,
    frost: 0,
    frostOpacity: 0,
    blur: 10,
    thickness: 18,
    glassColor: const Color(0x52FFFFFF),
    shadow: const [
      BoxShadow(
        color: Color(0x160E4D7A),
        blurRadius: 28,
        offset: Offset(0, 12),
      ),
    ],
  );

  static const Widget _lotusAsset = Image(
    image: ResizeImage(
      AssetImage('assets/icons/senbank_lotus_isolated.png'),
      width: 384,
      height: 384,
    ),
    width: 98,
    height: 98,
    fit: BoxFit.contain,
    filterQuality: FilterQuality.high,
  );

  late final AnimationController _controller;

  late final Animation<double> _auraReveal;
  late final Animation<double> _mistBloom;
  late final Animation<double> _dewdropScale;
  late final Animation<double> _lotusScale;
  late final Animation<double> _lotusRise;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<Offset> _wordmarkSlide;
  late final Animation<double> _sheenProgress;
  late final Animation<double> _softExitDrift;
  late final Animation<double> _exitTextFade;

  late final Future<void> _authFuture;

  ui.FragmentProgram? _auraProgram;
  ui.FragmentShader? _auraShader;
  bool _started = false;
  bool _sheenHapticFired = false;
  bool _isNavigating = false;
  bool _isLoggedIn = false;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();

    _auraProgram = _cachedAuraProgram;
    _auraShader = _auraProgram?.fragmentShader();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalDurationMs),
    );

    // 0 -> 1000ms: Silk Aurora + Soft Lotus Mist nở dịu
    _auraReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.36, curve: Curves.easeInOutCubic),
    );
    _mistBloom = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.46, curve: Curves.easeInOutSine),
    );

    // 180 -> 1320ms: Giọt kính & đóa sen nâng mượt theo đường cong lụa
    _dewdropScale = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.06, 0.48, curve: _silkCurve),
      ),
    );
    _lotusScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.50, curve: _silkCurve),
      ),
    );
    _lotusRise = Tween<double>(begin: 8.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.50, curve: Curves.easeInOutSine),
      ),
    );

    // 560 -> 1540ms: Nhãn hiệu xuất hiện nhẹ nhàng
    _wordmarkOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.20, 0.50, curve: Curves.easeInOutSine),
    );
    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.20, 0.55, curve: _silkCurve),
      ),
    );

    // 950 -> 1960ms: 1 nhịp ánh sáng lụa quét êm (0.34..0.70)
    _sheenProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.34, 0.70, curve: Curves.easeInOutSine),
    );

    // 2180 -> 2800ms: Hơi thở phóng nhẹ & tan chữ dịu trước khi sương mở màn
    _softExitDrift = Tween<double>(begin: 1.0, end: 1.028).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.78, 1.0, curve: Curves.easeInOutSine),
      ),
    );
    _exitTextFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.78, 0.96, curve: Curves.easeInOutSine),
      ),
    );

    _controller.addListener(_handleTimelineUpdates);
    _authFuture = _prefetchAuthStatus();
    if (_auraProgram == null) {
      _loadAuraShader();
    }
    unawaited(ThemeMeshBackground.prewarmShader());
  }

  Future<void> _loadAuraShader() async {
    final program = await ensureAuraProgram();
    if (!mounted || program == null) return;
    setState(() {
      _auraShader?.dispose();
      _auraProgram = program;
      _auraShader = program.fragmentShader();
    });
  }

  void _handleTimelineUpdates() {
    if (_sheenHapticFired) return;
    if (_controller.value >= 0.50 &&
        _controller.status == AnimationStatus.forward) {
      _sheenHapticFired = true;
      HapticFeedback.selectionClick();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reduceMotion = AppMotion.isReduceMotion(context);
    if (reduceMotion) {
      _sheenHapticFired = true;
      _controller.value = 0.74;
      _authFuture.whenComplete(() {
        if (mounted) _navigateToNextScreen();
      });
    } else {
      _controller.forward().whenComplete(() async {
        await _authFuture;
        if (mounted) {
          _navigateToNextScreen();
        }
      });
    }
  }

  Future<void> _prefetchAuthStatus() async {
    try {
      const storage = AppSecureStorage.instance;
      final cached = await AppSecureStorage.safeReadMany(storage, const [
        AppConstants.keyAccessToken,
        AppConstants.keyPhoneNumber,
        AppConstants.keyFullName,
        'biometric_saved_password',
        AppConstants.keyUserId,
        AppConstants.keyWalletId,
        'device_id',
      ]);
      final token = cached[AppConstants.keyAccessToken];
      if (token != null && token.isNotEmpty) {
        if (_isJwtExpired(token)) {
          await AppSecureStorage.safeDelete(
            storage,
            key: AppConstants.keyAccessToken,
          );
          await AppSecureStorage.safeDelete(
            storage,
            key: AppConstants.keyRefreshToken,
          );
          _isLoggedIn = false;
          _sessionExpired = true;
        } else {
          _isLoggedIn = true;
          _sessionExpired = false;
        }
      } else {
        _isLoggedIn = false;
        _sessionExpired = false;
      }
    } catch (_) {
      _isLoggedIn = false;
      _sessionExpired = false;
    }
  }

  bool _isJwtExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payloadNormalized = base64Url.normalize(parts[1]);
      final payloadString = utf8.decode(base64Url.decode(payloadNormalized));
      final Map<String, dynamic> payloadMap = json.decode(payloadString);
      if (!payloadMap.containsKey('exp')) return false;
      final exp = payloadMap['exp'];
      if (exp is! num) return false;
      final expSeconds = exp.toInt();
      final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return nowSeconds >= (expSeconds - 5);
    } catch (_) {
      return true;
    }
  }

  Future<void> _navigateToNextScreen() async {
    if (!mounted || _isNavigating) return;
    _isNavigating = true;
    HapticFeedback.selectionClick();

    try {
      await _authFuture;
      if (!mounted) return;
      if (_isLoggedIn && AppSession.unlocked) {
        context.go('/');
      } else if (_sessionExpired) {
        context.go('/auth/login?sessionExpired=true');
      } else {
        context.go('/auth/login');
      }
    } catch (_) {
      // Hỗ trợ môi trường test widget độc lập
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTimelineUpdates);
    _controller.dispose();
    _auraShader?.dispose();
    _auraShader = null;
    super.dispose();
  }

  Widget _applySilkSheen({
    required Widget child,
    required double progress,
    double peakAlpha = 0.68,
  }) {
    if (progress <= 0.0 || progress >= 1.0) {
      return child;
    }
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) {
        return LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.transparent,
            _kSenRose.withValues(alpha: peakAlpha * 0.24),
            Colors.white.withValues(alpha: peakAlpha),
            _kGlacierCyan.withValues(alpha: peakAlpha * 0.36),
            Colors.transparent,
          ],
          stops: const [0.0, 0.32, 0.50, 0.68, 1.0],
          transform: _DiagonalSheenGradientTransform(progress: progress),
        ).createShader(bounds);
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: _kPearlBg,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _navigateToNextScreen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // LAYER 1: Nền Ngọc Trai Sáng & Sen Hồng Silk Aurora Shader
              RepaintBoundary(
                child: _auraShader != null
                    ? CustomPaint(
                        painter: _SplashAuraShaderPainter(
                          shader: _auraShader!,
                          progress: _controller,
                          revealAnimation: _auraReveal,
                        ),
                        size: Size.infinite,
                      )
                    : const _FallbackPearlAuroraBackground(),
              ),

              // LAYER 2: Hạt sáng tinh khiết nhẹ nhàng trên nền sáng
              RepaintBoundary(
                child: CustomPaint(
                  painter: _SoftMistMotesPainter(
                    progress: _controller,
                    revealAnimation: _auraReveal,
                  ),
                  size: Size.infinite,
                ),
              ),

              // LAYER 3: Quầng sương hoa sen 8 cánh mềm mại + Giọt kính Liquid Glass
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    ScaleTransition(
                      scale: _softExitDrift,
                      child: SizedBox(
                        width: 264,
                        height: 264,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // 8 cánh sương tản gradient mềm mại (0 nét kẻ cứng)
                            RepaintBoundary(
                              child: CustomPaint(
                                size: const Size(264, 264),
                                painter: _SoftLotusMistPainter(
                                  progress: _controller,
                                  bloomAnimation: _mistBloom,
                                ),
                              ),
                            ),

                            // Giọt kính tròn Liquid Glass sáng trong
                            ScaleTransition(
                              scale: _dewdropScale,
                              child: SizedBox(
                                width: 152,
                                height: 152,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    AdaptiveLiquidGlassLayer(
                                      quality: GlassQuality.premium,
                                      settings: _dewdropGlassSettings,
                                      child: AdaptiveGlass.grouped(
                                        shape: const LiquidOval(),
                                        quality: GlassQuality.premium,
                                        child: SizedBox(
                                          width: 152,
                                          height: 152,
                                          child: Center(
                                            child: RepaintBoundary(
                                              child: AnimatedBuilder(
                                                animation: _controller,
                                                child: _lotusAsset,
                                                builder: (context, lotusChild) {
                                                  final breathY = math.sin(
                                                        _controller.value *
                                                            math.pi *
                                                            2.0,
                                                      ) *
                                                      2.2;
                                                  return Transform.translate(
                                                    offset: Offset(
                                                      0,
                                                      _lotusRise.value +
                                                          breathY,
                                                    ),
                                                    child: Transform.scale(
                                                      scale: _lotusScale.value,
                                                      child: _applySilkSheen(
                                                        progress: _sheenProgress
                                                            .value,
                                                        peakAlpha: 0.72,
                                                        child: lotusChild!,
                                                      ),
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    IgnorePointer(
                                      child: RepaintBoundary(
                                        child: CustomPaint(
                                          size: const Size(152, 152),
                                          painter: _SoftDewdropRimPainter(
                                            progress: _controller,
                                            intensityAnimation: _auraReveal,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // LAYER 4: Nhãn hiệu tinh gọn SEN HỒNG BANK
                    FadeTransition(
                      opacity: _exitTextFade,
                      child: SlideTransition(
                        position: _wordmarkSlide,
                        child: FadeTransition(
                          opacity: _wordmarkOpacity,
                          child: RepaintBoundary(
                            child: AnimatedBuilder(
                              animation: _sheenProgress,
                              child: Text(
                                'SEN HỒNG BANK',
                                style: AppTheme.font(
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryText,
                                  letterSpacing: 3.4,
                                ),
                              ),
                              builder: (context, wordmarkChild) {
                                return _applySilkSheen(
                                  progress: _sheenProgress.value,
                                  peakAlpha: 0.65,
                                  child: wordmarkChild!,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DiagonalSheenGradientTransform extends GradientTransform {
  final double progress;

  const _DiagonalSheenGradientTransform({required this.progress});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final shiftX = (-1.45 + 2.90 * progress) * bounds.width;
    final shiftY = (-0.55 + 1.10 * progress) * bounds.height;
    return Matrix4.translationValues(shiftX, shiftY, 0.0);
  }

  @override
  bool operator ==(Object other) =>
      other is _DiagonalSheenGradientTransform && other.progress == progress;

  @override
  int get hashCode => progress.hashCode;
}

class _FallbackPearlAuroraBackground extends StatelessWidget {
  const _FallbackPearlAuroraBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.0, -0.14),
          radius: 1.08,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFEDF5FF),
            Color(0xFFFCEFF6),
          ],
          stops: [0.0, 0.56, 1.0],
        ),
      ),
    );
  }
}

class _SplashAuraShaderPainter extends CustomPainter {
  final ui.FragmentShader shader;
  final Animation<double> progress;
  final Animation<double> revealAnimation;

  const _SplashAuraShaderPainter({
    required this.shader,
    required this.progress,
    required this.revealAnimation,
  }) : super(repaint: progress);

  static final Paint _shaderPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, progress.value * 2.4)
      ..setFloat(3, revealAnimation.value);
    _shaderPaint.shader = shader;
    canvas.drawRect(Offset.zero & size, _shaderPaint);
  }

  @override
  bool shouldRepaint(covariant _SplashAuraShaderPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.revealAnimation != revealAnimation ||
      oldDelegate.shader != shader;
}

/// 8 cánh sương hoa sen dùng RadialGradient pastel mềm mại trên nền ngọc trai.
class _SoftLotusMistPainter extends CustomPainter {
  final Animation<double> progress;
  final Animation<double> bloomAnimation;

  const _SoftLotusMistPainter({
    required this.progress,
    required this.bloomAnimation,
  }) : super(repaint: progress);

  static final Paint _lobePaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final bloom = bloomAnimation.value.clamp(0.0, 1.0);
    if (bloom <= 0.005) return;

    final t = progress.value;
    final breath = 1.0 + math.sin(t * math.pi * 2.0) * 0.04;
    final exitFade = 1.0 - ((t - 0.78) / 0.22).clamp(0.0, 1.0);
    final center = Offset(size.width / 2, size.height / 2);
    final reach = size.shortestSide * (0.20 + 0.14 * bloom) * breath;
    final lobeRadius = size.shortestSide * 0.17 * (0.75 + 0.25 * bloom);
    final gentleSpin = math.sin(t * math.pi) * 0.12;

    for (var i = 0; i < 8; i++) {
      final angle = gentleSpin + (i * math.pi / 4.0);
      final lobeCenter = Offset(
        center.dx + math.cos(angle) * reach,
        center.dy + math.sin(angle) * reach,
      );
      final accent =
          i.isEven ? const Color(0xFFF472B6) : const Color(0xFF38BDF8);
      final rect = Rect.fromCircle(center: lobeCenter, radius: lobeRadius);
      _lobePaint.shader = RadialGradient(
        colors: [
          accent.withValues(alpha: 0.22 * bloom * exitFade),
          accent.withValues(alpha: 0.08 * bloom * exitFade),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
      canvas.drawCircle(lobeCenter, lobeRadius, _lobePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SoftLotusMistPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.bloomAnimation != bloomAnimation;
}

/// Ánh phản quang nhẹ rất mảnh ở mép trên-trái giọt kính trên nền sáng.
class _SoftDewdropRimPainter extends CustomPainter {
  final Animation<double> progress;
  final Animation<double> intensityAnimation;

  const _SoftDewdropRimPainter({
    required this.progress,
    required this.intensityAnimation,
  }) : super(repaint: progress);

  static final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = intensityAnimation.value.clamp(0.0, 1.0);
    if (alpha <= 0.01) return;

    final rect = (Offset.zero & size).deflate(0.8);
    _rimPaint.shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Colors.white.withValues(alpha: 0.85 * alpha),
        const Color(0xFFF472B6).withValues(alpha: 0.26 * alpha),
        const Color(0xFF38BDF8).withValues(alpha: 0.22 * alpha),
        Colors.transparent,
      ],
      stops: const [0.0, 0.34, 0.68, 1.0],
    ).createShader(rect);
    canvas.drawOval(rect, _rimPaint);
  }

  @override
  bool shouldRepaint(covariant _SoftDewdropRimPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.intensityAnimation != intensityAnimation;
}

/// Hạt ánh sáng pastel dịu nhẹ nổi trên nền ngọc trai sáng.
class _SoftMistMotesPainter extends CustomPainter {
  final Animation<double> progress;
  final Animation<double> revealAnimation;

  const _SoftMistMotesPainter({
    required this.progress,
    required this.revealAnimation,
  }) : super(repaint: progress);

  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;

  static const _motes = [
    (0.18, 0.25, 2.2, 0.3, 0.8),
    (0.82, 0.22, 2.4, 1.4, 0.7),
    (0.26, 0.39, 1.8, 2.2, 0.9),
    (0.76, 0.37, 2.0, 3.6, 0.75),
    (0.16, 0.56, 2.2, 4.7, 0.65),
    (0.84, 0.54, 1.9, 0.8, 0.85),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final fade = revealAnimation.value.clamp(0.0, 1.0) *
        (1.0 - ((t - 0.78) / 0.22).clamp(0.0, 1.0));
    if (fade <= 0.0) return;

    for (var i = 0; i < _motes.length; i++) {
      final (xf, yf, radius, phase, speed) = _motes[i];
      final driftX = math.sin(t * math.pi * 1.1 * speed + phase) * 8.0;
      final driftY = -t * 10.0 * speed;
      final pos = Offset(size.width * xf + driftX, size.height * yf + driftY);
      final twinkle = 0.4 + 0.6 * math.sin(t * math.pi * 2.0 + phase).abs();
      final alpha = fade * twinkle;

      _dotPaint.color =
          (i.isEven ? const Color(0xFFF472B6) : const Color(0xFF38BDF8))
              .withValues(alpha: 0.16 * alpha);
      canvas.drawCircle(pos, radius * 2.6, _dotPaint);

      _dotPaint.color = Colors.white.withValues(alpha: 0.78 * alpha);
      canvas.drawCircle(pos, radius, _dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SoftMistMotesPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.revealAnimation != revealAnimation;
}
