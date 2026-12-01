import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/hero_banner_notifier.dart';

/// Thẻ cài đặt cho phép người dùng xem trước, chọn 1 trong 6 mẫu Hero Trang chủ
/// hoặc tải ảnh từ thư viện / máy ảnh thiết bị lên làm Hero Banner.
class HeroBannerSettingsCard extends StatefulWidget {
  /// Callback tùy chọn phục vụ kiểm thử (thay thế ImagePicker thật khi test).
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  const HeroBannerSettingsCard({
    super.key,
    this.imagePickerOverride,
  });

  @override
  State<HeroBannerSettingsCard> createState() => _HeroBannerSettingsCardState();
}

class _HeroBannerSettingsCardState extends State<HeroBannerSettingsCard> {
  static const int _maxUploadBytes = 5 * 1024 * 1024;
  final ImagePicker _picker = ImagePicker();
  bool _isPickingImage = false;

  Future<void> _pickAndApplyFromDevice(ImageSource source) async {
    if (_isPickingImage) return;
    HapticFeedback.selectionClick();
    setState(() => _isPickingImage = true);

    try {
      Uint8List? bytes;
      if (widget.imagePickerOverride != null) {
        bytes = await widget.imagePickerOverride!(source);
      } else {
        final XFile? picked = await _picker.pickImage(
          source: source,
          maxWidth: 1600,
          maxHeight: 1000,
          imageQuality: 85,
        );
        if (picked != null) {
          bytes = await picked.readAsBytes();
        }
      }

      if (!mounted || bytes == null || bytes.isEmpty) return;

      if (bytes.length > _maxUploadBytes) {
        _showFeedback(
          'Ảnh vượt quá dung lượng tối đa 5 MB. Vui lòng chọn ảnh nhẹ hơn.',
          isError: true,
        );
        return;
      }

      await HeroBannerNotifier.setCustomImageBytes(bytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _showFeedback('Đã cập nhật ảnh bìa Hero Trang chủ từ thiết bị!');
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showFeedback(
        'Không thể truy cập ảnh (${e.message ?? e.code}). Vui lòng kiểm tra quyền ứng dụng.',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showFeedback('Không thể tải ảnh lên: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isPickingImage = false);
    }
  }

  Future<void> _selectPreset(HeroBannerPreset preset) async {
    HapticFeedback.selectionClick();
    await HeroBannerNotifier.selectPreset(preset);
    if (!mounted) return;
    _showFeedback('Đã áp dụng Hero "${preset.title}" cho Trang chủ!');
  }

  Future<void> _resetDefault() async {
    HapticFeedback.selectionClick();
    await HeroBannerNotifier.resetToDefault();
    if (!mounted) return;
    _showFeedback('Đã khôi phục Hero Banner mặc định!');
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
    return ValueListenableBuilder<HeroBannerState>(
      valueListenable: HeroBannerNotifier.bannerNotifier,
      builder: (context, heroState, _) {
        const presets = HeroBannerNotifier.presets;
        return GlassCard(
          quality: GlassQuality.standard,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLivePreview(heroState),
                const SizedBox(height: 12),
                _buildStatusRow(heroState),
                const SizedBox(height: 12),
                _buildUploadButtons(),
                if (heroState.hasCustomSaved) ...[
                  const SizedBox(height: 12),
                  _buildSavedCustomTile(heroState),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.sparkles,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '6 MẪU HERO SENBANK & VIỆT NAM',
                        style: AppTheme.font(
                          color: AppColors.primaryText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (int i = 0; i < presets.length; i += 2) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildPresetTile(
                          preset: presets[i],
                          isDefaultPreset: i == 0,
                          isSelected: heroState.source == presets[i].assetPath,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < presets.length
                            ? _buildPresetTile(
                                preset: presets[i + 1],
                                isDefaultPreset: false,
                                isSelected: heroState.source ==
                                    presets[i + 1].assetPath,
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                  if (i + 2 < presets.length) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLivePreview(HeroBannerState heroState) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 148,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: SizedBox.expand(
                key: ValueKey('preview_${heroState.source}'),
                child: HeroBannerNotifier.buildHeroImage(
                  heroState.source,
                  predecodedBytes: heroState.decodedBytes,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  cacheWidth: 960,
                ),
              ),
            ),
            // Lớp phủ tối bán trong suốt bảo đảm tương phản cho chữ trắng xem trước
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    const Color(0xFF041E3A).withValues(alpha: 0.90),
                    const Color(0xFF0A2E50).withValues(alpha: 0.80),
                    const Color(0xFF041E3A).withValues(alpha: 0.92),
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                              color: const Color(0xCC041E3A),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.bottomBarGlow
                                    .withValues(alpha: 0.6),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  CupertinoIcons.photo_fill,
                                  size: 12,
                                  color: AppColors.bottomBarGlow,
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
                              color: AppColors.bottomBarGlow,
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
                                  fontSize: 20,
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
                                color: AppColors.bottomBarGlow,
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
    );
  }

  Widget _buildStatusRow(HeroBannerState heroState) {
    return Row(
      children: [
        const Icon(
          CupertinoIcons.checkmark_seal_fill,
          size: 18,
          color: AppColors.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Đang áp dụng: ${heroState.displayLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: AppColors.textPrimaryLight,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Tự động đồng bộ ngay trên màn hình Trang chủ',
                style: AppTheme.font(
                  color: AppColors.textSecondaryLight,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        if (!heroState.isDefault) ...[
          const SizedBox(width: 8),
          TextButton(
            onPressed: _resetDefault,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primaryText,
              backgroundColor: AppColors.infoBg,
              minimumSize: const Size(44, 36),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.infoBorder, width: 0.8),
              ),
            ),
            child: Text(
              'Mặc định',
              style: AppTheme.font(
                color: AppColors.primaryText,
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
          child: SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: _isPickingImage
                  ? null
                  : () => _pickAndApplyFromDevice(ImageSource.gallery),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: _isPickingImage
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(CupertinoIcons.photo_on_rectangle, size: 18),
              label: Text(
                'Tải từ thiết bị',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _isPickingImage
                  ? null
                  : () => _pickAndApplyFromDevice(ImageSource.camera),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryText,
                side: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.35),
                  width: 1,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(
                CupertinoIcons.camera_fill,
                size: 17,
                color: AppColors.primaryText,
              ),
              label: Text(
                'Chụp ảnh mới',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: AppColors.primaryText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSavedCustomTile(HeroBannerState heroState) {
    final isActive = heroState.isCustom;
    return Material(
      color: isActive ? AppColors.infoBg : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () async {
          HapticFeedback.selectionClick();
          await HeroBannerNotifier.selectSavedCustom();
          if (mounted) {
            _showFeedback('Đã áp dụng ảnh tùy chỉnh từ thiết bị!');
          }
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive
                  ? AppColors.primary
                  : Colors.black.withValues(alpha: 0.08),
              width: isActive ? 1.6 : 0.8,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 60,
                  height: 40,
                  child: HeroBannerNotifier.buildHeroImage(
                    heroState.customSource!,
                    predecodedBytes: heroState.customDecodedBytes,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    cacheWidth: 420,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ảnh đã tải lên từ thiết bị',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: AppColors.textPrimaryLight,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      isActive
                          ? 'Đang sử dụng làm Hero Trang chủ'
                          : 'Chạm để áp dụng lại ảnh này',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: isActive
                            ? AppColors.primaryText
                            : AppColors.textSecondaryLight,
                        fontSize: 11.5,
                        fontWeight:
                            isActive ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (isActive)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
              IconButton(
                tooltip: 'Xóa ảnh đã tải lên',
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  await HeroBannerNotifier.clearCustomImage();
                  if (mounted) {
                    _showFeedback('Đã xóa ảnh tải lên tùy chỉnh.');
                  }
                },
                icon: const Icon(
                  CupertinoIcons.trash,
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
    required HeroBannerPreset preset,
    required bool isDefaultPreset,
    required bool isSelected,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _selectPreset(preset),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : Colors.black.withValues(alpha: 0.08),
              width: isSelected ? 2.0 : 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      preset.assetPath,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      cacheWidth: 420,
                    ),
                    if (isSelected)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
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
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      preset.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: isSelected
                            ? AppColors.primaryText
                            : AppColors.textPrimaryLight,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      preset.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.font(
                        color: AppColors.textSecondaryLight,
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
