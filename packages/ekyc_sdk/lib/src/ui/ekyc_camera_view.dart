import 'dart:async';

import 'package:camera/camera.dart' show XFile;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/ekyc_models.dart';
import 'native_camera_controller.dart';

export 'native_camera_controller.dart';

/// Painter vẽ khung phủ đen mờ và đục lỗ bầu dục vector bằng PathFillType.evenOdd.
/// Hoạt động 100% trong suốt mượt mà trên cả Skia và Impeller (Android Vulkan / iOS Metal).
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
  final List<LivenessChallenge>? challenges;
  final VoidCallback? onCancel;

  @visibleForTesting
  final NativeCameraClient? cameraClient;

  const EkycCameraView({
    super.key,
    this.onCompleted,
    this.onCompletedWithDetails,
    this.onCompletedWithAttestation,
    this.challenges,
    this.onCancel,
    this.cameraClient,
  });

  @override
  State<EkycCameraView> createState() => _EkycCameraViewState();
}

class _EkycCameraViewState extends State<EkycCameraView>
    with WidgetsBindingObserver {
  late final NativeCameraClient _client;
  StreamSubscription<NativeCameraEvent>? _eventSub;
  NativeCameraSessionInfo? _session;

  bool _isInitializing = true;
  bool _hasCameraError = false;
  bool _isFinalizing = false;
  bool _isDisposed = false;

  int _stepNumber = 1;
  late int _totalSteps;
  double _progress = 0.0;
  String _hintMessage = 'Căn chỉnh khuôn mặt vào giữa khung bầu dục';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _client = widget.cameraClient ?? MethodChannelNativeCameraClient();
    _totalSteps = (widget.challenges != null && widget.challenges!.isNotEmpty)
        ? widget.challenges!.length
        : 3;
    _initializeNativeCamera(fromInit: true);
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_teardownCamera());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_teardownCamera());
    } else if (state == AppLifecycleState.resumed && !_isFinalizing) {
      _initializeNativeCamera();
    }
  }

  Future<void> _teardownCamera() async {
    await _eventSub?.cancel();
    _eventSub = null;
    if (mounted && !_isDisposed) {
      setState(() => _session = null);
    }
    try {
      await _client.dispose();
    } catch (_) {}
  }

  Future<void> _initializeNativeCamera({bool fromInit = false}) async {
    if (_isDisposed) return;
    if (!fromInit && mounted) {
      setState(() {
        _isInitializing = true;
        _hasCameraError = false;
      });
    }

    try {
      final oldSub = _eventSub;
      _eventSub = null;
      if (oldSub != null) {
        await oldSub.cancel();
      }
      _eventSub = _client.events.listen(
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
      );

      if (!mounted || _isDisposed) {
        await _client.dispose();
        return;
      }

      await _client.startLivenessStream(challenges: widget.challenges);
      if (!mounted || _isDisposed) {
        await _client.dispose();
        return;
      }

      setState(() {
        _session = session;
        _isInitializing = false;
        _hasCameraError = false;
      });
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
    }
  }

  void _onNativeCameraEvent(NativeCameraEvent ev) {
    if (!mounted || _isDisposed) return;
    if (ev.stepJustPassed) {
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _hintMessage = ev.hintMessage;
      _stepNumber = ev.stepNumber;
      _totalSteps = ev.totalSteps > 0 ? ev.totalSteps : _totalSteps;
      _progress = ev.progress.clamp(0.0, 1.0);
    });
    if (ev.isCompleted && !_isFinalizing) {
      unawaited(_finalizeFromNativeBundle());
    }
  }

  Future<void> _finalizeFromNativeBundle() async {
    if (_isFinalizing || _isDisposed) return;
    _isFinalizing = true;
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
    } catch (e) {
      debugPrint('[eKYC] Native bundle capture failed: $e');
      _isFinalizing = false;
      if (!mounted || _isDisposed) return;
      setState(() {
        _hintMessage =
            'Chụp ảnh chưa thành công. Vui lòng nhìn thẳng camera và giữ máy ổn định để thử lại.';
      });
      try {
        await _client.startLivenessStream(challenges: widget.challenges);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasCameraError) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.exclamationmark_triangle,
                color: Colors.white54, size: 40),
            const SizedBox(height: 12),
            const Text(
              'Không truy cập được camera.\nVui lòng cấp quyền camera và thử lại.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              onPressed: _initializeNativeCamera,
              icon: const Icon(CupertinoIcons.arrow_clockwise, size: 16),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    final session = _session;
    if (_isInitializing || session == null || session.textureId < 0) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: CupertinoActivityIndicator(color: Colors.white, radius: 16),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        final ovalWidth = width * 0.70;
        final ovalHeight = height * 0.65;
        final ovalCenter = Offset(width / 2.0, height * 0.44);
        final ovalRect = Rect.fromCenter(
          center: ovalCenter,
          width: ovalWidth,
          height: ovalHeight,
        );

        final previewW =
            session.previewWidth > 0 ? session.previewWidth : width;
        final previewH =
            session.previewHeight > 0 ? session.previewHeight : height;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Native Camera Texture (zero platform-view jank, zero Dart pixel conversion)
            ClipRect(
              child: SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: previewW,
                    height: previewH,
                    child: Texture(textureId: session.textureId),
                  ),
                ),
              ),
            ),

            // 2. Vector Cutout Overlay với CustomPainter (Trong suốt 100% trên Impeller & Skia)
            CustomPaint(
              size: Size(width, height),
              painter: BiometricOvalCutoutPainter(
                ovalRect: ovalRect,
                overlayColor: Colors.black.withValues(alpha: 0.60),
                borderColor: const Color(0xFF00E5FF),
                borderWidth: 2.5,
              ),
            ),

            // 3. Tiến trình & Nút hủy ở đỉnh khung
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (widget.onCancel != null)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(CupertinoIcons.xmark_circle_fill,
                              color: Colors.white70, size: 24),
                          onPressed: widget.onCancel,
                        )
                      else
                        const SizedBox(width: 24),
                      Text(
                        'Bước $_stepNumber/$_totalSteps',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 24),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: _progress,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF00E5FF)),
                      minHeight: 3.5,
                    ),
                  ),
                ],
              ),
            ),

            // 4. Khung thông điệp chỉ dẫn ở đáy
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white12, width: 0.5),
                ),
                child: Text(
                  _hintMessage,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
