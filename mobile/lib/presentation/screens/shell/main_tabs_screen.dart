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
    final isDark =
        tokens.isDark || Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? tokens.accentGlow : tokens.brandPrimary;
    final inactiveColor =
        isDark ? const Color(0xB8FFFFFF) : AppColors.textSecondaryLight;
    // GlassScaffold tự bọc GlassPage, đăng ký nền GlassBackgroundSource, lo
    // z-order và edgeFade — tránh lồng 2 lần GlassPage ở vỏ điều hướng chính.
    return GlassScaffold(
      transitionCornerRadius:
          defaultTargetPlatform == TargetPlatform.iOS ? null : 0.0,
      background: const ThemeMeshBackground(),
      statusBarStyle:
          isDark ? GlassStatusBarStyle.light : GlassStatusBarStyle.auto,
      extendBody: true,
      body: navigationShell,
      bottomBar: GlassTabBar.bottom(
          tabs: [
            GlassTab(
              icon: const Icon(LucideIcons.house),
              label: 'Trang chủ',
              glowColor: activeColor,
            ),
            GlassTab(
              icon: const Icon(LucideIcons.creditCard),
              label: 'Thẻ',
              glowColor: activeColor,
            ),
            GlassTab(
              icon: _buildGiftIcon(),
              label: 'Ưu đãi',
              glowColor: activeColor,
            ),
            GlassTab(
              icon: const Icon(LucideIcons.layoutGrid),
              label: 'Xem thêm',
              glowColor: activeColor,
            ),
          ],
          selectedIndex: navigationShell.currentIndex,
          onTabSelected: _onTabSelected,
          // Nút hành động bên phải pill (kiểu iOS 26 toolbar): mở máy quét QR.
          // Bật repeat: true để thanh quét di chuyển lên xuống liên tục;
          // AnimatedScanQrIcon đã bọc RepaintBoundary 30x30 và tab bar dùng
          // GlassQuality.minimal nên không kéo repaint shader toàn thanh kính.
          extraButton: GlassTabBarExtraButton(
            icon: AnimatedScanQrIcon(
              size: 30,
              color: activeColor,
              repeat: true,
            ),
            label: 'Quét mã QR',
            iconColor: activeColor,
            onTap: () => _openQrScanner(context),
          ),
          // Accent thương hiệu theo chủ đề đang chọn; chất liệu kính giữ nguyên
          // preset ios26 của LiquidGlassWidgets.wrap ở main.dart.
          selectedIconColor: activeColor,
          unselectedIconColor: inactiveColor,
          selectedLabelColor: activeColor,
          unselectedLabelColor: inactiveColor,
          // Demo repo dùng activeBlue alpha 0.2 — indicatorColor gán vào
          // glassColor của lens nên alpha quyết định độ đục của kính.
          indicatorColor: isDark
              ? tokens.brandPrimary.withValues(alpha: 0.34)
              : tokens.brandPrimary.withValues(alpha: 0.2),
          // Kính mờ đục (frosted blur): dùng GlassQuality.minimal + blur 22 + saturation 1.0
          // để giữ BackdropFilter mượt không qua fragment shader/texture copy, kết hợp
          // nền trắng ngọc trai 75% (minimal tôn trọng glassColor.a trực tiếp thay vì giảm
          // còn 12% như shader standard) và giữ MaskingQuality.high để tránh overlap nhãn tab.
          quality: GlassQuality.minimal,
          maskingQuality: MaskingQuality.high,
          settings: isDark
              ? LiquidGlassSettings.ios26Dark.copyWith(
                  bodyMode: GlassBodyMode.clear,
                  blur: 22.0,
                  saturation: 1.0,
                  frost: 0,
                  frostOpacity: 0,
                  glassColor: const Color(0xCC120C10),
                )
              : LiquidGlassSettings.ios26Light.copyWith(
                  bodyMode: GlassBodyMode.clear,
                  blur: 22.0,
                  saturation: 1.0,
                  frost: 0,
                  frostOpacity: 0,
                  glassColor: const Color(0xBFFBFBFF),
                ),
        ),
    );
  }
}
