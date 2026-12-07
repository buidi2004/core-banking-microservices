import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Bộ quản lý lưu trữ bảo mật cấp ứng dụng (chuẩn ngân hàng).
/// Được cấu hình tự động xử lý và phục hồi khi KeyStore của thiết bị Android bị lỗi hoặc đổi khóa
/// (như BadPaddingException, Cipher BAD_DECRYPT sau khi backup, update hoặc cài đè bản build).
class AppSecureStorage {
  static const AndroidOptions androidOptions = AndroidOptions(
    resetOnError: true,
  );

  static const IOSOptions iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock,
    synchronizable: false,
  );

  static const FlutterSecureStorage instance = FlutterSecureStorage(
    aOptions: androidOptions,
    iOptions: iosOptions,
  );

  /// Bộ đệm L1 RAM cache tốc độ cao (0ms, loại bỏ overhead MethodChannel IPC cho mỗi request)
  static final Map<String, String> _memoryCache = {};
  static final Set<String> _knownReadKeys = {};

  /// Đọc đồng bộ từ L1 RAM cache (0ms, không tạo Future/microtask).
  static String? readCached(String key) => _memoryCache[key];

  /// Xóa đồng bộ danh sách khóa khỏi L1 RAM cache (0ms, không chờ KeyStore IPC).
  static void evictCachedKeys(List<String> keys) {
    for (final key in keys) {
      _memoryCache.remove(key);
      _knownReadKeys.add(key);
    }
  }

  /// Kiểm tra khóa đã từng được đọc/ghi vào L1 cache hay chưa (kể cả khi giá trị null).
  static bool isKeyKnown(String key) =>
      _memoryCache.containsKey(key) || _knownReadKeys.contains(key);

  /// Đọc dữ liệu an toàn từ L1 Cache hoặc SecureStorage.
  static Future<String?> safeRead(FlutterSecureStorage storage,
      {required String key}) async {
    final useL1Cache = identical(storage, instance);
    if (useL1Cache) {
      if (_memoryCache.containsKey(key)) {
        return _memoryCache[key];
      }
      if (_knownReadKeys.contains(key)) {
        return null;
      }
    }
    try {
      final val = await storage.read(key: key);
      if (useL1Cache) {
        _knownReadKeys.add(key);
        if (val != null) {
          _memoryCache[key] = val;
        }
      }
      return val;
    } on MissingPluginException {
      rethrow;
    } catch (e) {
      debugPrint('[AppSecureStorage] Lỗi an toàn khi đọc khóa $key: $e');
      return null;
    }
  }

  /// Ghi dữ liệu an toàn vào SecureStorage và cập nhật L1 cache.
  static Future<void> safeWrite(FlutterSecureStorage storage,
      {required String key, required String value}) async {
    final useL1Cache = identical(storage, instance);
    if (useL1Cache) {
      _knownReadKeys.add(key);
      _memoryCache[key] = value;
    }
    try {
      await storage.write(key: key, value: value);
    } on MissingPluginException {
      rethrow;
    } catch (e) {
      debugPrint(
          '[AppSecureStorage] Lỗi an toàn khi ghi khóa $key: $e. Đang thiết lập lại...');
      try {
        await storage.deleteAll();
        await storage.write(key: key, value: value);
      } on MissingPluginException {
        rethrow;
      } catch (e) {
        if (e is MissingPluginException) {
          rethrow;
        }
      }
    }
  }

  /// Đọc song song nhiều khóa từ L1 cache / SecureStorage.
  static Future<Map<String, String?>> safeReadMany(
    FlutterSecureStorage storage,
    List<String> keys,
  ) async {
    final values = await Future.wait(
      keys.map((k) => safeRead(storage, key: k)),
    );
    return {
      for (var i = 0; i < keys.length; i++) keys[i]: values[i],
    };
  }

  /// Ghi đồng thời nhiều khóa (giảm độ trễ KeyStore/IPC từ N lần tuần tự xuống 1 batch).
  static Future<void> safeWriteBatch(
    FlutterSecureStorage storage,
    Map<String, String> entries,
  ) async {
    if (entries.isEmpty) return;
    if (identical(storage, instance)) {
      _knownReadKeys.addAll(entries.keys);
      _memoryCache.addAll(entries);
    }
    try {
      await Future.wait(
        entries.entries.map((e) => storage.write(key: e.key, value: e.value)),
      );
    } on MissingPluginException {
      rethrow;
    } catch (e) {
      debugPrint(
          '[AppSecureStorage] Lỗi batch ghi KeyStore: $e. Đang thiết lập lại...');
      try {
        await storage.deleteAll();
        await Future.wait(
          entries.entries.map((e) => storage.write(key: e.key, value: e.value)),
        );
      } on MissingPluginException {
        rethrow;
      } catch (retryErr) {
        if (retryErr is MissingPluginException) {
          rethrow;
        }
      }
    }
  }

  /// Xóa khóa an toàn khỏi cả L1 cache và SecureStorage.
  static Future<void> safeDelete(FlutterSecureStorage storage,
      {required String key}) async {
    if (identical(storage, instance)) {
      _memoryCache.remove(key);
      _knownReadKeys.add(key);
    }
    try {
      await storage.delete(key: key);
    } on MissingPluginException {
      rethrow;
    } catch (_) {}
  }

  /// Xóa đồng thời nhiều khóa khỏi L1 cache và SecureStorage.
  static Future<void> safeDeleteMany(
      FlutterSecureStorage storage, List<String> keys) async {
    if (keys.isEmpty) return;
    if (identical(storage, instance)) {
      for (final key in keys) {
        _memoryCache.remove(key);
        _knownReadKeys.add(key);
      }
    }
    try {
      await Future.wait(keys.map((k) => storage.delete(key: k)));
    } on MissingPluginException {
      rethrow;
    } catch (_) {}
  }

  /// Xóa toàn bộ dữ liệu an toàn
  static Future<void> safeDeleteAll(FlutterSecureStorage storage) async {
    if (identical(storage, instance)) {
      _memoryCache.clear();
      _knownReadKeys.clear();
    }
    try {
      await storage.deleteAll();
    } catch (_) {}
  }
}
