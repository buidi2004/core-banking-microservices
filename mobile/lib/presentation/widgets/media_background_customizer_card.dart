import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/custom_media_image_helper.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'crimson_aura_background.dart';
import 'sen_action_button.dart';

/// Mô tả chung một mẫu ảnh nền/banner dùng cho bộ tùy biến media dùng lại.
@immutable
class MediaBackgroundPresetOption {
  final String id;
  final String title;
  final String subtitle;
  final String assetPath;

  const MediaBackgroundPresetOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.assetPath,
  });
}

/// Thành phần dùng chung cho bộ tùy biến ảnh bìa Hero Trang chủ và Hình nền Đăng nhập:
/// gom logic chọn/chụp ảnh, kiểm tra dung lượng 5 MB, xem trước trực tiếp,
/// khôi phục mặc định và lưới mẫu có sẵn.
class MediaBackgroundCustomizerCard extends StatefulWidget {
  final Widget livePreview;
  final String statusTitle;
  final String statusSubtitle;
  final bool isDefault;
  final String resetButtonLabel;
  final Future<void> Function() onResetDefault;
  final String defaultResetFeedback;

  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;
  final String galleryButtonLabel;
  final String cameraButtonLabel;
  final double maxPickWidth;
  final double maxPickHeight;
  final Future<void> Function(Uint8List bytes) onApplyCustomBytes;
  final String customAppliedFeedback;

  final bool hasCustomSaved;
  final bool isCustomActive;
  final String? customSource;
  final Uint8List? customDecodedBytes;
  final String savedTileTitle;
  final String savedTileActiveSub;
  final String savedTileInactiveSub;
  final IconData deleteIcon;
  final Widget Function(String source, Uint8List? predecoded) customImageBuilder;
  final Future<void> Function() onSelectSavedCustom;
  final String savedSelectedFeedback;
  final Future<void> Function() onClearCustom;
  final String customClearedFeedback;

  final IconData presetsHeaderIcon;
  final String presetsHeaderLabel;
  final List<MediaBackgroundPresetOption> presets;
  final String activeSource;
  final String defaultPresetId;
  final double thumbnailAspectRatio;
  final Alignment thumbnailAlignment;
  final Future<void> Function(MediaBackgroundPresetOption preset) onSelectPreset;
  final String Function(MediaBackgroundPresetOption preset)
      presetAppliedFeedback;

  /// Đặt `true` khi nhúng bên trong thẻ Studio hợp nhất để tránh lồng viền kính.
  final bool embedded;

  const MediaBackgroundCustomizerCard({
    super.key,
    required this.livePreview,
    required this.statusTitle,
    required this.statusSubtitle,
    required this.isDefault,
    required this.resetButtonLabel,
    required this.onResetDefault,
    required this.defaultResetFeedback,
    required this.imagePickerOverride,
    required this.galleryButtonLabel,
    required this.cameraButtonLabel,
    required this.maxPickWidth,
    required this.maxPickHeight,
    required this.onApplyCustomBytes,
    required this.customAppliedFeedback,
    required this.hasCustomSaved,
    required this.isCustomActive,
    required this.customSource,
    required this.customDecodedBytes,
    required this.savedTileTitle,
    required this.savedTileActiveSub,
    required this.savedTileInactiveSub,
    required this.deleteIcon,
    required this.customImageBuilder,
    required this.onSelectSavedCustom,
    required this.savedSelectedFeedback,
    required this.onClearCustom,
    required this.customClearedFeedback,
    required this.presetsHeaderIcon,
    required this.presetsHeaderLabel,
    required this.presets,
    required this.activeSource,
    required this.defaultPresetId,
    required this.thumbnailAspectRatio,
    required this.thumbnailAlignment,
    required this.onSelectPreset,
    required this.presetAppliedFeedback,
    this.embedded = false,
  });

  @override
  State<MediaBackgroundCustomizerCard> createState() =>
      _MediaBackgroundCustomizerCardState();
}

class _MediaBackgroundCustomizerCardState
    extends State<MediaBackgroundCustomizerCard> {
  final ImagePicker _picker = ImagePicker();
  bool _isPickingImage = false;

  Future<void> _pickAndApplyFromDevice(ImageSource source) async {
    if (_isPickingImage) return;
    HapticFeedback.selectionClick();
    setState(() => _isPickingImage = true);

    try {
      final bytes = await CustomMediaImageHelper.pickImageBytes(
        source: source,
        maxWidth: widget.maxPickWidth,
        maxHeight: widget.maxPickHeight,
        override: widget.imagePickerOverride,
        picker: _picker,
      );

      if (!mounted || bytes == null) return;

      final validationError =
          await CustomMediaImageHelper.validateImageBytes(bytes);
      if (!mounted) return;
      if (validationError != null) {
        _showFeedback(validationError, isError: true);
        return;
      }

      await widget.onApplyCustomBytes(bytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _showFeedback(widget.customAppliedFeedback);
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showFeedback(
        CustomMediaImageHelper.friendlyPlatformError(e),
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showFeedback('Không thể tải ảnh lên: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _handleSelectPreset(MediaBackgroundPresetOption preset) async {
    HapticFeedback.selectionClick();
    await widget.onSelectPreset(preset);
    if (!mounted) return;
    _showFeedback(widget.presetAppliedFeedback(preset));
  }

  Future<void> _handleResetDefault() async {
    HapticFeedback.selectionClick();
    await widget.onResetDefault();
    if (!mounted) return;
    _showFeedback(widget.defaultResetFeedback);
  }

  void _showFeedback(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor:
              isError ? AppColors.error : AppColors.emeraldGreen,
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
    final tokens = SenThemeTokens.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        widget.livePreview,
        const SizedBox(height: 12),
        _buildStatusRow(tokens),
        const SizedBox(height: 12),
        _buildUploadButtons(),
        if (widget.hasCustomSaved && widget.customSource != null) ...[
          const SizedBox(height: 12),
          _buildSavedCustomTile(tokens),
        ],
        const SizedBox(height: 14),
        Row(
          children: [
            Icon(
              widget.presetsHeaderIcon,
              size: 15,
              color: tokens.brandPrimary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                widget.presetsHeaderLabel,
                style: AppTheme.font(
                  color: tokens.brandPrimaryText,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (int i = 0; i < widget.presets.length; i += 2) ...[
          RepaintBoundary(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildPresetTile(
                    preset: widget.presets[i],
                    isDefaultPreset:
                        widget.presets[i].id == widget.defaultPresetId,
                    isSelected:
                        widget.activeSource == widget.presets[i].assetPath,
                    tokens: tokens,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: i + 1 < widget.presets.length
                      ? _buildPresetTile(
                          preset: widget.presets[i + 1],
                          isDefaultPreset:
                              widget.presets[i + 1].id == widget.defaultPresetId,
                          isSelected: widget.activeSource ==
                              widget.presets[i + 1].assetPath,
                          tokens: tokens,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          if (i + 2 < widget.presets.length) const SizedBox(height: 10),
        ],
      ],
    );

    if (widget.embedded) return content;

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: content,
      ),
    );
  }

  Widget _buildStatusRow(SenThemeTokens tokens) {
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
                widget.statusTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: tokens.pageTextPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                widget.statusSubtitle,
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
        if (!widget.isDefault) ...[
          const SizedBox(width: 8),
          TextButton(
            onPressed: _handleResetDefault,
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
              widget.resetButtonLabel,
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

  Widget _buildUploadButtons() {
    return Row(
      children: [
        Expanded(
          child: SenPrimaryButton(
            label: widget.galleryButtonLabel,
            icon: CupertinoIcons.photo_on_rectangle,
            isLoading: _isPickingImage,
            height: 44,
            borderRadius: 12,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: AppTheme.font(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
            onPressed: _isPickingImage
                ? null
                : () => _pickAndApplyFromDevice(ImageSource.gallery),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SenSecondaryButton(
            label: widget.cameraButtonLabel,
            icon: CupertinoIcons.camera_fill,
            height: 44,
            borderRadius: 12,
            onPressed: _isPickingImage
                ? null
                : () => _pickAndApplyFromDevice(ImageSource.camera),
          ),
        ),
      ],
    );
  }

  Widget _buildSavedCustomTile(SenThemeTokens tokens) {
    final isActive = widget.isCustomActive;
    return Material(
      color: isActive ? tokens.buttonSecondaryBg : tokens.cardElevatedSurface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () async {
          HapticFeedback.selectionClick();
          await widget.onSelectSavedCustom();
          if (mounted) {
            _showFeedback(widget.savedSelectedFeedback);
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? tokens.brandPrimary : tokens.cardBorder,
              width: isActive ? 1.5 : 0.7,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 40,
                  child: widget.customImageBuilder(
                    widget.customSource!,
                    widget.customDecodedBytes,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.savedTileTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: tokens.pageTextPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isActive
                          ? widget.savedTileActiveSub
                          : widget.savedTileInactiveSub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: isActive
                            ? tokens.brandPrimaryText
                            : tokens.pageTextSecondary,
                        fontSize: 11.5,
                        fontWeight:
                            isActive ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (isActive)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    color: tokens.brandPrimary,
                    size: 20,
                  ),
                ),
              IconButton(
                tooltip: 'Xóa ảnh đã tải lên',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  await widget.onClearCustom();
                  if (mounted) {
                    _showFeedback(widget.customClearedFeedback);
                  }
                },
                icon: Icon(
                  widget.deleteIcon,
                  color: AppColors.errorText,
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresetTile({
    required MediaBackgroundPresetOption preset,
    required bool isDefaultPreset,
    required bool isSelected,
    required SenThemeTokens tokens,
  }) {
    return Material(
      color: isSelected
          ? tokens.buttonSecondaryBg.withValues(alpha: 0.72)
          : tokens.cardElevatedSurface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _handleSelectPreset(preset),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? tokens.brandPrimary : tokens.cardBorder,
              width: isSelected ? 1.8 : 0.7,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: widget.thumbnailAspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (preset.assetPath == CrimsonAuraBackground.sourceKey)
                      const CrimsonAuraBackground(
                        animate: false,
                        showOrb: true,
                        orbAlignment: Alignment(0.0, -0.05),
                      )
                    else
                      Image.asset(
                        preset.assetPath,
                        fit: BoxFit.cover,
                        alignment: widget.thumbnailAlignment,
                        cacheWidth: 300,
                      ),
                    if (isSelected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: tokens.brandPrimary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 1.5),
                          ),
                          child: const Icon(
                            CupertinoIcons.checkmark_alt,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      )
                    else if (isDefaultPreset)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: const Color(0xD90F172A),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Mặc định',
                            style: AppTheme.font(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preset.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: isSelected
                            ? tokens.brandPrimaryText
                            : tokens.pageTextPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      preset.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: tokens.pageTextSecondary,
                        fontSize: 10.5,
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
}
