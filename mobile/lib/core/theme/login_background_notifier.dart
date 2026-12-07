import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/widgets/crimson_aura_background.dart';
import '../constants/app_constants.dart';
import 'custom_media_image_helper.dart';
import 'sen_theme_tokens.dart';

/// Mô tả một mẫu hình nền cài sẵn cho màn hình Đăng nhập.
class LoginBackgroundPreset {
  final String id;
  final String title;
  final String subtitle;
  final String assetPath;

  const LoginBackgroundPreset({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.assetPath,
  });
}

/// Trạng thái hình nền hiện tại của màn hình Đăng nhập.
class LoginBackgroundState {
  /// Có thể là asset path (`assets/...`), `data:image/...;base64,...`,
  /// hoặc đường dẫn file cục bộ trên thiết bị.
  final String source;

  /// Ảnh tùy chỉnh gần nhất người dùng đã tải lên từ thiết bị (nếu có).
  final String? customSource;

  /// Bộ đệm byte đã giải mã cho ảnh data URI để chuyển màn Đăng nhập mượt.
  final Uint8List? decodedBytes;

  /// Bộ đệm byte đã giải mã cho ảnh tùy chỉnh đã lưu.
  final Uint8List? customDecodedBytes;

  const LoginBackgroundState({
    required this.source,
    this.customSource,
    this.decodedBytes,
    this.customDecodedBytes,
  });

  bool get isAsset => source.startsWith('assets/');
  bool get isCustom => !isAsset;
  bool get isDefault => source == LoginBackgroundNotifier.defaultAssetPath;
  bool get hasCustomSaved => customSource != null && customSource!.isNotEmpty;

  LoginBackgroundPreset? get activePreset {
    for (final preset in LoginBackgroundNotifier.presets) {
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

/// Bộ quản lý & đồng bộ hình nền Màn hình Đăng nhập giữa SettingsScreen và LoginScreen.
class LoginBackgroundNotifier {
  LoginBackgroundNotifier._();

  /// Nền kính Liquid Glass gốc của toàn app (với họa tiết hoa sen chìm).
  static const String glassLotusAssetPath =
      'assets/images/glass_background_pattern.webp';

  /// Nền mặc định hiển thị ngay trên màn hình Đăng nhập.
  static const String defaultAssetPath =
      'assets/images/login_tropical_beach.webp';

  /// 12 mẫu hình nền chính thức cho màn Đăng nhập của Sen Hồng Bank
  /// (bao gồm 6 mẫu đồng bộ bảng màu chủ đề trong app + 6 mẫu di sản/kính gốc).
  static const List<LoginBackgroundPreset> presets = [
    LoginBackgroundPreset(
      id: 'tropical_beach',
      title: 'Biển Nhiệt Đới',
      subtitle: 'Xanh biển nắng vàng · Chủ đề Sen Hồng Classic',
      assetPath: 'assets/images/login_tropical_beach.webp',
    ),
    LoginBackgroundPreset(
      id: 'crimson_forest',
      title: 'Rừng Đỏ Hoàng Hôn',
      subtitle: 'Sắc đỏ son · Chủ đề Hào khí Việt Nam',
      assetPath: 'assets/images/login_crimson_forest.webp',
    ),
    LoginBackgroundPreset(
      id: 'emerald_forest',
      title: 'Rừng Ngọc Bích',
      subtitle: 'Xanh ngọc sâu · Chủ đề Ngọc bích Hạ Long',
      assetPath: 'assets/images/login_emerald_forest.webp',
    ),
    LoginBackgroundPreset(
      id: 'amber_sunset',
      title: 'Hoàng Hôn Hoàng Kim',
      subtitle: 'Vàng hổ phách · Chủ đề Hoàng Kim Sen Vàng',
      assetPath: 'assets/images/login_amber_sunset.webp',
    ),
    LoginBackgroundPreset(
      id: 'violet_sakura',
      title: 'Anh Đào Hoàng Hôn Tím',
      subtitle: 'Tím mộng mơ · Chủ đề Tím Tràng An',
      assetPath: 'assets/images/login_violet_sakura.webp',
    ),
    LoginBackgroundPreset(
      id: 'obsidian_peak',
      title: 'Đỉnh Đêm Obsidian',
      subtitle: 'Đêm than chì · Chủ đề Obsidian Thanh Lịch',
      assetPath: 'assets/images/login_obsidian_peak.webp',
    ),
    LoginBackgroundPreset(
      id: 'crimson_aura',
      title: 'Đêm Đỏ Hào Quang',
      subtitle: 'Nền đen tuyền · Hào quang đỏ chế độ tối',
      assetPath: CrimsonAuraBackground.sourceKey,
    ),
    LoginBackgroundPreset(
      id: 'glass_liquid',
      title: 'Kính Liquid Glass',
      subtitle: 'Nền kính hoa sen SenBank',
      assetPath: 'assets/images/glass_background_pattern.webp',
    ),
    LoginBackgroundPreset(
      id: 'senbank_festival',
      title: 'Lễ hội SenBank',
      subtitle: 'Tòa nhà Sen Hồng & sen vàng',
      assetPath: 'assets/images/senbank_hero_banner.jpg',
    ),
    LoginBackgroundPreset(
      id: 'vietnam_spirit',
      title: 'Hào khí Việt Nam',
      subtitle: 'Kỳ đài, Cầu Rồng, Landmark 81',
      assetPath: 'assets/images/vietnam_hero_banner.jpg',
    ),
    LoginBackgroundPreset(
      id: 'halong_bay',
      title: 'Vịnh Hạ Long',
      subtitle: 'Di sản thiên nhiên thế giới · Quảng Ninh',
      assetPath: 'assets/images/banners/halong_bay.webp',
    ),
    LoginBackgroundPreset(
      id: 'trang_an',
      title: 'Non nước Tràng An',
      subtitle: 'Danh thắng di sản · Ninh Bình',
      assetPath: 'assets/images/banners/trang_an.webp',
    ),
    LoginBackgroundPreset(
      id: 'golden_bridge',
      title: 'Cầu Vàng Bà Nà',
      subtitle: 'Kỳ quan trên mây · Đà Nẵng',
      assetPath: 'assets/images/banners/da_nang_golden_bridge.webp',
    ),
  ];

  static LoginBackgroundPreset byId(String? id) {
    if (id == null || id.isEmpty) return presets.first;
    for (final preset in presets) {
      if (preset.id == id) return preset;
    }
    return presets.first;
  }

  static final ValueNotifier<LoginBackgroundState> backgroundNotifier =
      ValueNotifier<LoginBackgroundState>(
    const LoginBackgroundState(source: defaultAssetPath),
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

  /// Khởi tạo hình nền Đăng nhập đã lưu trong SharedPreferences khi mở ứng dụng.
  static Future<void> init() async {
    _fileExistsCache.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedSourceRaw = prefs.getString(AppConstants.keyLoginBackground);
      // Di chuyển path nền kính cũ (.png -> .webp) cho máy nâng cấp từ bản cũ.
      final savedSource =
          savedSourceRaw == 'assets/images/glass_background_pattern.png'
              ? glassLotusAssetPath
              : savedSourceRaw;
      final savedCustom =
          prefs.getString(AppConstants.keyCustomLoginBackground);

      final customBytes = _tryDecodeDataUri(savedCustom);
      final validCustom =
          _isSourceValid(savedCustom, customBytes) ? savedCustom : null;

      if (savedSource == CustomMediaImageHelper.customSentinel) {
        if (validCustom != null) {
          backgroundNotifier.value = LoginBackgroundState(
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
          backgroundNotifier.value = LoginBackgroundState(
            source: savedSource,
            customSource: validCustom,
            decodedBytes: activeBytes,
            customDecodedBytes: customBytes,
          );
          return;
        }
      }

      backgroundNotifier.value = LoginBackgroundState(
        source: defaultAssetPath,
        customSource: validCustom,
        customDecodedBytes: customBytes,
      );
    } catch (_) {}
  }

  /// Chọn một trong 6 mẫu hình nền có sẵn.
  static Future<void> selectPreset(LoginBackgroundPreset preset) async {
    final current = backgroundNotifier.value;
    backgroundNotifier.value = LoginBackgroundState(
      source: preset.assetPath,
      customSource: current.customSource,
      customDecodedBytes: current.customDecodedBytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyLoginBackground, preset.assetPath);
    } catch (_) {}
  }

  /// Lưu và áp dụng hình nền người dùng tải lên từ thiết bị.
  static Future<void> setCustomImageBytes(Uint8List bytes) async {
    final mime = CustomMediaImageHelper.detectMime(bytes);
    final dataUri = 'data:$mime;base64,${base64Encode(bytes)}';
    backgroundNotifier.value = LoginBackgroundState(
      source: dataUri,
      customSource: dataUri,
      decodedBytes: bytes,
      customDecodedBytes: bytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          AppConstants.keyLoginBackground, CustomMediaImageHelper.customSentinel);
      await prefs.setString(AppConstants.keyCustomLoginBackground, dataUri);
    } catch (_) {}
  }

  /// Áp dụng lại ảnh tùy chỉnh đã tải lên trước đó.
  static Future<void> selectSavedCustom() async {
    final current = backgroundNotifier.value;
    if (!current.hasCustomSaved) return;
    final customSource = current.customSource!;
    final bytes = current.customDecodedBytes ?? _tryDecodeDataUri(customSource);
    backgroundNotifier.value = LoginBackgroundState(
      source: customSource,
      customSource: customSource,
      decodedBytes: bytes,
      customDecodedBytes: bytes,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          AppConstants.keyLoginBackground, CustomMediaImageHelper.customSentinel);
    } catch (_) {}
  }

  /// Xóa ảnh tùy chỉnh đã tải lên và quay về mặc định nếu đang dùng ảnh đó.
  static Future<void> clearCustomImage() async {
    final current = backgroundNotifier.value;
    final nextSource = current.isCustom ? defaultAssetPath : current.source;
    backgroundNotifier.value = LoginBackgroundState(
      source: nextSource,
      customSource: null,
      decodedBytes: current.isCustom ? null : current.decodedBytes,
      customDecodedBytes: null,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.keyCustomLoginBackground);
      if (current.isCustom) {
        await prefs.setString(
            AppConstants.keyLoginBackground, defaultAssetPath);
      }
    } catch (_) {}
  }

  /// Khôi phục nền kính Liquid Glass mặc định của Sen Hồng Bank.
  static Future<void> resetToDefault() async {
    await selectPreset(presets.first);
  }

  /// Render thống nhất cho asset, data URI base64 và file cục bộ kèm fallback
  /// về nền kính mặc định — dùng cho cả Màn hình Đăng nhập và thẻ cài đặt.
  static Widget buildBackgroundImage(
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
          orbAlignment: Alignment(0.0, -0.58),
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

  /// Nền mặc định vẽ bằng code: navy Sen Hồng + hoa sen, không phụ thuộc ảnh.
  static const List<Color> brandNavyGradient = [
    Color(0xFF0A2A5E),
    Color(0xFF071D45),
    Color(0xFF04122B),
  ];

  /// Lớp phủ navy đè lên nền Màn hình Đăng nhập. Màn hình dùng chữ trắng trên
  /// thẻ kính trong, nên cần lớp phủ để đọc được trên mọi ảnh — kể cả ảnh sáng
  /// hoặc nhiều chi tiết do người dùng tải lên. Đậm dần xuống đáy: 50% ở vùng
  /// logo, ≥ 66% phía sau thẻ đăng nhập (ảnh trắng hoàn toàn vẫn đạt tương
  /// phản > 5:1 với chữ trắng).
  static const LinearGradient scrimGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0x8004122B),
      Color(0xA804122B),
      Color(0xD904122B),
    ],
    stops: [0.0, 0.26, 0.62],
  );

  /// Tạo lớp phủ tối hài hòa theo sắc độ chủ đề đang kích hoạt mà vẫn đảm bảo
  /// độ tương phản chữ trắng > 5:1 trên toàn bộ màn Đăng nhập và ô xem trước.
  static LinearGradient scrimGradientFor(
    SenThemeTokens? tokens, {
    String? source,
  }) {
    if (source == CrimsonAuraBackground.sourceKey) {
      return const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x00000000),
          Color(0x1F000000),
          Color(0x2E000000),
        ],
        stops: [0.0, 0.45, 0.85],
      );
    }
    if (tokens == null) return scrimGradient;
    const baseDark = Color(0xFF060C18);
    final topTint =
        Color.lerp(baseDark, tokens.brandPrimaryDark, 0.26)!.withValues(alpha: 0.56);
    final midTint =
        Color.lerp(baseDark, tokens.brandPrimaryDark, 0.20)!.withValues(alpha: 0.64);
    final bottomTint =
        Color.lerp(baseDark, tokens.brandPrimaryDark, 0.28)!.withValues(alpha: 0.82);
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [topTint, midTint, bottomTint],
      stops: const [0.0, 0.26, 0.62],
    );
  }

  /// Key của lớp phủ navy, dùng để kiểm thử và định vị.
  static const Key scrimKey = ValueKey('login_background_scrim');

  /// Hình nền hoàn chỉnh của Màn hình Đăng nhập (nền + lớp phủ hòa sắc chủ đề).
  /// Dùng chung cho Màn hình Đăng nhập và ô xem trước trong Cài đặt.
  static Widget buildBackdrop(
    String source, {
    Uint8List? predecodedBytes,
    int? cacheWidth,
    SenThemeTokens? tokens,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Tách lớp nền riêng để cuộn nội dung đăng nhập không vẽ lại nền
        RepaintBoundary(
          child: _buildBase(source, predecodedBytes, cacheWidth, tokens),
        ),
        DecoratedBox(
          key: scrimKey,
          decoration: BoxDecoration(
            gradient: scrimGradientFor(tokens, source: source),
          ),
        ),
      ],
    );
  }

  /// Lớp nền phía dưới lớp phủ: nền chủ đề + hoa sen (Kính Liquid Glass) hoặc ảnh đã chọn.
  static Widget _buildBase(
    String source,
    Uint8List? bytes,
    int? cacheWidth, [
    SenThemeTokens? tokens,
  ]) {
    if (source == glassLotusAssetPath) {
      final gradientColors = tokens == null
          ? brandNavyGradient
          : <Color>[
              tokens.balanceCardColors[0],
              tokens.balanceCardColors[1],
              tokens.balanceCardColors[2],
            ];
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: gradientColors,
          ),
        ),
        child: const Align(
          alignment: Alignment(0, -0.72),
          child: Image(
            image: ResizeImage(
              AssetImage('assets/icons/senbank_lotus_isolated.png'),
              width: 384,
              height: 384,
            ),
            width: 340,
            fit: BoxFit.contain,
            color: Color.fromRGBO(255, 255, 255, 0.42),
            colorBlendMode: BlendMode.modulate,
          ),
        ),
      );
    }
    return buildBackgroundImage(
      source,
      predecodedBytes: bytes,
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
