import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';

/// Widget văn bản xoay vòng mượt mà với hiệu ứng trượt dọc (Vertical Slide) kết hợp mờ dần (Fade).
/// Thường dùng cho placeholder thanh tìm kiếm thông minh trong ứng dụng ngân hàng.
class AnimatedHintTicker extends StatefulWidget {
  final List<String> hints;
  final Duration interval;
  final Duration animationDuration;
  final TextStyle? textStyle;
  final ValueChanged<int>? onIndexChanged;

  const AnimatedHintTicker({
    super.key,
    required this.hints,
    this.interval = const Duration(milliseconds: 3500),
    this.animationDuration = const Duration(milliseconds: 350),
    this.textStyle,
    this.onIndexChanged,
  });

  @override
  State<AnimatedHintTicker> createState() => AnimatedHintTickerState();
}

class AnimatedHintTickerState extends State<AnimatedHintTicker>
    with WidgetsBindingObserver {
  int _currentIndex = 0;
  Timer? _timer;
  bool _tickerEnabled = true;
  bool _lifecycleResumed = true;

  int get currentIndex => _currentIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _syncTimer() {
    final enabled = _lifecycleResumed &&
        TickerMode.of(context) &&
        !AppMotion.isDisableAnimations(context);
    if (enabled == _tickerEnabled && (_timer != null || !enabled)) return;
    _tickerEnabled = enabled;
    if (enabled) {
      _startTimer();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _lifecycleResumed) return;
    _lifecycleResumed = resumed;
    if (mounted) _syncTimer();
  }

  void _startTimer() {
    if (!_tickerEnabled || widget.hints.length <= 1) return;
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % widget.hints.length;
      });
      widget.onIndexChanged?.call(_currentIndex);
    });
  }

  @override
  void didUpdateWidget(covariant AnimatedHintTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hints != widget.hints ||
        oldWidget.interval != widget.interval) {
      _startTimer();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.hints.isEmpty) return const SizedBox.shrink();

    final currentText = widget.hints[_currentIndex];
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    return ClipRect(
      child: AnimatedSwitcher(
        duration: disable
            ? Duration.zero
            : (reduce ? AppMotion.fadeDuration : widget.animationDuration),
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: Alignment.centerLeft,
            children: <Widget>[
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          );
        },
        transitionBuilder: (child, animation) {
          if (reduce) {
            return FadeTransition(opacity: animation, child: child);
          }
          final isCurrent = child.key == ValueKey<int>(_currentIndex);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: isCurrent
                  ? Tween<Offset>(
                      begin: const Offset(0.0, 0.6),
                      end: Offset.zero,
                    ).animate(CurvedAnimation(
                      parent: animation,
                      curve: AppMotion.enterCurve,
                    ))
                  : Tween<Offset>(
                      begin: const Offset(0.0, -0.6),
                      end: Offset.zero,
                    ).animate(CurvedAnimation(
                      parent: animation,
                      curve: AppMotion.exitCurve,
                    )),
              child: child,
            ),
          );
        },
        child: Text(
          currentText,
          key: ValueKey<int>(_currentIndex),
          style: widget.textStyle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
