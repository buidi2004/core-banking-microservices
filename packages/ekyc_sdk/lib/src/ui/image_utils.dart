import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';

/// Bộ tiện ích xử lý ảnh chuyên dụng cho eKYC:
/// - Khử lỗi xoay ngang EXIF qua Hardware Accelerated Codec của Skia/Impeller
/// - Giới hạn kích thước ảnh (targetWidth: 720 - 1080px)
/// - Trích xuất khung hình phụ (auxFrames) từ CameraImage YUV/NV21/BGRA không làm giật UI
class EkycImageUtils {
  /// Chuẩn hóa mảng byte ảnh chụp trước khi gửi lên AI Microservice
  static Future<Uint8List> prepareImageBytes(
    Uint8List rawBytes, {
    int targetWidth = 1080,
  }) async {
    if (rawBytes.isEmpty) return rawBytes;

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

  /// Chuyển 1 frame CameraImage (NV21 / YUV420 / BGRA) sang PNG thu nhỏ để làm auxFrame chống đánh tráo người.
  static Future<Uint8List?> encodeCameraImageAsPng(
    CameraImage image, {
    int maxWidth = 480,
    int sensorOrientation = 0,
  }) async {
    try {
      final int srcW = image.width;
      final int srcH = image.height;
      if (srcW <= 0 || srcH <= 0 || image.planes.isEmpty) return null;

      // Trên iOS (1 plane BGRA8888), AVCaptureVideoDataOutput thường đã xuất sẵn
      // buffer theo chiều dọc (srcW < srcH) dù sensorOrientation báo 90.
      final bool isIosAlreadyPortrait =
          image.planes.length == 1 && image.planes[0].bytesPerRow >= srcW * 4 && srcW < srcH;
      final int effectiveOrientation =
          isIosAlreadyPortrait ? 0 : ((sensorOrientation % 360) + 360) % 360;

      final bool isRotated = effectiveOrientation == 90 || effectiveOrientation == 270;
      final int orientedW = isRotated ? srcH : srcW;
      final int orientedH = isRotated ? srcW : srcH;

      final int step = math.max(1, (orientedW / maxWidth).ceil());
      final int outW = math.max(1, orientedW ~/ step);
      final int outH = math.max(1, orientedH ~/ step);
      final rgba = Uint8List(outW * outH * 4);

      if (image.planes.length == 1 && image.planes[0].bytesPerRow >= srcW * 4) {
        // BGRA8888 (iOS)
        final plane = image.planes[0];
        for (int dy = 0; dy < outH; dy++) {
          final oy = dy * step;
          for (int dx = 0; dx < outW; dx++) {
            final ox = dx * step;
            final (sx, sy) = _mapRotatedCoord(ox, oy, srcW, srcH, effectiveOrientation);
            final srcIdx = sy * plane.bytesPerRow + sx * 4;
            final dstIdx = (dy * outW + dx) * 4;
            if (srcIdx + 3 < plane.bytes.length) {
              rgba[dstIdx] = plane.bytes[srcIdx + 2];
              rgba[dstIdx + 1] = plane.bytes[srcIdx + 1];
              rgba[dstIdx + 2] = plane.bytes[srcIdx];
              rgba[dstIdx + 3] = 255;
            }
          }
        }
      } else if (image.planes.length >= 2) {
        final yPlane = image.planes[0];
        final uPlane = image.planes[1];
        final vPlane = image.planes.length > 2 ? image.planes[2] : null;
        final int uPixelStride = uPlane.bytesPerPixel ?? (vPlane == null ? 2 : 1);
        final int vPixelStride = vPlane?.bytesPerPixel ?? 2;

        for (int dy = 0; dy < outH; dy++) {
          final oy = dy * step;
          for (int dx = 0; dx < outW; dx++) {
            final ox = dx * step;
            final (sx, sy) = _mapRotatedCoord(ox, oy, srcW, srcH, effectiveOrientation);
            final yIdx = sy * yPlane.bytesPerRow + sx;
            final int yVal = yIdx < yPlane.bytes.length ? yPlane.bytes[yIdx] : 128;

            final int uvx = sx >> 1;
            final int uvy = sy >> 1;
            int uVal = 128;
            int vVal = 128;
            if (vPlane == null) {
              // NV21: plane[1] xen kẽ VU
              final vuIdx = uvy * uPlane.bytesPerRow + uvx * uPixelStride;
              if (vuIdx + 1 < uPlane.bytes.length) {
                vVal = uPlane.bytes[vuIdx];
                uVal = uPlane.bytes[vuIdx + 1];
              }
            } else {
              final uIdx = uvy * uPlane.bytesPerRow + uvx * uPixelStride;
              final vIdx = uvy * vPlane.bytesPerRow + uvx * vPixelStride;
              if (uIdx < uPlane.bytes.length) uVal = uPlane.bytes[uIdx];
              if (vIdx < vPlane.bytes.length) vVal = vPlane.bytes[vIdx];
            }

            final int c = yVal - 16;
            final int d = uVal - 128;
            final int e = vVal - 128;
            final int dstIdx = (dy * outW + dx) * 4;
            rgba[dstIdx] = ((298 * c + 409 * e + 128) >> 8).clamp(0, 255);
            rgba[dstIdx + 1] = ((298 * c - 100 * d - 208 * e + 128) >> 8).clamp(0, 255);
            rgba[dstIdx + 2] = ((298 * c + 516 * d + 128) >> 8).clamp(0, 255);
            rgba[dstIdx + 3] = 255;
          }
        }
      } else {
        return null;
      }

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        rgba,
        outW,
        outH,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      final decoded = await completer.future;
      final byteData = await decoded.toByteData(format: ui.ImageByteFormat.png);
      decoded.dispose();
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  static (int, int) _mapRotatedCoord(
    int ox,
    int oy,
    int srcW,
    int srcH,
    int sensorOrientation,
  ) {
    switch (sensorOrientation) {
      case 90:
        return (oy.clamp(0, srcW - 1), (srcH - 1 - ox).clamp(0, srcH - 1));
      case 180:
        return ((srcW - 1 - ox).clamp(0, srcW - 1), (srcH - 1 - oy).clamp(0, srcH - 1));
      case 270:
        return ((srcW - 1 - oy).clamp(0, srcW - 1), ox.clamp(0, srcH - 1));
      default:
        return (ox.clamp(0, srcW - 1), oy.clamp(0, srcH - 1));
    }
  }
}
