import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bộ chuyển trang cao cấp chuẩn Apple Fintech (Apple Fluid Deceleration + Spatial Depth Parallax):
/// - Chuyển động êm ái, nhịp độ vừa phải (Cinematic Smooth Pacing) để cảm nhận rõ độ sâu không gian
/// - Màn hình mới trượt vào kết hợp dải đổ bóng quang học mép trái (Edge Drop Shadow)
/// - Màn hình cũ lùi thị sai (Slide Out -10%), co nhẹ chiều sâu 3D (Scale 0.94) và mờ nhẹ (Opacity 0.80)
/// - Đường cong chuyển động Cubic(0.16, 1.0, 0.3, 1.0) chuẩn Apple thế hệ mới: êm mượt, không giật cục
class SmoothFintechPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothFintechPageTransitionsBuilder();

  // Đường cong gia tốc chuyển động mượt mà êm dịu (Fluid Smooth Deceleration)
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
      animation: animation,
      secondaryAnimation: secondaryAnimation,
      child: child,
    );
  }
}

/// Cây transition được build MỘT LẦN và tái sử dụng giữa các frame.
///
/// Framework (`_PageTransitionsThemeTransitions`) gọi [buildTransitions] lại
/// mỗi frame animation. Bản cũ tạo mới CurvedAnimation/Tween/Stack/gradient
/// mỗi frame → 14–21 widget rebuild/frame cho cả 2 trang + relayout Stack
/// (audit: pop frame#0 nặng 2–5× frame thường, nguyên nhân bị "lag nhẹ").
/// Bản này cache toàn bộ cây: khi build trả về chính widget instance cũ,
/// Element bỏ qua rebuild và SlideTransition/FadeTransition chỉ cập nhật
/// transform/opacity layer — giống hệt cách Material Zoom tự tối ưu.
/// Tween/curve/duration giữ nguyên 100% so với bản cũ (giống hệt về hình ảnh).
class _SmoothFintechTransition extends StatefulWidget {
  const _SmoothFintechTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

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
  CurvedAnimation? _fadeIn;
  Widget? _cachedTree;

  @override
  void initState() {
    super.initState();
    _cachedTree = _buildTree();
  }

  @override
  void didUpdateWidget(_SmoothFintechTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nội dung trang đổi (setState trong page) hoặc route được tái sử dụng
    // với animation khác → dựng lại cache đúng một lần, không phải mỗi frame.
    if (widget.child != oldWidget.child ||
        widget.animation != oldWidget.animation ||
        widget.secondaryAnimation != oldWidget.secondaryAnimation) {
      _disposeCurves();
      _cachedTree = _buildTree();
    }
  }

  void _disposeCurves() {
    _primaryCurve?.dispose();
    _secondaryCurve?.dispose();
    _fadeIn?.dispose();
    _primaryCurve = null;
    _secondaryCurve = null;
    _fadeIn = null;
  }

  Widget _buildTree() {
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
    _fadeIn = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
    );

    // 1. Màn hình mới tiến vào: Trượt từ phải 30% + Fade in từ 0.10 lên 1.0
    final slideIn = Tween<Offset>(
      begin: const Offset(0.30, 0.0),
      end: Offset.zero,
    ).animate(_primaryCurve!);

    final fadeIn = Tween<double>(
      begin: 0.10,
      end: 1.0,
    ).animate(_fadeIn!);

    // 2. Màn hình cũ lùi về sau (Spatial Depth Push-Back):
    // Trượt lùi -10% + Co nhẹ về 0.94 + Mờ nhẹ xuống 80%
    final parallaxSlideOut = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.10, 0.0),
    ).animate(_secondaryCurve!);

    final parallaxScaleOut = Tween<double>(
      begin: 1.0,
      end: 0.94,
    ).animate(_secondaryCurve!);

    final parallaxFadeOut = Tween<double>(
      begin: 1.0,
      end: 0.80,
    ).animate(_secondaryCurve!);

    // RepaintBoundary đầu cây: nội dung tĩnh của trang không bị vẽ lại khi
    // trang bên cạnh đang animate (pop cách ly repaint 2 trang với nhau).
    return RepaintBoundary(
      child: SlideTransition(
        position: parallaxSlideOut,
        child: ScaleTransition(
          scale: parallaxScaleOut,
          child: FadeTransition(
            opacity: parallaxFadeOut,
            child: SlideTransition(
              position: slideIn,
              child: FadeTransition(
                opacity: fadeIn,
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    widget.child,
                    // Đổ bóng quang học mép trái tạo cảm giác chiều sâu nổi khối
                    // — tĩnh 100% nên bọc RepaintBoundary: gradient chỉ raster
                    // một lần, các frame sau chỉ composite layer với transform mới.
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: 18,
                      child: IgnorePointer(
                        child: RepaintBoundary(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                colors: [
                                  Colors.black.withOpacity(0.14),
                                  Colors.black.withOpacity(0.04),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.45, 1.0],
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
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Tôn trọng thiết lập "Giảm chuyển động" (Reduce Motion) của iOS/Android.
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    // Trả về chính instance đã cache → Element.updateChild thấy widget giống
    // hệt frame trước và bỏ qua toàn bộ rebuild của cây transition.
    return _cachedTree!;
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
  /// Nhịp độ 460ms chậm rãi, mượt mà kết hợp trượt nhẹ 10% từ dưới lên và phóng nhẹ (0.96 -> 1.0)
  static Page<T> searchTransition<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 460),
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 360),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
          return child;
        }
        final curve = CurvedAnimation(
          parent: animation,
          curve: fluidCurve,
          reverseCurve: Curves.easeInCubic,
        );

        final slide = Tween<Offset>(
          begin: const Offset(0.0, 0.10),
          end: Offset.zero,
        ).animate(curve);

        final scale = Tween<double>(
          begin: 0.96,
          end: 1.0,
        ).animate(curve);

        final fade = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.70, curve: Curves.easeOut),
        ));

        return SlideTransition(
          position: slide,
          child: ScaleTransition(
            scale: scale,
            child: FadeTransition(
              opacity: fade,
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Hiệu ứng trượt từ dưới lên (Modal Slide Up) cho QR Scanner, My QR, Bộ lọc
  static Page<T> modalSlideUp<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 460),
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 360),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
          return child;
        }
        final curve = CurvedAnimation(
          parent: animation,
          curve: fluidCurve,
          reverseCurve: Curves.easeInCubic,
        );

        final slideUp = Tween<Offset>(
          begin: const Offset(0.0, 0.28),
          end: Offset.zero,
        ).animate(curve);

        final fadeIn = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
        ));

        final scaleIn = Tween<double>(
          begin: 0.94,
          end: 1.0,
        ).animate(curve);

        return SlideTransition(
          position: slideUp,
          child: FadeTransition(
            opacity: fadeIn,
            child: ScaleTransition(
              scale: scaleIn,
              child: child,
            ),
          ),
        );
      },
    );
  }

  /// Hiệu ứng Phóng to & Hòa tan (Celebration Zoom) cho màn hình hoàn tất giao dịch
  static Page<T> celebrationZoom<T>({
    required Widget child,
    required LocalKey key,
    Duration duration = const Duration(milliseconds: 500),
  }) {
    if (_useNativeIosPage) {
      return CupertinoPage<T>(key: key, child: child);
    }
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: const Duration(milliseconds: 360),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
          return child;
        }
        final curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );

        final scale = Tween<double>(
          begin: 0.88,
          end: 1.0,
        ).animate(curve);

        final fadeIn = Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.60, curve: Curves.easeOut),
        ));

        return ScaleTransition(
          scale: scale,
          child: FadeTransition(
            opacity: fadeIn,
            child: child,
          ),
        );
      },
    );
  }
}
