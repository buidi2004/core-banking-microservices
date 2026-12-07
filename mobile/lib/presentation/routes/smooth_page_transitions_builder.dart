import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';

/// Bộ chuyển trang chuẩn Apple Fintech (Apple Fluid Deceleration + Spatial Parallax):
/// - Màn hình mới trượt vào mượt mà trên nền ảnh kính đồng nhất, không đè chữ/glass 2 màn lúc trượt
/// - Màn hình cũ lùi thị sai ngang (-18%) thuần GPU transform (không ScaleTransition làm resample Liquid Glass)
/// - Khi màn hình đứng yên hoàn toàn, bỏ hết lớp phủ/shadow thừa để chỉ còn RepaintBoundary gọn nhẹ
/// - Không bọc FadeTransition/Opacity lên toàn bộ màn hình chứa Liquid Glass / BackdropFilter
class SmoothFintechPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothFintechPageTransitionsBuilder();

  static const Curve _fluidCurve = Cubic(0.22, 0.96, 0.36, 1.0);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _SmoothFintechTransition(
      opaqueRoute: route.opaque,
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

class _EdgeShadowStrip extends StatelessWidget {
  const _EdgeShadowStrip();

  @override
  Widget build(BuildContext context) {
    return const RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              Color(0x24000000),
              Color(0x0A000000),
              Color(0x00000000),
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}

class _TransitionGlassBacking extends StatelessWidget {
  const _TransitionGlassBacking();

  @override
  Widget build(BuildContext context) {
    // Dùng gradient tĩnh cực nhẹ thay vì dựng shader ThemeMeshBackground hoặc giải mã
    // lại ảnh nền lớn trong lúc trượt route — tránh vẽ chồng 2 lớp nặng trên nền gốc.
    return ValueListenableBuilder<AppThemeState>(
      valueListenable: AppThemeNotifier.themeNotifier,
      builder: (context, themeState, _) {
        final mesh = themeState.tokens.meshColors;
        final isDark = themeState.isDarkMode;
        final top = isDark
            ? const Color(0xFF000000)
            : Color.lerp(const Color(0xFFF6F7F8), mesh.first, 0.22)!;
        final mid = isDark
            ? const Color(0xFF100203)
            : Color.lerp(const Color(0xFFF4F6F9), mesh[1 % mesh.length], 0.18)!;
        final bottom = isDark
            ? const Color(0xFF1D0305)
            : Color.lerp(const Color(0xFFF1F4F7), mesh[2 % mesh.length], 0.16)!;
        return RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [top, mid, bottom],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SmoothFintechTransition extends StatefulWidget {
  const _SmoothFintechTransition({
    required this.opaqueRoute,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final bool opaqueRoute;
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<_SmoothFintechTransition> createState() =>
      _SmoothFintechTransitionState();
}

class _SmoothFintechTransitionState extends State<_SmoothFintechTransition> {
  CurvedAnimation? _primaryCurve;
  CurvedAnimation? _secondaryCurve;
  CurvedAnimation? _shadowCurve;

  Animation<Offset>? _slideIn;
  Animation<Offset>? _parallaxSlideOut;
  Animation<double>? _scrimOpacity;
  Animation<double>? _shadowOpacity;

  final ValueNotifier<bool> _primaryAnimatingNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _secondaryAnimatingNotifier =
      ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _ensureAnimations();
    _attachStatusListeners();
  }

  bool _statusIsActive(AnimationStatus status) =>
      status == AnimationStatus.forward || status == AnimationStatus.reverse;

  void _onPrimaryStatusChanged(AnimationStatus status) {
    final active = _statusIsActive(status);
    if (active != _primaryAnimatingNotifier.value && mounted) {
      _primaryAnimatingNotifier.value = active;
    }
  }

  void _onSecondaryStatusChanged(AnimationStatus status) {
    final active = _statusIsActive(status);
    if (active != _secondaryAnimatingNotifier.value && mounted) {
      _secondaryAnimatingNotifier.value = active;
    }
  }

  void _attachStatusListeners() {
    widget.animation.addStatusListener(_onPrimaryStatusChanged);
    widget.secondaryAnimation.addStatusListener(_onSecondaryStatusChanged);
    _primaryAnimatingNotifier.value = _statusIsActive(widget.animation.status);
    _secondaryAnimatingNotifier.value =
        _statusIsActive(widget.secondaryAnimation.status);
  }

  void _detachStatusListeners([_SmoothFintechTransition? target]) {
    final w = target ?? widget;
    w.animation.removeStatusListener(_onPrimaryStatusChanged);
    w.secondaryAnimation.removeStatusListener(_onSecondaryStatusChanged);
  }

  void _ensureAnimations() {
    if (_primaryCurve != null &&
        _secondaryCurve != null &&
        _shadowCurve != null) {
      return;
    }
    _disposeCurves();
    _primaryCurve = CurvedAnimation(
      parent: widget.animation,
      curve: SmoothFintechPageTransitionsBuilder._fluidCurve,
      reverseCurve: const Cubic(0.36, 0.0, 0.66, 1.0),
    );
    _secondaryCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: SmoothFintechPageTransitionsBuilder._fluidCurve,
      reverseCurve: const Cubic(0.36, 0.0, 0.66, 1.0),
    );
    _shadowCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
    );

    _slideIn = Tween<Offset>(
      begin: const Offset(0.24, 0.0),
      end: Offset.zero,
    ).animate(_primaryCurve!);

    // Giữ nguyên route nền (MainTabsScreen + GlassTabBar) đứng yên tại Offset.zero
    // bằng AlwaysStoppedAnimation để không kích hoạt ticker/FractionalTranslation
    // mỗi frame trên route nền khi push/pop.
    _parallaxSlideOut = const AlwaysStoppedAnimation<Offset>(Offset.zero);

    _scrimOpacity = Tween<double>(
      begin: 0.0,
      end: 0.10,
    ).animate(_secondaryCurve!);

    _shadowOpacity = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_shadowCurve!);
  }

  @override
  void didUpdateWidget(_SmoothFintechTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation ||
        widget.secondaryAnimation != oldWidget.secondaryAnimation) {
      _detachStatusListeners(oldWidget);
      _disposeCurves();
      _attachStatusListeners();
    }
    _ensureAnimations();
  }

  void _disposeCurves() {
    _primaryCurve?.dispose();
    _secondaryCurve?.dispose();
    _shadowCurve?.dispose();
    _primaryCurve = null;
    _secondaryCurve = null;
    _shadowCurve = null;
  }

  @override
  void dispose() {
    _detachStatusListeners();
    _disposeCurves();
    _primaryAnimatingNotifier.dispose();
    _secondaryAnimatingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    _ensureAnimations();

    return SlideTransition(
      position: _parallaxSlideOut!,
      transformHitTests: false,
      child: SlideTransition(
        position: _slideIn!,
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            // Luôn giữ cố định vị trí các slot trong Stack và chỉ cập nhật
            // từng slot overlay qua ValueListenableBuilder để bấm nút Back/Push
            // không gây setState rebuild toàn bộ màn hình con.
            Positioned.fill(
              child: widget.opaqueRoute
                  ? ValueListenableBuilder<bool>(
                      valueListenable: _primaryAnimatingNotifier,
                      builder: (context, isAnimating, child) =>
                          isAnimating ? child! : const SizedBox.shrink(),
                      child: const IgnorePointer(
                        child: _TransitionGlassBacking(),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            RepaintBoundary(child: widget.child),
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _secondaryAnimatingNotifier,
                  builder: (context, isAnimating, child) =>
                      isAnimating ? child! : const SizedBox.shrink(),
                  child: FadeTransition(
                    opacity: _scrimOpacity!,
                    child: const ColoredBox(color: Colors.black),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 18,
              child: IgnorePointer(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _primaryAnimatingNotifier,
                  builder: (context, isAnimating, child) =>
                      isAnimating ? child! : const SizedBox.shrink(),
                  child: FadeTransition(
                    opacity: _shadowOpacity!,
                    child: const _EdgeShadowStrip(),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wrapper cache CurvedAnimation cho CustomTransitionPage (tránh cấp phát lại mỗi frame).
class _CachedModalTransition extends StatefulWidget {
  const _CachedModalTransition({
    required this.animation,
    required this.slideBegin,
    required this.scaleBegin,
    required this.curve,
    required this.useFade,
    this.useGlassBacking = false,
    required this.child,
  });

  final Animation<double> animation;
  final Offset slideBegin;
  final double scaleBegin;
  final Curve curve;
  final bool useFade;
  final bool useGlassBacking;
  final Widget child;

  @override
  State<_CachedModalTransition> createState() => _CachedModalTransitionState();
}

class _CachedModalTransitionState extends State<_CachedModalTransition> {
  CurvedAnimation? _motionCurve;
  CurvedAnimation? _fadeCurve;
  Animation<Offset>? _slide;
  Animation<double>? _scale;
  Animation<double>? _fade;
  final ValueNotifier<bool> _animatingNotifier = ValueNotifier<bool>(false);

  bool _statusIsActive(AnimationStatus status) =>
      status == AnimationStatus.forward || status == AnimationStatus.reverse;

  void _onStatusChanged(AnimationStatus status) {
    final active = _statusIsActive(status);
    if (active != _animatingNotifier.value && mounted) {
      _animatingNotifier.value = active;
    }
  }

  void _attachStatusListener() {
    widget.animation.addStatusListener(_onStatusChanged);
    _animatingNotifier.value = _statusIsActive(widget.animation.status);
  }

  void _detachStatusListener([_CachedModalTransition? target]) {
    (target ?? widget).animation.removeStatusListener(_onStatusChanged);
  }

  @override
  void initState() {
    super.initState();
    _ensureAnimations();
    _attachStatusListener();
  }

  void _ensureAnimations() {
    if (_motionCurve != null && _fadeCurve != null) return;
    _disposeCurves();
    _motionCurve = CurvedAnimation(
      parent: widget.animation,
      curve: widget.curve,
      reverseCurve: Curves.easeInCubic,
    );
    _fadeCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
    );
    _slide = Tween<Offset>(
      begin: widget.slideBegin,
      end: Offset.zero,
    ).animate(_motionCurve!);
    _scale = Tween<double>(
      begin: widget.scaleBegin,
      end: 1.0,
    ).animate(_motionCurve!);
    _fade = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(_fadeCurve!);
  }

  @override
  void didUpdateWidget(_CachedModalTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation ||
        widget.slideBegin != oldWidget.slideBegin ||
        widget.scaleBegin != oldWidget.scaleBegin ||
        widget.curve != oldWidget.curve) {
      _detachStatusListener(oldWidget);
      _disposeCurves();
      _attachStatusListener();
    }
    _ensureAnimations();
  }

  void _disposeCurves() {
    _motionCurve?.dispose();
    _fadeCurve?.dispose();
    _motionCurve = null;
    _fadeCurve = null;
  }

  @override
  void dispose() {
    _detachStatusListener();
    _disposeCurves();
    _animatingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    _ensureAnimations();

    final Widget surface = widget.useGlassBacking
        ? Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(
                child: ValueListenableBuilder<bool>(
                  valueListenable: _animatingNotifier,
                  builder: (context, isAnimating, child) =>
                      isAnimating ? child! : const SizedBox.shrink(),
                  child: const IgnorePointer(
                    child: _TransitionGlassBacking(),
                  ),
                ),
              ),
              RepaintBoundary(child: widget.child),
            ],
          )
        : RepaintBoundary(child: widget.child);

    Widget result = ScaleTransition(
      scale: _scale!,
      child: surface,
    );
    if (widget.slideBegin != Offset.zero) {
      result = SlideTransition(
        position: _slide!,
        child: result,
      );
    }
    if (widget.useFade) {
      result = FadeTransition(
        opacity: _fade!,
        child: result,
      );
    }
    return result;
  }
}

/// Chuyển cảnh vào app kiểu Feathered Silk Mist Reveal (Sương sáng tan mềm):
/// - Màn hình đích (`LiquidGlass`) giữ nguyên `opacity = 1.0` và tỷ lệ `1:1`
///   (0 `FadeTransition`, 0 `ScaleTransition` để không gây `saveLayer`/resample).
/// - Lớp sương Sapphire + ánh Sen Hồng/Băng Lam tán rộng với biên gradient mờ êm
///   (không cắt mép cứng `evenOdd`, không viền kẻ cứng), tan mượt như nước.
class _CachedAppEntryTransition extends StatefulWidget {
  const _CachedAppEntryTransition({
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  State<_CachedAppEntryTransition> createState() =>
      _CachedAppEntryTransitionState();
}

class _CachedAppEntryTransitionState extends State<_CachedAppEntryTransition> {
  CurvedAnimation? _mistCurve;
  final ValueNotifier<bool> _animatingNotifier = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _ensureAnimations();
    _attachListener();
  }

  void _onStatusChanged(AnimationStatus status) {
    final active =
        status == AnimationStatus.forward || status == AnimationStatus.reverse;
    if (active != _animatingNotifier.value && mounted) {
      _animatingNotifier.value = active;
    }
  }

  void _attachListener() {
    widget.animation.addStatusListener(_onStatusChanged);
    final st = widget.animation.status;
    _animatingNotifier.value =
        st == AnimationStatus.forward || st == AnimationStatus.reverse;
  }

  void _detachListener([_CachedAppEntryTransition? target]) {
    (target ?? widget).animation.removeStatusListener(_onStatusChanged);
  }

  void _ensureAnimations() {
    if (_mistCurve != null) return;
    _mistCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Cubic(0.25, 0.85, 0.35, 1.0),
      reverseCurve: Curves.easeInOutSine,
    );
  }

  @override
  void didUpdateWidget(_CachedAppEntryTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation) {
      _detachListener(oldWidget);
      _mistCurve?.dispose();
      _mistCurve = null;
      _attachListener();
    }
    _ensureAnimations();
  }

  @override
  void dispose() {
    _detachListener();
    _mistCurve?.dispose();
    _animatingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppMotion.isReduceMotion(context)) {
      return widget.child;
    }
    _ensureAnimations();
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: widget.child),
        Positioned.fill(
          child: IgnorePointer(
            child: ValueListenableBuilder<bool>(
              valueListenable: _animatingNotifier,
              builder: (context, active, _) {
                if (!active) return const SizedBox.shrink();
                return CustomPaint(
                  painter: _SilkenMistRevealPainter(progress: _mistCurve!),
                  size: Size.infinite,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _SilkenMistRevealPainter extends CustomPainter {
  const _SilkenMistRevealPainter({required this.progress})
      : super(repaint: progress);

  final Animation<double> progress;

  static final Paint _mistPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value.clamp(0.0, 1.0);
    if (t >= 0.995 || size.isEmpty) return;

    final rect = Offset.zero & size;
    final outerOpacity = (1.0 - Curves.easeInOutSine.transform(t)) * 0.92;
    if (outerOpacity <= 0.004) return;

    // Biên trong suốt nở rộng kèm dải sương chuyển tiếp rất rộng (~38% bán kính)
    final clearStop = (t * 1.18 - 0.32).clamp(0.0, 0.95);
    final softStop = (clearStop + 0.16).clamp(clearStop, 0.98);
    final bloomStop = (softStop + 0.22).clamp(softStop, 1.0);

    _mistPaint.shader = RadialGradient(
      center: const Alignment(0.0, -0.12),
      radius: 0.95 + (1.15 * t),
      colors: [
        const Color(0x00F4F8FF),
        const Color(0xFFE0F2FE).withValues(alpha: 0.45 * outerOpacity),
        const Color(0xFFFCE7F3).withValues(alpha: 0.55 * outerOpacity),
        const Color(0xFFF4F8FF).withValues(alpha: outerOpacity),
      ],
      stops: [clearStop, softStop, bloomStop, 1.0],
    ).createShader(rect);

    canvas.drawRect(rect, _mistPaint);
  }

  @override
  bool shouldRepaint(covariant _SilkenMistRevealPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Các kiểu chuyển trang tùy biến chuyên sâu cho các tác vụ đặc biệt (Bottom Sheet, QR, Tìm kiếm, Hoàn tất)
abstract final class AppPageTransitions {
  // Đường cong chuyển động êm dịu đồng nhất cho toàn app
  static const Curve fluidCurve = Cubic(0.22, 0.96, 0.36, 1.0);

  /// Hiệu ứng tan sương mềm mại từ Splash vào màn Đăng nhập hoặc Trang chủ
  /// mà không bọc `Opacity` hay `ScaleTransition` lên cây `LiquidGlass`.
  static Page<T> appEntryReveal<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 500),
  }) {
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return _CachedAppEntryTransition(
          animation: animation,
          child: child,
        );
      },
    );
  }

  /// Trên iOS luôn trả về [CupertinoPage] để giữ gesture vuốt-mép-trái quay lại.
  /// Các hiệu ứng tùy biến chỉ áp dụng cho nền tảng khác.
  static bool get _useNativeIosPage =>
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Hiệu ứng mở Tìm kiếm (Search Transition):
  /// Trượt nhẹ 10% từ dưới lên và phóng nhẹ (0.96 -> 1.0), tái sử dụng curve mỗi frame.
  static Page<T> searchTransition<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return _CachedModalTransition(
          animation: animation,
          slideBegin: const Offset(0.0, 0.10),
          scaleBegin: 0.96,
          curve: fluidCurve,
          useFade: false,
          child: child,
        );
      },
    );
  }

  /// Hiệu ứng trượt từ dưới lên (Modal Slide Up) cho QR Scanner, My QR, Bộ lọc.
  static Page<T> modalSlideUp<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 320),
    bool useGlassBacking = false,
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 240),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return _CachedModalTransition(
          animation: animation,
          slideBegin: const Offset(0.0, 0.24),
          scaleBegin: 0.96,
          curve: fluidCurve,
          useFade: false,
          useGlassBacking: useGlassBacking,
          child: child,
        );
      },
    );
  }

  /// Hiệu ứng Phóng to & Hòa tan (Celebration Zoom) cho màn hình hoàn tất giao dịch.
  static Page<T> celebrationZoom<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 340),
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 240),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return _CachedModalTransition(
          animation: animation,
          slideBegin: Offset.zero,
          scaleBegin: 0.94,
          curve: AppPageTransitions.fluidCurve,
          useFade: true,
          useGlassBacking: true,
          child: child,
        );
      },
    );
  }
}
