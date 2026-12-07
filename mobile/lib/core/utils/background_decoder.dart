import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show Uint8List, compute, kIsWeb;

/// Tách tác vụ giải mã JSON / Base64 dung lượng lớn (> 4 KB) sang isolate nền
/// qua [compute] nhằm tránh giật khung hình trên UI Isolate, đồng thời giữ
/// đường chạy đồng bộ cho payload nhỏ và môi trường `flutter_test` (`FakeAsync`).
class BackgroundDecoder {
  BackgroundDecoder._();

  static const int offloadThresholdChars = 4096;

  static bool get _canUseBackgroundIsolate =>
      !kIsWeb && !Platform.environment.containsKey('FLUTTER_TEST');

  /// Giải mã chuỗi JSON; chuỗi > 4 KB được đẩy sang isolate nền trên thiết bị.
  static Future<dynamic> decodeJson(String raw) {
    if (_canUseBackgroundIsolate && raw.length > offloadThresholdChars) {
      return compute(decodeJsonSync, raw);
    }
    return Future<dynamic>.value(decodeJsonSync(raw));
  }

  /// Giải mã hàng loạt chuỗi JSON object thành danh sách Map.
  static Future<List<Map<String, dynamic>>> decodeJsonMapBatch(
    List<String> rawPayloads, {
    int? totalChars,
  }) {
    final chars =
        totalChars ?? rawPayloads.fold<int>(0, (sum, item) => sum + item.length);
    if (_canUseBackgroundIsolate && chars > offloadThresholdChars) {
      return compute(decodeJsonMapBatchSync, rawPayloads);
    }
    return Future<List<Map<String, dynamic>>>.value(
      decodeJsonMapBatchSync(rawPayloads),
    );
  }

  /// Làm sạch khoảng trắng và giải mã chuỗi Base64 thành bytes.
  static Future<({Uint8List bytes, String cleanB64})?> decodeBase64(
    String raw,
  ) {
    if (_canUseBackgroundIsolate && raw.length > offloadThresholdChars) {
      return compute(cleanAndDecodeBase64Sync, raw);
    }
    return Future<({Uint8List bytes, String cleanB64})?>.value(
      cleanAndDecodeBase64Sync(raw),
    );
  }
}

/// Top-level helper dùng cho [compute] giải mã chuỗi JSON.
dynamic decodeJsonSync(String raw) => jsonDecode(raw);

/// Top-level helper dùng cho [compute] giải mã danh sách chuỗi JSON object.
List<Map<String, dynamic>> decodeJsonMapBatchSync(List<String> payloads) {
  return payloads.map((raw) {
    if (raw.isEmpty) return const <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return const <String, dynamic>{};
  }).toList(growable: false);
}

/// Top-level helper dùng cho [compute] làm sạch và giải mã Base64.
({Uint8List bytes, String cleanB64})? cleanAndDecodeBase64Sync(String raw) {
  if (raw.isEmpty) return null;
  try {
    final cleanB64 = raw.replaceAll(RegExp(r'\s+'), '');
    return (bytes: base64Decode(cleanB64), cleanB64: cleanB64);
  } catch (_) {
    return null;
  }
}
