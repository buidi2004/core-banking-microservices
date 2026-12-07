import 'package:flutter/material.dart';

import 'sen_theme_tokens.dart';

/// Mô tả một chủ đề màu & phong cách nút bấm cài sẵn cho Sen Hồng Bank.
@immutable
class AppThemePreset {
  final String id;
  final String title;
  final String subtitle;
  final String linkedHeroBannerId;
  final String linkedLoginBackgroundId;
  final SenThemeTokens tokens;

  const AppThemePreset({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.linkedHeroBannerId,
    required this.linkedLoginBackgroundId,
    required this.tokens,
  });
}

/// Danh mục 6 chủ đề chính thức của Sen Hồng Bank — mọi cặp màu nút & chữ
/// nhấn đều đạt chuẩn tương phản WCAG AA (>= 4.5:1).
class AppThemePresets {
  AppThemePresets._();

  static const String defaultPresetId = 'sen_sapphire';

  static const List<AppThemePreset> presets = [
    AppThemePreset(
      id: 'sen_sapphire',
      title: 'Sen Hồng Classic',
      subtitle: 'Xanh Sapphire chuẩn mực · mặc định',
      linkedHeroBannerId: 'tropical_beach',
      linkedLoginBackgroundId: 'tropical_beach',
      tokens: SenThemeTokens.classicSapphire,
    ),
    AppThemePreset(
      id: 'vietnam_crimson',
      title: 'Hào khí Việt Nam',
      subtitle: 'Đỏ son rực rỡ & hổ phách ấm áp',
      linkedHeroBannerId: 'crimson_forest',
      linkedLoginBackgroundId: 'crimson_forest',
      tokens: SenThemeTokens(
        presetId: 'vietnam_crimson',
        brandPrimary: Color(0xFFB91C1C),
        brandPrimaryDark: Color(0xFF991B1B),
        brandPrimaryLight: Color(0xFFDC2626),
        brandPrimaryText: Color(0xFF881322),
        accentGlow: Color(0xFFEA580C),
        buttonPrimaryBg: Color(0xFFB91C1C),
        buttonPrimaryFg: Colors.white,
        buttonGradientStart: Color(0xFF991B1B),
        buttonGradientEnd: Color(0xFFC2410C),
        buttonShadow: Color(0xFFEF4444),
        buttonSecondaryBg: Color(0xFFFEF0EE),
        buttonSecondaryFg: Color(0xFF881322),
        buttonOutlinedBorder: Color(0xFFB91C1C),
        buttonOutlinedFg: Color(0xFF881322),
        chipSelectedBg: Color(0xFFB91C1C),
        chipSelectedFg: Colors.white,
        chipSelectedBorder: Color(0xFFEA580C),
        balanceCardColors: [
          Color(0xFF881322),
          Color(0xFFB91C1C),
          Color(0xFFC2410C),
          Color(0xFFD97706),
        ],
        meshColors: [
          Color(0xFFFFF8F7),
          Color(0xFFFEEEEB),
          Color(0xFFFDE8DE),
          Color(0xFFFFF4EE),
        ],
      ),
    ),
    AppThemePreset(
      id: 'halong_emerald',
      title: 'Ngọc bích Hạ Long',
      subtitle: 'Xanh ngọc lục bảo · di sản biển đảo',
      linkedHeroBannerId: 'emerald_forest',
      linkedLoginBackgroundId: 'emerald_forest',
      tokens: SenThemeTokens(
        presetId: 'halong_emerald',
        brandPrimary: Color(0xFF047857),
        brandPrimaryDark: Color(0xFF065F46),
        brandPrimaryLight: Color(0xFF059669),
        brandPrimaryText: Color(0xFF064E3B),
        accentGlow: Color(0xFF0D9488),
        buttonPrimaryBg: Color(0xFF047857),
        buttonPrimaryFg: Colors.white,
        buttonGradientStart: Color(0xFF065F46),
        buttonGradientEnd: Color(0xFF0F766E),
        buttonShadow: Color(0xFF10B981),
        buttonSecondaryBg: Color(0xFFEAFBF4),
        buttonSecondaryFg: Color(0xFF064E3B),
        buttonOutlinedBorder: Color(0xFF047857),
        buttonOutlinedFg: Color(0xFF064E3B),
        chipSelectedBg: Color(0xFF047857),
        chipSelectedFg: Colors.white,
        chipSelectedBorder: Color(0xFF0D9488),
        balanceCardColors: [
          Color(0xFF064E3B),
          Color(0xFF047857),
          Color(0xFF0F766E),
          Color(0xFF0D9488),
        ],
        meshColors: [
          Color(0xFFF4FCF9),
          Color(0xFFE3F7F0),
          Color(0xFFDDF3F2),
          Color(0xFFEEFAF6),
        ],
      ),
    ),
    AppThemePreset(
      id: 'lotus_amber',
      title: 'Hoàng Kim Sen Vàng',
      subtitle: 'Vàng đồng sang trọng · tài lộc',
      linkedHeroBannerId: 'amber_sunset',
      linkedLoginBackgroundId: 'amber_sunset',
      tokens: SenThemeTokens(
        presetId: 'lotus_amber',
        brandPrimary: Color(0xFFB45309),
        brandPrimaryDark: Color(0xFF92400E),
        brandPrimaryLight: Color(0xFFC2410C),
        brandPrimaryText: Color(0xFF78350F),
        accentGlow: Color(0xFFD97706),
        buttonPrimaryBg: Color(0xFFB45309),
        buttonPrimaryFg: Colors.white,
        buttonGradientStart: Color(0xFF92400E),
        buttonGradientEnd: Color(0xFFB45309),
        buttonShadow: Color(0xFFF59E0B),
        buttonSecondaryBg: Color(0xFFFFF5E6),
        buttonSecondaryFg: Color(0xFF78350F),
        buttonOutlinedBorder: Color(0xFFB45309),
        buttonOutlinedFg: Color(0xFF78350F),
        chipSelectedBg: Color(0xFFB45309),
        chipSelectedFg: Colors.white,
        chipSelectedBorder: Color(0xFFD97706),
        balanceCardColors: [
          Color(0xFF78350F),
          Color(0xFF92400E),
          Color(0xFFB45309),
          Color(0xFFD97706),
        ],
        meshColors: [
          Color(0xFFFFFCF5),
          Color(0xFFFEF4E2),
          Color(0xFFFDEED6),
          Color(0xFFFFF8EC),
        ],
      ),
    ),
    AppThemePreset(
      id: 'trang_an_violet',
      title: 'Tím Tràng An',
      subtitle: 'Tím chàm hiện đại · thanh lịch',
      linkedHeroBannerId: 'violet_sakura',
      linkedLoginBackgroundId: 'violet_sakura',
      tokens: SenThemeTokens(
        presetId: 'trang_an_violet',
        brandPrimary: Color(0xFF6D28D9),
        brandPrimaryDark: Color(0xFF5B21B6),
        brandPrimaryLight: Color(0xFF7C3AED),
        brandPrimaryText: Color(0xFF4C1D95),
        accentGlow: Color(0xFF8B5CF6),
        buttonPrimaryBg: Color(0xFF6D28D9),
        buttonPrimaryFg: Colors.white,
        buttonGradientStart: Color(0xFF5B21B6),
        buttonGradientEnd: Color(0xFF4F46E5),
        buttonShadow: Color(0xFF8B5CF6),
        buttonSecondaryBg: Color(0xFFF3EEFF),
        buttonSecondaryFg: Color(0xFF4C1D95),
        buttonOutlinedBorder: Color(0xFF6D28D9),
        buttonOutlinedFg: Color(0xFF4C1D95),
        chipSelectedBg: Color(0xFF6D28D9),
        chipSelectedFg: Colors.white,
        chipSelectedBorder: Color(0xFF8B5CF6),
        balanceCardColors: [
          Color(0xFF4C1D95),
          Color(0xFF5B21B6),
          Color(0xFF6D28D9),
          Color(0xFF4F46E5),
        ],
        meshColors: [
          Color(0xFFF9F7FF),
          Color(0xFFEEEAFE),
          Color(0xFFE8EDFF),
          Color(0xFFF4F1FE),
        ],
      ),
    ),
    AppThemePreset(
      id: 'obsidian_slate',
      title: 'Obsidian Thanh Lịch',
      subtitle: 'Than chì tối giản · chuẩn Apple Card',
      linkedHeroBannerId: 'obsidian_peak',
      linkedLoginBackgroundId: 'obsidian_peak',
      tokens: SenThemeTokens(
        presetId: 'obsidian_slate',
        brandPrimary: Color(0xFF1E293B),
        brandPrimaryDark: Color(0xFF0F172A),
        brandPrimaryLight: Color(0xFF334155),
        brandPrimaryText: Color(0xFF0F172A),
        accentGlow: Color(0xFF0284C7),
        buttonPrimaryBg: Color(0xFF0F172A),
        buttonPrimaryFg: Colors.white,
        buttonGradientStart: Color(0xFF0F172A),
        buttonGradientEnd: Color(0xFF1E3A5F),
        buttonShadow: Color(0xFF334155),
        buttonSecondaryBg: Color(0xFFEDF1F7),
        buttonSecondaryFg: Color(0xFF0F172A),
        buttonOutlinedBorder: Color(0xFF334155),
        buttonOutlinedFg: Color(0xFF0F172A),
        chipSelectedBg: Color(0xFF0F172A),
        chipSelectedFg: Colors.white,
        chipSelectedBorder: Color(0xFF0284C7),
        balanceCardColors: [
          Color(0xFF090D16),
          Color(0xFF0F172A),
          Color(0xFF1E293B),
          Color(0xFF1E3A5F),
        ],
        meshColors: [
          Color(0xFFF6F8FB),
          Color(0xFFE9EEF5),
          Color(0xFFE3EAF4),
          Color(0xFFF0F4F8),
        ],
      ),
    ),
  ];

  static AppThemePreset get defaultPreset => presets.first;

  static AppThemePreset byId(String? id) {
    if (id == null || id.isEmpty) return defaultPreset;
    for (final preset in presets) {
      if (preset.id == id) return preset;
    }
    return defaultPreset;
  }

  /// Tìm chủ đề gắn liền với [mediaId] của Hero Banner hoặc Nền Đăng nhập.
  static AppThemePreset? findByLinkedMediaId(String? mediaId) {
    if (mediaId == null || mediaId.isEmpty) return null;
    for (final preset in presets) {
      if (preset.linkedHeroBannerId == mediaId ||
          preset.linkedLoginBackgroundId == mediaId) {
        return preset;
      }
    }
    return null;
  }
}
