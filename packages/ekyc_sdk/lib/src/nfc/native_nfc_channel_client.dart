import 'dart:async';

import 'package:flutter/services.dart';

import '../platform/ekyc_sdk_channels.dart';

class NativeNfcProgressEvent {
  final double progress;
  final String message;
  final String stage;

  const NativeNfcProgressEvent({
    required this.progress,
    required this.message,
    required this.stage,
  });

  factory NativeNfcProgressEvent.fromDynamic(dynamic raw) {
    if (raw is Map) {
      return NativeNfcProgressEvent(
        progress: (raw['progress'] as num?)?.toDouble() ?? 0.0,
        message: raw['message']?.toString() ?? '',
        stage: raw['stage']?.toString() ?? 'READING',
      );
    }
    return const NativeNfcProgressEvent(
      progress: 0.0,
      message: '',
      stage: 'READING',
    );
  }
}

/// Client giao tiếp với native NFC plugin (`MethodChannel("com.senhong.ekyc/nfc")`
/// & `EventChannel("com.senhong.ekyc/nfc_progress")`).
class NativeNfcChannelClient {
  final MethodChannel _methodChannel;
  final EventChannel _progressChannel;

  NativeNfcChannelClient({
    MethodChannel? methodChannel,
    EventChannel? progressChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(EkycSdkChannels.nfcMethod),
        _progressChannel =
            progressChannel ?? const EventChannel(EkycSdkChannels.nfcProgressEvent);

  Future<bool> isNfcAvailable() async {
    try {
      final result = await _methodChannel.invokeMethod<bool>('isNfcAvailable');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<void> cancelRead() async {
    try {
      await _methodChannel.invokeMethod<dynamic>('cancelRead');
    } on MissingPluginException {
      // No-op in headless widget/unit tests.
    }
  }

  Stream<NativeNfcProgressEvent> progressStream() {
    return _progressChannel
        .receiveBroadcastStream()
        .map(NativeNfcProgressEvent.fromDynamic);
  }

  Future<Map<String, dynamic>> readChip({
    required String authMode,
    String? documentNumber,
    String? dateOfBirth,
    String? dateOfExpiry,
    String? can,
    String? fallbackCan,
    List<String> fallbackExpiryDates = const [],
    bool includeSod = true,
    int timeoutMs = 25000,
  }) async {
    final raw = await _methodChannel.invokeMapMethod<dynamic, dynamic>('readChip', {
      'authMode': authMode,
      if (documentNumber != null) 'documentNumber': documentNumber,
      if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
      if (dateOfExpiry != null) 'dateOfExpiry': dateOfExpiry,
      if (can != null) 'can': can,
      if (fallbackCan != null) 'fallbackCan': fallbackCan,
      if (fallbackExpiryDates.isNotEmpty)
        'fallbackExpiryDates': fallbackExpiryDates,
      'includeSod': includeSod,
      'timeoutMs': timeoutMs,
    });
    if (raw == null) {
      return const {};
    }
    return _deepStringKeyMap(raw);
  }

  static Map<String, dynamic> _deepStringKeyMap(Map<dynamic, dynamic> input) {
    final out = <String, dynamic>{};
    input.forEach((key, value) {
      if (key == null) return;
      final k = key.toString();
      if (value is Map) {
        out[k] = _deepStringKeyMap(value);
      } else {
        out[k] = value;
      }
    });
    return out;
  }
}
