import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/sen_theme_tokens.dart';
import 'hero_banner_settings_card.dart';
import 'login_background_settings_card.dart';
import 'theme_preset_settings_card.dart';

/// Khối Studio hợp nhất 3 phần tùy biến giao diện (`Chủ đề & Nút`,
/// `Hero Trang chủ`, `Nền Đăng nhập`) vào 1 thẻ điều khiển phân đoạn gọn nhẹ.
class AppearanceSettingsStudio extends StatefulWidget {
  final int initialTab;
  final ValueChanged<int>? onTabChanged;
  final Future<Uint8List?> Function(ImageSource source)? heroImagePicker;
  final Future<Uint8List?> Function(ImageSource source)? loginBgImagePicker;

  const AppearanceSettingsStudio({
    super.key,
    this.initialTab = 0,
    this.onTabChanged,
    this.heroImagePicker,
    this.loginBgImagePicker,
  });

  @override
  State<AppearanceSettingsStudio> createState() =>
      _AppearanceSettingsStudioState();
}

class _AppearanceSettingsStudioState extends State<AppearanceSettingsStudio> {
  static const List<String> _segmentLabels = [
    'Chủ đề & Nút',
    'Hero Trang chủ',
    'Nền Đăng nhập',
  ];

  late final ValueNotifier<int> _selectedTabNotifier;
  final Set<int> _visitedTabs = <int>{};

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTab.clamp(0, _segmentLabels.length - 1);
    _selectedTabNotifier = ValueNotifier<int>(initial);
    _visitedTabs.add(initial);
  }

  @override
  void didUpdateWidget(covariant AppearanceSettingsStudio oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab) {
      final next = widget.initialTab.clamp(0, _segmentLabels.length - 1);
      _visitedTabs.add(next);
      _selectedTabNotifier.value = next;
    }
  }

  @override
  void dispose() {
    _selectedTabNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xDCFBFBFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.black.withValues(alpha: 0.06),
            width: 0.6,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ValueListenableBuilder<int>(
            valueListenable: _selectedTabNotifier,
            builder: (context, selectedTab, _) {
              _visitedTabs.add(selectedTab);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildSegmentedTabs(tokens, selectedTab),
                  const SizedBox(height: 12),
                  for (int idx = 0; idx < _segmentLabels.length; idx++)
                    if (_visitedTabs.contains(idx))
                      Offstage(
                        offstage: selectedTab != idx,
                        child: TickerMode(
                          enabled: selectedTab == idx,
                          child: RepaintBoundary(
                            child: _buildTabBody(idx),
                          ),
                        ),
                      ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedTabs(SenThemeTokens tokens, int selectedTab) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.6,
        ),
      ),
      child: Row(
        children: List.generate(_segmentLabels.length, (idx) {
          final isActive = selectedTab == idx;
          return Expanded(
            child: GestureDetector(
              key: ValueKey('appearance_studio_tab_$idx'),
              onTap: () {
                if (_selectedTabNotifier.value == idx) return;
                HapticFeedback.selectionClick();
                _visitedTabs.add(idx);
                _selectedTabNotifier.value = idx;
                widget.onTabChanged?.call(idx);
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: isActive ? tokens.chipSelectedBg : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: isActive
                      ? Border.all(
                          color: tokens.chipSelectedBorder,
                          width: 0.7,
                        )
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _segmentLabels[idx],
                    maxLines: 1,
                    style: AppTheme.font(
                      color: isActive
                          ? tokens.chipSelectedFg
                          : AppColors.textPrimaryLight,
                      fontSize: 12,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTabBody(int idx) => switch (idx) {
        0 => const ThemePresetSettingsCard(embedded: true),
        1 => HeroBannerSettingsCard(
            embedded: true,
            imagePickerOverride: widget.heroImagePicker,
          ),
        _ => LoginBackgroundSettingsCard(
            embedded: true,
            imagePickerOverride: widget.loginBgImagePicker,
          ),
      };
}
