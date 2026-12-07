import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_theme_notifier.dart';
import '../../core/theme/app_theme_presets.dart';
import '../../core/theme/hero_banner_notifier.dart';
import '../../core/theme/login_background_notifier.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'crimson_aura_background.dart';
import 'sen_action_button.dart';
import 'theme_mesh_background.dart';

/// Thẻ cài đặt cho phép xem trước trực tiếp và đổi Chủ đề màu nút,
/// kiểu hoàn thiện nút (Đơn sắc / Gradient / Kính tint), nền Mesh động
/// và đồng bộ Hero Banner theo chủ đề.
class ThemePresetSettingsCard extends StatefulWidget {
  /// Đặt `true` khi hiển thị bên trong `AppearanceSettingsStudio`.
  final bool embedded;

  const ThemePresetSettingsCard({
    super.key,
    this.embedded = false,
  });

  @override
  State<ThemePresetSettingsCard> createState() =>
      _ThemePresetSettingsCardState();
}

class _ThemePresetSettingsCardState extends State<ThemePresetSettingsCard> {
  Future<void> _selectPreset(AppThemePreset preset) async {
    HapticFeedback.selectionClick();
    await AppThemeNotifier.selectPreset(preset);
    if (!mounted) return;
    _showFeedback('Đã áp dụng chủ đề "${preset.title}" toàn ứng dụng!');
  }

  Future<void> _selectButtonFinish(AppButtonFinish finish) async {
    HapticFeedback.selectionClick();
    await AppThemeNotifier.setButtonFinish(finish);
  }

  Future<void> _resetDefault() async {
    HapticFeedback.selectionClick();
    await AppThemeNotifier.resetToDefault();
    if (!mounted) return;
    _showFeedback('Đã khôi phục chủ đề Sen Hồng Classic mặc định!');
  }

  void _showFeedback(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          content: Text(
            message,
            style: AppTheme.font(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeState>(
      valueListenable: AppThemeNotifier.themeNotifier,
      builder: (context, themeState, _) {
        final tokens = themeState.tokens;
        final activePreset = themeState.preset;
        const presets = AppThemePresets.presets;

        final content = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildLivePreview(themeState, tokens),
            const SizedBox(height: 12),
            _buildStatusRow(themeState, activePreset, tokens),
            const SizedBox(height: 12),
            _buildSectionLabel(
              icon: CupertinoIcons.square_grid_2x2_fill,
              label: 'KIỂU HOÀN THIỆN NÚT BẤM',
              color: tokens.brandPrimary,
              textColor: tokens.brandPrimaryText,
            ),
            const SizedBox(height: 8),
            _buildButtonFinishSelector(themeState.buttonFinish, tokens),
            const SizedBox(height: 14),
            _buildSectionLabel(
              icon: CupertinoIcons.color_filter_fill,
              label: '6 CHỦ ĐỀ MÀU NÚT & ĐIỂM NHẤN',
              color: tokens.brandPrimary,
              textColor: tokens.brandPrimaryText,
            ),
            const SizedBox(height: 8),
            RepaintBoundary(
              child: Column(
                children: [
                  for (int i = 0; i < presets.length; i += 2) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _buildCompactPresetTile(
                            preset: presets[i],
                            buttonFinish: themeState.buttonFinish,
                            isDefaultPreset: i == 0,
                            isSelected: activePreset.id == presets[i].id,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: i + 1 < presets.length
                              ? _buildCompactPresetTile(
                                  preset: presets[i + 1],
                                  buttonFinish: themeState.buttonFinish,
                                  isDefaultPreset: false,
                                  isSelected:
                                      activePreset.id == presets[i + 1].id,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    if (i + 2 < presets.length) const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildOptionsBox(themeState, tokens),
          ],
        );

        if (widget.embedded) return content;

        return RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: tokens.cardSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: tokens.cardBorder,
                width: 0.7,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: content,
            ),
          ),
        );
      },
    );
  }

  Widget _buildLivePreview(AppThemeState themeState, SenThemeTokens tokens) {
    final finishBadgeBg =
        Color.lerp(Colors.black, tokens.brandPrimaryDark, 0.50)!
            .withValues(alpha: 0.84);

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: tokens.brandPrimary.withValues(alpha: 0.16),
            width: 0.8,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: ThemeMeshBackground(
                forceMesh: themeState.isDarkMode ? null : themeState.useMeshBackground,
                colorsOverride: themeState.isDarkMode ? null : tokens.meshColors,
                animate: false,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildBannerSyncPreviewRow(themeState, tokens),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 9),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          tokens.balanceCardColors[0],
                          tokens.balanceCardColors[1],
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: [
                        BoxShadow(
                          color: tokens.brandPrimary.withValues(alpha: 0.18),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SỐ DƯ XEM TRƯỚC',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.font(
                                  color: Colors.white.withValues(alpha: 0.94),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              const SizedBox(height: 1.5),
                              Text(
                                '12.580.000 VND',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.font(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: finishBadgeBg,
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            themeState.buttonFinish.label,
                            style: AppTheme.font(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Theme(
                    data: AppTheme.buildLightTheme(tokens),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: SenPrimaryButton(
                            label: 'Xác nhận chuyển tiền',
                            height: 44,
                            borderRadius: 11,
                            textStyle: AppTheme.font(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            onPressed: () => HapticFeedback.selectionClick(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: SenSecondaryButton(
                            label: 'Chi tiết',
                            height: 44,
                            borderRadius: 11,
                            onPressed: () => HapticFeedback.selectionClick(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildBannerSyncPreviewRow(
    AppThemeState themeState,
    SenThemeTokens tokens,
  ) {
    final useDarkAuraHero = themeState.isDarkMode &&
        HeroBannerNotifier.bannerNotifier.value.source ==
            CrimsonAuraBackground.sourceKey;
    final useDarkAuraLogin = themeState.isDarkMode &&
        LoginBackgroundNotifier.backgroundNotifier.value.source ==
            CrimsonAuraBackground.sourceKey;
    final linkedHero = HeroBannerNotifier.byId(
      useDarkAuraHero ? 'crimson_aura' : themeState.preset.linkedHeroBannerId,
    );
    final linkedLogin = LoginBackgroundNotifier.byId(
      useDarkAuraLogin
          ? 'crimson_aura'
          : themeState.preset.linkedLoginBackgroundId,
    );
    final heroHighlight = Color.lerp(tokens.accentGlow, Colors.white, 0.72)!;

    return Row(
      children: [
        Expanded(
          flex: 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              height: 50,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  HeroBannerNotifier.buildHeroImage(
                    linkedHero.assetPath,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    cacheWidth: 420,
                  ),
                  // Đặt Padding làm child của DecoratedBox với màn tối dịu để ảnh thật không bị ám màu
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color.lerp(
                            const Color(0xFF060C18),
                            tokens.brandPrimaryDark,
                            0.18,
                          )!
                              .withValues(alpha: 0.78),
                          Color.lerp(
                            const Color(0xFF060C18),
                            tokens.brandPrimaryDark,
                            0.12,
                          )!
                              .withValues(alpha: 0.56),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: heroHighlight,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: GestureDetector(
                                  onTap: themeState.syncHeroWithTheme
                                      ? null
                                      : () {
                                          HapticFeedback.selectionClick();
                                          AppThemeNotifier.setSyncHeroWithTheme(
                                              true);
                                        },
                                  child: Text(
                                    themeState.syncHeroWithTheme
                                        ? 'HERO & ĐĂNG NHẬP ĐỒNG BỘ'
                                        : 'NỀN RIÊNG · BẬT ĐỒNG BỘ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      color: heroHighlight,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                      decoration: themeState.syncHeroWithTheme
                                          ? null
                                          : TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            linkedHero.title == linkedLogin.title
                                ? linkedHero.title
                                : '${linkedHero.title} · ${linkedLogin.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.font(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  tokens.meshColors[0],
                  Color.lerp(tokens.meshColors[2], tokens.accentGlow, 0.24)!,
                ],
              ),
              border: Border.all(
                color: tokens.buttonOutlinedBorder.withValues(alpha: 0.28),
                width: 0.7,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'Banner ưu đãi',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.font(
                    color: tokens.pageTextPrimary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2.5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: tokens.primaryButtonDecoration(
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '+5% Hoàn',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.font(
                      color: tokens.primaryButtonForeground(),
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRow(
    AppThemeState themeState,
    AppThemePreset activePreset,
    SenThemeTokens tokens,
  ) {
    return Row(
      children: [
        Icon(
          CupertinoIcons.checkmark_seal_fill,
          size: 18,
          color: tokens.brandPrimary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chủ đề: ${activePreset.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: tokens.pageTextPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Kiểu nút ${themeState.buttonFinish.label} · đồng bộ tức thì',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: tokens.pageTextSecondary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        if (!themeState.isDefault) ...[
          const SizedBox(width: 8),
          TextButton(
            onPressed: _resetDefault,
            style: TextButton.styleFrom(
              foregroundColor: tokens.brandPrimaryText,
              backgroundColor: tokens.buttonSecondaryBg,
              minimumSize: const Size(44, 44),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(
                  color: tokens.buttonOutlinedBorder.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
            ),
            child: Text(
              'Mặc định',
              style: AppTheme.font(
                color: tokens.brandPrimaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionLabel({
    required IconData icon,
    required String label,
    required Color color,
    required Color textColor,
  }) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: AppTheme.font(
              color: textColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtonFinishSelector(
    AppButtonFinish selected,
    SenThemeTokens tokens,
  ) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tokens.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: tokens.cardBorder,
          width: 0.6,
        ),
      ),
      child: Row(
        children: AppButtonFinish.values.map((finish) {
          final isActive = finish == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => _selectButtonFinish(finish),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  gradient: isActive && finish == AppButtonFinish.gradient
                      ? tokens.primaryGradient
                      : null,
                  color: isActive && finish != AppButtonFinish.gradient
                      ? (finish == AppButtonFinish.tintedGlass
                          ? tokens.buttonSecondaryBg
                          : tokens.buttonPrimaryBg)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: isActive && finish == AppButtonFinish.tintedGlass
                      ? Border.all(
                          color: tokens.buttonPrimaryBg.withValues(alpha: 0.45),
                          width: 1,
                        )
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    finish.label,
                    maxLines: 1,
                    style: AppTheme.font(
                      color: isActive
                          ? (finish == AppButtonFinish.tintedGlass
                              ? tokens.brandPrimaryText
                              : tokens.buttonPrimaryFg)
                          : tokens.pageTextSecondary,
                      fontSize: 12.5,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Thẻ chọn chủ đề gọn gàng 1 hàng: vòng sắc độ + tên + mô tả ngắn 1 dòng.
  Widget _buildCompactPresetTile({
    required AppThemePreset preset,
    required AppButtonFinish buttonFinish,
    required bool isDefaultPreset,
    required bool isSelected,
  }) {
    final baseTokens = preset.tokens.copyWith(buttonFinish: buttonFinish);
    final pTokens =
        SenThemeTokens.of(context).isDark ? baseTokens.forDarkMode() : baseTokens;
    final parentTokens = SenThemeTokens.of(context);
    return Material(
      color: isSelected
          ? pTokens.buttonSecondaryBg
          : parentTokens.cardElevatedSurface,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: () => _selectPreset(preset),
        borderRadius: BorderRadius.circular(13),
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelected ? pTokens.brandPrimary : parentTokens.cardBorder,
              width: isSelected ? 1.7 : 0.7,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      pTokens.buttonPrimaryBg,
                      pTokens.buttonGradientEnd,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(
                    color: Colors.white,
                    width: 1.8,
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        CupertinoIcons.checkmark_alt,
                        size: 14,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      preset.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: isSelected
                            ? pTokens.brandPrimaryText
                            : parentTokens.pageTextPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      isDefaultPreset
                          ? 'Mặc định · ${preset.subtitle.split('·').first.trim()}'
                          : preset.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: parentTokens.pageTextSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionsBox(AppThemeState themeState, SenThemeTokens tokens) {
    return Container(
      decoration: BoxDecoration(
        color: tokens.isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: tokens.cardBorder,
          width: 0.6,
        ),
      ),
      child: Column(
        children: [
          _buildToggleItem(
            title: 'Chế độ Tối · Đỏ Huyền Bí',
            subtitle:
                'Nền đen OLED ánh đỏ hào quang áp dụng cho toàn bộ ứng dụng',
            value: themeState.isDarkMode,
            tokens: tokens,
            activeColor: tokens.brandPrimary,
            switchKey: const ValueKey('dark_mode_theme_switch'),
            onChanged: (v) {
              HapticFeedback.selectionClick();
              AppThemeNotifier.setDarkMode(v);
            },
          ),
          Divider(
            height: 1,
            color: tokens.subtleDivider,
            indent: 12,
            endIndent: 12,
          ),
          _buildToggleItem(
            title: 'Nền Mesh Gradient động theo chủ đề',
            subtitle: 'Vẽ nền bằng GPU shader mịn nhẹ thay cho ảnh nền tĩnh',
            value: themeState.useMeshBackground,
            tokens: tokens,
            activeColor: tokens.brandPrimary,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              AppThemeNotifier.setUseMeshBackground(v);
            },
          ),
          Divider(
            height: 1,
            color: tokens.subtleDivider,
            indent: 12,
            endIndent: 12,
          ),
          _buildToggleItem(
            title: 'Đồng bộ Hero Banner theo chủ đề',
            subtitle:
                'Tự động đổi ảnh bìa Trang chủ & Đăng nhập khi chọn chủ đề',
            value: themeState.syncHeroWithTheme,
            tokens: tokens,
            activeColor: tokens.brandPrimary,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              AppThemeNotifier.setSyncHeroWithTheme(v);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildToggleItem({
    required String title,
    required String subtitle,
    required bool value,
    required SenThemeTokens tokens,
    required Color activeColor,
    Key? switchKey,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.font(
                    color: tokens.pageTextPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1.5),
                Text(
                  subtitle,
                  style: AppTheme.font(
                    color: tokens.pageTextSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CupertinoSwitch(
            key: switchKey,
            value: value,
            activeTrackColor: activeColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
