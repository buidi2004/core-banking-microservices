import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/biometric_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transfer_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_transaction_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/custom_pin_numpad.dart';
import 'package:sen_hong_bank/presentation/widgets/qd2345_biometric_helper.dart';

typedef ChatTransferCompletedCallback = void Function(
  Map<String, dynamic> originalCard,
  Map<String, dynamic> receiptCard,
);

/// Danh sách thẻ tương tác gắn trong bong bóng phản hồi của Trợ lý AI Sen Hồng
/// (biểu đồ chi tiêu, lịch trả nợ vay, lộ trình mục tiêu, bảng so sánh, xác nhận & biên lai chuyển tiền).
class ChatUiCardsList extends StatelessWidget {
  final List<Map<String, dynamic>> cards;
  final SenThemeTokens tokens;
  final ChatTransferCompletedCallback? onTransferSuccess;
  final bool darkSurface;

  const ChatUiCardsList({
    super.key,
    required this.cards,
    required this.tokens,
    this.onTransferSuccess,
    this.darkSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty) return const SizedBox.shrink();
    final palette = _ChatCardPalette.resolve(tokens, darkSurface);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: cards.map((card) {
        final type = card['type']?.toString() ?? '';
        switch (type) {
          case 'spending_pie_chart':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SpendingPieCard(card: card, tokens: tokens, palette: palette),
            );
          case 'loan_schedule_card':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _LoanScheduleCard(card: card, tokens: tokens, palette: palette),
            );
          case 'goal_projection_card':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _GoalProjectionCard(card: card, tokens: tokens, palette: palette),
            );
          case 'comparison_table_card':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ComparisonTableCard(card: card, tokens: tokens, palette: palette),
            );
          case 'transfer_confirm_card':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TransferConfirmCard(
                card: card,
                tokens: tokens,
                palette: palette,
                onTransferSuccess: onTransferSuccess,
              ),
            );
          case 'transfer_receipt_card':
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _TransferReceiptCard(card: card, tokens: tokens, palette: palette),
            );
          default:
            return const SizedBox.shrink();
        }
      }).toList(),
    );
  }
}

class _ChatCardPalette {
  final bool isDark;
  final Color cardBg;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color accentText;
  final Color trackBg;
  final Color positiveText;
  final Color negativeText;
  final Color warningBg;
  final Color warningBorder;
  final Color warningText;
  final Color receiptBg;
  final Color receiptBorder;

  const _ChatCardPalette({
    required this.isDark,
    required this.cardBg,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.accentText,
    required this.trackBg,
    required this.positiveText,
    required this.negativeText,
    required this.warningBg,
    required this.warningBorder,
    required this.warningText,
    required this.receiptBg,
    required this.receiptBorder,
  });

  factory _ChatCardPalette.resolve(SenThemeTokens tokens, bool isDark) {
    if (isDark) {
      return _ChatCardPalette(
        isDark: true,
        cardBg: const Color(0xFF17171C),
        border: Colors.white.withValues(alpha: 0.10),
        textPrimary: Colors.white,
        textSecondary: const Color(0xFFB8B8C2),
        accentText: const Color(0xFFFCA5A5),
        trackBg: Colors.white.withValues(alpha: 0.12),
        positiveText: const Color(0xFF6EE7B7),
        negativeText: const Color(0xFFFCA5A5),
        warningBg: const Color(0xFF2B2010),
        warningBorder: const Color(0xFFF59E0B).withValues(alpha: 0.45),
        warningText: const Color(0xFFFCD34D),
        receiptBg: const Color(0xFF0E2920),
        receiptBorder: const Color(0xFF34D399).withValues(alpha: 0.40),
      );
    }
    return _ChatCardPalette(
      isDark: false,
      cardBg: const Color(0xFFFDFDFE),
      border: Colors.black.withValues(alpha: 0.08),
      textPrimary: AppColors.textPrimaryLight,
      textSecondary: AppColors.textSecondaryLight,
      accentText: tokens.brandPrimaryText,
      trackBg: Colors.black.withValues(alpha: 0.06),
      positiveText: AppColors.successTextLight,
      negativeText: AppColors.errorText,
      warningBg: const Color(0xFFFEF3C7),
      warningBorder: const Color(0xFFF59E0B).withValues(alpha: 0.45),
      warningText: const Color(0xFF92400E),
      receiptBg: const Color(0xFFECFDF5),
      receiptBorder: AppColors.emeraldGreen.withValues(alpha: 0.4),
    );
  }

  BoxDecoration shellDecoration({Color? borderColor}) => BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? border, width: 0.8),
      );
}

Color _parseHexColor(String? raw, Color fallback) {
  if (raw == null || raw.isEmpty) return fallback;
  final clean = raw.replaceFirst('#', '').trim();
  if (clean.length == 6) {
    final val = int.tryParse('FF$clean', radix: 16);
    if (val != null) return Color(val);
  } else if (clean.length == 8) {
    final val = int.tryParse(clean, radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

const TextStyle _tabularNumStyle = TextStyle(
  fontFeatures: [FontFeature.tabularFigures()],
);

// ============================================================================
// 1. SPENDING BREAKDOWN PIE CHART CARD
// ============================================================================
class _SpendingPieCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;

  const _SpendingPieCard({
    required this.card,
    required this.tokens,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final rawCats = card['categories'] is List ? card['categories'] as List : const [];
    final categories = rawCats
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final warnings = card['warnings'] is List
        ? (card['warnings'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final changePct = (card['change_pct'] as num?)?.toDouble();
    final budgetUsedPct = (card['budget_used_pct'] as num?)?.toDouble() ?? 0.0;
    final monthlyBudget = (card['monthly_budget_vnd'] as num?)?.toInt() ?? 0;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: palette.shellDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.pieChart, size: 16, color: palette.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card['title']?.toString() ?? 'Cơ cấu chi tiêu',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (changePct != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: (changePct > 0
                            ? palette.negativeText
                            : palette.positiveText)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${changePct >= 0 ? '+' : ''}${changePct.toStringAsFixed(1)}%',
                    style: _tabularNumStyle.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: changePct > 0
                          ? palette.negativeText
                          : palette.positiveText,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Tổng chi: ${card['fmt_total_spent'] ?? '0 VNĐ'}',
            style: _tabularNumStyle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          if (monthlyBudget > 0) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Ngân sách: ${card['fmt_monthly_budget'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '${budgetUsedPct.toStringAsFixed(0)}%',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _tabularNumStyle.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: budgetUsedPct >= 80
                          ? palette.negativeText
                          : palette.accentText,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (budgetUsedPct / 100.0).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: palette.trackBg,
                color: budgetUsedPct >= 80
                    ? palette.negativeText
                    : (palette.isDark ? palette.accentText : tokens.brandPrimary),
              ),
            ),
          ],
          if (warnings.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: palette.warningBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: palette.warningBorder,
                  width: 0.5,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.triangleAlert,
                      size: 14, color: palette.warningText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      warnings.join(' '),
                      style:
                          TextStyle(fontSize: 11, color: palette.warningText),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: CustomPaint(
                    painter: _SpendingPiePainter(
                      categories: categories,
                      trackColor: palette.trackBg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: categories.map((cat) {
                      final color = _parseHexColor(
                        cat['color']?.toString(),
                        tokens.brandPrimary,
                      );
                      final pct = (cat['pct'] as num?)?.toDouble() ?? 0.0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                cat['name']?.toString() ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(0)}%',
                              style: _tabularNumStyle.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SpendingPiePainter extends CustomPainter {
  final List<Map<String, dynamic>> categories;
  final Color trackColor;

  _SpendingPiePainter({
    required this.categories,
    this.trackColor = const Color(0x14000000),
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = categories.fold<double>(
      0.0,
      (sum, c) => sum + ((c['amount'] as num?)?.toDouble() ?? 0.0),
    );
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: math.min(size.width, size.height) / 2 - 4,
    );
    if (total <= 0) {
      final p = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14;
      canvas.drawArc(rect, 0, math.pi * 2, false, p);
      return;
    }
    var startAngle = -math.pi / 2;
    for (var i = 0; i < categories.length; i++) {
      final val = (categories[i]['amount'] as num?)?.toDouble() ?? 0.0;
      if (val <= 0) continue;
      final sweep = (val / total) * math.pi * 2;
      final color = _parseHexColor(
        categories[i]['color']?.toString(),
        Colors.teal,
      );
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, math.max(0.05, sweep - 0.03), false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _SpendingPiePainter oldDelegate) =>
      oldDelegate.categories != categories ||
      oldDelegate.trackColor != trackColor;
}

// ============================================================================
// 2. LOAN SCHEDULE / GOAL PROJECTION / COMPARISON TABLE CARDS
// ============================================================================
class _LoanScheduleCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;

  const _LoanScheduleCard({
    required this.card,
    required this.tokens,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final rows = (card['rows'] is List ? card['rows'] as List : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: palette.shellDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.calendarDays, size: 16, color: palette.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card['title']?.toString() ?? 'Lịch trả nợ tham khảo',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Kỳ đầu: ${card['first_month_payment'] ?? ''}  •  Tổng lãi: ${card['total_interest'] ?? ''}',
            style: _tabularNumStyle.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: palette.accentText,
            ),
          ),
          if (rows.isNotEmpty) ...[
            const SizedBox(height: 8),
            ...rows.take(5).map((r) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text('Kỳ ${r['month']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11, color: palette.textSecondary)),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          r['payment']?.toString() ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _tabularNumStyle.copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }
}

class _GoalProjectionCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;

  const _GoalProjectionCard({
    required this.card,
    required this.tokens,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: palette.shellDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.target, size: 16, color: palette.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card['title']?.toString() ?? 'Kế hoạch tích lũy',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Cần góp: ${card['monthly_deposit'] ?? ''}/tháng',
            style: _tabularNumStyle.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: palette.accentText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Mục tiêu ${card['fmt_target_amount'] ?? ''} trong ${card['term_months'] ?? ''} tháng • Lãi dự kiến: ${card['earned_interest'] ?? ''}',
            style: _tabularNumStyle.copyWith(
              fontSize: 11.5,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComparisonTableCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;

  const _ComparisonTableCard({
    required this.card,
    required this.tokens,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final cols = card['columns'] is List
        ? (card['columns'] as List).map((e) => e.toString()).toList()
        : <String>[];
    final rows = (card['rows'] is List ? card['rows'] as List : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: palette.shellDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.scale, size: 15, color: palette.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  card['title']?.toString() ?? 'Bảng so sánh',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (cols.isNotEmpty)
            Row(
              children: cols
                  .map((c) => Expanded(
                        child: Text(
                          c,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          Divider(height: 10, thickness: 0.5, color: palette.border),
          ...rows.map((r) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: cols
                      .map((c) => Expanded(
                            child: Text(
                              r[c]?.toString() ?? '',
                              style: _tabularNumStyle.copyWith(
                                fontSize: 11.5,
                                color: palette.textPrimary,
                                fontWeight: c == cols.first ? FontWeight.w600 : FontWeight.w500,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              )),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. AI SUPERVISED TRANSFER CONFIRMATION + IN-CHAT PIN/BIOMETRIC EXECUTION
// ============================================================================
class _TransferConfirmCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;
  final ChatTransferCompletedCallback? onTransferSuccess;

  const _TransferConfirmCard({
    required this.card,
    required this.tokens,
    required this.palette,
    this.onTransferSuccess,
  });

  @override
  Widget build(BuildContext context) {
    final executed = card['_executed'] == true;
    final budgetWarning = card['budget_warning']?.toString();
    final requireBio = card['require_biometric'] == true;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: palette.shellDecoration(
        borderColor: palette.isDark
            ? palette.border
            : tokens.brandPrimary.withValues(alpha: 0.28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.send, size: 16, color: palette.accentText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  executed ? 'Đã xác nhận chuyển tiền' : 'Xác nhận lệnh chuyển tiền',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: executed ? palette.positiveText : palette.accentText,
                  ),
                ),
              ),
              if (card['is_saved_beneficiary'] == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: palette.accentText.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Danh bạ đã lưu',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: palette.accentText,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            card['fmt_amount']?.toString() ?? '',
            style: _tabularNumStyle.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          _infoRow('Người nhận', card['recipient_name']?.toString() ?? ''),
          if ((card['recipient_phone']?.toString() ?? '').isNotEmpty)
            _infoRow('Số điện thoại', card['recipient_phone'].toString()),
          _infoRow('Phí giao dịch', card['fmt_fee']?.toString() ?? 'Miễn phí'),
          _infoRow('Nội dung', card['note']?.toString() ?? ''),
          if (budgetWarning != null && budgetWarning.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: palette.warningBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: palette.warningBorder,
                  width: 0.5,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.shieldAlert,
                      size: 15, color: palette.warningText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      budgetWarning,
                      style:
                          TextStyle(fontSize: 11, color: palette.warningText),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: executed
                  ? null
                  : () async {
                      HapticFeedback.selectionClick();
                      final receipt = await showModalBottomSheet<Map<String, dynamic>>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.white,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                        ),
                        builder: (ctx) => _ChatTransferAuthSheet(
                          card: card,
                          tokens: tokens,
                          requireFaceByDefault: requireBio,
                        ),
                      );
                      if (receipt != null && onTransferSuccess != null) {
                        onTransferSuccess!(card, receipt);
                      }
                    },
              icon: Icon(
                executed ? LucideIcons.checkCheck : LucideIcons.fingerprint,
                size: 17,
              ),
              label: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  executed
                      ? 'Giao dịch đã hoàn tất'
                      : (requireBio
                          ? 'Xác thực Khuôn mặt & PIN'
                          : 'Xác nhận (Vân tay / Khuôn mặt / PIN)'),
                  maxLines: 1,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: executed
                    ? palette.positiveText.withValues(alpha: 0.16)
                    : (palette.isDark
                        ? const Color(0xFFDC2626)
                        : tokens.resolvedElevatedBg),
                foregroundColor: executed
                    ? palette.positiveText
                    : (palette.isDark
                        ? Colors.white
                        : tokens.resolvedElevatedFg),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferReceiptCard extends StatelessWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final _ChatCardPalette palette;

  const _TransferReceiptCard({
    required this.card,
    required this.tokens,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: palette.receiptBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: palette.receiptBorder,
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.circleCheck,
                  size: 18, color: palette.positiveText),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Chuyển tiền thành công',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: palette.positiveText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            card['fmt_amount']?.toString() ?? '',
            style: _tabularNumStyle.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Người nhận: ${card['recipient_name'] ?? ''}\n'
            'Mã GD: ${card['transaction_id'] ?? ''}\n'
            'Nội dung: ${card['note'] ?? ''}\n'
            'Thời gian: ${card['completed_at'] ?? ''}',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// SECURE AUTH BOTTOM SHEET (FINGERPRINT / FACE SCAN -> AUTO PIN CONFIRMATION)
// ============================================================================
class _ChatTransferAuthSheet extends StatefulWidget {
  final Map<String, dynamic> card;
  final SenThemeTokens tokens;
  final bool requireFaceByDefault;

  const _ChatTransferAuthSheet({
    required this.card,
    required this.tokens,
    this.requireFaceByDefault = false,
  });

  @override
  State<_ChatTransferAuthSheet> createState() => _ChatTransferAuthSheetState();
}

class _ChatTransferAuthSheetState extends State<_ChatTransferAuthSheet> {
  final LocalAuthentication _localAuth = LocalAuthentication();
  String _pin = '';
  String? _biometricToken;
  String? _bioMethodLabel;
  bool _isSubmitting = false;
  String? _errorMsg;

  Future<void> _authenticateFingerprint() async {
    if (_isSubmitting) return;
    setState(() => _errorMsg = null);
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck && !isSupported) {
        setState(() => _errorMsg = 'Thiết bị chưa hỗ trợ hoặc chưa cài đặt vân tay.');
        return;
      }
      final ok = await _localAuth.authenticate(
        localizedReason:
            'Xác thực vân tay để chuyển ${widget.card['fmt_amount']} tới ${widget.card['recipient_name']}',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!ok || !mounted) return;
      HapticFeedback.mediumImpact();
      String? token;
      try {
        final bioRes = await BiometricRemoteDataSource().verify(
          metadata: {'method': 'FINGERPRINT_DEVICE'},
        );
        token = bioRes['biometricToken']?.toString() ?? bioRes['pinToken']?.toString();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _biometricToken = token ?? 'DEVICE_FINGERPRINT_OK';
        _bioMethodLabel = 'Đã xác thực Vân tay — vui lòng nhập mã PIN để ký lệnh';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'Xác thực vân tay thất bại: $e');
      }
    }
  }

  Future<void> _authenticateFace() async {
    if (_isSubmitting) return;
    setState(() => _errorMsg = null);
    try {
      final token = await Qd2345BiometricHelper.verifyFace(context);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _biometricToken = token;
        _bioMethodLabel = 'Đã quét Khuôn mặt — vui lòng nhập mã PIN để ký lệnh';
      });
    } on BiometricCancelledException catch (e) {
      if (mounted) setState(() => _errorMsg = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMsg = extractErrorMessage(e));
    }
  }

  Future<void> _onPinChanged(String val) async {
    if (_isSubmitting) return;
    setState(() {
      _pin = val;
      _errorMsg = null;
    });
    if (val.length == 6) {
      await _executeTransfer(val);
    }
  }

  Future<void> _executeTransfer(String pin) async {
    setState(() {
      _isSubmitting = true;
      _errorMsg = null;
    });
    try {
      final amount = ((widget.card['amount'] as num?) ?? 0).toDouble();
      final note = widget.card['note']?.toString() ?? '';
      final targetUserId = widget.card['target_user_id']?.toString() ?? '';
      final targetWalletId = widget.card['target_wallet_id']?.toString() ?? '';
      var sourceUserId = widget.card['source_user_id']?.toString() ?? '';
      var biometricToken = _biometricToken;

      double dailySpent = 0;
      try {
        final wallet = await WalletRemoteDataSource().getMyWallet();
        dailySpent = wallet.dailySpent;
        if (sourceUserId.isEmpty) sourceUserId = wallet.userId;
      } catch (_) {}

      final needFaceScan = widget.requireFaceByDefault ||
          await Qd2345BiometricHelper.isFaceScanRequired(
            amount: amount,
            dailySpent: dailySpent,
          );
      if (needFaceScan && (biometricToken == null || biometricToken.isEmpty || biometricToken == 'DEVICE_FINGERPRINT_OK')) {
        if (!mounted) return;
        biometricToken = await Qd2345BiometricHelper.verifyFace(context);
      }

      final pinToken = await WalletTransactionRemoteDataSource().verifyPin(pin);
      final transferApi = TransferRemoteDataSource();
      final txData = await transferApi.initTransfer(
        sourceUserId: sourceUserId,
        targetUserId: targetUserId,
        targetWalletId: targetWalletId.isNotEmpty ? targetWalletId : null,
        amount: amount,
        note: note,
        idempotencyKey: widget.card['idempotency_key']?.toString(),
        pinToken: pinToken,
        biometricToken: biometricToken == 'DEVICE_FINGERPRINT_OK' ? null : biometricToken,
      );
      final txId = (txData['transactionId'] ?? txData['id'] ?? '').toString();
      if (txId.isNotEmpty) {
        await transferApi.confirmTransfer(
          transactionId: txId,
          pin: pin,
          pinToken: pinToken,
        );
      }

      final now = DateTime.now();
      final completedAt =
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} '
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

      if (!mounted) return;
      Navigator.of(context).pop(<String, dynamic>{
        'type': 'transfer_receipt_card',
        'transaction_id': txId.isNotEmpty ? txId : (widget.card['idempotency_key'] ?? 'SENHONG-TX'),
        'recipient_name': widget.card['recipient_name'] ?? '',
        'amount': amount,
        'fmt_amount': widget.card['fmt_amount'] ?? '',
        'note': note,
        'completed_at': completedAt,
      });
    } on BiometricCancelledException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _pin = '';
        _errorMsg = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _pin = '';
        _errorMsg = extractErrorMessage(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Xác nhận chuyển ${widget.card['fmt_amount'] ?? ''}',
                style: _tabularNumStyle.copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tới: ${widget.card['recipient_name'] ?? ''}',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondaryLight),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _authenticateFingerprint,
                        icon: const Icon(LucideIcons.fingerprint, size: 17),
                        label: const Text('Quét Vân tay', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : _authenticateFace,
                        icon: const Icon(LucideIcons.scanFace, size: 17),
                        label: const Text('Quét Khuôn mặt', style: TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  ),
                ],
              ),
              if (_bioMethodLabel != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.emeraldGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _bioMethodLabel!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.emeraldGreen,
                    ),
                  ),
                ),
              ],
              if (_errorMsg != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _errorMsg!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.error),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Nhập mã PIN 6 số để xác nhận giao dịch',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              if (_isSubmitting)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: CircularProgressIndicator(),
                )
              else
                CustomPinNumpad(
                  pin: _pin,
                  onPinChanged: _onPinChanged,
                  showBiometric: true,
                  onBiometricPressed: _authenticateFingerprint,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
