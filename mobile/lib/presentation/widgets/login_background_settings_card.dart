import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_theme_presets.dart';
import '../../core/theme/login_background_notifier.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'media_background_customizer_card.dart';

/// Thẻ cài đặt cho phép xem trước trực tiếp, chọn 1 trong 12 mẫu hình nền
/// cho màn hình Đăng nhập hoặc tải ảnh từ thiết bị lên làm hình nền.
class LoginBackgroundSettingsCard extends StatelessWidget {
  /// Callback tùy chọn phục vụ kiểm thử (thay thế ImagePicker thật khi test).
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  /// Đặt `true` khi hiển thị bên trong `AppearanceSettingsStudio`.
  final bool embedded;

  const LoginBackgroundSettingsCard({
    super.key,
    this.imagePickerOverride,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final presetOptions = LoginBackgroundNotifier.presets
        .map(
          (p) => MediaBackgroundPresetOption(
            id: p.id,
            title: p.title,
            subtitle: p.subtitle,
            assetPath: p.assetPath,
          ),
        )
        .toList(growable: false);

    return ValueListenableBuilder<LoginBackgroundState>(
      valueListenable: LoginBackgroundNotifier.backgroundNotifier,
      builder: (context, bgState, _) {
        return MediaBackgroundCustomizerCard(
          embedded: embedded,
          livePreview: _LoginBackgroundPreview(bgState: bgState),
          statusTitle: 'Nền đang áp dụng: ${bgState.displayLabel}',
          statusSubtitle: 'Đồng bộ tức thì cho màn Đăng nhập',
          isDefault: bgState.isDefault,
          resetButtonLabel: 'Nền mặc định',
          onResetDefault: LoginBackgroundNotifier.resetToDefault,
          defaultResetFeedback: 'Đã khôi phục hình nền Đăng nhập mặc định!',
          imagePickerOverride: imagePickerOverride,
          galleryButtonLabel: 'Tải ảnh nền',
          cameraButtonLabel: 'Chụp ảnh nền',
          maxPickWidth: 1440,
          maxPickHeight: 2560,
          onApplyCustomBytes: LoginBackgroundNotifier.setCustomImageBytes,
          customAppliedFeedback: 'Đã cập nhật hình nền Màn Đăng nhập!',
          hasCustomSaved: bgState.hasCustomSaved,
          isCustomActive: bgState.isCustom,
          customSource: bgState.customSource,
          customDecodedBytes: bgState.customDecodedBytes,
          savedTileTitle: 'Ảnh nền đã tải lên',
          savedTileActiveSub: 'Đang dùng làm nền Màn Đăng nhập',
          savedTileInactiveSub: 'Chạm để áp dụng lại ảnh này',
          deleteIcon: CupertinoIcons.delete,
          customImageBuilder: (source, predecoded) =>
              LoginBackgroundNotifier.buildBackgroundImage(
            source,
            predecodedBytes: predecoded,
            fit: BoxFit.cover,
            alignment: Alignment.center,
            cacheWidth: 420,
          ),
          onSelectSavedCustom: LoginBackgroundNotifier.selectSavedCustom,
          savedSelectedFeedback: 'Đã áp dụng lại ảnh nền từ thiết bị!',
          onClearCustom: LoginBackgroundNotifier.clearCustomImage,
          customClearedFeedback: 'Đã xóa ảnh nền tùy chỉnh.',
          presetsHeaderIcon: CupertinoIcons.photo_fill_on_rectangle_fill,
          presetsHeaderLabel: '12 MẪU NỀN ĐĂNG NHẬP SENBANK',
          presets: presetOptions,
          activeSource: bgState.source,
          defaultPresetId: LoginBackgroundNotifier.presets.first.id,
          thumbnailAspectRatio: 4 / 3,
          thumbnailAlignment: Alignment.center,
          onSelectPreset: (option) {
            final preset = LoginBackgroundNotifier.presets
                .firstWhere((p) => p.id == option.id);
            return LoginBackgroundNotifier.selectPreset(preset);
          },
          presetAppliedFeedback: (option) =>
              'Đã đổi hình nền Đăng nhập sang "${option.title}"!',
        );
      },
    );
  }
}

class _LoginBackgroundPreview extends StatelessWidget {
  final LoginBackgroundState bgState;

  const _LoginBackgroundPreview({required this.bgState});

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final isClassic = tokens.presetId == AppThemePresets.defaultPresetId;
    final highlightColor = Color.lerp(tokens.accentGlow, Colors.white, 0.72)!;

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 152,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: SizedBox.expand(
                  key: ValueKey('login_preview_${bgState.source}'),
                  child: LoginBackgroundNotifier.buildBackgroundImage(
                    bgState.source,
                    predecodedBytes: bgState.decodedBytes,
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
                  colors: bgState.source ==
                          LoginBackgroundNotifier.glassLotusAssetPath
                      ? [
                          Colors.white.withValues(alpha: 0.14),
                          Colors.black.withValues(alpha: 0.44),
                        ]
                      : isClassic
                          ? [
                              const Color(0xFF020C1F).withValues(alpha: 0.56),
                              const Color(0xFF0A2444).withValues(alpha: 0.34),
                              const Color(0xFF020B1C).withValues(alpha: 0.74),
                            ]
                          : [
                              Color.lerp(
                                const Color(0xFF060C18),
                                tokens.brandPrimaryDark,
                                0.16,
                              )!
                                  .withValues(alpha: 0.52),
                              Color.lerp(
                                const Color(0xFF060C18),
                                tokens.brandPrimaryDark,
                                0.10,
                              )!
                                  .withValues(alpha: 0.24),
                              Color.lerp(
                                const Color(0xFF060C18),
                                tokens.brandPrimaryDark,
                                0.16,
                              )!
                                  .withValues(alpha: 0.68),
                            ],
                  stops: bgState.source ==
                          LoginBackgroundNotifier.glassLotusAssetPath
                      ? null
                      : const [0.0, 0.45, 1.0],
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
                                  .withValues(alpha: 0.74),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: highlightColor.withValues(alpha: 0.55),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.device_phone_portrait,
                                  size: 12,
                                  color: highlightColor,
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Xem trước Màn Đăng nhập',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.font(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'SenBank',
                          style: AppTheme.font(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    // Thẻ kính mini mô phỏng form Đăng nhập
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 11, vertical: 9),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.24),
                          width: 0.8,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Chào mừng trở lại',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    color: Colors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '••••••••••  ·  Đăng nhập sinh trắc',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.font(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: tokens.primaryGradient,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Mở khóa',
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
