import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ocr/mrz_parser.dart';
import 'native_card_scanner_controller.dart';

/// Kết quả hoàn tất từ phiên quét CCCD tự động 1-session native (`EkycCardAutoScannerView`).
class CardAutoScanOutcome {
  final Uint8List? frontBytes;
  final FrontCccdResult? frontData;
  final Uint8List? backBytes;
  final BackCccdResult? backData;
  final MrzResult? mrzResult;

  const CardAutoScanOutcome({
    this.frontBytes,
    this.frontData,
    this.backBytes,
    this.backData,
    this.mrzResult,
  });
}

/// CustomPainter vẽ lớp phủ tối 65% + đục lỗ bo góc chuẩn thẻ ID-1 (85.6 × 54 mm)
/// + 4 góc định vị và tia laser quét mượt trên Skia/Impeller.
class CardCutoutOverlayPainter extends CustomPainter {
  final Rect cardRect;
  final Color accentColor;
  final double scanProgress;
  final bool showLaser;
  final Color overlayColor;

  const CardCutoutOverlayPainter({
    required this.cardRect,
    required this.accentColor,
    required this.scanProgress,
    this.showLaser = true,
    this.overlayColor = const Color(0xA6000000),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(cardRect, const Radius.circular(16)))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(bgPath, Paint()..color = overlayColor);

    // Viền mảnh toàn khung thẻ
    canvas.drawRRect(
      RRect.fromRectAndRadius(cardRect, const Radius.circular(16)),
      Paint()
        ..color = accentColor.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 4 góc bo dày tạo cảm giác neo khung chuẩn ngân hàng
    final bracketLen = math.min(28.0, cardRect.width * 0.10);
    final bracketPaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;

    final l = cardRect.left;
    final t = cardRect.top;
    final r = cardRect.right;
    final b = cardRect.bottom;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(l, t + bracketLen)
        ..lineTo(l, t + 10)
        ..quadraticBezierTo(l, t, l + 10, t)
        ..lineTo(l + bracketLen, t),
      bracketPaint,
    );
    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(r - bracketLen, t)
        ..lineTo(r - 10, t)
        ..quadraticBezierTo(r, t, r, t + 10)
        ..lineTo(r, t + bracketLen),
      bracketPaint,
    );
    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(l, b - bracketLen)
        ..lineTo(l, b - 10)
        ..quadraticBezierTo(l, b, l + 10, b)
        ..lineTo(l + bracketLen, b),
      bracketPaint,
    );
    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(r - bracketLen, b)
        ..lineTo(r - 10, b)
        ..quadraticBezierTo(r, b, r, b - 10)
        ..lineTo(r, b - bracketLen),
      bracketPaint,
    );

    if (showLaser) {
      final laserY = cardRect.top + 14 + (cardRect.height - 28) * scanProgress;
      final laserRect = Rect.fromLTWH(cardRect.left + 12, laserY, cardRect.width - 24, 2.5);
      final shader = LinearGradient(
        colors: [
          accentColor.withValues(alpha: 0.0),
          accentColor.withValues(alpha: 0.9),
          accentColor.withValues(alpha: 0.0),
        ],
      ).createShader(laserRect);
      canvas.drawRect(
        laserRect,
        Paint()..shader = shader,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CardCutoutOverlayPainter oldDelegate) {
    return oldDelegate.cardRect != cardRect ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.scanProgress != scanProgress ||
        oldDelegate.showLaser != showLaser ||
        oldDelegate.overlayColor != overlayColor;
  }
}

/// Camera quét CCCD tự động 1-session native (`CameraX`/`AVFoundation` + `FlutterTexture` + ML Kit/Vision):
/// - Quét liên tục mặt trước (`QR + OCR`) -> tự khóa ảnh JPG 1080px khi đủ nét & không chói
/// - Tự chuyển pha sang mặt sau (`MRZ TD1 + CAN`) trên cùng luồng camera (0ms trễ)
/// - Có fallback nút chụp thủ công sau [manualFallbackDelay] (mặc định 6 giây) nếu thẻ mờ/xước.
class EkycCardAutoScannerView extends StatefulWidget {
  final CardScanMode mode;
  final String? title;
  final String? frontHint;
  final String? backHint;
  final FrontCccdResult? initialFrontData;
  final ValueChanged<CardAutoScanOutcome> onCompleted;
  final VoidCallback? onCancel;

  @visibleForTesting
  final NativeCardScannerClient? scannerClient;

  @visibleForTesting
  final Duration manualFallbackDelay;

  @visibleForTesting
  final Duration transitionPause;

  const EkycCardAutoScannerView({
    super.key,
    this.mode = CardScanMode.frontThenBack,
    this.title,
    this.frontHint,
    this.backHint,
    this.initialFrontData,
    required this.onCompleted,
    this.onCancel,
    this.scannerClient,
    this.manualFallbackDelay = const Duration(seconds: 6),
    this.transitionPause = const Duration(milliseconds: 700),
  });

  @override
  State<EkycCardAutoScannerView> createState() =>
      _EkycCardAutoScannerViewState();
}

class _EkycCardAutoScannerViewState extends State<EkycCardAutoScannerView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static int _sessionSeq = 0;

  late final NativeCardScannerClient _client;
  late final String _viewSessionId;
  late final AnimationController _laserController;

  StreamSubscription<NativeCardScanEvent>? _eventSub;
  NativeCardSessionInfo? _session;
  Timer? _manualFallbackTimer;
  Timer? _focusReticleTimer;
  Future<void> _lifecycleChain = Future<void>.value();

  late CardScanSide _currentSide;
  Offset? _focusTapPos;
  bool _isInitializing = true;
  bool _hasError = false;
  bool _isDisposed = false;
  bool _pausedByLifecycle = false;
  bool _isCapturingSnapshot = false;
  bool _isTransitioningSide = false;
  bool _isCompleted = false;
  bool _isTorchOn = false;
  bool _showManualButton = false;

  String _statusMessage = 'Đưa mặt trước CCCD vào khung hình';
  String _qualityHint = '';

  // Front aggregation & stability tracking
  CardQrResult? _bestFrontQr;
  FrontCccdResult? _bestFrontOcr;
  FrontCccdResult? _capturedFrontData;
  Uint8List? _capturedFrontBytes;
  int _frontStableCount = 0;

  // Back aggregation & stability tracking
  int _backEventsSeen = 0;
  int _backStableCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _viewSessionId = 'ekyc_card_${_sessionSeq++}';
    _client = widget.scannerClient ?? MethodChannelNativeCardScannerClient();
    _currentSide = widget.mode == CardScanMode.backOnly
        ? CardScanSide.back
        : CardScanSide.front;
    _capturedFrontData = widget.initialFrontData;
    _statusMessage = _defaultPromptForSide(_currentSide);

    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _enqueueInitialize(fromInit: true);
  }

  String _defaultPromptForSide(CardScanSide side) {
    if (side == CardScanSide.front) {
      return widget.frontHint ??
          'Đưa mặt trước CCCD vào khung — tự động chụp khi rõ nét';
    }
    return widget.backHint ??
        'Lật mặt sau CCCD (mã MRZ) vào khung — tự động chụp';
  }

  @override
  void dispose() {
    _isDisposed = true;
    _manualFallbackTimer?.cancel();
    _focusReticleTimer?.cancel();
    _laserController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    final sub = _eventSub;
    _eventSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    unawaited(_client.dispose(sessionId: _viewSessionId));
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_isDisposed || _isCompleted) return;
    if (state == AppLifecycleState.paused) {
      if (_isInitializing) return;
      _pausedByLifecycle = true;
      _enqueueTeardown();
    } else if (state == AppLifecycleState.resumed &&
        _pausedByLifecycle &&
        !_hasError) {
      _pausedByLifecycle = false;
      _enqueueInitialize();
    }
  }

  void _enqueueInitialize({bool fromInit = false}) {
    _lifecycleChain =
        _lifecycleChain.then((_) => _initializeNativeScanner(fromInit: fromInit));
  }

  void _enqueueTeardown() {
    _lifecycleChain = _lifecycleChain.then((_) => _teardownScanner());
  }

  Future<void> _teardownScanner() async {
    _manualFallbackTimer?.cancel();
    final sub = _eventSub;
    _eventSub = null;
    if (sub != null) {
      await sub.cancel();
    }
    try {
      await _client.dispose(sessionId: _viewSessionId);
    } catch (_) {}
  }

  Future<void> _initializeNativeScanner({bool fromInit = false}) async {
    if (_isDisposed || _isCompleted) return;
    if (!fromInit && mounted) {
      setState(() {
        _isInitializing = true;
        _hasError = false;
      });
    }

    await _eventSub?.cancel();
    _eventSub = null;
    if (!fromInit) {
      try {
        await _client.dispose(sessionId: _viewSessionId);
      } catch (_) {}
    }
    if (_isDisposed || !mounted) return;

    try {
      _eventSub = _client
          .eventsForSession(_viewSessionId)
          .listen(_handleScanEvent, onError: (_) {});

      final info = await _client.initialize(
        initialSide: _currentSide,
        targetMaxWidth: 1080,
        sessionId: _viewSessionId,
      );
      if (!mounted || _isDisposed) {
        unawaited(_client.dispose(sessionId: _viewSessionId));
        return;
      }

      setState(() {
        _session = info;
        _isInitializing = false;
        _hasError = false;
        _statusMessage = _defaultPromptForSide(_currentSide);
      });
      _armManualFallbackTimer();
    } catch (e) {
      debugPrint('[eKYC Card] Native card scanner init failed: $e');
      if (!mounted || _isDisposed) return;
      setState(() {
        _isInitializing = false;
        _hasError = true;
      });
    }
  }

  void _armManualFallbackTimer() {
    _manualFallbackTimer?.cancel();
    if (mounted) {
      setState(() => _showManualButton = false);
    }
    _manualFallbackTimer = Timer(widget.manualFallbackDelay, () {
      if (mounted && !_isDisposed && !_isCompleted) {
        setState(() => _showManualButton = true);
      }
    });
  }

  void _handleScanEvent(NativeCardScanEvent event) {
    if (!mounted ||
        _isDisposed ||
        _isCompleted ||
        _isCapturingSnapshot ||
        _isTransitioningSide) {
      return;
    }

    // Ignore events from previous side queued during native switch.
    if (event.side != _currentSide) return;

    if (event.hasExcessiveGlare) {
      _resetCurrentStability();
      if (_qualityHint != 'Ánh sáng hơi chói — nghiêng nhẹ thẻ') {
        setState(() {
          _qualityHint = 'Ánh sáng hơi chói — nghiêng nhẹ thẻ';
        });
      }
      return;
    }

    final hasValidQr = event.side == CardScanSide.front &&
        event.qrRawValue != null &&
        MrzScanner.parseFrontQrCode(event.qrRawValue!) != null;
    final hasValidBackMrz = event.side == CardScanSide.back &&
        event.orderedLines.isNotEmpty &&
        (MrzScanner.parseBackTextLines(
              event.orderedLines,
              frontData: _capturedFrontData ?? widget.initialFrontData,
              knownCccd12:
                  (_capturedFrontData ?? widget.initialFrontData)?.cccdNumber,
            ).mrzResult?.isValidChecksum ==
            true);

    if (event.hasTextInRoi &&
        !event.isSharpEnough &&
        !hasValidQr &&
        !hasValidBackMrz) {
      _resetCurrentStability();
      if (_qualityHint != 'Giữ chắc tay để camera tự lấy nét rõ chữ') {
        setState(() {
          _qualityHint = 'Giữ chắc tay để camera tự lấy nét rõ chữ';
        });
      }
      return;
    }

    if (_qualityHint.isNotEmpty) {
      setState(() => _qualityHint = '');
    }

    if (_currentSide == CardScanSide.front) {
      _processFrontEvent(event);
    } else {
      _processBackEvent(event);
    }
  }

  void _resetCurrentStability() {
    if (_currentSide == CardScanSide.front) {
      _frontStableCount = 0;
    } else {
      _backStableCount = 0;
    }
  }

  void _processFrontEvent(NativeCardScanEvent event) {
    final qrRaw = event.qrRawValue;
    if (qrRaw != null && qrRaw.isNotEmpty) {
      final parsedQr = MrzScanner.parseFrontQrCode(qrRaw);
      if (parsedQr != null) {
        _bestFrontQr = parsedQr;
      }
    }

    FrontCccdResult? ocr;
    if (event.orderedLines.isNotEmpty) {
      ocr = MrzScanner.parseFrontText(
        event.fullText,
        orderedLines: event.orderedLines,
      );
      if (_shouldReplaceFrontOcr(_bestFrontOcr, ocr)) {
        _bestFrontOcr = ocr;
      }
    }

    final merged = MrzScanner.mergeFrontQrAndOcr(
      qr: _bestFrontQr,
      ocr: _bestFrontOcr ?? ocr,
    );

    final hasMinimumIdentity = merged.cccdNumber != null &&
        merged.cccdNumber!.length == 12 &&
        (merged.birthDateYYMMDD != null || merged.fullName != null);
    final hasQr = _bestFrontQr != null;
    final requiredFrames = hasQr ? 2 : 3;

    if (hasMinimumIdentity && (event.isSharpEnough || hasQr)) {
      _frontStableCount++;
      setState(() {
        _statusMessage =
            'Đã nhận diện CCCD ${merged.cccdNumber} — giữ yên ${math.max(0, requiredFrames - _frontStableCount)}...';
      });
      if (_frontStableCount >= requiredFrames) {
        unawaited(_captureFrontAndAdvance(merged));
      }
    } else {
      _frontStableCount = 0;
      if (event.hasTextInRoi &&
          _statusMessage != 'Đưa mặt trước CCCD lại gần hơn chút để rõ 12 số') {
        setState(() {
          _statusMessage = 'Đưa mặt trước CCCD lại gần hơn chút để rõ 12 số';
        });
      }
    }
  }

  bool _shouldReplaceFrontOcr(
      FrontCccdResult? existing, FrontCccdResult candidate) {
    if (existing == null) return candidate.cccdNumber != null || candidate.fullName != null;
    int score(FrontCccdResult r) {
      var s = 0;
      if (r.cccdNumber != null) s += 4;
      if (r.birthDateYYMMDD != null) s += 2;
      if (r.expiryDateYYMMDD != null) s += 2;
      if (r.fullName != null) s += 2;
      if (r.placeOfOrigin != null) s += 1;
      if (r.placeOfResidence != null) s += 1;
      return s;
    }

    return score(candidate) >= score(existing);
  }

  void _processBackEvent(NativeCardScanEvent event) {
    _backEventsSeen++;
    if (event.orderedLines.isEmpty) {
      _backStableCount = 0;
      return;
    }

    final frontRef = _capturedFrontData ?? widget.initialFrontData;
    final parsedBack = MrzScanner.parseBackTextLines(
      event.orderedLines,
      frontData: frontRef,
      knownCccd12: frontRef?.cccdNumber,
    );

    final mrz = parsedBack.mrzResult;
    final strictReady =
        mrz != null && mrz.isValidChecksum && (event.isSharpEnough || event.sharpnessScore >= 18.0);
    final relaxedReady = _backEventsSeen >= 8 &&
        mrz != null &&
        event.isSharpEnough &&
        (parsedBack.canNumber != null ||
            parsedBack.issueDate != null ||
            frontRef?.cccdNumber != null);

    if (strictReady || relaxedReady) {
      _backStableCount++;
      setState(() {
        _statusMessage = 'Đã khóa mã MRZ mặt sau — giữ yên...';
      });
      if (_backStableCount >= 2) {
        unawaited(_captureBackAndComplete(parsedBack));
      }
    } else {
      _backStableCount = 0;
    }
  }

  Future<void> _captureFrontAndAdvance(FrontCccdResult detectedFront) async {
    if (_isCapturingSnapshot || _isDisposed || _isCompleted) return;
    _isCapturingSnapshot = true;
    HapticFeedback.mediumImpact();

    try {
      final snap = await _client.captureSnapshot(
        side: CardScanSide.front,
        maxWidth: 1080,
        quality: 90,
        sessionId: _viewSessionId,
      );
      if (!mounted || _isDisposed) return;

      var resolvedFront = detectedFront;
      if (!resolvedFront.hasBacKeys ||
          resolvedFront.placeOfOrigin == null ||
          resolvedFront.fullName == null) {
        try {
          final refinedEvent = await _client.scanCardImageBytes(
            snap.jpegBytes,
            side: CardScanSide.front,
          );
          if (refinedEvent != null) {
            final qr = refinedEvent.qrRawValue != null
                ? MrzScanner.parseFrontQrCode(refinedEvent.qrRawValue!)
                : null;
            final ocr = refinedEvent.orderedLines.isNotEmpty
                ? MrzScanner.parseFrontText(
                    refinedEvent.fullText,
                    orderedLines: refinedEvent.orderedLines,
                  )
                : null;
            resolvedFront = MrzScanner.mergeFrontQrAndOcr(
              qr: qr ?? _bestFrontQr,
              ocr: ocr ?? _bestFrontOcr,
            );
          }
        } catch (_) {}
      }
      if (!mounted || _isDisposed) return;

      _capturedFrontBytes = snap.jpegBytes;
      _capturedFrontData = resolvedFront;

      if (widget.mode == CardScanMode.frontOnly) {
        _completeOutcome(
          CardAutoScanOutcome(
            frontBytes: snap.jpegBytes,
            frontData: resolvedFront,
          ),
        );
        return;
      }

      // Live switch to Back CCCD without re-initializing CameraX/AVFoundation.
      _isTransitioningSide = true;
      _backEventsSeen = 0;
      _backStableCount = 0;
      _qualityHint = '';
      setState(() {
        _currentSide = CardScanSide.back;
        _statusMessage = 'Xong mặt trước! Hãy lật sang mặt sau CCCD (MRZ)';
      });

      await _client.setTargetSide(CardScanSide.back, sessionId: _viewSessionId);
      _armManualFallbackTimer();

      await Future<void>.delayed(widget.transitionPause);
      if (!mounted || _isDisposed) return;
      _isTransitioningSide = false;
      setState(() {
        _statusMessage = _defaultPromptForSide(CardScanSide.back);
      });
    } catch (e) {
      debugPrint('[eKYC Card] Front capture error: $e');
      _frontStableCount = 0;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chưa chụp được mặt trước, đang thử lại: $e')),
        );
      }
    } finally {
      _isCapturingSnapshot = false;
    }
  }

  Future<void> _captureBackAndComplete(BackCccdResult detectedBack) async {
    if (_isCapturingSnapshot || _isDisposed || _isCompleted) return;
    _isCapturingSnapshot = true;
    HapticFeedback.heavyImpact();

    try {
      final snap = await _client.captureSnapshot(
        side: CardScanSide.back,
        maxWidth: 1080,
        quality: 90,
        sessionId: _viewSessionId,
      );
      if (!mounted || _isDisposed) return;

      var resolvedBack = detectedBack;
      if (resolvedBack.mrzResult == null || !resolvedBack.mrzResult!.isValidChecksum) {
        try {
          final frontRef = _capturedFrontData ?? widget.initialFrontData;
          final refinedEvent = await _client.scanCardImageBytes(
            snap.jpegBytes,
            side: CardScanSide.back,
          );
          if (refinedEvent != null && refinedEvent.orderedLines.isNotEmpty) {
            final parsedRefined = MrzScanner.parseBackTextLines(
              refinedEvent.orderedLines,
              frontData: frontRef,
              knownCccd12: frontRef?.cccdNumber,
            );
            resolvedBack = BackCccdResult(
              issueDate: parsedRefined.issueDate ?? resolvedBack.issueDate,
              expiryDate: parsedRefined.expiryDate ?? resolvedBack.expiryDate,
              personalIdentification: parsedRefined.personalIdentification ??
                  resolvedBack.personalIdentification,
              issuingAuthority: parsedRefined.issuingAuthority ??
                  resolvedBack.issuingAuthority,
              canNumber: parsedRefined.canNumber ?? resolvedBack.canNumber,
              placeOfResidence: parsedRefined.placeOfResidence ??
                  resolvedBack.placeOfResidence,
              placeOfBirth:
                  parsedRefined.placeOfBirth ?? resolvedBack.placeOfBirth,
              mrzRawLines: parsedRefined.mrzRawLines.isNotEmpty
                  ? parsedRefined.mrzRawLines
                  : resolvedBack.mrzRawLines,
              mrzResult: parsedRefined.mrzResult ?? resolvedBack.mrzResult,
              rawText: parsedRefined.rawText ?? resolvedBack.rawText,
            );
          }
        } catch (_) {}
      }
      if (!mounted || _isDisposed) return;

      _completeOutcome(
        CardAutoScanOutcome(
          frontBytes: _capturedFrontBytes,
          frontData: _capturedFrontData ?? widget.initialFrontData,
          backBytes: snap.jpegBytes,
          backData: resolvedBack,
          mrzResult: resolvedBack.mrzResult,
        ),
      );
    } catch (e) {
      debugPrint('[eKYC Card] Back capture error: $e');
      _backStableCount = 0;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Chưa chụp được mặt sau, đang thử lại: $e')),
        );
      }
    } finally {
      _isCapturingSnapshot = false;
    }
  }

  Future<void> _captureManualNow() async {
    if (_isCapturingSnapshot || _isInitializing || _isDisposed || _isCompleted) {
      return;
    }
    if (_currentSide == CardScanSide.front) {
      final fallback = MrzScanner.mergeFrontQrAndOcr(
        qr: _bestFrontQr,
        ocr: _bestFrontOcr,
      );
      await _captureFrontAndAdvance(fallback);
    } else {
      final frontRef = _capturedFrontData ?? widget.initialFrontData;
      final emptyBack = frontRef != null && frontRef.hasBacKeys
          ? BackCccdResult(
              mrzResult: MrzResult(
                documentNumber: frontRef.documentNumber!,
                birthDateYYMMDD: frontRef.birthDateYYMMDD!,
                expiryDateYYMMDD: frontRef.expiryDateYYMMDD!,
                fullName: frontRef.fullName ?? '',
                isValidChecksum: false,
                wasAutoCorrected: true,
                fullCccdNumber: frontRef.cccdNumber,
              ),
            )
          : const BackCccdResult();
      await _captureBackAndComplete(emptyBack);
    }
  }

  void _completeOutcome(CardAutoScanOutcome outcome) {
    if (_isCompleted || _isDisposed) return;
    _isCompleted = true;
    _manualFallbackTimer?.cancel();
    widget.onCompleted(outcome);
  }

  Future<void> _toggleTorch() async {
    final next = !_isTorchOn;
    try {
      await _client.setTorch(next);
      if (mounted) {
        setState(() => _isTorchOn = next);
        HapticFeedback.selectionClick();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final activeTitle = widget.title ??
        (widget.mode == CardScanMode.backOnly
            ? 'Quét Mặt Sau CCCD'
            : widget.mode == CardScanMode.frontOnly
                ? 'Quét Mặt Trước CCCD'
                : 'Quét Tự Động CCCD 2 Mặt');

    final isLocked = _currentSide == CardScanSide.front
        ? _frontStableCount > 0
        : _backStableCount > 0;
    final accentColor = _isTransitioningSide || isLocked
        ? const Color(0xFF00E676)
        : (_qualityHint.isNotEmpty
            ? const Color(0xFFFFB300)
            : const Color(0xFF00E5FF));

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(CupertinoIcons.xmark,
                        color: Colors.white, size: 24),
                    onPressed:
                        widget.onCancel ?? () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          activeTitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            height: 1.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _buildSideProgressPills(accentColor),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isTorchOn
                          ? CupertinoIcons.bolt_fill
                          : CupertinoIcons.bolt_slash,
                      color: _isTorchOn ? Colors.amberAccent : Colors.white70,
                      size: 22,
                    ),
                    onPressed: _toggleTorch,
                    tooltip: 'Bật/tắt đèn flash',
                  ),
                ],
              ),
            ),

            // Viewfinder + Native Texture + Card Cutout Overlay
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: _buildViewfinder(accentColor),
                ),
              ),
            ),

            // Bottom live guidance + manual fallback after 6s
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: accentColor.withValues(alpha: 0.45),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        if (_isCapturingSnapshot)
                          const CupertinoActivityIndicator(
                            color: Colors.white,
                            radius: 9,
                          )
                        else
                          Icon(
                            isLocked || _isTransitioningSide
                                ? CupertinoIcons.checkmark_seal_fill
                                : CupertinoIcons.viewfinder,
                            color: accentColor,
                            size: 18,
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _isCapturingSnapshot
                                ? 'Đang khóa nét & trích xuất dữ liệu...'
                                : (_qualityHint.isNotEmpty
                                    ? _qualityHint
                                    : _statusMessage),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_showManualButton) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00E5FF),
                          foregroundColor: Colors.black,
                          disabledBackgroundColor: Colors.white24,
                          disabledForegroundColor: Colors.white54,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed:
                            _isCapturingSnapshot ? null : _captureManualNow,
                        icon: _isCapturingSnapshot
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.black54),
                              )
                            : const Icon(CupertinoIcons.camera_fill, size: 18),
                        label: Text(
                          _currentSide == CardScanSide.front
                              ? 'Chụp mặt trước thủ công'
                              : 'Chụp mặt sau thủ công',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSideProgressPills(Color accentColor) {
    if (widget.mode != CardScanMode.frontThenBack) {
      return Text(
        _currentSide == CardScanSide.front
            ? 'Mặt trước CCCD'
            : 'Mặt sau CCCD (MRZ)',
        style: TextStyle(
          color: accentColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          height: 1.25,
        ),
      );
    }

    final frontDone = _currentSide == CardScanSide.back;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildSidePillChip(
            label: '1. Mặt trước',
            done: frontDone,
            active: !frontDone,
            accentColor: accentColor,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              CupertinoIcons.chevron_right,
              size: 11,
              color: frontDone ? const Color(0xFF00E676) : Colors.white38,
            ),
          ),
          _buildSidePillChip(
            label: '2. Mặt sau MRZ',
            done: false,
            active: frontDone,
            accentColor: accentColor,
          ),
        ],
      ),
    );
  }

  Widget _buildSidePillChip({
    required String label,
    required bool done,
    required bool active,
    required Color accentColor,
  }) {
    final color = done
        ? const Color(0xFF00E676)
        : (active ? accentColor : Colors.white54);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: done || active ? 0.16 : 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withValues(alpha: done || active ? 0.5 : 0.18),
          width: 0.7,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (done) ...[
            const Icon(CupertinoIcons.checkmark_alt,
                size: 11, color: Color(0xFF00E676)),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinder(Color accentColor) {
    if (_hasError) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(CupertinoIcons.exclamationmark_triangle,
                color: Colors.white54, size: 42),
            const SizedBox(height: 12),
            const Text(
              'Không truy cập được camera quét CCCD.\nVui lòng cấp quyền camera và thử lại.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, fontSize: 13.5, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF00E5FF),
                minimumSize: const Size(120, 44),
              ),
              onPressed: () => _enqueueInitialize(),
              icon: const Icon(CupertinoIcons.arrow_clockwise, size: 18),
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
        final cardAspect = 85.6 / 54.0;
        final cardWidth = math.min(width * 0.90, height * 0.78 * cardAspect);
        final cardHeight = cardWidth / cardAspect;
        final cardRect = Rect.fromCenter(
          center: Offset(width / 2.0, height / 2.0),
          width: cardWidth,
          height: cardHeight,
        );

        final previewW = session.previewWidth > 0 ? session.previewWidth : width;
        final previewH =
            session.previewHeight > 0 ? session.previewHeight : height;

        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) async {
                final xNorm =
                    (details.localPosition.dx / width).clamp(0.0, 1.0);
                final yNorm =
                    (details.localPosition.dy / height).clamp(0.0, 1.0);
                _focusReticleTimer?.cancel();
                setState(() => _focusTapPos = details.localPosition);
                _focusReticleTimer = Timer(const Duration(milliseconds: 650), () {
                  if (mounted && !_isDisposed) {
                    setState(() => _focusTapPos = null);
                  }
                });
                try {
                  await _client.setFocusPoint(
                    xNorm,
                    yNorm,
                    sessionId: _viewSessionId,
                  );
                  HapticFeedback.selectionClick();
                } catch (_) {}
              },
              child: ClipRect(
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
            ),
            IgnorePointer(
              child: AnimatedBuilder(
                animation: _laserController,
                builder: (context, _) {
                  return CustomPaint(
                    size: Size(width, height),
                    painter: CardCutoutOverlayPainter(
                      cardRect: cardRect,
                      accentColor: accentColor,
                      scanProgress: _laserController.value,
                      showLaser: !_isTransitioningSide && !_isCapturingSnapshot,
                    ),
                  );
                },
              ),
            ),
            if (_focusTapPos != null)
              Positioned(
                left: (_focusTapPos!.dx - 24).clamp(4.0, math.max(4.0, width - 52)),
                top: (_focusTapPos!.dy - 24).clamp(4.0, math.max(4.0, height - 52)),
                child: IgnorePointer(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF00E5FF),
                        width: 1.8,
                      ),
                      color: const Color(0xFF00E5FF).withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ),
            if (_isTransitioningSide)
              Center(
                child: IgnorePointer(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: math.max(160.0, width * 0.86)),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFF00E676).withValues(alpha: 0.75),
                          width: 1.2,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.checkmark_circle_fill,
                            color: Color(0xFF00E676),
                            size: 22,
                          ),
                          SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Xong mặt trước • Lật mặt sau',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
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

/// Wrapper tương thích ngược cho caller cũ truyền `onCaptured(Uint8List)` đơn mặt.
class EkycCardCameraView extends StatelessWidget {
  final String title;
  final String hint;
  final ValueChanged<Uint8List> onCaptured;
  final VoidCallback? onCancel;

  @visibleForTesting
  final NativeCardScannerClient? scannerClient;

  const EkycCardCameraView({
    super.key,
    required this.title,
    required this.hint,
    required this.onCaptured,
    this.onCancel,
    this.scannerClient,
  });

  @override
  Widget build(BuildContext context) {
    final isBack = title.toLowerCase().contains('sau') ||
        title.toLowerCase().contains('mrz');
    return EkycCardAutoScannerView(
      mode: isBack ? CardScanMode.backOnly : CardScanMode.frontOnly,
      title: title,
      frontHint: hint,
      backHint: hint,
      scannerClient: scannerClient,
      onCancel: onCancel,
      onCompleted: (outcome) {
        final bytes = isBack ? outcome.backBytes : outcome.frontBytes;
        if (bytes != null) {
          onCaptured(bytes);
        }
      },
    );
  }
}
