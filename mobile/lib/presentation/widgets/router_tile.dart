import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';

/// Tile điều hướng dùng chung cho các Router Hub Card (GlassCard kính mờ)
/// xuất hiện ở cuối màn đăng nhập, xác nhận chuyển tiền, kết quả giao dịch,
/// yêu cầu chuyển tiền...
///
/// Trước đây logic này bị copy lặp ở từng màn hình; gom về một nơi duy nhất
/// để mọi Router Hub có cùng kiểu dáng và hành vi.
class RouterTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const RouterTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: SenThemeTokens.of(context).brandPrimary, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: AppTypography.bodySmall(color: AppColors.textPrimaryLight)
                    .copyWith(fontWeight: FontWeight.w600, fontSize: 12),
              ),
            ),
            const Icon(CupertinoIcons.chevron_forward,
                color: AppColors.textMutedLight, size: 14),
          ],
        ),
      ),
    );
  }
}
