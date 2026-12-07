import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme_notifier.dart';
import '../../core/theme/app_theme_presets.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'crimson_aura_background.dart';

/// Nền toàn ứng dụng hỗ trợ chuyển đổi linh hoạt giữa ảnh kính mặc định
/// (`glass_background_pattern.webp`) và nền Mesh Gradient động theo chủ đề.
class ThemeMeshBackground extends StatelessWidget {
  const ThemeMeshBackground({
    super.key,
    this.forceMesh,
    this.colorsOverride,
    this.animate = true,
  });

  /// Biên dịch trước `shaders/theme_mesh.frag` lúc khởi động để tránh khựng frame đầu.
  static Future<ui.FragmentProgram?> prewarmShader() {
    return _AnimatedThemeMeshCanvasState.ensureProgram();
  }

  /// Nếu null, tự đồng bộ theo [AppThemeNotifier.themeNotifier].
  final bool? forceMesh;

  /// Cho phép truyền trực tiếp 4 màu mesh (dùng trong ô xem trước Cài đặt).
  final List<Color>? colorsOverride;

  /// Bật chuyển động trôi nhẹ; tắt khi chỉ cần xem trước tĩnh gọn nhẹ.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeState>(
      valueListenable: AppThemeNotifier.themeNotifier,
      builder: (context, themeState, _) {
        final useMesh = forceMesh ?? themeState.useMeshBackground;
        final isDark = themeState.isDarkMode && colorsOverride == null;
        if (isDark && forceMesh == null) {
          // Chế độ tối luôn dùng đúng dãy màu nền Đêm Đỏ Hào Quang từ ảnh mẫu
          // (#000000 -> #140000 -> #800002 -> #FB0208) cho toàn bộ ứng dụng.
          return CrimsonAuraBackground(
            key: const ValueKey('theme_dark_crimson_aura'),
            showOrb: false,
            animate: animate && useMesh,
          );
        }
        final rawColors = colorsOverride ?? themeState.tokens.meshColors;
        final colors = rawColors.length >= 3
            ? rawColors
            : SenThemeTokens.classicSapphire.meshColors;
        if (!useMesh) {
          final isClassic = colorsOverride == null &&
              themeState.presetId == AppThemePresets.defaultPresetId;
          final basePattern = Image.asset(
            'assets/images/glass_background_pattern.webp',
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            cacheWidth: 720,
          );
          if (isClassic) return basePattern;
          return RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                basePattern,
                DecoratedBox(
                  key: const ValueKey('theme_glass_tint_wash'),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        colors[0].withValues(alpha: 0.72),
                        colors[1].withValues(alpha: 0.66),
                        colors[2].withValues(alpha: 0.76),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        if (!animate) {
          return RepaintBoundary(
            child: DecoratedBox(
              key: const ValueKey('theme_mesh_static_preview'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors.length >= 3
                      ? [colors[0], colors[1], colors[2], colors.last]
                      : colors,
                ),
              ),
              child: const SizedBox.expand(),
            ),
          );
        }
        return _AnimatedThemeMeshCanvas(
          colors: colors,
          animate: animate,
        );
      },
    );
  }
}

class _AnimatedThemeMeshCanvas extends StatefulWidget {
  const _AnimatedThemeMeshCanvas({
    required this.colors,
    required this.animate,
  });

  final List<Color> colors;
  final bool animate;

  @override
  State<_AnimatedThemeMeshCanvas> createState() =>
      _AnimatedThemeMeshCanvasState();
}

class _AnimatedThemeMeshCanvasState extends State<_AnimatedThemeMeshCanvas>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static ui.FragmentProgram? _cachedProgram;
  static Future<ui.FragmentProgram?>? _programFuture;

  static Future<ui.FragmentProgram?> ensureProgram() {
    if (_cachedProgram != null) {
      return SynchronousFuture<ui.FragmentProgram?>(_cachedProgram);
    }
    return _programFuture ??=
        ui.FragmentProgram.fromAsset('shaders/theme_mesh.frag')
            .then<ui.FragmentProgram?>((p) {
              _cachedProgram = p;
              return p;
            })
            .catchError((_) => null)
            .whenComplete(() => _programFuture = null);
  }

  ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  late final AnimationController _colorMorphController;
  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0.0);
  late final Listenable _repaintListenable;
  int _lastTickUs = 0;

  late List<Color> _fromColors;
  late List<Color> _toColors;

  bool _lifecycleResumed = true;
  bool _tickerModeEnabled = true;
  bool _isKeyboardOpen = false;
  bool _reduceMotion = false;
  double _dpr = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _fromColors = _normalizeColors(widget.colors);
    _toColors = _fromColors;

    _colorMorphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );

    _ticker = createTicker((elapsed) {
      final nowUs = elapsed.inMicroseconds;
      // Giới hạn ~30fps cho dải mesh trôi chậm để giảm tải fragment shader và
      // tránh ép LiquidGlass / GlassTabBar tái chụp backdrop 60-120 lần/giây.
      if (_lastTickUs != 0 && nowUs - _lastTickUs < 32000) return;
      _lastTickUs = nowUs;
      _timeNotifier.value = nowUs / 1e6;
    });

    _repaintListenable =
        Listenable.merge(<Listenable>[_timeNotifier, _colorMorphController]);

    ensureProgram().then((p) {
      if (mounted && p != null) {
        setState(() {
          _program = p;
          _shader?.dispose();
          _shader = p.fragmentShader();
        });
      }
    });
  }

  List<Color> _normalizeColors(List<Color> source) {
    if (source.length >= 4) return source.sublist(0, 4);
    final base = SenThemeTokens.classicSapphire.meshColors;
    return List<Color>.generate(
      4,
      (i) => i < source.length ? source[i] : base[i],
      growable: false,
    );
  }

  List<Color> _currentInterpolatedColors() {
    final t = Curves.easeInOutCubic.transform(_colorMorphController.value);
    if (t >= 1.0) return _toColors;
    return List<Color>.generate(
      4,
      (i) => Color.lerp(_fromColors[i], _toColors[i], t)!,
      growable: false,
    );
  }

  void _syncTicker() {
    final shouldRun = widget.animate &&
        _lifecycleResumed &&
        _tickerModeEnabled &&
        !_isKeyboardOpen &&
        !_reduceMotion;
    if (shouldRun && !_ticker.isActive) {
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedThemeMeshCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextColors = _normalizeColors(widget.colors);
    if (!_listEquals(nextColors, _toColors)) {
      _fromColors = _currentInterpolatedColors();
      _toColors = nextColors;
      if (AppMotion.isDisableAnimations(context)) {
        _colorMorphController.value = 1.0;
      } else {
        _colorMorphController.forward(from: 0.0);
      }
    }
    _syncTicker();
  }

  bool _listEquals(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerModeEnabled = TickerMode.of(context);
    _reduceMotion = AppMotion.isReduceMotion(context);
    _dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    _isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _colorMorphController.dispose();
    _timeNotifier.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Không bọc AnimatedBuilder quanh CustomPaint — màu và thời gian được đọc
    // trực tiếp trong paint() qua Listenable.merge để tránh rebuild widget tree.
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ThemeMeshPainter(
          program: _program,
          shader: _shader,
          timeNotifier: _timeNotifier,
          dpr: _dpr,
          colorResolver: _currentInterpolatedColors,
          repaint: _repaintListenable,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ThemeMeshPainter extends CustomPainter {
  _ThemeMeshPainter({
    required this.program,
    required this.shader,
    required this.timeNotifier,
    required this.dpr,
    required this.colorResolver,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final ui.FragmentProgram? program;
  final ui.FragmentShader? shader;
  final ValueNotifier<double> timeNotifier;
  final double dpr;
  final List<Color> Function() colorResolver;

  static final Paint _shaderPaint = Paint();
  final Paint _basePaint = Paint();
  final List<Paint> _blobPaints =
      List<Paint>.generate(4, (_) => Paint(), growable: false);

  Size? _cachedBaseSize;
  Color? _cachedC0;
  Color? _cachedC1;
  Color? _cachedC2;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = colorResolver();
    final activeShader = shader;
    if (activeShader != null) {
      activeShader
        ..setFloat(0, size.width * dpr)
        ..setFloat(1, size.height * dpr)
        ..setFloat(2, timeNotifier.value);

      // Truyền 4 màu (uColor0..uColor3) ở các chỉ số float 3..14
      var idx = 3;
      for (final c in colors) {
        activeShader
          ..setFloat(idx++, c.r)
          ..setFloat(idx++, c.g)
          ..setFloat(idx++, c.b);
      }
      _shaderPaint.shader = activeShader;
      canvas.drawRect(Offset.zero & size, _shaderPaint);
      return;
    }

    // Fallback CustomPainter (test environment hoặc thiết bị chưa nạp shader)
    final rect = Offset.zero & size;
    if (_cachedBaseSize != size ||
        _cachedC0 != colors[0] ||
        _cachedC1 != colors[1] ||
        _cachedC2 != colors[2]) {
      _cachedBaseSize = size;
      _cachedC0 = colors[0];
      _cachedC1 = colors[1];
      _cachedC2 = colors[2];
      _basePaint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [colors[0], colors[1], colors[2]],
      ).createShader(rect);
    }
    canvas.drawRect(rect, _basePaint);

    final t = timeNotifier.value * 0.35;
    final centers = [
      Offset(
        size.width * (0.28 + 0.08 * math.sin(t * 0.6)),
        size.height * (0.22 + 0.06 * math.cos(t * 0.5)),
      ),
      Offset(
        size.width * (0.76 + 0.08 * math.cos(t * 0.5 + 1.2)),
        size.height * (0.30 + 0.07 * math.sin(t * 0.7 + 0.8)),
      ),
      Offset(
        size.width * (0.26 + 0.09 * math.sin(t * 0.4 + 2.3)),
        size.height * (0.78 + 0.06 * math.cos(t * 0.6 + 1.7)),
      ),
      Offset(
        size.width * (0.78 + 0.08 * math.cos(t * 0.6 + 3.4)),
        size.height * (0.74 + 0.07 * math.sin(t * 0.5 + 2.5)),
      ),
    ];

    final blobRadius = math.max(size.width, size.height) * 0.55;
    for (int i = 0; i < 4; i++) {
      _blobPaints[i].shader = RadialGradient(
        colors: [
          colors[i].withValues(alpha: 0.72),
          colors[i].withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: centers[i], radius: blobRadius),
      );
      canvas.drawCircle(centers[i], blobRadius, _blobPaints[i]);
    }
  }

  @override
  bool shouldRepaint(covariant _ThemeMeshPainter oldDelegate) =>
      oldDelegate.program != program || oldDelegate.dpr != dpr;
}
