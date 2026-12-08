import 'dart:async';

import 'package:flutter/services.dart';

import '../models/ekyc_models.dart';
import '../platform/ekyc_sdk_channels.dart';

class NativeCameraSessionInfo {
  final int textureId;
  final double previewWidth;
  final double previewHeight;
  final int sensorOrientation;
  final String cameraId;
  final String lensFacing;
  final String hardwareLevel;
  final bool isMirrored;

  const NativeCameraSessionInfo({
    required this.textureId,
    required this.previewWidth,
    required this.previewHeight,
    required this.sensorOrientation,
    required this.cameraId,
    required this.lensFacing,
    required this.hardwareLevel,
    this.isMirrored = false,
  });

  factory NativeCameraSessionInfo.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    return NativeCameraSessionInfo(
      textureId: (map['textureId'] as num?)?.toInt() ?? -1,
      previewWidth: (map['previewWidth'] as num?)?.toDouble() ?? 720.0,
      previewHeight: (map['previewHeight'] as num?)?.toDouble() ?? 1280.0,
      sensorOrientation: (map['sensorOrientation'] as num?)?.toInt() ?? 0,
      cameraId: map['cameraId']?.toString() ?? 'unknown',
      lensFacing: map['lensFacing']?.toString() ?? 'UNKNOWN',
      hardwareLevel: map['hardwareLevel']?.toString() ?? 'UNKNOWN',
      isMirrored: map['isMirrored'] == true,
    );
  }
}

class NativeCameraEvent {
  final bool faceDetected;
  final bool inOval;
  final String hintCode;
  final String hintMessage;
  final int stepNumber;
  final int totalSteps;
  final double progress;
  final String? currentChallenge;
  final List<String> completedChallenges;
  final double? meanBrightness;
  final bool stepJustPassed;
  final bool isCompleted;

  const NativeCameraEvent({
    required this.faceDetected,
    required this.inOval,
    required this.hintCode,
    required this.hintMessage,
    required this.stepNumber,
    required this.totalSteps,
    required this.progress,
    this.currentChallenge,
    this.completedChallenges = const [],
    this.meanBrightness,
    this.stepJustPassed = false,
    this.isCompleted = false,
  });

  factory NativeCameraEvent.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    final rawCompleted = map['completedChallenges'];
    final completed = rawCompleted is List
        ? rawCompleted.map((e) => e.toString()).toList(growable: false)
        : const <String>[];
    return NativeCameraEvent(
      faceDetected: map['faceDetected'] as bool? ?? false,
      inOval: map['inOval'] as bool? ?? false,
      hintCode: map['hintCode']?.toString() ?? '',
      hintMessage: map['hintMessage']?.toString() ??
          'Căn chỉnh khuôn mặt vào giữa vòng tròn',
      stepNumber: (map['stepNumber'] as num?)?.toInt() ?? 1,
      totalSteps: (map['totalSteps'] as num?)?.toInt() ?? 3,
      progress: (map['progress'] as num?)?.toDouble() ?? 0.0,
      currentChallenge: map['currentChallenge']?.toString(),
      completedChallenges: completed,
      meanBrightness: (map['meanBrightness'] as num?)?.toDouble(),
      stepJustPassed: map['stepJustPassed'] as bool? ?? false,
      isCompleted: map['isCompleted'] as bool? ?? false,
    );
  }
}

class NativeVerificationBundle {
  final Uint8List bestFrameJpegBytes;
  final String? bestFramePath;
  final List<Uint8List> auxFramesJpegBytes;
  final List<Uint8List> burstFramesJpegBytes;
  final List<String> completedChallenges;
  final Map<String, dynamic> cameraAttestation;
  final Map<String, dynamic> qualityTelemetry;

  const NativeVerificationBundle({
    required this.bestFrameJpegBytes,
    this.bestFramePath,
    required this.auxFramesJpegBytes,
    this.burstFramesJpegBytes = const [],
    required this.completedChallenges,
    required this.cameraAttestation,
    this.qualityTelemetry = const {},
  });

  factory NativeVerificationBundle.fromMap(Map<Object?, Object?> raw) {
    final map = deepNormalizePlatformMap(raw);
    final bestRaw = map['bestFrameJpegBytes'];
    final bestBytes = bestRaw is Uint8List
        ? bestRaw
        : (bestRaw is List
            ? Uint8List.fromList(bestRaw.cast<int>())
            : Uint8List(0));

    final auxList = <Uint8List>[];
    final rawAux = map['auxFramesJpegBytes'];
    if (rawAux is List) {
      for (final item in rawAux) {
        if (item is Uint8List && item.isNotEmpty) {
          auxList.add(item);
        } else if (item is List && item.isNotEmpty) {
          auxList.add(Uint8List.fromList(item.cast<int>()));
        }
      }
    }

    final rawCompleted = map['completedChallenges'];
    final completed = rawCompleted is List
        ? rawCompleted.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    final rawAtt = map['cameraAttestation'];
    final attestation = rawAtt is Map
        ? deepNormalizePlatformMap(rawAtt)
        : const <String, dynamic>{};

    final rawPath = map['bestFramePath']?.toString();

    final burstList = <Uint8List>[];
    final rawBurst = map['burstFramesJpegBytes'];
    if (rawBurst is List) {
      for (final item in rawBurst) {
        if (item is Uint8List && item.isNotEmpty) {
          burstList.add(item);
        } else if (item is List && item.isNotEmpty) {
          burstList.add(Uint8List.fromList(item.cast<int>()));
        }
      }
    }

    final rawTelemetry = map['qualityTelemetry'];
    final telemetry = rawTelemetry is Map
        ? deepNormalizePlatformMap(rawTelemetry)
        : const <String, dynamic>{};

    return NativeVerificationBundle(
      bestFrameJpegBytes: bestBytes,
      bestFramePath: (rawPath != null && rawPath.isNotEmpty) ? rawPath : null,
      auxFramesJpegBytes: List<Uint8List>.unmodifiable(auxList),
      burstFramesJpegBytes: List<Uint8List>.unmodifiable(burstList),
      completedChallenges: completed,
      cameraAttestation: attestation,
      qualityTelemetry: telemetry,
    );
  }
}

abstract interface class NativeCameraClient {
  Stream<NativeCameraEvent> get events;

  Stream<NativeCameraEvent> eventsForSession(String sessionId) => events;

  Future<NativeCameraSessionInfo> initialize({
    String lensDirection = 'front',
    int targetMaxWidth = 1080,
    int auxMaxWidth = 480,
    List<LivenessChallenge>? challenges,
    String? sessionId,
    String? ekycSessionId,
    Map<String, dynamic>? qualityConfig,
    String? playIntegrityToken,
  });

  Future<void> startLivenessStream({List<LivenessChallenge>? challenges});

  Future<void> stopStream();

  Future<NativeVerificationBundle> captureVerificationBundle();

  Future<void> setTorch(bool enabled);

  Future<void> dispose({String? sessionId});
}

abstract interface class ScreenFillLightCapable {
  Future<void> setScreenFillLight(bool enabled);
}

class MethodChannelNativeCameraClient
    implements NativeCameraClient, ScreenFillLightCapable {
  static const MethodChannel _method =
      MethodChannel(EkycSdkChannels.cameraMethod);
  static const EventChannel _eventsChannel =
      EventChannel(EkycSdkChannels.cameraEvent);

  Stream<NativeCameraEvent>? _cachedEvents;
  String? _activeSessionId;

  @override
  Stream<NativeCameraEvent> get events => _cachedEvents ??= _eventsChannel
      .receiveBroadcastStream()
      .where((event) => event is Map)
      .map((event) => NativeCameraEvent.fromMap(event as Map<Object?, Object?>));

  @override
  Stream<NativeCameraEvent> eventsForSession(String sessionId) => _eventsChannel
      .receiveBroadcastStream(sessionId)
      .where((event) => event is Map)
      .map((event) => NativeCameraEvent.fromMap(event as Map<Object?, Object?>));

  @override
  Future<NativeCameraSessionInfo> initialize({
    String lensDirection = 'front',
    int targetMaxWidth = 1080,
    int auxMaxWidth = 480,
    List<LivenessChallenge>? challenges,
    String? sessionId,
    String? ekycSessionId,
    Map<String, dynamic>? qualityConfig,
    String? playIntegrityToken,
  }) async {
    _activeSessionId = sessionId;
    final wireChallenges = challenges?.map((c) => c.wireName).toList();
    final raw = await _method.invokeMapMethod<Object?, Object?>(
      'initialize',
      <String, dynamic>{
        'lensDirection': lensDirection,
        'targetMaxWidth': targetMaxWidth,
        'auxMaxWidth': auxMaxWidth,
        if (wireChallenges != null && wireChallenges.isNotEmpty)
          'challenges': wireChallenges,
        if (sessionId != null) 'sessionId': sessionId,
        if (ekycSessionId != null && ekycSessionId.isNotEmpty)
          'ekycSessionId': ekycSessionId,
        if (qualityConfig != null && qualityConfig.isNotEmpty)
          'qualityConfig': qualityConfig,
        if (playIntegrityToken != null && playIntegrityToken.isNotEmpty)
          'playIntegrityToken': playIntegrityToken,
      },
    );
    if (raw == null) {
      throw PlatformException(
        code: 'null_session',
        message: 'Native camera returned null session info',
      );
    }
    return NativeCameraSessionInfo.fromMap(raw);
  }

  @override
  Future<void> startLivenessStream({List<LivenessChallenge>? challenges}) async {
    final wireChallenges = challenges?.map((c) => c.wireName).toList();
    await _method.invokeMethod<void>(
      'startLivenessStream',
      <String, dynamic>{
        if (wireChallenges != null && wireChallenges.isNotEmpty)
          'challenges': wireChallenges,
      },
    );
  }

  @override
  Future<void> stopStream() async {
    await _method.invokeMethod<void>('stopStream');
  }

  @override
  Future<NativeVerificationBundle> captureVerificationBundle() async {
    final raw = await _method
        .invokeMapMethod<Object?, Object?>('captureVerificationBundle');
    if (raw == null) {
      throw PlatformException(
        code: 'null_bundle',
        message: 'Native camera returned null verification bundle',
      );
    }
    return NativeVerificationBundle.fromMap(raw);
  }

  @override
  Future<void> setTorch(bool enabled) async {
    await _method.invokeMethod<void>('setTorch', {'enabled': enabled});
  }

  @override
  Future<void> setScreenFillLight(bool enabled) async {
    try {
      await _method
          .invokeMethod<void>('setScreenFillLight', {'enabled': enabled});
    } on MissingPluginException {
      // Safe no-op in widget/unit test environments without native runner.
    }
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
      // Safe no-op in widget/unit test environments without native runner.
    } finally {
      if (id == _activeSessionId) {
        _activeSessionId = null;
      }
    }
  }
}

/// Normalizes nested platform channel maps recursively without copying bytes.
Map<String, dynamic> deepNormalizePlatformMap(Map<Object?, Object?> input) {
  final out = <String, dynamic>{};
  input.forEach((key, value) {
    if (key == null) return;
    out[key.toString()] = _normalizeValue(value);
  });
  return out;
}

dynamic _normalizeValue(dynamic value) {
  if (value is Uint8List) return value;
  if (value is Map) {
    return deepNormalizePlatformMap(value.cast<Object?, Object?>());
  }
  if (value is List) {
    return value.map(_normalizeValue).toList(growable: false);
  }
  return value;
}
