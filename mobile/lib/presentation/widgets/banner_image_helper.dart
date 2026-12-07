import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/dio_client.dart';

/// Chuẩn hóa đường dẫn ảnh banner từ backend:
/// - `assets/...` -> giữ nguyên để tải bằng `Image.asset`
/// - `/promotions/media/{id}` hoặc `/api/v1/promotions/media/{id}` -> ghép baseUrl hiện hành của DioClient
/// - `http(s)://...` -> giữ nguyên URL mạng
String? resolveBannerImageUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  if (trimmed.startsWith('/promotions/media/') ||
      trimmed.startsWith('/api/v1/promotions/media/')) {
    var base = DioClient.sharedDio.options.baseUrl.trim();
    while (base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    if (trimmed.startsWith('/api/v1/') && base.endsWith('/api/v1')) {
      base = base.substring(0, base.length - '/api/v1'.length);
    }
    return '$base$trimmed';
  }
  return null;
}

/// Dựng widget ảnh banner an toàn (hỗ trợ cả asset cục bộ lẫn ảnh upload/HTTPS từ Web CMS).
Widget buildBannerImage(
  String? source, {
  required String fallbackAsset,
  BoxFit fit = BoxFit.cover,
  Alignment alignment = Alignment.centerRight,
  int? cacheWidth,
  double? height,
}) {
  final effectiveSource =
      (source == null || source.trim().isEmpty) ? fallbackAsset : source.trim();
  final networkUrl = resolveBannerImageUrl(effectiveSource);

  Widget buildFallback() => Image.asset(
        fallbackAsset,
        fit: fit,
        alignment: alignment,
        cacheWidth: cacheWidth,
        height: height,
      );

  if (networkUrl != null) {
    return Image.network(
      networkUrl,
      fit: fit,
      alignment: alignment,
      height: height,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      headers: const {
        'ngrok-skip-browser-warning': 'true',
        'X-Tunnel-Skip-AntiPhishing-Page': 'true',
      },
      errorBuilder: (_, __, ___) => buildFallback(),
    );
  }

  return Image.asset(
    effectiveSource,
    fit: fit,
    alignment: alignment,
    cacheWidth: cacheWidth,
    height: height,
    errorBuilder: (_, __, ___) => buildFallback(),
  );
}

/// Điều hướng an toàn theo route cấu hình trên banner (rơi về `/promotions` nếu route không hợp lệ).
void navigateBannerRoute(BuildContext context, String? rawRoute) {
  HapticFeedback.lightImpact();
  final candidate = (rawRoute ?? '').trim();
  final safeRoute =
      candidate.startsWith('/') && candidate.length > 1 ? candidate : '/promotions';
  try {
    context.push(safeRoute);
  } catch (_) {
    try {
      context.push('/promotions');
    } catch (_) {}
  }
}
