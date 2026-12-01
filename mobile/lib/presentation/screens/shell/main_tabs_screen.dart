import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/apple_hig_tokens.dart';

class MainTabsScreen extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainTabsScreen({
    super.key,
    required this.navigationShell,
  });

  void _onTabSelected(int index) {
    AppHaptics.selection();
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _openQrScanner(BuildContext context) {
    AppHaptics.medium();
    context.push('/scan-qr');
  }

  /// Tab "Ưu đãi" kèm chấm báo đỏ (iOS System Red) góc trên phải icon.
  /// GlassTab.icon là Widget nên tự bọc Stack để gắn badge.
  Widget _buildGiftIcon() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        const Icon(LucideIcons.gift),
        Positioned(
          top: -2,
          right: -4,
          child: Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Color(0xFFFF3B30), // iOS System Red
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Pattern chuẩn của repo (demo glass_tab_bar_bottom_demo):
    // GlassPage đăng ký ảnh nền làm nguồn khúc xạ (GlassBackgroundSource) →
    // GlassScaffold lo z-order, edge fade và extendBody → GlassTabBar.bottom
    // khúc xạ nội dung phía sau đúng như demo iOS 26 Liquid Glass.
    return GlassPage(
      transitionCornerRadius:
          defaultTargetPlatform == TargetPlatform.iOS ? null : 0.0,
      background: Image.asset(
        'assets/images/glass_background_pattern.png',
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        cacheWidth: 720,
      ),
      statusBarStyle: GlassStatusBarStyle.auto,
      child: GlassScaffold(
        extendBody: true,
        body: navigationShell,
        bottomBar: GlassTabBar.bottom(
          tabs: [
            const GlassTab(
              icon: Icon(LucideIcons.house),
              label: 'Trang chủ',
              glowColor: AppColors.primary,
            ),
            const GlassTab(
              icon: Icon(LucideIcons.creditCard),
              label: 'Thẻ',
              glowColor: AppColors.primary,
            ),
            GlassTab(
              icon: _buildGiftIcon(),
              label: 'Ưu đãi',
              glowColor: AppColors.primary,
            ),
            const GlassTab(
              icon: Icon(LucideIcons.layoutGrid),
              label: 'Xem thêm',
              glowColor: AppColors.primary,
            ),
          ],
          selectedIndex: navigationShell.currentIndex,
          onTabSelected: _onTabSelected,
          // Nút hành động bên phải pill (kiểu iOS 26 toolbar): mở máy quét QR.
          extraButton: GlassTabBarExtraButton(
            icon: const Icon(LucideIcons.scanLine),
            label: 'Quét mã QR',
            iconColor: AppColors.primary,
            onTap: () => _openQrScanner(context),
          ),
          // Accent xanh thương hiệu Sen Hồng; chất liệu kính lấy từ preset
          // ios26 của LiquidGlassWidgets.wrap ở main.dart (không override settings).
          selectedIconColor: AppColors.primary,
          unselectedIconColor: AppColors.textSecondaryLight,
          selectedLabelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondaryLight,
          // Demo repo dùng activeBlue alpha 0.2 — indicatorColor gán vào
          // glassColor của lens nên alpha quyết định độ đục của kính.
          indicatorColor: AppColors.primary.withValues(alpha: 0.2),
          maskingQuality: MaskingQuality.high,
          // Chất liệu Apple Glass.clear cho track (theo demo
          // color_fidelity_demo của repo): bodyMode clear = tint hợp trực
          // tiếp, không luminance normalization; bỏ frost của preset
          // ios26Light (0.82) — nguyên nhân track bị mờ trắng đục. Giữ nguyên
          // khúc xạ paraxial + viền Fresnel/rim của preset.
          settings: LiquidGlassSettings.ios26Light.copyWith(
            bodyMode: GlassBodyMode.clear,
            frost: 0,
            frostOpacity: 0,
            glassColor: const Color(0x4DFBFBFF), // ~30% trắng thay vì 62%
          ),
        ),
      ),
    );
  }
}
