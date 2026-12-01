import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bộ chuyển trang chuẩn Apple Fintech (Apple Fluid Deceleration + Spatial Parallax):
/// - Màn hình mới trượt vào mượt mà trên nền ảnh kính đồng nhất, không đè chữ/glass 2 màn lúc trượt
/// - Màn hình cũ lùi thị sai ngang (-18%) thuần GPU transform (không ScaleTransition làm resample Liquid Glass)
/// - Khi màn hình đứng yên hoàn toàn, bỏ hết lớp phủ/shadow thừa để chỉ còn RepaintBoundary gọn nhẹ
/// - Không bọc FadeTransition/Opacity lên toàn bộ màn hình chứa Liquid Glass / BackdropFilter
class SmoothFintechPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothFintechPageTransitionsBuilder();

  static const Curve _fluidCurve = Cubic(0.16, 1.0, 0.3, 1.0);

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
    return RepaintBoundary(
      child: Image.asset(
        'assets/images/glass_background_pattern.png',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 720,
        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE0E2E1)),
      ),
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
      reverseCurve: Curves.easeInCubic,
    );
    _secondaryCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: SmoothFintechPageTransitionsBuilder._fluidCurve,
      reverseCurve: Curves.easeInCubic,
    );
    _shadowCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
    );

    _slideIn = Tween<Offset>(
      begin: const Offset(0.30, 0.0),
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
    required this.child,
  });

  final Animation<double> animation;
  final Offset slideBegin;
  final double scaleBegin;
  final Curve curve;
  final bool useFade;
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

  @override
  void initState() {
    super.initState();
    _ensureAnimations();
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
      _disposeCurves();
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
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    _ensureAnimations();

    Widget result = ScaleTransition(
      scale: _scale!,
      child: RepaintBoundary(child: widget.child),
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

/// Các kiểu chuyển trang tùy biến chuyên sâu cho các tác vụ đặc biệt (Bottom Sheet, QR, Tìm kiếm, Hoàn tất)
abstract final class AppPageTransitions {
  // Đường cong chuyển động êm dịu đồng nhất cho toàn app
  static const Curve fluidCurve = Cubic(0.16, 1.0, 0.3, 1.0);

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
          scaleBegin: 0.90,
          curve: Curves.easeOutBack,
          useFade: true,
          child: child,
        );
      },
    );
  }
}
