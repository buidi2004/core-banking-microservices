import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_theme_notifier.dart';
import '../../core/theme/app_theme_presets.dart';
import '../../core/theme/hero_banner_notifier.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'media_background_customizer_card.dart';

/// Thẻ cài đặt cho phép xem trước, chọn 1 trong 6 mẫu Hero Trang chủ
/// hoặc tải ảnh từ thư viện / máy ảnh thiết bị lên làm Hero Banner.
class HeroBannerSettingsCard extends StatelessWidget {
  /// Callback tùy chọn phục vụ kiểm thử (thay thế ImagePicker thật khi test).
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  /// Đặt `true` khi hiển thị bên trong `AppearanceSettingsStudio`.
  final bool embedded;

  const HeroBannerSettingsCard({
    super.key,
    this.imagePickerOverride,
    this.embedded = false,
  });

  static final List<MediaBackgroundPresetOption> _presetOptions =
      HeroBannerNotifier.presets
          .map(
            (p) => MediaBackgroundPresetOption(
              id: p.id,
              title: p.title,
              subtitle: p.subtitle,
              assetPath: p.assetPath,
            ),
          )
          .toList(growable: false);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HeroBannerState>(
      valueListenable: HeroBannerNotifier.bannerNotifier,
      builder: (context, heroState, _) {
        return MediaBackgroundCustomizerCard(
          embedded: embedded,
          livePreview: _HeroLivePreview(heroState: heroState),
          statusTitle: 'Đang áp dụng: ${heroState.displayLabel}',
          statusSubtitle: 'Tự động đồng bộ Trang chủ, Đăng nhập & Chủ đề',
          isDefault: heroState.isDefault,
          resetButtonLabel: 'Mặc định',
          onResetDefault: HeroBannerNotifier.resetToDefault,
          defaultResetFeedback: 'Đã khôi phục Hero Banner mặc định!',
          imagePickerOverride: imagePickerOverride,
          galleryButtonLabel: 'Tải từ thiết bị',
          cameraButtonLabel: 'Chụp ảnh mới',
          maxPickWidth: 1600,
          maxPickHeight: 1000,
          onApplyCustomBytes: HeroBannerNotifier.setCustomImageBytes,
          customAppliedFeedback:
              'Đã cập nhật ảnh bìa Hero Trang chủ từ thiết bị!',
          hasCustomSaved: heroState.hasCustomSaved,
          isCustomActive: heroState.isCustom,
          customSource: heroState.customSource,
          customDecodedBytes: heroState.customDecodedBytes,
          savedTileTitle: 'Ảnh đã tải lên từ thiết bị',
          savedTileActiveSub: 'Đang sử dụng làm Hero Trang chủ',
          savedTileInactiveSub: 'Chạm để áp dụng lại ảnh này',
          deleteIcon: CupertinoIcons.trash,
          customImageBuilder: (source, predecoded) =>
              HeroBannerNotifier.buildHeroImage(
            source,
            predecodedBytes: predecoded,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            cacheWidth: 300,
          ),
          onSelectSavedCustom: HeroBannerNotifier.selectSavedCustom,
          savedSelectedFeedback: 'Đã áp dụng ảnh tùy chỉnh từ thiết bị!',
          onClearCustom: HeroBannerNotifier.clearCustomImage,
          customClearedFeedback: 'Đã xóa ảnh tải lên tùy chỉnh.',
          presetsHeaderIcon: CupertinoIcons.sparkles,
          presetsHeaderLabel: '13 MẪU HERO SENBANK & VIỆT NAM',
          presets: _presetOptions,
          activeSource: heroState.source,
          defaultPresetId: HeroBannerNotifier.presets.first.id,
          thumbnailAspectRatio: 16 / 9,
          thumbnailAlignment: Alignment.center,
          onSelectPreset: (option) {
            final preset = HeroBannerNotifier.presets
                .firstWhere((p) => p.id == option.id);
            return AppThemeNotifier.syncFromHeroSelection(preset);
          },
          presetAppliedFeedback: (option) =>
              'Đã áp dụng Hero "${option.title}" cho Trang chủ!',
        );
      },
    );
  }
}

class _HeroLivePreview extends StatelessWidget {
  final HeroBannerState heroState;

  const _HeroLivePreview({required this.heroState});

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final isClassic = tokens.presetId == AppThemePresets.defaultPresetId;
    final highlightColor = Color.lerp(tokens.accentGlow, Colors.white, 0.72)!;

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 128,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: SizedBox.expand(
                  key: ValueKey('preview_${heroState.source}'),
                  child: HeroBannerNotifier.buildHeroImage(
                    heroState.source,
                    predecodedBytes: heroState.decodedBytes,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    cacheWidth: 640,
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isClassic
                      ? [
                          const Color(0xFF041E3A).withValues(alpha: 0.72),
                          const Color(0xFF0A2E50).withValues(alpha: 0.28),
                          const Color(0xFF041E3A).withValues(alpha: 0.68),
                        ]
                      : [
                          Color.lerp(
                            const Color(0xFF060C18),
                            tokens.brandPrimaryDark,
                            0.18,
                          )!
                              .withValues(alpha: 0.68),
                          Color.lerp(
                            const Color(0xFF060C18),
                            tokens.brandPrimaryDark,
                            0.12,
                          )!
                              .withValues(alpha: 0.24),
                          Color.lerp(
                            const Color(0xFF060C18),
                            tokens.brandPrimaryDark,
                            0.18,
                          )!
                              .withValues(alpha: 0.66),
                        ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: Color.lerp(
                                Colors.black,
                                tokens.brandPrimaryDark,
                                0.45,
                              )!
                                  .withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: highlightColor.withValues(alpha: 0.55),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.photo_fill,
                                  size: 12,
                                  color: highlightColor,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Xem trước Trang chủ',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'SenBank Premier',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.font(
                              color: highlightColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'TK THANH TOÁN · KHẢ DỤNG',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.font(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.7,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                '12.580.000',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.font(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'VND',
                              style: AppTheme.font(
                                color: highlightColor,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}
