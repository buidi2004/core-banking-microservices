import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../presentation/widgets/crimson_aura_background.dart';
import '../constants/app_constants.dart';
import 'app_theme_presets.dart';
import 'hero_banner_notifier.dart';
import 'login_background_notifier.dart';
import 'sen_theme_tokens.dart';

/// Trạng thái chủ đề giao diện & kiểu nút đang kích hoạt toàn ứng dụng.
@immutable
class AppThemeState {
  final String presetId;
  final AppButtonFinish buttonFinish;
  final bool syncHeroWithTheme;
  final bool useMeshBackground;
  final bool isDarkMode;

  const AppThemeState({
    this.presetId = AppThemePresets.defaultPresetId,
    this.buttonFinish = AppButtonFinish.solid,
    this.syncHeroWithTheme = true,
    this.useMeshBackground = false,
    this.isDarkMode = false,
  });

  AppThemePreset get preset => AppThemePresets.byId(presetId);

  SenThemeTokens get tokens {
    final base = buttonFinish == preset.tokens.buttonFinish
        ? preset.tokens
        : preset.tokens.copyWith(buttonFinish: buttonFinish);
    return isDarkMode ? base.forDarkMode() : base;
  }

  bool get isDefault =>
      preset.id == AppThemePresets.defaultPresetId &&
      buttonFinish == AppButtonFinish.solid &&
      syncHeroWithTheme &&
      !useMeshBackground &&
      !isDarkMode;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppThemeState &&
        other.presetId == presetId &&
        other.buttonFinish == buttonFinish &&
        other.syncHeroWithTheme == syncHeroWithTheme &&
        other.useMeshBackground == useMeshBackground &&
        other.isDarkMode == isDarkMode;
  }

  @override
  int get hashCode => Object.hash(
      presetId, buttonFinish, syncHeroWithTheme, useMeshBackground, isDarkMode);

  AppThemeState copyWith({
    String? presetId,
    AppButtonFinish? buttonFinish,
    bool? syncHeroWithTheme,
    bool? useMeshBackground,
    bool? isDarkMode,
  }) {
    return AppThemeState(
      presetId: presetId ?? this.presetId,
      buttonFinish: buttonFinish ?? this.buttonFinish,
      syncHeroWithTheme: syncHeroWithTheme ?? this.syncHeroWithTheme,
      useMeshBackground: useMeshBackground ?? this.useMeshBackground,
      isDarkMode: isDarkMode ?? this.isDarkMode,
    );
  }
}

/// Bộ quản lý & đồng bộ chủ đề màu nút + điểm nhấn toàn app qua `SharedPreferences`.
class AppThemeNotifier {
  AppThemeNotifier._();

  static final ValueNotifier<AppThemeState> themeNotifier =
      ValueNotifier<AppThemeState>(const AppThemeState());
  static String? _presetIdBeforeDarkMode;

  static SenThemeTokens get currentTokens => themeNotifier.value.tokens;

  /// Khôi phục chủ đề đã lưu khi mở ứng dụng.
  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPresetId = prefs.getString(AppConstants.keyAppThemePreset);
      final savedFinishId = prefs.getString(AppConstants.keyThemeButtonFinish);
      final savedSyncHero =
          prefs.getBool(AppConstants.keySyncHeroWithTheme) ?? true;
      final savedMeshBg =
          prefs.getBool(AppConstants.keyUseMeshBackground) ?? false;
      final savedDarkMode =
          prefs.getBool(AppConstants.keyAppDarkMode) ?? false;

      final resolvedPreset = AppThemePresets.byId(savedPresetId);
      final resolvedFinish = AppButtonFinish.fromId(savedFinishId);

      themeNotifier.value = AppThemeState(
        presetId: resolvedPreset.id,
        buttonFinish: resolvedFinish,
        syncHeroWithTheme: savedSyncHero,
        useMeshBackground: savedMeshBg,
        isDarkMode: savedDarkMode,
      );
    } catch (_) {
      themeNotifier.value = const AppThemeState();
    }
  }

  /// Chọn một trong 6 chủ đề màu nút & điểm nhấn.
  static Future<void> selectPreset(AppThemePreset preset) async {
    final next = themeNotifier.value.copyWith(presetId: preset.id);
    themeNotifier.value = next;

    Future<void> persistPreset() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.keyAppThemePreset, preset.id);
      } catch (_) {}
    }

    if (next.syncHeroWithTheme) {
      await Future.wait<void>([
        _syncHeroBannerForPreset(preset),
        persistPreset(),
      ]);
    } else {
      await persistPreset();
    }
  }

  /// Đổi kiểu hoàn thiện nút bấm (Đơn sắc / Gradient / Kính tint).
  static Future<void> setButtonFinish(AppButtonFinish finish) async {
    themeNotifier.value = themeNotifier.value.copyWith(buttonFinish: finish);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyThemeButtonFinish, finish.id);
    } catch (_) {}
  }

  /// Bật/tắt tự động đổi Hero Banner Trang chủ theo chủ đề màu.
  static Future<void> setSyncHeroWithTheme(bool enabled) async {
    final next = themeNotifier.value.copyWith(syncHeroWithTheme: enabled);
    themeNotifier.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.keySyncHeroWithTheme, enabled);
    } catch (_) {}

    if (enabled) {
      await _syncHeroBannerForPreset(next.preset);
    }
  }

  /// Bật/tắt nền Mesh Gradient động vẽ bằng code theo bảng màu chủ đề.
  static Future<void> setUseMeshBackground(bool enabled) async {
    themeNotifier.value =
        themeNotifier.value.copyWith(useMeshBackground: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppConstants.keyUseMeshBackground, enabled);
    } catch (_) {}
  }

  /// Bật/tắt Chế độ Tối Đỏ Huyền Bí (nền đen tuyền + hào quang đỏ) cho toàn app.
  static Future<void> setDarkMode(bool enabled) async {
    final current = themeNotifier.value;
    if (enabled && !current.isDarkMode) {
      _presetIdBeforeDarkMode = current.presetId;
    }
    final nextPresetId = enabled
        ? 'vietnam_crimson'
        : (_presetIdBeforeDarkMode ??
            (current.presetId == 'vietnam_crimson'
                ? AppThemePresets.defaultPresetId
                : current.presetId));
    if (!enabled) {
      _presetIdBeforeDarkMode = null;
    }
    final next = current.copyWith(
      isDarkMode: enabled,
      presetId: nextPresetId,
    );
    themeNotifier.value = next;

    Future<void> persist() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await Future.wait<bool>([
          prefs.setBool(AppConstants.keyAppDarkMode, enabled),
          prefs.setString(AppConstants.keyAppThemePreset, nextPresetId),
        ]);
      } catch (_) {}
    }

    if (next.syncHeroWithTheme) {
      await Future.wait<void>([
        _syncMediaForState(next),
        persist(),
      ]);
    } else {
      await persist();
    }
  }

  /// Khôi phục chủ đề mặc định Sen Hồng Classic.
  static Future<void> resetToDefault() async {
    final shouldSyncHero = themeNotifier.value.syncHeroWithTheme;
    const defaultState = AppThemeState();
    themeNotifier.value = defaultState;

    Future<void> persistDefaults() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await Future.wait<bool>([
          prefs.setString(
            AppConstants.keyAppThemePreset,
            AppThemePresets.defaultPresetId,
          ),
          prefs.setString(
            AppConstants.keyThemeButtonFinish,
            AppButtonFinish.solid.id,
          ),
          prefs.setBool(AppConstants.keySyncHeroWithTheme, true),
          prefs.setBool(AppConstants.keyUseMeshBackground, false),
          prefs.setBool(AppConstants.keyAppDarkMode, false),
        ]);
      } catch (_) {}
    }

    if (shouldSyncHero) {
      await Future.wait<void>([
        _syncHeroBannerForPreset(AppThemePresets.defaultPreset),
        persistDefaults(),
      ]);
    } else {
      await persistDefaults();
    }
  }

  static Future<void> _syncMediaForState(AppThemeState state) async {
    if (state.isDarkMode && state.presetId == 'vietnam_crimson') {
      await Future.wait<void>([
        HeroBannerNotifier.selectPreset(HeroBannerNotifier.byId('crimson_aura')),
        LoginBackgroundNotifier.selectPreset(
            LoginBackgroundNotifier.byId('crimson_aura')),
      ]);
      return;
    }
    await _syncHeroBannerForPreset(state.preset);
  }

  static Future<void> _syncHeroBannerForPreset(AppThemePreset preset) async {
    if (themeNotifier.value.isDarkMode) {
      await Future.wait<void>([
        HeroBannerNotifier.selectPreset(HeroBannerNotifier.byId('crimson_aura')),
        LoginBackgroundNotifier.selectPreset(
            LoginBackgroundNotifier.byId('crimson_aura')),
      ]);
      return;
    }
    await Future.wait<void>([
      HeroBannerNotifier.selectPreset(
        HeroBannerNotifier.byId(preset.linkedHeroBannerId),
      ),
      LoginBackgroundNotifier.selectPreset(
        LoginBackgroundNotifier.byId(preset.linkedLoginBackgroundId),
      ),
    ]);
  }

  /// Áp dụng Hero Banner từ giao diện cài đặt; nếu [syncHeroWithTheme] đang bật
  /// và mẫu Hero gắn liền với một chủ đề màu, tự động đồng bộ luôn Chủ đề + Nền Đăng nhập.
  static Future<void> syncFromHeroSelection(HeroBannerPreset preset) async {
    final current = themeNotifier.value;
    if (current.syncHeroWithTheme &&
        preset.assetPath == CrimsonAuraBackground.sourceKey) {
      await setDarkMode(true);
      return;
    }
    final linkedTheme = current.syncHeroWithTheme
        ? AppThemePresets.findByLinkedMediaId(preset.id)
        : null;
    if (linkedTheme == null) {
      await HeroBannerNotifier.selectPreset(preset);
      return;
    }

    themeNotifier.value = current.copyWith(presetId: linkedTheme.id);
    Future<void> persistPreset() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.keyAppThemePreset, linkedTheme.id);
      } catch (_) {}
    }

    await Future.wait<void>([
      HeroBannerNotifier.selectPreset(preset),
      LoginBackgroundNotifier.selectPreset(
        LoginBackgroundNotifier.byId(linkedTheme.linkedLoginBackgroundId),
      ),
      persistPreset(),
    ]);
  }

  /// Áp dụng Nền Đăng nhập từ giao diện cài đặt hoặc LoginScreen; nếu
  /// [syncHeroWithTheme] đang bật và mẫu nền gắn liền với một chủ đề màu, tự động
  /// đồng bộ luôn Chủ đề + Hero Trang chủ.
  static Future<void> syncFromLoginSelection(
      LoginBackgroundPreset preset) async {
    final current = themeNotifier.value;
    if (current.syncHeroWithTheme &&
        preset.assetPath == CrimsonAuraBackground.sourceKey) {
      await setDarkMode(true);
      return;
    }
    final linkedTheme = current.syncHeroWithTheme
        ? AppThemePresets.findByLinkedMediaId(preset.id)
        : null;
    if (linkedTheme == null) {
      await LoginBackgroundNotifier.selectPreset(preset);
      return;
    }

    themeNotifier.value = current.copyWith(presetId: linkedTheme.id);
    Future<void> persistPreset() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(AppConstants.keyAppThemePreset, linkedTheme.id);
      } catch (_) {}
    }

    await Future.wait<void>([
      LoginBackgroundNotifier.selectPreset(preset),
      HeroBannerNotifier.selectPreset(
        HeroBannerNotifier.byId(linkedTheme.linkedHeroBannerId),
      ),
      persistPreset(),
    ]);
  }
}
