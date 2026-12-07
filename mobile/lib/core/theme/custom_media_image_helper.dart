import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Tiện ích dùng chung cho luồng chọn ảnh nền / Hero Banner từ thiết bị:
/// - Gọi `ImagePicker` với `requestFullMetadata: false` để tránh xin quyền EXIF thừa.
/// - Kiểm tra giới hạn dung lượng 5 MB và xác thực cấu trúc header nhị phân của tệp ảnh.
class CustomMediaImageHelper {
  CustomMediaImageHelper._();

  /// Ngưỡng dung lượng tối đa cho ảnh người dùng tải từ thiết bị (5 MB).
  static const int maxUploadBytes = 5 * 1024 * 1024;

  /// Khóa đánh dấu trong `SharedPreferences` khi ảnh đang dùng chính là ảnh tùy
  /// chỉnh đã lưu ở slot `keyCustom*`, tránh lưu trùng chuỗi Base64 gấp đôi.
  static const String customSentinel = '__SEN_CUSTOM_SAVED__';

  /// Mở bộ chọn ảnh/camera (hoặc [override] khi kiểm thử) và đọc bytes an toàn.
  static Future<Uint8List?> pickImageBytes({
    required ImageSource source,
    required double maxWidth,
    required double maxHeight,
    Future<Uint8List?> Function(ImageSource source)? override,
    ImagePicker? picker,
  }) async {
    if (override != null) {
      return override(source);
    }
    final activePicker = picker ?? ImagePicker();
    final XFile? picked = await activePicker.pickImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: 85,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    return picked.readAsBytes();
  }

  /// Trả về thông báo lỗi tiếng Việt nếu [bytes] vượt giới hạn hoặc không phải
  /// tệp ảnh hợp lệ; trả về `null` khi hợp lệ.
  static Future<String?> validateImageBytes(Uint8List bytes) async {
    if (bytes.isEmpty) {
      return 'Tệp ảnh rỗng hoặc không đọc được dữ liệu.';
    }
    if (bytes.length > maxUploadBytes) {
      return 'Ảnh vượt quá dung lượng tối đa 5 MB. Vui lòng chọn ảnh nhẹ hơn.';
    }
    if (!_hasValidImageSignature(bytes)) {
      return 'Tệp ảnh không hợp lệ hoặc bị hỏng. Vui lòng chọn ảnh PNG, JPG hoặc WEBP.';
    }
    return null;
  }

  static bool _hasValidImageSignature(Uint8List bytes) {
    // PNG: 8-byte signature + IHDR chunk (>= 24 bytes) with positive width/height
    if (bytes.length >= 24 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      final width =
          (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
      final height =
          (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
      return width > 0 && height > 0;
    }
    // JPEG: SOI (FF D8) + marker prefix FF (>= 16 bytes)
    if (bytes.length >= 16 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return true;
    }
    // WEBP: RIFF....WEBP (>= 16 bytes)
    if (bytes.length >= 16 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    // GIF: GIF87a / GIF89a (>= 14 bytes)
    if (bytes.length >= 14 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x38 &&
        (bytes[4] == 0x37 || bytes[4] == 0x39) &&
        bytes[5] == 0x61) {
      return true;
    }
    // BMP: BM (>= 26 bytes)
    if (bytes.length >= 26 && bytes[0] == 0x42 && bytes[1] == 0x4D) {
      return true;
    }
    // HEIC / HEIF / AVIF: ISO-BMFF 'ftyp' at offset 4
    if (bytes.length >= 16 &&
        bytes[4] == 0x66 &&
        bytes[5] == 0x74 &&
        bytes[6] == 0x79 &&
        bytes[7] == 0x70) {
      return true;
    }
    return false;
  }

  /// Định dạng MIME theo magic header thực tế của tệp ảnh.
  static String detectMime(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return 'image/gif';
    }
    return 'image/jpeg';
  }

  /// Chuyển [PlatformException] khi truy cập thư viện/camera thành thông báo dễ hiểu.
  static String friendlyPlatformError(PlatformException e) {
    return 'Không thể truy cập ảnh (${e.message ?? e.code}). Vui lòng kiểm tra quyền ứng dụng.';
  }
}
