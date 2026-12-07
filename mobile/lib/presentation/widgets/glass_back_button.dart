import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/apple_hig_tokens.dart';
import '../../core/utils/navigation_utils.dart';

/// Chất liệu kính Apple Glass.clear trùng khớp với track của GlassTabBar.bottom
/// ở shell (preset ios26Light: bỏ frost, tint hợp trực tiếp không luminance
/// normalization) — theo demo color_fidelity_demo của repo liquid_glass_widgets.
/// Khác preset ở 3 điểm để hợp nút 44dp (preset được đo cho track bar 64dp):
/// - thickness 12 thay vì 32: dome lens không tràn quá bounds rồi bị cắt mép
///   (lý do nút "méo, chưa tròn").
/// - blur 5 thay vì 0.6: hiệu ứng kính mờ nhìn thấy được cả trên nền sáng.
/// - shadow nhỏ hơn để không tràn dưới đáy AppBar.
final LiquidGlassSettings kGlassClearMaterial =
    LiquidGlassSettings.ios26Light.copyWith(
  bodyMode: GlassBodyMode.clear,
  frost: 0,
  frostOpacity: 0,
  blur: 5,
  thickness: 12,
  shadow: const [
    BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 4)),
  ],
  glassColor: const Color(0x4DFBFBFF), // ~30% trắng
);

final LiquidGlassSettings kGlassDarkClearMaterial =
    LiquidGlassSettings.ios26Dark.copyWith(
  bodyMode: GlassBodyMode.clear,
  frost: 0,
  frostOpacity: 0,
  blur: 5,
  thickness: 12,
  shadow: const [
    BoxShadow(color: Color(0x4D000000), blurRadius: 10, offset: Offset(0, 4)),
  ],
  glassColor: const Color(0x5A1C1216),
);

/// Chất liệu Liquid Glass trong suốt cho thẻ diện tích lớn (Đăng nhập, Thông báo):
/// dùng trực tiếp thông số quang học của GlassTabBar.bottom (ios26Light: blur 0.6,
/// thickness 32, paraxial refraction, rimLight 1.0, bỏ frost) và hạ nhẹ tint
/// trắng xuống 0x29FBFBFF (~16% trắng) để thẻ trong trẻo đúng như bottom bar.
final LiquidGlassSettings kGlassCardClearMaterial =
    LiquidGlassSettings.ios26Light.copyWith(
  bodyMode: GlassBodyMode.clear,
  frost: 0,
  frostOpacity: 0,
  glassColor: const Color(0x29FBFBFF), // ~16% trắng trong suốt
);

final LiquidGlassSettings kGlassDarkCardClearMaterial =
    LiquidGlassSettings.ios26Dark.copyWith(
  bodyMode: GlassBodyMode.clear,
  frost: 0,
  frostOpacity: 0,
  glassColor: const Color(0x9E160F12),
);

/// Chất liệu kính trắng sữa dùng cho [AdaptiveLiquidGlassLayer] gom nhóm nhiều
/// thẻ form tĩnh trên 1 GPU layer (tắt frost đa pass, giữ nguyên độ tương phản chữ).
final LiquidGlassSettings kGlassGroupedFormMaterial =
    LiquidGlassSettings.ios26Light.copyWith(
  frost: 0,
  frostOpacity: 0,
);

/// Nút quay lại chất liệu Liquid Glass dùng chung cho mọi AppBar.
/// Mặc định: rung nhẹ + Navigator.maybePop; truyền [onTap] để giữ
/// luồng điều hướng riêng của từng màn hình (popUntil, pushReplacement…).
/// [iconColor] để đổi màu icon trên nền tối (mặc định navy sáng).
class GlassBackButton extends StatelessWidget {
  const GlassBackButton({
    super.key,
    this.onTap,
    this.iconColor,
  });

  final VoidCallback? onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Thở thêm 6dp bên trái — mặc định AppBar leading ép nút sát mép màn hình.
    // GlassBackdropGroup cho nút dùng chung một canvas bắt backdrop LỚN HƠN
    // nút: nếu không, useOwnLayer tạo layer đúng 44x44 và cắt cụt dome + bóng
    // đổ tràn ra ngoài (nguyên nhân nút bị "méo, chưa tròn").
    return Padding(
      padding: const EdgeInsets.only(left: 6),
      child: GlassBackdropGroup(
        child: SizedBox(
          width: 50,
          height: 54,
          child: Center(
            child: GlassIconButton(
              // Chevron trái kiểu iOS (khớp hình mẫu + icon back cũ của app)
              icon: const Icon(LucideIcons.chevronLeft, size: 22),
              semanticLabel: 'Quay lại',
              size: 44,
              iconColor:
                  iconColor ?? (isDark ? Colors.white : AppColors.textPrimaryLight),
              settings: isDark ? kGlassDarkClearMaterial : kGlassClearMaterial,
              // GlassButton mặc định chạy quality standard (chỉ BackdropFilter,
              // KHÔNG khúc xạ) — ép premium để có khúc xạ paraxial thật ở mép kính.
              quality: GlassQuality.premium,
              onPressed: onTap ??
                  () {
                    AppHaptics.light();
                    final router = GoRouter.maybeOf(context);
                    if (router != null && !router.canPop()) {
                      final path = resolveTopRouteUri(router).path;
                      if (path != '/' &&
                          path != '/splash' &&
                          !path.startsWith('/auth/login')) {
                        router.go(
                            path.startsWith('/auth/') ? '/auth/login' : '/');
                        return;
                      }
                    }
                    Navigator.of(context).maybePop();
                  },
            ),
          ),
        ),
      ),
    );
  }
}
