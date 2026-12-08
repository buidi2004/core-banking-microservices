import 'dart:async';
import 'dart:math' as math;

import 'package:cross_file/cross_file.dart' show XFile;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ekyc_models.dart';
import 'face_id_ring_painter.dart';
import 'native_camera_controller.dart';

export 'package:cross_file/cross_file.dart' show XFile;
export 'face_id_ring_painter.dart';
export 'native_camera_controller.dart';

/// Painter vẽ khung phủ đen mờ và đục lỗ bầu dục vector bằng PathFillType.evenOdd.
/// Hoạt động 100% trong suốt mượt mà trên cả Skia và Impeller (Android Vulkan / iOS Metal).
/// Giữ nguyên để tương thích ngược với các caller/test hiện có; màn quét chính
/// sử dụng [FaceIdCircleRingPainter] chuẩn vòng tròn iPhone Face ID.
class BiometricOvalCutoutPainter extends CustomPainter {
  final Rect ovalRect;
  final Color overlayColor;
  final Color borderColor;
  final double borderWidth;

  const BiometricOvalCutoutPainter({
    required this.ovalRect,
    this.overlayColor = const Color(0xB3000000), // 70% black
    this.borderColor = const Color(0xFF00E5FF),
    this.borderWidth = 2.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final path = Path()
      ..addRect(bgRect)
      ..addOval(ovalRect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(path, Paint()..color = overlayColor);

    // Viền dạ quang neon bao quanh lỗ đục
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;
    canvas.drawOval(ovalRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant BiometricOvalCutoutPainter oldDelegate) {
    return oldDelegate.ovalRect != ovalRect ||
        oldDelegate.overlayColor != overlayColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderWidth != borderWidth;
  }
}

/// Tính hình chữ nhật hiển thị Camera Texture đúng tỷ lệ gốc (không bị `BoxFit.cover`
/// zoom-crop ~1.62x trên màn hình 20:9), đồng thời căn tâm nhận diện (0.5, 0.45) của
/// LivenessAnalyzer trùng khớp 1:1 với tâm vòng tròn Face ID.
@visibleForTesting
Rect computeFacePreviewRect({
  required Size viewport,
  required Offset circleCenter,
  required double circleRadius,
  required double previewWidth,
  required double previewHeight,
}) {
  final safeW = previewWidth > 0 ? previewWidth : viewport.width;
  final safeH = previewHeight > 0 ? previewHeight : viewport.height;
  final aspect = safeW / safeH;

  var displayW = (circleRadius * 2.0) / 0.68;
  var displayH = displayW / aspect;

  final minCoverage = circleRadius + 4.0;
  if (displayW / 2.0 < minCoverage) {
    displayW = minCoverage * 2.0;
    displayH = displayW / aspect;
  }
  if (displayH * 0.45 < minCoverage) {
    displayH = minCoverage / 0.45;
    displayW = displayH * aspect;
  }
  if (displayH * 0.55 < minCoverage) {
    displayH = minCoverage / 0.55;
    displayW = displayH * aspect;
  }

  final left = circleCenter.dx - displayW / 2.0;
  final top = circleCenter.dy - displayH * 0.45;
  return Rect.fromLTWH(left, top, displayW, displayH);
}

class EkycCameraView extends StatefulWidget {
  final Function(XFile bestFrame)? onCompleted;
  final void Function(
    XFile bestFrame,
    List<Uint8List> auxFrames,
    List<String> completedChallenges,
  )? onCompletedWithDetails;
  final void Function(
    XFile bestFrame,
    List<Uint8List> auxFrames,
    List<String> completedChallenges,
    Map<String, dynamic> cameraAttestation,
  )? onCompletedWithAttestation;
  final void Function(NativeVerificationBundle bundle)? onCompletedWithBundle;
  final List<LivenessChallenge>? challenges;
  final String? ekycSessionId;
  final Map<String, dynamic>? qualityConfig;
  final String? playIntegrityToken;
  final VoidCallback? onCancel;
  final String? title;

  @visibleForTesting
  final NativeCameraClient? cameraClient;

  const EkycCameraView({
    super.key,
    this.onCompleted,
    this.onCompletedWithDetails,
    this.onCompletedWithAttestation,
    this.onCompletedWithBundle,
    this.challenges,
    this.ekycSessionId,
    this.qualityConfig,
    this.playIntegrityToken,
    this.onCancel,
    this.title,
    this.cameraClient,
  });

  @override
  State<EkycCameraView> createState() => _EkycCameraViewState();
}

class _EkycCameraViewState extends State<EkycCameraView>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static int _viewSessionSeq = 0;

  static const Set<String> _repositionHintCodes = {
    'NOT_IN_OVAL',
    'TOO_FAR',
    'TOO_CLOSE',
    'PITCH_HIGH',
    'PITCH_LOW',
    'ROLL_TILTED',
    'OCCLUDED',
    'MULTIPLE_FACES',
    'WRONG_TURN_DIRECTION',
    'TOO_DARK',
    'OVEREXPOSED',
    'BACKLIGHT_UNEVEN',
    'TOO_BLURRY',
  };

  late final NativeCameraClient _client;
  late final String _viewSessionId;
  StreamSubscription<NativeCameraEvent>? _eventSub;
  NativeCameraSessionInfo? _session;
  Future<void> _lifecycleChain = Future<void>.value();

  late final AnimationController _sweepController;
  late final AnimationController _progressController;
  late final AnimationController _rippleController;

  double _animatedProgressFrom = 0.0;
  double _animatedProgressTo = 0.0;
  bool _reduceMotion = false;
  bool _tickerActive = true;

  bool _isInitializing = true;
  bool _hasCameraError = false;
  bool _isFinalizing = false;
  bool _isDisposed = false;
  bool _pausedByLifecycle = false;

  bool _faceDetected = false;
  bool _inOval = false;
  bool _isScanCompleted = false;
  String _hintCode = '';
  String? _currentChallenge;
  List<String> _completedChallenges = const [];

  int _stepNumber = 1;
  late int _totalSteps;
  String _hintMessage = 'Đưa khuôn mặt vào chính giữa vòng tròn';

  // Đèn bù sáng màn hình có trễ (hysteresis) + nút bật/tắt thủ công tránh nhấp nháy tắt/bật
  bool _autoFillLight = false;
  bool? _manualFillLightOverride;
  int _brightFrameStreak = 0;
  // Chống nháy cảnh báo TOO_BLURRY chỉ vì 1 frame rung thoáng qua (90ms)
  int _blurryFrameStreak = 0;

  static const double _autoFillLightOnLuma = 72.0;
  static const double _autoFillLightOffLuma = 135.0;
  static const int _autoFillLightOffStreak = 8;

  bool get _isFillLightActive =>
      _manualFillLightOverride ?? (_autoFillLight || _hintCode == 'TOO_DARK');

  void _notifyNativeFillLight(bool enabled) {
    final Object client = _client;
    if (client is ScreenFillLightCapable) {
      unawaited(client.setScreenFillLight(enabled));
    }
  }

  void _toggleFillLight() {
    HapticFeedback.selectionClick();
    final next = !_isFillLightActive;
    setState(() {
      _manualFillLightOverride = next;
    });
    _notifyNativeFillLight(next);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _viewSessionId = 'ekyc_cam_${_viewSessionSeq++}';
    _client = widget.cameraClient ?? MethodChannelNativeCameraClient();
    _totalSteps = (widget.challenges != null && widget.challenges!.isNotEmpty)
        ? widget.challenges!.length
        : 3;

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    _progressController = AnimationController(
      vsync: this,
      duration: Durations.medium4,
      value: 1.0,
    );
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );

    _enqueueInitialize(fromInit: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = isFaceIdReduceMotionEnabled(context);
    _tickerActive = TickerMode.valuesOf(context).enabled;
    _syncAmbientLoop();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    final sub = _eventSub;
    _eventSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    _sweepController.dispose();
    _progressController.dispose();
    _rippleController.dispose();
    unawaited(_client.dispose(sessionId: _viewSessionId));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed) return;
    // Ignore AppLifecycleState.inactive so system camera permission dialog doesn't kill initialization.
    if (state == AppLifecycleState.paused) {
      if (_isInitializing) return;
      _pausedByLifecycle = true;
      _enqueueTeardown();
    } else if (state == AppLifecycleState.resumed &&
        _pausedByLifecycle &&
        !_isFinalizing &&
        !_hasCameraError) {
      _pausedByLifecycle = false;
      _enqueueInitialize();
    }
  }

  void _syncAmbientLoop() {
    final ringState = _resolveRingVisualState();
    final shouldSweep = !_reduceMotion &&
        _tickerActive &&
        !_hasCameraError &&
        ringState != FaceIdRingVisualState.completed;
    if (shouldSweep) {
      if (!_sweepController.isAnimating) {
        _sweepController.repeat();
      }
    } else {
      _sweepController.stop(canceled: false);
    }
  }

  FaceIdRingVisualState _resolveRingVisualState() {
    if (_isScanCompleted || _isFinalizing || _hintCode == 'CAPTURING') {
      return FaceIdRingVisualState.completed;
    }
    if (_repositionHintCodes.contains(_hintCode) ||
        (_faceDetected && !_inOval)) {
      return FaceIdRingVisualState.reposition;
    }
    if (_faceDetected && _inOval) {
      return FaceIdRingVisualState.aligned;
    }
    return FaceIdRingVisualState.searching;
  }

  double get _currentAnimatedProgress {
    final t = Easing.emphasizedDecelerate.transform(_progressController.value);
    return (_animatedProgressFrom +
            (_animatedProgressTo - _animatedProgressFrom) * t)
        .clamp(0.0, 1.0);
  }

  void _animateProgressTo(double target) {
    final clamped = target.clamp(0.0, 1.0);
    if ((clamped - _animatedProgressTo).abs() < 0.001) return;
    if (_reduceMotion) {
      _animatedProgressFrom = clamped;
      _animatedProgressTo = clamped;
      _progressController.value = 1.0;
      return;
    }
    _animatedProgressFrom = _currentAnimatedProgress;
    _animatedProgressTo = clamped;
    _progressController.forward(from: 0.0);
  }

  void _triggerRipple() {
    if (_reduceMotion || !_tickerActive) return;
    _rippleController.forward(from: 0.0);
  }

  void _enqueueTeardown() {
    _lifecycleChain = _lifecycleChain.then((_) => _teardownCamera());
  }

  void _enqueueInitialize({bool fromInit = false}) {
    _lifecycleChain = _lifecycleChain
        .then((_) => _initializeNativeCamera(fromInit: fromInit));
  }

  Future<void> _teardownCamera() async {
    final sub = _eventSub;
    _eventSub = null;
    if (sub != null) {
      await sub.cancel();
    }
    if (mounted && !_isDisposed) {
      setState(() => _session = null);
    }
    try {
      await _client.dispose(sessionId: _viewSessionId);
    } catch (_) {}
  }

  Future<void> _initializeNativeCamera({bool fromInit = false}) async {
    if (_isDisposed) return;
    if (!fromInit && mounted) {
      setState(() {
        _isInitializing = true;
        _hasCameraError = false;
      });
    } else {
      _isInitializing = true;
      _hasCameraError = false;
    }

    try {
      final oldSub = _eventSub;
      _eventSub = null;
      if (oldSub != null) {
        await oldSub.cancel();
      }
      _eventSub = _client.eventsForSession(_viewSessionId).listen(
        _onNativeCameraEvent,
        onError: (Object err) {
          debugPrint('[eKYC] Native camera event stream error: $err');
        },
      );

      final session = await _client.initialize(
        lensDirection: 'front',
        targetMaxWidth: 1080,
        auxMaxWidth: 480,
        challenges: widget.challenges,
        sessionId: _viewSessionId,
        ekycSessionId: widget.ekycSessionId,
        qualityConfig: widget.qualityConfig,
        playIntegrityToken: widget.playIntegrityToken,
      );

      if (!mounted || _isDisposed) {
        await _client.dispose(sessionId: _viewSessionId);
        return;
      }

      await _client.startLivenessStream(challenges: widget.challenges);
      if (!mounted || _isDisposed) {
        await _client.dispose(sessionId: _viewSessionId);
        return;
      }

      setState(() {
        _session = session;
        _isInitializing = false;
        _hasCameraError = false;
      });
      _syncAmbientLoop();
    } catch (e) {
      debugPrint('[eKYC] Native camera init error: $e');
      final sub = _eventSub;
      _eventSub = null;
      if (sub != null) {
        unawaited(sub.cancel());
      }
      if (!mounted || _isDisposed) return;
      setState(() {
        _isInitializing = false;
        _hasCameraError = true;
      });
      _syncAmbientLoop();
    }
  }

  void _onNativeCameraEvent(NativeCameraEvent ev) {
    if (!mounted || _isDisposed) return;
    if (ev.stepJustPassed) {
      HapticFeedback.mediumImpact();
      _triggerRipple();
    }

    // Tự động chốt bật đèn bù sáng màn hình khi thiếu sáng (kể cả khi chưa phát hiện mặt)
    // và chỉ tự tắt sau nhiều frame sáng ổn định để loại bỏ hiện tượng nhấp nháy.
    final luma = ev.meanBrightness;
    if (ev.hintCode == 'TOO_DARK' ||
        (luma != null && luma < _autoFillLightOnLuma)) {
      _brightFrameStreak = 0;
      if (!_autoFillLight) {
        _autoFillLight = true;
        if (_manualFillLightOverride == null) {
          _notifyNativeFillLight(true);
        }
      }
    } else if (_autoFillLight &&
        luma != null &&
        luma > _autoFillLightOffLuma) {
      _brightFrameStreak++;
      if (_brightFrameStreak >= _autoFillLightOffStreak) {
        _autoFillLight = false;
        _brightFrameStreak = 0;
        if (_manualFillLightOverride == null) {
          _notifyNativeFillLight(false);
        }
      }
    } else {
      _brightFrameStreak = 0;
    }

    final isTransientBlur = ev.hintCode == 'TOO_BLURRY' && !ev.isCompleted;
    if (isTransientBlur) {
      _blurryFrameStreak++;
    } else {
      _blurryFrameStreak = 0;
    }
    final suppressSingleBlurFrame = isTransientBlur &&
        _blurryFrameStreak < 2 &&
        _hintCode.isNotEmpty &&
        _hintCode != 'TOO_BLURRY';

    final targetProgress = (ev.isCompleted || ev.hintCode == 'CAPTURING')
        ? 1.0
        : (ev.hintCode == 'HOLD_NEUTRAL'
            ? math.max(ev.progress.clamp(0.0, 1.0), 0.92)
            : ev.progress.clamp(0.0, 1.0));

    _animateProgressTo(targetProgress);

    setState(() {
      _faceDetected = ev.faceDetected;
      _inOval = ev.inOval;
      if (!suppressSingleBlurFrame) {
        _hintCode = ev.hintCode;
        _hintMessage = ev.hintMessage;
      }
      _stepNumber = ev.stepNumber;
      _totalSteps = ev.totalSteps > 0 ? ev.totalSteps : _totalSteps;
      _currentChallenge = ev.currentChallenge;
      _completedChallenges = ev.completedChallenges;
      _isScanCompleted = ev.isCompleted;
    });
    _syncAmbientLoop();

    if (ev.isCompleted && !_isFinalizing) {
      _triggerRipple();
      unawaited(_finalizeFromNativeBundle());
    }
  }

  Future<void> _finalizeFromNativeBundle() async {
    if (_isFinalizing || _isDisposed) return;
    _isFinalizing = true;
    _animateProgressTo(1.0);
    _syncAmbientLoop();
    HapticFeedback.heavyImpact();

    try {
      final bundle = await _client.captureVerificationBundle();
      if (!mounted || _isDisposed) return;

      final bestFrame = bundle.bestFrameJpegBytes.isNotEmpty
          ? XFile.fromData(
              bundle.bestFrameJpegBytes,
              mimeType: 'image/jpeg',
              name: 'ekyc_selfie.jpg',
            )
          : XFile(
              bundle.bestFramePath ?? '',
              mimeType: 'image/jpeg',
              name: 'ekyc_selfie.jpg',
            );

      widget.onCompleted?.call(bestFrame);
      widget.onCompletedWithDetails?.call(
        bestFrame,
        bundle.auxFramesJpegBytes,
        bundle.completedChallenges,
      );
      widget.onCompletedWithAttestation?.call(
        bestFrame,
        bundle.auxFramesJpegBytes,
        bundle.completedChallenges,
        bundle.cameraAttestation,
      );
      widget.onCompletedWithBundle?.call(bundle);
    } catch (e) {
      debugPrint('[eKYC] Native bundle capture failed: $e');
      _isFinalizing = false;
      if (!mounted || _isDisposed) return;
      setState(() {
        _isScanCompleted = false;
        _hintMessage =
            'Chụp ảnh chưa thành công. Vui lòng nhìn thẳng camera và giữ máy ổn định để thử lại.';
      });
      _syncAmbientLoop();
      try {
        await _client.startLivenessStream(challenges: widget.challenges);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final fillLightOn = _isFillLightActive;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: fillLightOn
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: fillLightOn ? const Color(0xFFF5F7FA) : Colors.black,
        child: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_hasCameraError) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _buildTopBar(showStepBadge: false),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.06),
                      border: Border.all(
                        color: FaceIdCircleRingPainter.faceIdAmber
                            .withValues(alpha: 0.45),
                        width: 1.2,
                      ),
                    ),
                    child: const Icon(
                      CupertinoIcons.exclamationmark_triangle,
                      color: FaceIdCircleRingPainter.faceIdAmberBright,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Không truy cập được camera.\nVui lòng cấp quyền camera và thử lại.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: FaceIdCircleRingPainter.faceIdCyan,
                      minimumSize: const Size(140, 44),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(
                          color: FaceIdCircleRingPainter.faceIdCyan
                              .withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    onPressed: _enqueueInitialize,
                    icon: const Icon(CupertinoIcons.arrow_clockwise, size: 17),
                    label: const Text(
                      'Thử lại',
                      style: TextStyle(
                          fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final session = _session;
    if (_isInitializing || session == null || session.textureId < 0) {
      return Stack(
        fit: StackFit.expand,
        children: [
          _buildTopBar(showStepBadge: false),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FaceIdAnimatedRing(
                  diameter: 184,
                  progress: 0.0,
                  state: FaceIdRingVisualState.searching,
                  child: Container(
                    color: const Color(0xFF0A0F1A),
                    alignment: Alignment.center,
                    child: const CupertinoActivityIndicator(
                      color: Colors.white,
                      radius: 15,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Đang khởi động camera sinh trắc học...',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final safePad = MediaQuery.paddingOf(context);
        final usableHeight = math.max(
          260.0,
          height - safePad.top - safePad.bottom,
        );

        // Khung tròn Face ID tỷ lệ chuẩn iPhone (~68% chiều ngang, giữ vừa khít cả màn nhỏ 320x568).
        final maxDiameterByWidth = width * 0.68;
        final maxDiameterByHeight =
            math.max(128.0, (usableHeight - 220.0) * 0.80);
        final circleRadius =
            (math.min(maxDiameterByWidth, maxDiameterByHeight) / 2.0)
                .clamp(64.0, 154.0);
        final outerExtent =
            FaceIdCircleRingPainter.outerExtentForRadius(circleRadius);

        final minCenterY = safePad.top + 60.0 + outerExtent + 12.0;
        final maxCenterY = math.max(
          minCenterY,
          height - safePad.bottom - 148.0 - outerExtent,
        );
        final circleCenter = Offset(
          width / 2.0,
          (safePad.top + usableHeight * 0.42).clamp(minCenterY, maxCenterY),
        );
        final ringBottom = circleCenter.dy + outerExtent;

        final previewRect = computeFacePreviewRect(
          viewport: Size(width, height),
          circleCenter: circleCenter,
          circleRadius: circleRadius,
          previewWidth: session.previewWidth,
          previewHeight: session.previewHeight,
        );

        final shouldMirror =
            session.lensFacing.toUpperCase() == 'FRONT' && !session.isMirrored;
        final previewWidget = Texture(textureId: session.textureId);

        final ringState = _resolveRingVisualState();
        final fillLightOn = _isFillLightActive;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Native Camera Texture giữ nguyên FOV góc rộng (không bị BoxFit.cover zoom-crop 1.62x)
            // và căn tâm (0.5, 0.45) khớp 1:1 với LivenessAnalyzer
            ClipRect(
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: previewRect,
                    child: shouldMirror
                        ? Transform.flip(
                            flipX: true,
                            child: previewWidget,
                          )
                        : previewWidget,
                  ),
                ],
              ),
            ),

            // 2. Lớp phủ đen OLED (hoặc nền trắng bù sáng toàn màn hình) + Vòng Face ID
            IgnorePointer(
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _sweepController,
                    _progressController,
                    _rippleController,
                  ]),
                  builder: (context, _) {
                    final sweep = _sweepController.value;
                    final pulse = 0.5 - 0.5 * math.cos(sweep * 2 * math.pi);
                    return CustomPaint(
                      size: Size(width, height),
                      painter: FaceIdCircleRingPainter(
                        center: circleCenter,
                        radius: circleRadius,
                        progress: _currentAnimatedProgress,
                        sweepPhase: sweep,
                        pulsePhase: pulse,
                        rippleProgress: _rippleController.value,
                        state: ringState,
                        // Đèn bù sáng toàn màn hình ổn định (có hysteresis + bật/tắt thủ công)
                        overlayColor: fillLightOn
                            ? const Color(0xFFF5F7FA)
                            : Colors.black,
                        drawCutout: true,
                        reducedMotion: _reduceMotion,
                        isLightOverlay: fillLightOn,
                      ),
                    );
                  },
                ),
              ),
            ),

            // 3. Thanh điều hướng tối giản trên đỉnh (Hủy + Bật/tắt đèn màn hình + Huy hiệu bước)
            _buildTopBar(
              showStepBadge: true,
              isDarkFillLight: fillLightOn,
              showFillLightToggle: true,
            ),

            // 4. Vùng thông điệp & tiến trình thử thách phía dưới vòng tròn
            Positioned(
              top: ringBottom + 16,
              bottom: safePad.bottom + 14,
              left: 24,
              right: 24,
              child: _buildBottomGuidance(
                ringState,
                isDarkFillLight: fillLightOn,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTopBar({
    required bool showStepBadge,
    bool isDarkFillLight = false,
    bool showFillLightToggle = false,
  }) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final titleColor =
        isDarkFillLight ? const Color(0xFF334155) : Colors.white70;
    final badgeBg = isDarkFillLight
        ? const Color(0x140F172A)
        : Colors.white.withValues(alpha: 0.10);
    final badgeBorder = isDarkFillLight
        ? const Color(0x2E0F172A)
        : Colors.white.withValues(alpha: 0.16);
    final badgeTextColor =
        isDarkFillLight ? const Color(0xFF0F172A) : Colors.white;
    final cancelColor = isDarkFillLight
        ? const Color(0xFF0284C7)
        : FaceIdCircleRingPainter.faceIdCyan;

    return Positioned(
      top: safeTop + 6,
      left: 10,
      right: 14,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (widget.onCancel != null)
            Semantics(
              button: true,
              label: 'Hủy',
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: cancelColor,
                  minimumSize: const Size(56, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: widget.onCancel,
                child: const Text(
                  'Hủy',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            )
          else
            const SizedBox(width: 56, height: 44),
          if (widget.title != null)
            Expanded(
              child: Text(
                widget.title!,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: titleColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            const Spacer(),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showFillLightToggle)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Semantics(
                    button: true,
                    toggled: isDarkFillLight,
                    label: isDarkFillLight
                        ? 'Tắt đèn bù sáng màn hình'
                        : 'Bật đèn bù sáng màn hình',
                    child: IconButton(
                      tooltip: 'Đèn bù sáng màn hình',
                      onPressed: _toggleFillLight,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      padding: EdgeInsets.zero,
                      icon: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDarkFillLight
                              ? const Color(0x26F59E0B)
                              : badgeBg,
                          border: Border.all(
                            color: isDarkFillLight
                                ? const Color(0x66D97706)
                                : badgeBorder,
                            width: 0.6,
                          ),
                        ),
                        child: Icon(
                          isDarkFillLight
                              ? CupertinoIcons.sun_max_fill
                              : CupertinoIcons.sun_max,
                          size: 16,
                          color: isDarkFillLight
                              ? const Color(0xFFD97706)
                              : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              if (showStepBadge)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: badgeBorder,
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    'Bước $_stepNumber/$_totalSteps',
                    style: TextStyle(
                      color: badgeTextColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                )
              else
                const SizedBox(width: 56),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomGuidance(
    FaceIdRingVisualState ringState, {
    bool isDarkFillLight = false,
  }) {
    final challengeIcon = _iconForCurrentChallenge(_currentChallenge);
    final statusBadge = _statusBadgeConfig(ringState);
    final badgeAccent = isDarkFillLight &&
            ringState == FaceIdRingVisualState.reposition
        ? const Color(0xFFB45309)
        : statusBadge.accent;
    final headlineColor =
        isDarkFillLight ? const Color(0xFF0F172A) : Colors.white;
    final subheadColor =
        isDarkFillLight ? const Color(0xFF475569) : Colors.white54;
    final inactiveBarColor = isDarkFillLight
        ? const Color(0x2E0F172A)
        : Colors.white.withValues(alpha: 0.22);

    return LayoutBuilder(
      builder: (context, constraints) {
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: constraints.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Trạng thái căn chỉnh vòng tròn
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: badgeAccent),
                  duration: _reduceMotion ? Duration.zero : Durations.short4,
                  curve: Easing.standard,
                  builder: (context, animatedAccent, _) {
                    final accent = animatedAccent ?? badgeAccent;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            challengeIcon ?? statusBadge.icon,
                            color: accent,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              statusBadge.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),

                // Thông điệp chỉ dẫn chính kiểu iPhone Face ID
                AnimatedSwitcher(
                  duration: _reduceMotion ? Duration.zero : Durations.short4,
                  switchInCurve: Easing.emphasizedDecelerate,
                  switchOutCurve: Easing.standardAccelerate,
                  child: Text(
                    _hintMessage,
                    key: ValueKey<String>(_hintMessage),
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: headlineColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      height: 1.32,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Các đoạn tiến trình thử thách liveness
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_totalSteps, (index) {
                    final done = _isScanCompleted ||
                        index < _completedChallenges.length ||
                        index < (_stepNumber - 1);
                    final active = !done && index == (_stepNumber - 1);
                    final barColor = done
                        ? FaceIdCircleRingPainter.faceIdGreen
                        : (active
                            ? (ringState == FaceIdRingVisualState.reposition
                                ? badgeAccent
                                : FaceIdCircleRingPainter.faceIdCyan)
                            : inactiveBarColor);
                    return AnimatedContainer(
                      duration:
                          _reduceMotion ? Duration.zero : Durations.medium1,
                      curve: Easing.standard,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 28 : 20,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Text(
                  'Giữ khuôn mặt trong vòng tròn ở nơi đủ ánh sáng',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: subheadColor,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  IconData? _iconForCurrentChallenge(String? challenge) {
    switch (challenge?.toLowerCase()) {
      case 'blink':
        return CupertinoIcons.eye;
      case 'turn_left':
      case 'turnleft':
        return CupertinoIcons.arrow_left_circle;
      case 'turn_right':
      case 'turnright':
        return CupertinoIcons.arrow_right_circle;
      case 'smile':
        return CupertinoIcons.smiley;
      default:
        return null;
    }
  }

  ({Color accent, IconData icon, String label}) _statusBadgeConfig(
      FaceIdRingVisualState state) {
    switch (state) {
      case FaceIdRingVisualState.completed:
        return (
          accent: FaceIdCircleRingPainter.faceIdGreen,
          icon: CupertinoIcons.checkmark_circle_fill,
          label: 'Hoàn tất quét khuôn mặt',
        );
      case FaceIdRingVisualState.aligned:
        return (
          accent: FaceIdCircleRingPainter.faceIdGreen,
          icon: CupertinoIcons.viewfinder,
          label: 'Đang nhận diện khuôn mặt',
        );
      case FaceIdRingVisualState.reposition:
        return (
          accent: FaceIdCircleRingPainter.faceIdAmberBright,
          icon: CupertinoIcons.exclamationmark_circle,
          label: 'Điều chỉnh vị trí khuôn mặt',
        );
      case FaceIdRingVisualState.searching:
        return (
          accent: FaceIdCircleRingPainter.faceIdCyan,
          icon: CupertinoIcons.person_crop_circle,
          label: 'Đưa mặt vào khung tròn',
        );
    }
  }
}
