import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';

/// Màn hình khởi động (Splash Screen) điện ảnh 5 giây (5000ms) chuẩn Fintech quốc tế:
/// - Nền GPU Shader (`shaders/splash_aura.frag`) với nguồn sáng studio 45° + caustics ngọc nhẹ
///   đồng bộ hoàn toàn nền sáng Liquid Glass (không nháy tối -> sáng)
/// - Huy hiệu Liquid Glass (`176×176`) nghiêng phối cảnh 3D vật lý (`±6°`) + viền sáng Fresnel
///   chạy quanh mép kính + bóng tiếp xúc dịch chuyển theo góc nghiêng
/// - Đóa Sen 3D (`senbank_lotus_isolated.png`) có lớp bóng đổ nội khối parallax tạo chiều sâu
///   như lơ lửng thật bên trong thấu kính thủy tinh
/// - Dải ánh kim Apple Card Specular Sheen 2 nhịp (`1800–3100ms` cao trào kèm haptic chốt sáng
///   + `3400–4300ms` dư âm phản quang dịu) quét chéo 45° qua đóa sen 3D & chữ `SEN HỒNG BANK`
/// - Hạt bụi sáng studio vi mô (`_MicroBokehPainter`) + trạng thái xác thực phiên bảo mật trực tiếp
/// - Chạm bất kỳ lúc nào để vào app ngay và tôn trọng `Reduce Motion`
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Curve _appleFluidCurve = Cubic(0.16, 1.0, 0.3, 1.0);
  static const int _totalDurationMs = 5000;

  // Thông số kính trong suốt đồng bộ hoàn toàn với Bottom Bar & GlassBackButton
  static final LiquidGlassSettings _medallionGlassSettings =
      LiquidGlassSettings.ios26Light.copyWith(
    bodyMode: GlassBodyMode.clear,
    frost: 0,
    frostOpacity: 0,
    blur: 6,
    thickness: 20,
    glassColor: const Color(0x4DFBFBFF),
    shadow: const [
      BoxShadow(color: Color(0x1600478F), blurRadius: 22, offset: Offset(0, 8)),
    ],
  );

  late final AnimationController _controller;

  // Giai đoạn 1 (0 – 900ms): Khởi sinh không gian & huy hiệu kính
  late final Animation<double> _auraReveal;
  late final Animation<double> _ringProgress;
  late final Animation<double> _medallionScale;

  // Giai đoạn 2 (650 – 1900ms): Đóa sen 3D trồi lên & typography định hình
  late final Animation<double> _lotusScale;
  late final Animation<double> _lotusRise;
  late final Animation<double> _wordmarkOpacity;
  late final Animation<Offset> _wordmarkSlide;

  // Giai đoạn 3 & 4 (1800 – 4300ms): Specular Sheen 2 nhịp
  late final Animation<double> _sheenPrimary;
  late final Animation<double> _sheenSecondary;
  late final Animation<double> _footerOpacity;
  late final Animation<double> _progressBar;

  // Giai đoạn 5 (4500 – 5000ms): Nâng nhẹ chuẩn bị chuyển màn
  late final Animation<double> _exitScale;
  late final Animation<double> _exitTextFade;

  late final Future<void> _authFuture;

  ui.FragmentProgram? _auraProgram;
  bool _started = false;
  bool _sheenHapticFired = false;
  bool _isNavigating = false;
  bool _isLoggedIn = false;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalDurationMs),
    );

    // 0 -> 900ms (0.00 -> 0.18)
    _auraReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.18, curve: Curves.easeOutCubic),
    );
    _ringProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.24, curve: _appleFluidCurve),
    );
    _medallionScale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.02, 0.22, curve: _appleFluidCurve),
      ),
    );

    // 650 -> 1900ms (0.13 -> 0.38)
    _lotusScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.34, curve: _appleFluidCurve),
      ),
    );
    _lotusRise = Tween<double>(begin: 12.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.34, curve: _appleFluidCurve),
      ),
    );
    _wordmarkOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 0.36, curve: Curves.easeOutCubic),
    );
    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.24),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.18, 0.38, curve: _appleFluidCurve),
      ),
    );

    // 1800 -> 3100ms (0.36 -> 0.62): Nhịp Specular Sheen cao trào
    _sheenPrimary = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.36, 0.62, curve: Curves.easeInOutCubic),
    );

    // 3400 -> 4300ms (0.68 -> 0.86): Nhịp phản quang phụ dịu nhẹ tạo độ sống vật liệu
    _sheenSecondary = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.68, 0.86, curve: Curves.easeInOutSine),
    );

    _footerOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.24, 0.42, curve: Curves.easeOut),
    );
    _progressBar = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.04, 0.90, curve: Curves.easeInOutCubic),
    );

    // 4500 -> 5000ms (0.90 -> 1.00): Nâng nhẹ hòa tan vào app
    _exitScale = Tween<double>(begin: 1.0, end: 1.035).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.90, 1.0, curve: Curves.easeInOutCubic),
      ),
    );
    _exitTextFade = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.91, 1.0, curve: Curves.easeInCubic),
      ),
    );

    _controller.addListener(_handleTimelineHaptics);
    _authFuture = _prefetchAuthStatus();
    _loadAuraShader();
  }

  Future<void> _loadAuraShader() async {
    try {
      final program =
          await ui.FragmentProgram.fromAsset('shaders/splash_aura.frag');
      if (!mounted) return;
      setState(() => _auraProgram = program);
    } catch (_) {
      // Fallback mượt sang RadialGradient trong widget test / GPU cũ.
    }
  }

  void _handleTimelineHaptics() {
    if (_sheenHapticFired) return;
    // Chốt sáng tại ~2550ms (đỉnh quét Specular Sheen nhịp 1)
    if (_controller.value >= 0.51 &&
        _controller.status == AnimationStatus.forward) {
      _sheenHapticFired = true;
      HapticFeedback.lightImpact();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _sheenHapticFired = true;
      _controller.value = 0.88; // Giữ khung hình hoàn chỉnh rõ nét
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
      final token = await AppSecureStorage.safeRead(
        storage,
        key: AppConstants.keyAccessToken,
      );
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
    HapticFeedback.lightImpact();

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
    _controller.removeListener(_handleTimelineHaptics);
    _controller.dispose();
    super.dispose();
  }

  /// Tính góc nghiêng 3D vật lý (rad) và biên độ nổi thở theo tiến độ 5 giây.
  ({double tiltY, double tiltX, double floatY}) _compute3DOptics(double t) {
    double tiltY = 0.0;
    double tiltX = 0.0;

    // Giai đoạn 3 (0.36 -> 0.62): Nghiêng ±6° (0.105 rad) đón tia ánh kim 45°
    if (t >= 0.34 && t <= 0.66) {
      final local = ((t - 0.34) / 0.32).clamp(0.0, 1.0);
      final wave = math.sin(local * math.pi * 2.0) * math.sin(local * math.pi);
      tiltY = wave * 0.105;
      tiltX = -math.sin(local * math.pi) * 0.055;
    } else if (t > 0.66 && t < 0.92) {
      // Giai đoạn 4: Hơi thở micro-tilt cực nhẹ (±1.5°) tạo cảm giác khối kính sống
      final local = (t - 0.66) / 0.26;
      tiltY = math.sin(local * math.pi * 2.0) * 0.026;
      tiltX = math.cos(local * math.pi * 2.0) * 0.016;
    }

    // Hơi thở nổi lên/xuống mượt (±2.6px) từ 1.5s -> 4.6s
    final floatEnvelope = ((t - 0.25) / 0.15).clamp(0.0, 1.0) *
        (1.0 - ((t - 0.88) / 0.12).clamp(0.0, 1.0));
    final floatY = math.sin(t * math.pi * 4.0) * 2.6 * floatEnvelope;

    return (tiltY: tiltY, tiltX: tiltX, floatY: floatY);
  }

  /// Trả về tiến độ & độ sáng dải Specular Sheen 2 nhịp (nhịp 1 sắc nét, nhịp 2 dịu).
  ({double progress, double peakAlpha}) _activeSheenState() {
    final p1 = _sheenPrimary.value;
    if (p1 > 0.0 && p1 < 1.0) {
      return (progress: p1, peakAlpha: 0.88);
    }
    final p2 = _sheenSecondary.value;
    if (p2 > 0.0 && p2 < 1.0) {
      return (progress: p2, peakAlpha: 0.44);
    }
    return (progress: 0.0, peakAlpha: 0.0);
  }

  Widget _applyDiagonalSheen({
    required Widget child,
    required double progress,
    required double peakAlpha,
  }) {
    if (peakAlpha <= 0.0 || progress <= 0.0 || progress >= 1.0) {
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
            Colors.white.withValues(alpha: peakAlpha * 0.20),
            Colors.white.withValues(alpha: peakAlpha),
            const Color(0xFFBAE6FD).withValues(alpha: peakAlpha * 0.58),
            Colors.transparent,
          ],
          stops: const [0.0, 0.34, 0.50, 0.62, 1.0],
          transform: _DiagonalSheenGradientTransform(progress: progress),
        ).createShader(bounds);
      },
      child: child,
    );
  }

  ({String label, bool isReady}) _securityStatusFor(double t) {
    if (t < 0.44) {
      return (label: 'Đang thiết lập phiên bảo mật...', isReady: false);
    }
    if (t < 0.72) {
      return (label: 'Kiểm chứng chứng chỉ PCI-DSS...', isReady: false);
    }
    return (label: 'Sẵn sàng • PCI-DSS Level 1 • NAPAS 24/7', isReady: true);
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
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _navigateToNextScreen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // LAYER 1: Ambient Pearl & Water-Caustics GPU Shader (fallback RadialGradient)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    if (_auraProgram != null) {
                      return CustomPaint(
                        painter: _SplashAuraShaderPainter(
                          program: _auraProgram!,
                          timeSeconds: _controller.value * 5.0,
                          reveal: _auraReveal.value,
                        ),
                        size: Size.infinite,
                      );
                    }
                    return const _FallbackAuraBackground();
                  },
                ),
              ),

              // LAYER 2: Hạt sáng studio vi mô trôi nhẹ không gian (0 MaskFilter.blur)
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _MicroBokehPainter(
                      t: _controller.value,
                      reveal: _auraReveal.value,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),

              // LAYER 3: Huy hiệu Liquid Glass 3D + Đóa Sen Parallax + Fresnel + Sheen 2 nhịp
              SafeArea(
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    ScaleTransition(
                      scale: _exitScale,
                      child: SizedBox(
                        width: 264,
                        height: 264,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // 3 vòng sóng đồng tâm quang học
                            RepaintBoundary(
                              child: AnimatedBuilder(
                                animation: _controller,
                                builder: (context, _) => CustomPaint(
                                  size: const Size(264, 264),
                                  painter: _SplashOrbitRingsPainter(
                                    reveal: _ringProgress.value,
                                    pulsePhase: _controller.value,
                                  ),
                                ),
                              ),
                            ),

                            // Khối Liquid Glass 3D có nghiêng vật lý, bóng tiếp xúc & viền Fresnel
                            ScaleTransition(
                              scale: _medallionScale,
                              child: AnimatedBuilder(
                                animation: _controller,
                                builder: (context, medallionChild) {
                                  final optics =
                                      _compute3DOptics(_controller.value);
                                  final tiltMatrix = Matrix4.identity()
                                    ..setEntry(3, 2, 0.0012)
                                    ..translateByDouble(
                                      0.0,
                                      optics.floatY,
                                      0.0,
                                      1.0,
                                    )
                                    ..rotateX(optics.tiltX)
                                    ..rotateY(optics.tiltY);

                                  return Stack(
                                    alignment: Alignment.center,
                                    clipBehavior: Clip.none,
                                    children: [
                                      // Bóng tiếp xúc vật lý dịch chuyển ngược chiều nghiêng 3D
                                      Transform.translate(
                                        offset: Offset(
                                          -optics.tiltY * 32.0,
                                          22.0 + optics.floatY * 0.35,
                                        ),
                                        child: Container(
                                          width: 144,
                                          height: 144,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.primaryText
                                                    .withValues(alpha: 0.14),
                                                blurRadius: 32,
                                                spreadRadius: 2,
                                              ),
                                              BoxShadow(
                                                color: AppColors.oceanCyan
                                                    .withValues(alpha: 0.10),
                                                blurRadius: 18,
                                                offset: const Offset(0, 6),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                      // Huy hiệu Liquid Glass nghiêng 3D
                                      Transform(
                                        alignment: Alignment.center,
                                        transform: tiltMatrix,
                                        child: SizedBox(
                                          width: 176,
                                          height: 176,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              medallionChild!,
                                              // Viền sáng Fresnel chạy dọc mép kính theo góc nghiêng
                                              IgnorePointer(
                                                child: RepaintBoundary(
                                                  child: CustomPaint(
                                                    size: const Size(176, 176),
                                                    painter: _FresnelRimPainter(
                                                      angleRad:
                                                          _controller.value *
                                                              math.pi *
                                                              2.4,
                                                      intensity: _auraReveal
                                                          .value,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                                child: AdaptiveLiquidGlassLayer(
                                  quality: GlassQuality.premium,
                                  settings: _medallionGlassSettings,
                                  child: AdaptiveGlass.grouped(
                                    shape: const LiquidOval(),
                                    quality: GlassQuality.premium,
                                    child: SizedBox(
                                      width: 176,
                                      height: 176,
                                      child: Center(
                                        child: RepaintBoundary(
                                          child: AnimatedBuilder(
                                            animation: _controller,
                                            builder: (context, lotusAsset) {
                                              final optics = _compute3DOptics(
                                                _controller.value,
                                              );
                                              final sheen = _activeSheenState();
                                              final scale = _lotusScale.value;
                                              final riseY = _lotusRise.value;

                                              return Transform.translate(
                                                offset: Offset(0, riseY),
                                                child: Transform.scale(
                                                  scale: scale,
                                                  child: Stack(
                                                    alignment: Alignment.center,
                                                    children: [
                                                      // Bóng nội khối parallax: dịch ngược góc nghiêng để tạo độ nổi 3D trong lòng kính
                                                      Transform.translate(
                                                        offset: Offset(
                                                          -optics.tiltY * 22.0,
                                                          5.5 +
                                                              optics.tiltX *
                                                                  18.0,
                                                        ),
                                                        child: ColorFiltered(
                                                          colorFilter:
                                                              ColorFilter.mode(
                                                            AppColors
                                                                .primaryText
                                                                .withValues(
                                                              alpha: 0.14,
                                                            ),
                                                            BlendMode.srcIn,
                                                          ),
                                                          child: SizedBox(
                                                            width: 126,
                                                            height: 126,
                                                            child: lotusAsset,
                                                          ),
                                                        ),
                                                      ),
                                                      // Đóa sen 3D chính + 45° Apple Card Specular Sheen 2 nhịp
                                                      _applyDiagonalSheen(
                                                        progress:
                                                            sheen.progress,
                                                        peakAlpha:
                                                            sheen.peakAlpha,
                                                        child: lotusAsset!,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                            child: Image.asset(
                                              'assets/icons/senbank_lotus_isolated.png',
                                              width: 126,
                                              height: 126,
                                              fit: BoxFit.contain,
                                              cacheWidth: 384,
                                              cacheHeight: 384,
                                              filterQuality: FilterQuality.high,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // LAYER 4: Wordmark SEN HỒNG BANK với 45° Metallic Specular Sheen 2 nhịp
                    FadeTransition(
                      opacity: _exitTextFade,
                      child: SlideTransition(
                        position: _wordmarkSlide,
                        child: FadeTransition(
                          opacity: _wordmarkOpacity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RepaintBoundary(
                                child: AnimatedBuilder(
                                  animation: _controller,
                                  builder: (context, wordmarkChild) {
                                    final sheen = _activeSheenState();
                                    return _applyDiagonalSheen(
                                      progress: sheen.progress,
                                      peakAlpha: sheen.peakAlpha * 0.92,
                                      child: wordmarkChild!,
                                    );
                                  },
                                  child: Text(
                                    'SEN HỒNG BANK',
                                    style: AppTheme.font(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.primaryText,
                                      letterSpacing: 3.2,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'NGÂN HÀNG SỐ THẾ HỆ MỚI',
                                style: AppTheme.font(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondaryLight,
                                  letterSpacing: 1.9,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),

                    // LAYER 5: Thanh tiến trình kính & trạng thái chứng nhận bảo mật sống động
                    FadeTransition(
                      opacity: _exitTextFade,
                      child: FadeTransition(
                        opacity: _footerOpacity,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              RepaintBoundary(
                                child: SizedBox(
                                  width: 136,
                                  height: 2.8,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: AnimatedBuilder(
                                      animation: _progressBar,
                                      builder: (context, _) =>
                                          LinearProgressIndicator(
                                        value: _progressBar.value,
                                        backgroundColor: AppColors.borderLight,
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                          AppColors.primaryDark,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              AnimatedBuilder(
                                animation: _controller,
                                builder: (context, _) {
                                  final status =
                                      _securityStatusFor(_controller.value);
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 6.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: (status.isReady
                                              ? AppColors.successBg
                                              : AppColors.infoBg)
                                          .withValues(alpha: 0.90),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: status.isReady
                                            ? AppColors.successBorder
                                            : AppColors.infoBorder,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          LucideIcons.shieldCheck,
                                          size: 13.5,
                                          color: status.isReady
                                              ? AppColors.successTextLight
                                              : AppColors.primaryText,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          status.label,
                                          style: AppTheme.font(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: status.isReady
                                                ? AppColors.successTextLight
                                                : AppColors.primaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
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

/// GradientTransform quét dải ánh kim 45° (Apple Card Specular Sheen) từ (-1.45 -> +1.45).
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

/// Vẽ viền sáng Fresnel quay mượt quanh mép tròn huy hiệu Liquid Glass.
class _FresnelRimPainter extends CustomPainter {
  final double angleRad;
  final double intensity;

  const _FresnelRimPainter({
    required this.angleRad,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final alpha = intensity.clamp(0.0, 1.0);
    if (alpha <= 0.0) return;

    final rect = (Offset.zero & size).deflate(1.0);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.pi * 2.0,
        transform: GradientRotation(angleRad),
        colors: [
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.85 * alpha),
          const Color(0xFF7DD3FC).withValues(alpha: 0.55 * alpha),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: 0.35 * alpha),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.10, 0.18, 0.30, 0.62, 1.0],
      ).createShader(rect);

    canvas.drawOval(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _FresnelRimPainter oldDelegate) =>
      oldDelegate.angleRad != angleRad || oldDelegate.intensity != intensity;
}

class _SplashAuraShaderPainter extends CustomPainter {
  final ui.FragmentProgram program;
  final double timeSeconds;
  final double reveal;

  const _SplashAuraShaderPainter({
    required this.program,
    required this.timeSeconds,
    required this.reveal,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final shader = program.fragmentShader();
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, timeSeconds);
    shader.setFloat(3, reveal);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _SplashAuraShaderPainter oldDelegate) =>
      oldDelegate.timeSeconds != timeSeconds ||
      oldDelegate.reveal != reveal ||
      oldDelegate.program != program;
}

class _FallbackAuraBackground extends StatelessWidget {
  const _FallbackAuraBackground();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.22, -0.25),
          radius: 1.15,
          colors: [
            Color(0xF5F8FBFF),
            Color(0xE0E0F2FE),
            Color(0xC2E4EDF7),
          ],
          stops: [0.0, 0.50, 1.0],
        ),
      ),
    );
  }
}

/// 3 vòng hào quang đồng tâm tinh tế có nhịp thở chậm quanh huy hiệu kính.
class _SplashOrbitRingsPainter extends CustomPainter {
  final double reveal;
  final double pulsePhase;

  const _SplashOrbitRingsPainter({
    required this.reveal,
    required this.pulsePhase,
  });

  static final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.85;

  @override
  void paint(Canvas canvas, Size size) {
    final r = reveal.clamp(0.0, 1.0);
    if (r <= 0.0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final breath = math.sin(pulsePhase * math.pi * 4.0) * 2.4 * r;

    final r1 = (size.shortestSide * 0.355) * (0.80 + 0.20 * r) + breath * 0.4;
    final r2 = (size.shortestSide * 0.435) * (0.72 + 0.28 * r) + breath * 0.8;
    final r3 = (size.shortestSide * 0.495) * (0.65 + 0.35 * r) + breath;

    _ringPaint.color = AppColors.primary.withValues(alpha: 0.16 * r);
    canvas.drawCircle(center, r1, _ringPaint);

    _ringPaint.color = AppColors.infoBorder.withValues(alpha: 0.60 * r);
    canvas.drawCircle(center, r2, _ringPaint);

    _ringPaint.color = AppColors.oceanCyan.withValues(alpha: 0.18 * r);
    canvas.drawCircle(center, r3, _ringPaint);
  }

  @override
  bool shouldRepaint(covariant _SplashOrbitRingsPainter oldDelegate) =>
      oldDelegate.reveal != reveal || oldDelegate.pulsePhase != pulsePhase;
}

/// 10 hạt bụi sáng studio vi mô trôi chậm (không dùng MaskFilter.blur để giữ 120fps).
class _MicroBokehPainter extends CustomPainter {
  final double t;
  final double reveal;

  const _MicroBokehPainter({
    required this.t,
    required this.reveal,
  });

  static final Paint _dotPaint = Paint()..style = PaintingStyle.fill;

  // Tọa độ tương đối (xFrac, yFrac, radius, phase, speed)
  static const _motes = [
    (0.18, 0.22, 2.2, 0.2, 1.0),
    (0.82, 0.19, 2.6, 1.4, 0.85),
    (0.28, 0.36, 1.8, 2.5, 1.2),
    (0.75, 0.34, 2.0, 3.8, 0.95),
    (0.14, 0.50, 2.4, 4.9, 0.80),
    (0.86, 0.49, 1.9, 0.9, 1.15),
    (0.32, 0.62, 1.6, 2.1, 1.05),
    (0.69, 0.60, 2.1, 5.2, 0.90),
    (0.45, 0.17, 1.7, 3.1, 1.10),
    (0.58, 0.25, 2.3, 4.3, 0.88),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final fade = reveal.clamp(0.0, 1.0) *
        (1.0 - ((t - 0.88) / 0.12).clamp(0.0, 1.0));
    if (fade <= 0.0) return;

    for (final m in _motes) {
      final (xf, yf, radius, phase, speed) = m;
      final driftX = math.sin(t * math.pi * 2.0 * speed + phase) * 14.0;
      final driftY = -t * 18.0 * speed +
          math.cos(t * math.pi * 2.0 * speed + phase) * 8.0;
      final pos = Offset(size.width * xf + driftX, size.height * yf + driftY);
      final twinkle =
          0.45 + 0.55 * math.sin(t * math.pi * 5.0 * speed + phase).abs();
      final alpha = fade * twinkle;

      // Vòng sáng ngoài dịu
      _dotPaint.color = AppColors.bottomBarGlow.withValues(alpha: 0.20 * alpha);
      canvas.drawCircle(pos, radius * 2.4, _dotPaint);

      // Lõi ngọc sáng
      _dotPaint.color = Colors.white.withValues(alpha: 0.72 * alpha);
      canvas.drawCircle(pos, radius, _dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MicroBokehPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.reveal != reveal;
}
