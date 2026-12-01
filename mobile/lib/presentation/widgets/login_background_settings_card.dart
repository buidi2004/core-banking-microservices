import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/login_background_notifier.dart';

/// Thẻ cài đặt cho phép người dùng xem trước, chọn 1 trong 6 mẫu hình nền
/// Màn hình Đăng nhập hoặc tải ảnh từ thư viện / máy ảnh thiết bị lên.
class LoginBackgroundSettingsCard extends StatefulWidget {
  /// Callback tùy chọn phục vụ kiểm thử (thay thế ImagePicker thật khi test).
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  const LoginBackgroundSettingsCard({
    super.key,
    this.imagePickerOverride,
  });

  @override
  State<LoginBackgroundSettingsCard> createState() =>
      _LoginBackgroundSettingsCardState();
}

class _LoginBackgroundSettingsCardState
    extends State<LoginBackgroundSettingsCard> {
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
          maxWidth: 1080,
          maxHeight: 1920,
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

      await LoginBackgroundNotifier.setCustomImageBytes(bytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      _showFeedback('Đã cập nhật hình nền Màn hình Đăng nhập từ thiết bị!');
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

  Future<void> _selectPreset(LoginBackgroundPreset preset) async {
    HapticFeedback.selectionClick();
    await LoginBackgroundNotifier.selectPreset(preset);
    if (!mounted) return;
    _showFeedback('Đã áp dụng nền "${preset.title}" cho Màn Đăng nhập!');
  }

  Future<void> _resetDefault() async {
    HapticFeedback.selectionClick();
    await LoginBackgroundNotifier.resetToDefault();
    if (!mounted) return;
    _showFeedback('Đã khôi phục hình nền Đăng nhập mặc định!');
  }

  void _showFeedback(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: isError ? AppColors.error : AppColors.emeraldGreen,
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
    return ValueListenableBuilder<LoginBackgroundState>(
      valueListenable: LoginBackgroundNotifier.backgroundNotifier,
      builder: (context, bgState, _) {
        const presets = LoginBackgroundNotifier.presets;
        return GlassCard(
          quality: GlassQuality.standard,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildLivePreview(bgState),
                const SizedBox(height: 12),
                _buildStatusRow(bgState),
                const SizedBox(height: 12),
                _buildUploadButtons(),
                if (bgState.hasCustomSaved) ...[
                  const SizedBox(height: 12),
                  _buildSavedCustomTile(bgState),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Icon(
                      CupertinoIcons.paintbrush_fill,
                      size: 15,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '6 MẪU NỀN ĐĂNG NHẬP SENBANK',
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
                          isSelected: bgState.source == presets[i].assetPath,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: i + 1 < presets.length
                            ? _buildPresetTile(
                                preset: presets[i + 1],
                                isDefaultPreset: false,
                                isSelected:
                                    bgState.source == presets[i + 1].assetPath,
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

  /// Ô xem trước mô phỏng đúng Màn hình Đăng nhập thật: dùng chung hàm dựng nền
  /// (ảnh + lớp phủ sáng) và cùng màu chữ tối, nên xem trước = kết quả thực tế.
  Widget _buildLivePreview(LoginBackgroundState bgState) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 214,
        width: double.infinity,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: Stack(
            fit: StackFit.expand,
            key: ValueKey('login_preview_${bgState.source}'),
            children: [
              LoginBackgroundNotifier.buildBackdrop(
                bgState.source,
                predecodedBytes: bgState.decodedBytes,
                cacheWidth: 720,
              ),
              // Nội dung mô phỏng Màn hình Đăng nhập: logo, tên ngân hàng, thẻ kính
              // (giới hạn scale chữ để ô xem trước cố định chiều cao không bị tràn)
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.25,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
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
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.photo_fill,
                                size: 12,
                                color: AppColors.bottomBarGlow,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Xem trước Đăng nhập',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                AppColors.bottomBarCyan.withValues(alpha: 0.85),
                            width: 1.2,
                          ),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: ClipOval(
                          child: Image.asset(
                            'assets/icons/senbank_logo.png',
                            fit: BoxFit.contain,
                            cacheWidth: 120,
                            cacheHeight: 120,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'SENBANK',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.font(
                          color: AppColors.primaryDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Ngân Hàng Số & Ví Điện Tử Tài Chính',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.font(
                          color: AppColors.textSecondaryLight,
                          fontSize: 9.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Giả lập thẻ kính đăng nhập của màn thật
                      Container(
                        height: 58,
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.cardBorderLight,
                            width: 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Đăng nhập',
                              maxLines: 1,
                              style: AppTheme.font(
                                color: AppColors.textPrimaryLight,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              height: 12,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(6),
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

  Widget _buildStatusRow(LoginBackgroundState bgState) {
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
                'Nền đang áp dụng: ${bgState.displayLabel}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.font(
                  color: AppColors.textPrimaryLight,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'Đồng bộ ngay trên Màn hình Đăng nhập',
                style: AppTheme.font(
                  color: AppColors.textSecondaryLight,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        if (!bgState.isDefault) ...[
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
              'Nền mặc định',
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
                'Tải ảnh nền',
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
                'Chụp ảnh nền',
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

  Widget _buildSavedCustomTile(LoginBackgroundState bgState) {
    final isActive = bgState.isCustom;
    return Material(
      color: isActive ? AppColors.infoBg : Colors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () async {
          HapticFeedback.selectionClick();
          await LoginBackgroundNotifier.selectSavedCustom();
          if (mounted) {
            _showFeedback('Đã áp dụng lại ảnh nền từ thiết bị!');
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
                  child: LoginBackgroundNotifier.buildBackgroundImage(
                    bgState.customSource!,
                    predecodedBytes: bgState.customDecodedBytes,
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
                      'Ảnh nền đã tải lên',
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
                          ? 'Đang dùng làm nền Màn Đăng nhập'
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
                tooltip: 'Xóa ảnh nền đã tải lên',
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  await LoginBackgroundNotifier.clearCustomImage();
                  if (mounted) {
                    _showFeedback('Đã xóa ảnh nền tải lên tùy chỉnh.');
                  }
                },
                icon: const Icon(
                  CupertinoIcons.delete,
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
    required LoginBackgroundPreset preset,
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
              // Tỷ lệ dọc ~9:13 mô phỏng khung hình full-screen Màn Đăng nhập
              AspectRatio(
                aspectRatio: 9 / 13,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Dùng chung hàm dựng nền để thumbnail giống hệt kết quả thật
                    // (mẫu mặc định render navy + hoa sen, không phải ảnh kính)
                    LoginBackgroundNotifier.buildBackdrop(
                      preset.assetPath,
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
