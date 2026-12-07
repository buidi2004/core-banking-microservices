import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/widgets/crimson_aura_background.dart';
import '../constants/app_constants.dart';
import 'custom_media_image_helper.dart';

/// Mô tả một mẫu Hero Banner cài sẵn cho màn hình Trang chủ.
class HeroBannerPreset {
  final String id;
  final String title;
  final String subtitle;
  final String assetPath;
  final Color fallbackTopColor;
  final Color fallbackBottomColor;

  const HeroBannerPreset({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.assetPath,
    required this.fallbackTopColor,
    required this.fallbackBottomColor,
  });
}

/// Trạng thái Hero Banner hiện tại của Trang chủ.
class HeroBannerState {
  /// Có thể là asset path (`assets/...`), `data:image/...;base64,...`,
  /// hoặc đường dẫn file cục bộ trên thiết bị.
  final String source;

  /// Ảnh tùy chỉnh gần nhất người dùng đã tải lên từ thiết bị (nếu có).
  final String? customSource;

  /// Bộ đệm byte đã giải mã cho ảnh data URI để cuộn Trang chủ mượt 60/120fps.
  final Uint8List? decodedBytes;

  /// Bộ đệm byte đã giải mã cho ảnh tùy chỉnh đã lưu.
  final Uint8List? customDecodedBytes;

  const HeroBannerState({
    required this.source,
    this.customSource,
    this.decodedBytes,
    this.customDecodedBytes,
  });

  bool get isAsset => source.startsWith('assets/');
  bool get isCustom => !isAsset;
  bool get isDefault => source == HeroBannerNotifier.defaultAssetPath;
  bool get hasCustomSaved => customSource != null && customSource!.isNotEmpty;

  HeroBannerPreset? get activePreset {
    for (final preset in HeroBannerNotifier.presets) {
      if (preset.assetPath == source) return preset;
    }
    return null;
  }

  String get displayLabel {
    final preset = activePreset;
    if (preset != null) return preset.title;
    return 'Ảnh tùy chỉnh từ thiết bị';
  }
}

/// Bộ quản lý & đồng bộ Hero Banner Trang chủ giữa SettingsScreen và HomeScreen.
class HeroBannerNotifier {
  HeroBannerNotifier._();

  static const String defaultAssetPath =
      'assets/images/hero_tropical_beach.webp';

  /// 12 mẫu Hero Banner chính thức của Sen Hồng Bank:
  /// 6 mẫu phong cảnh đồng bộ 1-1 với Nền Đăng nhập & Chủ đề màu + 6 mẫu di sản gốc.
  static const List<HeroBannerPreset> presets = [
    HeroBannerPreset(
      id: 'tropical_beach',
      title: 'Biển Nhiệt Đới',
      subtitle: 'Xanh biển nắng vàng · Chủ đề Sen Hồng Classic',
      assetPath: 'assets/images/hero_tropical_beach.webp',
      fallbackTopColor: Color(0xFF041E3A),
      fallbackBottomColor: Color(0xFF0E4D7A),
    ),
    HeroBannerPreset(
      id: 'crimson_forest',
      title: 'Rừng Đỏ Hoàng Hôn',
      subtitle: 'Sắc đỏ son · Chủ đề Hào khí Việt Nam',
      assetPath: 'assets/images/hero_crimson_forest.webp',
      fallbackTopColor: Color(0xFF4A0A14),
      fallbackBottomColor: Color(0xFF881322),
    ),
    HeroBannerPreset(
      id: 'emerald_forest',
      title: 'Rừng Ngọc Bích',
      subtitle: 'Xanh ngọc sâu · Chủ đề Ngọc bích Hạ Long',
      assetPath: 'assets/images/hero_emerald_forest.webp',
      fallbackTopColor: Color(0xFF063B32),
      fallbackBottomColor: Color(0xFF047857),
    ),
    HeroBannerPreset(
      id: 'amber_sunset',
      title: 'Hoàng Hôn Hoàng Kim',
      subtitle: 'Vàng hổ phách · Chủ đề Hoàng Kim Sen Vàng',
      assetPath: 'assets/images/hero_amber_sunset.webp',
      fallbackTopColor: Color(0xFF451A03),
      fallbackBottomColor: Color(0xFF92400E),
    ),
    HeroBannerPreset(
      id: 'violet_sakura',
      title: 'Anh Đào Hoàng Hôn Tím',
      subtitle: 'Tím mộng mơ · Chủ đề Tím Tràng An',
      assetPath: 'assets/images/hero_violet_sakura.webp',
      fallbackTopColor: Color(0xFF2E1065),
      fallbackBottomColor: Color(0xFF5B21B6),
    ),
    HeroBannerPreset(
      id: 'obsidian_peak',
      title: 'Đỉnh Đêm Obsidian',
      subtitle: 'Đêm than chì · Chủ đề Obsidian Thanh Lịch',
      assetPath: 'assets/images/hero_obsidian_peak.webp',
      fallbackTopColor: Color(0xFF090D16),
      fallbackBottomColor: Color(0xFF1E293B),
    ),
    HeroBannerPreset(
      id: 'crimson_aura',
      title: 'Đêm Đỏ Hào Quang',
      subtitle: 'Nền đen tuyền · Hào quang đỏ chế độ tối',
      assetPath: CrimsonAuraBackground.sourceKey,
      fallbackTopColor: Color(0xFF020203),
      fallbackBottomColor: Color(0xFF8C000A),
    ),
    HeroBannerPreset(
      id: 'senbank_festival',
      title: 'Lễ hội SenBank',
      subtitle: 'Tòa nhà Sen Hồng & hoa sen vàng',
      assetPath: 'assets/images/senbank_hero_banner.jpg',
      fallbackTopColor: Color(0xFF041E3A),
      fallbackBottomColor: Color(0xFF0E4D7A),
    ),
    HeroBannerPreset(
      id: 'vietnam_spirit',
      title: 'Hào khí Việt Nam',
      subtitle: 'Kỳ đài Hà Nội, Cầu Rồng & Landmark 81',
      assetPath: 'assets/images/vietnam_hero_banner.jpg',
      fallbackTopColor: Color(0xFF4A0A14),
      fallbackBottomColor: Color(0xFF881322),
    ),
    HeroBannerPreset(
      id: 'halong_bay',
      title: 'Vịnh Hạ Long',
      subtitle: 'Di sản thiên nhiên thế giới · Quảng Ninh',
      assetPath: 'assets/images/banners/halong_bay.webp',
      fallbackTopColor: Color(0xFF063B32),
      fallbackBottomColor: Color(0xFF047857),
    ),
    HeroBannerPreset(
      id: 'trang_an',
      title: 'Non nước Tràng An',
      subtitle: 'Danh thắng di sản · Ninh Bình',
      assetPath: 'assets/images/banners/trang_an.webp',
      fallbackTopColor: Color(0xFF2E1065),
      fallbackBottomColor: Color(0xFF5B21B6),
    ),
    HeroBannerPreset(
      id: 'golden_bridge',
      title: 'Cầu Vàng Bà Nà',
      subtitle: 'Kỳ quan trên mây · Đà Nẵng',
      assetPath: 'assets/images/banners/da_nang_golden_bridge.webp',
      fallbackTopColor: Color(0xFF451A03),
      fallbackBottomColor: Color(0xFF92400E),
    ),
    HeroBannerPreset(
      id: 'sapa_terraces',
      title: 'Ruộng bậc thang Sa Pa',
      subtitle: 'Sắc xanh Tây Bắc · Lào Cai',
      assetPath: 'assets/images/banners/sapa_terraces.webp',
      fallbackTopColor: Color(0xFF090D16),
      fallbackBottomColor: Color(0xFF1E293B),
    ),
  ];

  static HeroBannerPreset byId(String? id) {
    if (id == null || id.isEmpty) return presets.first;
    for (final preset in presets) {
      if (preset.id == id) return preset;
    }
    return presets.first;
  }

  static final ValueNotifier<HeroBannerState> bannerNotifier =
      ValueNotifier<HeroBannerState>(
    const HeroBannerState(source: defaultAssetPath),
  );

  static final Map<String, bool> _fileExistsCache = {};

  static bool _cachedFileExists(String path) {
    final cached = _fileExistsCache[path];
    if (cached != null) return cached;
    final exists = File(path).existsSync();
    if (_fileExistsCache.length >= 16) {
      _fileExistsCache.remove(_fileExistsCache.keys.first);
    }
    _fileExistsCache[path] = exists;
    return exists;
  }

  @visibleForTesting
  static void clearFileExistsCache() => _fileExistsCache.clear();

  /// Khởi tạo Hero Banner đã lưu trong SharedPreferences khi mở ứng dụng.
  static Future<void> init() async {
    _fileExistsCache.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSource = prefs.getString(AppConstants.keyHeroBanner);
      final savedCustom = prefs.getString(AppConstants.keyCustomHeroBanner);

      final customBytes = _tryDecodeDataUri(savedCustom);
      final validCustom =
          _isSourceValid(savedCustom, customBytes) ? savedCustom : null;

      if (savedSource == CustomMediaImageHelper.customSentinel) {
        if (validCustom != null) {
          bannerNotifier.value = HeroBannerState(
            source: validCustom,
            customSource: validCustom,
            decodedBytes: customBytes,
            customDecodedBytes: customBytes,
          );
          return;
        }
      } else if (savedSource != null && savedSource.isNotEmpty) {
        final activeBytes = savedSource == validCustom
            ? customBytes
            : _tryDecodeDataUri(savedSource);
        if (_isSourceValid(savedSource, activeBytes)) {
          bannerNotifier.value = HeroBannerState(
            source: savedSource,
            customSource: validCustom,
            decodedBytes: activeBytes,
            customDecodedBytes: customBytes,
          );
          return;
        }
      }

      bannerNotifier.value = HeroBannerState(
        source: defaultAssetPath,
        customSource: validCustom,
        customDecodedBytes: customBytes,
      );
    } catch (_) {}
  }

  /// Chọn một trong 6 mẫu Hero Banner có sẵn.
  static Future<void> selectPreset(HeroBannerPreset preset) async {
    final current = bannerNotifier.value;
    bannerNotifier.value = HeroBannerState(
      source: preset.assetPath,
      customSource: current.customSource,
      customDecodedBytes: current.customDecodedBytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyHeroBanner, preset.assetPath);
    } catch (_) {}
  }

  /// Lưu và áp dụng ảnh Hero Banner người dùng tải lên từ thiết bị.
  static Future<void> setCustomImageBytes(Uint8List bytes) async {
    final mime = CustomMediaImageHelper.detectMime(bytes);
    final dataUri = 'data:$mime;base64,${base64Encode(bytes)}';
    bannerNotifier.value = HeroBannerState(
      source: dataUri,
      customSource: dataUri,
      decodedBytes: bytes,
      customDecodedBytes: bytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          AppConstants.keyHeroBanner, CustomMediaImageHelper.customSentinel);
      await prefs.setString(AppConstants.keyCustomHeroBanner, dataUri);
    } catch (_) {}
  }

  /// Áp dụng lại ảnh tùy chỉnh đã tải lên trước đó.
  static Future<void> selectSavedCustom() async {
    final current = bannerNotifier.value;
    if (!current.hasCustomSaved) return;
    final customSource = current.customSource!;
    final bytes = current.customDecodedBytes ?? _tryDecodeDataUri(customSource);
    bannerNotifier.value = HeroBannerState(
      source: customSource,
      customSource: customSource,
      decodedBytes: bytes,
      customDecodedBytes: bytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          AppConstants.keyHeroBanner, CustomMediaImageHelper.customSentinel);
    } catch (_) {}
  }

  /// Xóa ảnh tùy chỉnh đã tải lên và quay về mặc định nếu đang dùng ảnh đó.
  static Future<void> clearCustomImage() async {
    final current = bannerNotifier.value;
    final nextSource = current.isCustom ? defaultAssetPath : current.source;
    bannerNotifier.value = HeroBannerState(
      source: nextSource,
      customSource: null,
      decodedBytes: current.isCustom ? null : current.decodedBytes,
      customDecodedBytes: null,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.keyCustomHeroBanner);
      if (current.isCustom) {
        await prefs.setString(AppConstants.keyHeroBanner, defaultAssetPath);
      }
    } catch (_) {}
  }

  /// Khôi phục Hero Banner mặc định của Sen Hồng Bank.
  static Future<void> resetToDefault() async {
    await selectPreset(presets.first);
  }

  /// Render thống nhất cho asset, data URI base64 và file cục bộ kèm fallback an toàn.
  static Widget buildHeroImage(
    String source, {
    Uint8List? predecodedBytes,
    BoxFit fit = BoxFit.cover,
    Alignment alignment = Alignment.center,
    double? width,
    double? height,
    int? cacheWidth,
  }) {
    if (source == CrimsonAuraBackground.sourceKey) {
      return SizedBox(
        key: const ValueKey(CrimsonAuraBackground.sourceKey),
        width: width,
        height: height,
        child: const CrimsonAuraBackground(
          animate: false,
          showOrb: true,
          orbAlignment: Alignment(0.58, -0.10),
        ),
      );
    }
    if (source.startsWith('assets/')) {
      return Image.asset(
        source,
        key: ValueKey(source),
        fit: fit,
        alignment: alignment,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        errorBuilder: (_, __, ___) => _fallbackAsset(
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
        ),
      );
    }

    if (source.startsWith('data:image')) {
      final bytes = predecodedBytes ?? _tryDecodeDataUri(source);
      if (bytes != null && bytes.isNotEmpty) {
        return Image.memory(
          bytes,
          key: ValueKey('mem_${source.hashCode}'),
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _fallbackAsset(
            fit: fit,
            alignment: alignment,
            width: width,
            height: height,
            cacheWidth: cacheWidth,
          ),
        );
      }
    }

    if (!kIsWeb && source.isNotEmpty) {
      if (_cachedFileExists(source)) {
        final file = File(source);
        return Image.file(
          file,
          key: ValueKey('file_$source'),
          fit: fit,
          alignment: alignment,
          width: width,
          height: height,
          cacheWidth: cacheWidth,
          errorBuilder: (_, __, ___) {
            _fileExistsCache.remove(source);
            return _fallbackAsset(
              fit: fit,
              alignment: alignment,
              width: width,
              height: height,
              cacheWidth: cacheWidth,
            );
          },
        );
      }
    }

    return _fallbackAsset(
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      cacheWidth: cacheWidth,
    );
  }

  static Widget _fallbackAsset({
    required BoxFit fit,
    required Alignment alignment,
    double? width,
    double? height,
    int? cacheWidth,
  }) {
    return Image.asset(
      defaultAssetPath,
      key: const ValueKey(defaultAssetPath),
      fit: fit,
      alignment: alignment,
      width: width,
      height: height,
      cacheWidth: cacheWidth,
    );
  }

  static bool _isSourceValid(String? source, Uint8List? decoded) {
    if (source == null || source.isEmpty) return false;
    if (source == CrimsonAuraBackground.sourceKey) return true;
    if (source.startsWith('assets/')) {
      return presets.any((p) => p.assetPath == source);
    }
    if (source.startsWith('data:image')) {
      return decoded != null && decoded.isNotEmpty;
    }
    if (!kIsWeb) {
      return _cachedFileExists(source);
    }
    return false;
  }

  static Uint8List? _tryDecodeDataUri(String? source) {
    if (source == null || !source.startsWith('data:image')) return null;
    try {
      final b64 = source.contains(',') ? source.split(',').last : source;
      return base64Decode(b64.replaceAll(RegExp(r'\s+'), ''));
    } catch (_) {
      return null;
    }
  }

}
