import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/apple_hig_tokens.dart';
import '../../../core/theme/sen_theme_tokens.dart';
import '../../widgets/animated_scan_qr_icon.dart';
import '../../widgets/theme_mesh_background.dart';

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
    final tokens = SenThemeTokens.of(context);
    // GlassScaffold tự bọc GlassPage, đăng ký nền GlassBackgroundSource, lo
    // z-order và edgeFade — tránh lồng 2 lần GlassPage ở vỏ điều hướng chính.
    return GlassScaffold(
      transitionCornerRadius:
          defaultTargetPlatform == TargetPlatform.iOS ? null : 0.0,
      background: const ThemeMeshBackground(),
      statusBarStyle: GlassStatusBarStyle.auto,
      extendBody: true,
      body: navigationShell,
      bottomBar: GlassTabBar.bottom(
          tabs: [
            GlassTab(
              icon: const Icon(LucideIcons.house),
              label: 'Trang chủ',
              glowColor: tokens.brandPrimary,
            ),
            GlassTab(
              icon: const Icon(LucideIcons.creditCard),
              label: 'Thẻ',
              glowColor: tokens.brandPrimary,
            ),
            GlassTab(
              icon: _buildGiftIcon(),
              label: 'Ưu đãi',
              glowColor: tokens.brandPrimary,
            ),
            GlassTab(
              icon: const Icon(LucideIcons.layoutGrid),
              label: 'Xem thêm',
              glowColor: tokens.brandPrimary,
            ),
          ],
          selectedIndex: navigationShell.currentIndex,
          onTabSelected: _onTabSelected,
          // Nút hành động bên phải pill (kiểu iOS 26 toolbar): mở máy quét QR.
          extraButton: GlassTabBarExtraButton(
            icon: AnimatedScanQrIcon(
              size: 30,
              color: tokens.brandPrimary,
            ),
            label: 'Quét mã QR',
            iconColor: tokens.brandPrimary,
            onTap: () => _openQrScanner(context),
          ),
          // Accent thương hiệu theo chủ đề đang chọn; chất liệu kính giữ nguyên
          // preset ios26 của LiquidGlassWidgets.wrap ở main.dart.
          selectedIconColor: tokens.brandPrimary,
          unselectedIconColor: AppColors.textSecondaryLight,
          selectedLabelColor: tokens.brandPrimary,
          unselectedLabelColor: AppColors.textSecondaryLight,
          // Demo repo dùng activeBlue alpha 0.2 — indicatorColor gán vào
          // glassColor của lens nên alpha quyết định độ đục của kính.
          indicatorColor: tokens.brandPrimary.withValues(alpha: 0.2),
          // Trên Android (Impeller Vulkan / Mali-G77) dùng GlassQuality.standard
          // để chuyển sang LightweightLiquidGlass (không copy toàn màn hình mỗi
          // frame khi cuộn), giữ MaskingQuality.high để tránh overlap nhãn tab.
          quality: defaultTargetPlatform == TargetPlatform.iOS
              ? GlassQuality.premium
              : GlassQuality.standard,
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
    );
  }
}
