import 'dart:async';

import 'package:flutter/services.dart';

import '../platform/ekyc_sdk_channels.dart';
import 'native_camera_controller.dart' show deepNormalizePlatformMap;

enum CardScanSide {
  front('front'),
  back('back');

  final String wireName;
  const CardScanSide(this.wireName);

  static CardScanSide fromWire(String? raw) =>
      raw?.trim().toLowerCase() == 'back' ? CardScanSide.back : CardScanSide.front;
}

enum CardScanMode {
  frontOnly,
  backOnly,
  frontThenBack,
}

class NativeCardSessionInfo {
  final int textureId;
  final double previewWidth;
  final double previewHeight;
  final int sensorOrientation;

  const NativeCardSessionInfo({
    required this.textureId,
    required this.previewWidth,
    required this.previewHeight,
    required this.sensorOrientation,
  });

  factory NativeCardSessionInfo.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    return NativeCardSessionInfo(
      textureId: (map['textureId'] as num?)?.toInt() ?? -1,
      previewWidth: (map['previewWidth'] as num?)?.toDouble() ?? 1280.0,
      previewHeight: (map['previewHeight'] as num?)?.toDouble() ?? 960.0,
      sensorOrientation: (map['sensorOrientation'] as num?)?.toInt() ?? 0,
    );
  }
}

class NativeCardScanEvent {
  final CardScanSide side;
  final List<String> orderedLines;
  final String fullText;
  final String? qrRawValue;
  final double sharpnessScore;
  final double glareRatio;
  final bool hasTextInRoi;

  const NativeCardScanEvent({
    required this.side,
    this.orderedLines = const [],
    this.fullText = '',
    this.qrRawValue,
    this.sharpnessScore = 0.0,
    this.glareRatio = 0.0,
    this.hasTextInRoi = false,
  });

  bool get isSharpEnough => sharpnessScore >= 32.0;
  bool get hasExcessiveGlare => glareRatio >= 0.28;

  factory NativeCardScanEvent.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    final rawLines = map['orderedLines'];
    final lines = rawLines is List
        ? rawLines
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList(growable: false)
        : const <String>[];
    final qr = map['qrRawValue']?.toString().trim();
    return NativeCardScanEvent(
      side: CardScanSide.fromWire(map['side']?.toString()),
      orderedLines: lines,
      fullText: map['fullText']?.toString() ?? lines.join('\n'),
      qrRawValue: (qr != null && qr.isNotEmpty) ? qr : null,
      sharpnessScore: (map['sharpnessScore'] as num?)?.toDouble() ?? 0.0,
      glareRatio: (map['glareRatio'] as num?)?.toDouble() ?? 0.0,
      hasTextInRoi: map['hasTextInRoi'] == true,
    );
  }
}

class NativeCardSnapshot {
  final Uint8List jpegBytes;
  final int width;
  final int height;
  final double sharpnessScore;

  const NativeCardSnapshot({
    required this.jpegBytes,
    required this.width,
    required this.height,
    this.sharpnessScore = 0.0,
  });

  factory NativeCardSnapshot.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    final rawBytes = map['jpegBytes'];
    final Uint8List bytes;
    if (rawBytes is Uint8List) {
      bytes = rawBytes;
    } else if (rawBytes is List) {
      bytes = Uint8List.fromList(rawBytes.cast<int>());
    } else {
      bytes = Uint8List(0);
    }
    return NativeCardSnapshot(
      jpegBytes: bytes,
      width: (map['width'] as num?)?.toInt() ?? 0,
      height: (map['height'] as num?)?.toInt() ?? 0,
      sharpnessScore: (map['sharpnessScore'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

abstract class NativeCardScannerClient {
  Stream<NativeCardScanEvent> get events;

  Stream<NativeCardScanEvent> eventsForSession(String sessionId) => events;

  Future<NativeCardSessionInfo> initialize({
    CardScanSide initialSide = CardScanSide.front,
    int targetMaxWidth = 1080,
    String? sessionId,
  });

  Future<void> setTargetSide(CardScanSide side, {String? sessionId});

  Future<NativeCardSnapshot> captureSnapshot({
    required CardScanSide side,
    int maxWidth = 1080,
    int quality = 90,
    String? sessionId,
  });

  Future<void> setFocusPoint(double xNorm, double yNorm, {String? sessionId});

  Future<void> setTorch(bool enabled);

  Future<NativeCardScanEvent?> scanCardImageBytes(
    Uint8List bytes, {
    required CardScanSide side,
  });

  Future<void> dispose({String? sessionId});
}

class MethodChannelNativeCardScannerClient implements NativeCardScannerClient {
  static const MethodChannel _method =
      MethodChannel(EkycSdkChannels.cardScannerMethod);
  static const EventChannel _eventsChannel =
      EventChannel(EkycSdkChannels.cardScannerEvent);

  Stream<NativeCardScanEvent>? _cachedEvents;
  String? _activeSessionId;

  @override
  Stream<NativeCardScanEvent> get events => _cachedEvents ??= _eventsChannel
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .map((event) => NativeCardScanEvent.fromMap(event as Map<Object?, Object?>));

  @override
  Stream<NativeCardScanEvent> eventsForSession(String sessionId) => _eventsChannel
      .receiveBroadcastStream(sessionId)
      .where((event) => event is Map)
      .map((event) => NativeCardScanEvent.fromMap(event as Map<Object?, Object?>));

  @override
  Future<NativeCardSessionInfo> initialize({
    CardScanSide initialSide = CardScanSide.front,
    int targetMaxWidth = 1080,
    String? sessionId,
  }) async {
    _activeSessionId = sessionId;
    final raw = await _method.invokeMapMethod<Object?, Object?>(
      'initialize',
      <String, dynamic>{
        'side': initialSide.wireName,
        'targetMaxWidth': targetMaxWidth,
        if (sessionId != null) 'sessionId': sessionId,
      },
    );
    if (raw == null) {
      throw PlatformException(
        code: 'null_card_session',
        message: 'Native card scanner returned null session info',
      );
    }
    return NativeCardSessionInfo.fromMap(raw);
  }

  @override
  Future<void> setTargetSide(CardScanSide side, {String? sessionId}) async {
    final id = sessionId ?? _activeSessionId;
    await _method.invokeMethod<void>(
      'setTargetSide',
      <String, dynamic>{
        'side': side.wireName,
        if (id != null) 'sessionId': id,
      },
    );
  }

  @override
  Future<NativeCardSnapshot> captureSnapshot({
    required CardScanSide side,
    int maxWidth = 1080,
    int quality = 90,
    String? sessionId,
  }) async {
    final id = sessionId ?? _activeSessionId;
    final raw = await _method.invokeMapMethod<Object?, Object?>(
      'captureSnapshot',
      <String, dynamic>{
        'side': side.wireName,
        'maxWidth': maxWidth,
        'quality': quality,
        if (id != null) 'sessionId': id,
      },
    );
    if (raw == null) {
      throw PlatformException(
        code: 'null_card_snapshot',
        message: 'Native card scanner returned null snapshot',
      );
    }
    return NativeCardSnapshot.fromMap(raw);
  }

  @override
  Future<void> setFocusPoint(double xNorm, double yNorm, {String? sessionId}) async {
    final id = sessionId ?? _activeSessionId;
    await _method.invokeMethod<void>(
      'setFocusPoint',
      <String, dynamic>{
        'xNorm': xNorm.clamp(0.0, 1.0),
        'yNorm': yNorm.clamp(0.0, 1.0),
        if (id != null) 'sessionId': id,
      },
    );
  }

  @override
  Future<void> setTorch(bool enabled) async {
    await _method.invokeMethod<void>('setTorch', {'enabled': enabled});
  }

  @override
  Future<NativeCardScanEvent?> scanCardImageBytes(
    Uint8List bytes, {
    required CardScanSide side,
  }) async {
    final raw = await _method.invokeMapMethod<Object?, Object?>(
      'scanCardImageBytes',
      <String, dynamic>{
        'bytes': bytes,
        'side': side.wireName,
      },
    );
    if (raw == null) return null;
    final map = deepNormalizePlatformMap(raw);
    final rawLines = map['orderedLines'];
    final lines = rawLines is List
        ? rawLines.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const <String>[];
    final qr = (map['qrRawValue'] as String?)?.trim();
    return NativeCardScanEvent(
      side: side,
      orderedLines: lines,
      fullText: lines.join('\n'),
      qrRawValue: (qr == null || qr.isEmpty) ? null : qr,
      sharpnessScore: 100.0,
      glareRatio: 0.0,
      hasTextInRoi: lines.isNotEmpty || (qr != null && qr.isNotEmpty),
    );
  }

  @override
  Future<void> dispose({String? sessionId}) async {
    final id = sessionId ?? _activeSessionId;
    try {
      await _method.invokeMethod<void>(
        'dispose',
        id != null ? <String, dynamic>{'sessionId': id} : null,
      );
    } on MissingPluginException {
      // Safe no-op in widget/unit tests without native runner.
    } finally {
      if (id == _activeSessionId) {
        _activeSessionId = null;
      }
    }
  }
}
