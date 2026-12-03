import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../platform/ekyc_sdk_channels.dart';

/// Bộ tiện ích xử lý ảnh cho eKYC:
/// - Fast-path: bỏ qua decode/re-encode nếu ảnh đã là JPEG chuẩn hướng EXIF (Orientation=1/absent)
///   và chiều rộng <= [targetWidth] (ảnh do Native CameraX/AVFoundation xuất ra).
/// - Native JPEG normalize: dùng ImageIO / BitmapFactory phía native để xuất JPEG nhẹ (~150KB)
///   thay vì PNG ~4MB khi ảnh thẻ >1080px hoặc có thẻ EXIF xoay ngang.
/// - Fallback: khử lỗi xoay ngang EXIF & giới hạn kích thước qua Skia/Impeller codec nếu thiếu channel.
class EkycImageUtils {
  static const MethodChannel _cameraChannel =
      MethodChannel(EkycSdkChannels.cameraMethod);

  /// Chuẩn hóa mảng byte ảnh chụp trước khi gửi lên AI Microservice.
  static Future<Uint8List> prepareImageBytes(
    Uint8List rawBytes, {
    int targetWidth = 1080,
  }) async {
    if (rawBytes.isEmpty) return rawBytes;

    if (isUprightJpegWithinWidth(rawBytes, targetWidth)) {
      return rawBytes;
    }

    if (!kIsWeb) {
      try {
        final nativeNormalized = await _cameraChannel.invokeMethod<Uint8List>(
          'normalizeJpeg',
          <String, dynamic>{
            'bytes': rawBytes,
            'maxWidth': targetWidth,
            'quality': 88,
          },
        );
        if (nativeNormalized != null && nativeNormalized.isNotEmpty) {
          return nativeNormalized;
        }
      } on MissingPluginException {
        // Fallback to Flutter codec in unit tests / headless runners.
      } on PlatformException {
        // Fallback to Flutter codec below if native decoding fails.
      }
    }

    final codec = await ui.instantiateImageCodec(
      rawBytes,
      targetWidth: targetWidth,
      allowUpscaling: false,
    );
    final frameInfo = await codec.getNextFrame();
    final byteData =
        await frameInfo.image.toByteData(format: ui.ImageByteFormat.png);
    frameInfo.image.dispose();
    codec.dispose();

    if (byteData == null) return rawBytes;
    return byteData.buffer.asUint8List();
  }

  /// Kiểm tra nhanh JPEG đã xoay thẳng (EXIF orientation không tồn tại hoặc == 1)
  /// và chiều rộng <= [maxWidth] mà không cần giải mã toàn bộ pixel.
  static bool isUprightJpegWithinWidth(Uint8List bytes, int maxWidth) {
    if (bytes.length < 4 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      return false;
    }

    int offset = 2;
    int? sofWidth;
    bool exifCheckedOk = true;

    while (offset + 1 < bytes.length) {
      if (bytes[offset] != 0xFF) {
        return false;
      }
      while (offset < bytes.length && bytes[offset] == 0xFF) {
        offset++;
      }
      if (offset >= bytes.length) break;

      final marker = bytes[offset++];
      // EOI or SOS -> stop header scan
      if (marker == 0xD9 || marker == 0xDA) {
        break;
      }
      // Standalone markers without length
      if (marker == 0x00 ||
          marker == 0x01 ||
          (marker >= 0xD0 && marker <= 0xD7)) {
        continue;
      }

      if (offset + 1 >= bytes.length) break;
      final segLen = (bytes[offset] << 8) | bytes[offset + 1];
      if (segLen < 2 || offset + segLen > bytes.length) {
        return false;
      }

      final payloadStart = offset + 2;
      final payloadLen = segLen - 2;

      if (marker == 0xE1 && payloadLen >= 14) {
        final orientation = _readExifOrientation(bytes, payloadStart, payloadLen);
        if (orientation != null && orientation != 1) {
          exifCheckedOk = false;
        }
      } else if (_isSofMarker(marker) && payloadLen >= 5) {
        sofWidth = (bytes[payloadStart + 3] << 8) | bytes[payloadStart + 4];
        break;
      }

      offset += segLen;
    }

    return exifCheckedOk &&
        sofWidth != null &&
        sofWidth > 0 &&
        (maxWidth <= 0 || sofWidth <= maxWidth);
  }

  static bool _isSofMarker(int marker) {
    return (marker >= 0xC0 && marker <= 0xC3) ||
        (marker >= 0xC5 && marker <= 0xC7) ||
        (marker >= 0xC9 && marker <= 0xCB) ||
        (marker >= 0xCD && marker <= 0xCF);
  }

  static int? _readExifOrientation(Uint8List bytes, int start, int length) {
    if (length < 14) return null;
    // "Exif\0\0"
    if (bytes[start] != 0x45 ||
        bytes[start + 1] != 0x78 ||
        bytes[start + 2] != 0x69 ||
        bytes[start + 3] != 0x66 ||
        bytes[start + 4] != 0x00 ||
        bytes[start + 5] != 0x00) {
      return null;
    }
    final tiff = start + 6;
    final tiffLen = length - 6;
    if (tiffLen < 8) return null;

    final bool littleEndian;
    if (bytes[tiff] == 0x49 && bytes[tiff + 1] == 0x49) {
      littleEndian = true;
    } else if (bytes[tiff] == 0x4D && bytes[tiff + 1] == 0x4D) {
      littleEndian = false;
    } else {
      return null;
    }

    int readU16(int pos) {
      if (pos + 1 >= start + length) return 0;
      return littleEndian
          ? (bytes[pos] | (bytes[pos + 1] << 8))
          : ((bytes[pos] << 8) | bytes[pos + 1]);
    }

    int readU32(int pos) {
      if (pos + 3 >= start + length) return 0;
      return littleEndian
          ? (bytes[pos] |
              (bytes[pos + 1] << 8) |
              (bytes[pos + 2] << 16) |
              (bytes[pos + 3] << 24))
          : ((bytes[pos] << 24) |
              (bytes[pos + 1] << 16) |
              (bytes[pos + 2] << 8) |
              bytes[pos + 3]);
    }

    if (readU16(tiff + 2) != 0x002A) return null;
    final ifdOffset = readU32(tiff + 4);
    final ifdPos = tiff + ifdOffset;
    if (ifdPos < tiff || ifdPos + 2 > start + length) return null;

    final entries = readU16(ifdPos);
    for (int i = 0; i < entries; i++) {
      final entryPos = ifdPos + 2 + i * 12;
      if (entryPos + 12 > start + length) break;
      final tag = readU16(entryPos);
      if (tag == 0x0112) {
        return readU16(entryPos + 8);
      }
    }
    return null;
  }
}
