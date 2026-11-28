import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';

/// Hiển thị dialog chuẩn khi gọi endpoint BE chưa có sẵn.
/// Sử dụng chung cho toàn bộ mobile; Con 3 import từ file này.
Future<void> showFeatureUnavailable(
  BuildContext context, {
  required String feature,
  required String reason,
}) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dialogCtx) => PopScope(
      canPop: true,
      child: AlertDialog(
        backgroundColor: AppColors.surfaceLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 10, 0),
        contentPadding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: AppColors.warningBorder, width: 0.8),
              ),
              child: const Icon(
                CupertinoIcons.info_circle_fill,
                color: AppColors.warningText,
                size: 17,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Tính năng chưa sẵn sàng',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: AppColors.textPrimaryLight,
                ),
              ),
            ),
            Tooltip(
              message: 'Đóng',
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(dialogCtx, rootNavigator: true).pop();
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 36, minHeight: 36),
                    child: Center(
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: AppColors.textSecondaryLight
                              .withValues(alpha: 0.10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          CupertinoIcons.xmark,
                          size: 12,
                          color: AppColors.textSecondaryLight,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          reason,
          style: const TextStyle(
            color: AppColors.textSecondaryLight,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(dialogCtx, rootNavigator: true).pop();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryDark,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 42),
                padding: const EdgeInsets.symmetric(vertical: 10),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Đã hiểu',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
            ),
          ),
        ],
      ),
    ),
  );
}
