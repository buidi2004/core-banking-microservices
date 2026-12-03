import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';

/// Nền shader "Mesh drift" Obsidian chuyển động mượt mà. Đặt phía sau nội dung bằng Stack.
class ShaderBackground extends StatefulWidget {
  const ShaderBackground({super.key, this.child});

  final Widget? child;

  @override
  State<ShaderBackground> createState() => _ShaderBackgroundState();
}

class _ShaderBackgroundState extends State<ShaderBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  ui.FragmentProgram? _program;
  ui.FragmentShader? _shader;
  late final Ticker _ticker;
  final ValueNotifier<double> _timeNotifier = ValueNotifier<double>(0);
  bool _lifecycleResumed = true;
  bool _tickerModeEnabled = true;
  bool _isKeyboardOpen = false;
  bool _reduceMotion = false;
  double _dpr = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((elapsed) {
      _timeNotifier.value = (elapsed.inMicroseconds / 1e6) * 0.73;
    });

    ui.FragmentProgram.fromAsset('shaders/mesh_drift.frag').then((p) {
      if (mounted) {
        setState(() {
          _program = p;
          _shader?.dispose();
          _shader = p.fragmentShader();
        });
      }
    }).catchError((_) {
      // Graceful fallback cho môi trường test hoặc thiết bị chưa nạp shader
    });
  }

  void _syncTicker() {
    final shouldRun = _lifecycleResumed &&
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
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tickerModeEnabled = TickerMode.of(context);
    _reduceMotion = AppMotion.isReduceMotion(context);
    _dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
    _isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    _syncTicker();
  }

  // Tạm dừng khi app vào nền để tiết kiệm pin/GPU
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _timeNotifier.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ShaderPainter(_program, _shader, _timeNotifier, _dpr),
        child: widget.child ?? const SizedBox.expand(),
      ),
    );
  }
}

class _ShaderPainter extends CustomPainter {
  _ShaderPainter(this.program, this.shader, this.timeNotifier, this.dpr)
      : super(repaint: timeNotifier);

  final ui.FragmentProgram? program;
  final ui.FragmentShader? shader;
  final ValueNotifier<double> timeNotifier;
  final double dpr;

  static final Paint _shaderPaint = Paint();
  Size? _lastFallbackSize;
  Paint? _fallbackPaint;

  @override
  void paint(Canvas canvas, Size size) {
    final activeShader = shader;
    if (activeShader == null) {
      // Fallback nền Obsidian Full Black khi chưa load shader
      if (_lastFallbackSize != size || _fallbackPaint == null) {
        _lastFallbackSize = size;
        _fallbackPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF000000),
              Color(0xFF050508),
              Color(0xFF0C0D12),
            ],
          ).createShader(Offset.zero & size);
      }
      canvas.drawRect(Offset.zero & size, _fallbackPaint!);
      return;
    }
    final views = ui.PlatformDispatcher.instance.views;
    final fullDpr = views.isNotEmpty ? views.first.devicePixelRatio : dpr;
    activeShader
      ..setFloat(0, size.width * fullDpr)
      ..setFloat(1, size.height * fullDpr)
      ..setFloat(2, timeNotifier.value);
    _shaderPaint.shader = activeShader;
    canvas.drawRect(Offset.zero & size, _shaderPaint);
  }

  @override
  bool shouldRepaint(covariant _ShaderPainter old) =>
      old.program != program || old.shader != shader || old.dpr != dpr;
}
