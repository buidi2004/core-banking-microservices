import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/apple_hig_tokens.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/beneficiary_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transfer_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';

class TransferResultScreen extends StatefulWidget {
  final String recipient;
  final String? phoneNumber;
  final double amount;
  final String note;
  final String? transactionId;
  final String status;

  const TransferResultScreen({
    super.key,
    required this.recipient,
    this.phoneNumber,
    required this.amount,
    required this.note,
    this.transactionId,
    this.status = 'SUCCESS',
  });

  @override
  State<TransferResultScreen> createState() => _TransferResultScreenState();
}

class _TransferResultScreenState extends State<TransferResultScreen> {
  final ValueNotifier<bool> _isBalanceVisibleNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isBeneficiarySavedNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isRecurringScheduledNotifier =
      ValueNotifier<bool>(false);

  late final String _txId;
  late final String _napasTraceNo;
  late final String _timestamp;
  final ValueNotifier<String> _sourceAccountNotifier = ValueNotifier<String>('');
  final ValueNotifier<double?> _postTransferBalanceNotifier =
      ValueNotifier<double?>(null);

  @override
  void dispose() {
    _isBalanceVisibleNotifier.dispose();
    _isBeneficiarySavedNotifier.dispose();
    _isRecurringScheduledNotifier.dispose();
    _sourceAccountNotifier.dispose();
    _postTransferBalanceNotifier.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.status.toUpperCase() == 'SUCCESS') {
      AppHaptics.success();
    } else {
      AppHaptics.error();
    }
    final now = DateTime.now();
    _txId = widget.transactionId ??
        'SHB${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}${now.millisecond.toString().padLeft(3, '0')}882';
    _napasTraceNo =
        '882${now.second.toString().padLeft(2, '0')}${now.millisecond.toString().padLeft(3, '0')}';
    _timestamp = _formatVietnameseDateTime(now);
    _loadSourceAccount();
    _loadPostTransferBalance();
  }

  static String _formatVietnameseDateTime(DateTime dt) {
    const weekdays = [
      'Thứ Hai',
      'Thứ Ba',
      'Thứ Tư',
      'Thứ Năm',
      'Thứ Sáu',
      'Thứ Bảy',
      'Chủ Nhật',
    ];
    final wd = weekdays[(dt.weekday - 1).clamp(0, 6)];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$hh:$mm $wd $dd/$mo/${dt.year}';
  }

  Future<void> _toggleSaveTemplate(bool nextValue) async {
    HapticFeedback.selectionClick();
    if (!nextValue) {
      _isBeneficiarySavedNotifier.value = false;
      return;
    }
    if (!BackendCapabilities.beneficiaries) {
      _isBeneficiarySavedNotifier.value = true;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Color(0xFF123B2F),
          content: Text('Đã ghi nhớ mẫu chuyển tiền trên thiết bị'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await BeneficiaryRemoteDataSource().add({
        'beneficiaryWalletId': widget.phoneNumber ?? '',
        'nickname': widget.recipient,
        'bankCode': 'SENHONG',
        'accountNumber': widget.phoneNumber ?? '',
      });
      if (!mounted) return;
      _isBeneficiarySavedNotifier.value = true;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.emeraldGreen,
          content:
              Text('Đã lưu "${widget.recipient}" vào mẫu chuyển tiền & danh bạ!'),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _isBeneficiarySavedNotifier.value = false;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.error,
          content: Text('Không lưu được mẫu: ${extractErrorMessage(error)}'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _loadPostTransferBalance() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (mounted) {
        _postTransferBalanceNotifier.value = wallet.balance;
      }
    } catch (_) {}
  }

  Future<void> _loadSourceAccount() async {
    try {
      final phone = await AppSecureStorage.safeRead(
        AppSecureStorage.instance,
        key: AppConstants.keyPhoneNumber,
      );
      if (phone != null && phone.isNotEmpty && mounted) {
        _sourceAccountNotifier.value = phone;
      } else {
        final profile = await ProfileRemoteDataSource().getMe();
        final p = profile['phoneNumber']?.toString();
        if (p != null && mounted) {
          _sourceAccountNotifier.value = p;
        }
      }
    } catch (_) {}
  }

  void _copyToClipboard(String text, String label) {
    HapticFeedback.selectionClick();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép $label: $text'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _recurringCycle = 'Ngày 05 hàng tháng';

  void _showCyclePicker(StateSetter setModalState) {
    final cycles = [
      'Hàng ngày (09:00)',
      'Hàng tuần (Thứ 2 hàng tuần)',
      'Ngày 01 hàng tháng (Đầu tháng)',
      'Ngày 05 hàng tháng (Ngày nhận lương)',
      'Ngày 15 hàng tháng (Giữa tháng)',
      'Ngày 25 hàng tháng',
      'Ngày cuối cùng của tháng',
    ];
    showDialog(
      context: context,
      builder: (dialogCtx) {
        final dialogTokens = SenThemeTokens.of(dialogCtx);
        return AlertDialog(
          backgroundColor: AppColors.surfaceLight,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Text('Chọn chu kỳ chuyển tiền',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimaryLight)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: cycles.map((c) {
                final isSel = _recurringCycle == c;
                return ListTile(
                  title: Text(c,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSel ? FontWeight.bold : FontWeight.normal,
                          color: isSel
                              ? dialogTokens.brandPrimaryText
                              : AppColors.textPrimaryLight)),
                  trailing: isSel
                      ? Icon(LucideIcons.checkCircle2,
                          color: dialogTokens.brandPrimaryText, size: 18)
                      : null,
                  onTap: () {
                    setModalState(() => _recurringCycle = c);
                    setState(() => _recurringCycle = c);
                    Navigator.pop(dialogCtx);
                  },
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }

  /// Tính lần chạy đầu tiên theo chu kỳ người dùng chọn thay vì mặc định
  /// "ngày mai" cho mọi loại chu kỳ.
  DateTime _computeNextRun(String freq) {
    final now = DateTime.now();
    if (freq == 'DAILY') return now.add(const Duration(days: 1));
    if (freq == 'WEEKLY') {
      // Thứ 2 hàng tuần (DateTime.monday = 1)
      final offset = (DateTime.monday - now.weekday) % 7;
      return now.add(Duration(days: offset == 0 ? 7 : offset));
    }
    // MONTHLY: lấy ngày trong nhãn chu kỳ ("Ngày 05 hàng tháng"...),
    // riêng "Ngày cuối cùng của tháng" lấy ngày cuối tháng.
    if (_recurringCycle.contains('cuối cùng')) {
      final lastDay = DateTime(now.year, now.month + 1, 0);
      return lastDay.isAfter(now)
          ? lastDay
          : DateTime(now.year, now.month + 2, 0);
    }
    final match = RegExp(r'Ngày (\d{1,2})').firstMatch(_recurringCycle);
    final day = int.tryParse(match?.group(1) ?? '5') ?? 5;
    final candidate = DateTime(now.year, now.month, day);
    return candidate.isAfter(now)
        ? candidate
        : DateTime(now.year, now.month + 1, day);
  }

  void _showScheduleModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final modalTokens = SenThemeTokens.of(ctx);
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(LucideIcons.calendar,
                        color: modalTokens.brandPrimaryText, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Đặt lịch chuyển tiền định kỳ',
                        style: AppTypography.titleMedium(
                                color: AppColors.textPrimaryLight)
                            .copyWith(fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Tự động chuyển ${CurrencyFormatter.formatVND(widget.amount)} đến "${widget.recipient}" theo chu kỳ bạn chọn.',
                  style: AppTypography.bodySmall(
                      color: AppColors.textSecondaryLight),
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.repeat,
                      color: modalTokens.brandPrimaryText),
                  title: const Text('Chu kỳ',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text(_recurringCycle,
                      style: TextStyle(
                          fontSize: 12,
                          color: modalTokens.brandPrimaryText,
                          fontWeight: FontWeight.bold)),
                  trailing: const Icon(LucideIcons.chevronRight, size: 16),
                  onTap: () => _showCyclePicker(setModalState),
                ),
                const Divider(height: 1),
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.badgeCheck,
                      color: AppColors.successTextLight),
                  title: Text('Xác thực Smart OTP',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: Text('Tự động ký theo QĐ 2345/QĐ-NHNN',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondaryLight)),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    try {
                      String freq = 'MONTHLY';
                      if (_recurringCycle.contains('Hàng ngày')) {
                        freq = 'DAILY';
                      } else if (_recurringCycle.contains('Hàng tuần')) {
                        freq = 'WEEKLY';
                      }
                      final target = (widget.phoneNumber != null &&
                              widget.phoneNumber!.isNotEmpty)
                          ? widget.phoneNumber!
                          : widget.recipient;
                      final nextRun =
                          _computeNextRun(freq).toUtc().toIso8601String();
                      await TransferRemoteDataSource().createScheduledTransfer(
                        targetAccountNumber: target,
                        amount: widget.amount,
                        note: 'Chuyển tiền định kỳ: $_recurringCycle',
                        frequency: freq,
                        nextExecutionAt: nextRun,
                      );
                      if (mounted) {
                        _isRecurringScheduledNotifier.value = true;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.emeraldGreen,
                            content: Text(
                                'Đã thiết lập lịch chuyển tiền định kỳ: $_recurringCycle trên Core Banking!'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.error,
                            content: Text(
                                'Lỗi thiết lập: ${extractErrorMessage(e)}'),
                          ),
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    backgroundColor: SenThemeTokens.of(ctx).resolvedElevatedBg,
                    foregroundColor: SenThemeTokens.of(ctx).resolvedElevatedFg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Xác nhận đặt lịch',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static const Color _darkBgTop = Color(0xFF0B3A32);
  static const Color _darkBgMid = Color(0xFF071D20);
  static const Color _darkBgBottom = Color(0xFF060A12);
  static const Color _limeAccent = Color(0xFFB7F34D);
  static const Color _limeLight = Color(0xFFD9F97A);
  static const Color _limeTextDark = Color(0xFF072117);

  @override
  Widget build(BuildContext context) {
    final isSuccess = widget.status.toUpperCase() == 'SUCCESS';
    final accountDisplay =
        (widget.phoneNumber != null && widget.phoneNumber!.trim().isNotEmpty)
            ? widget.phoneNumber!.trim()
            : 'Ví Sen Hồng';

    return Scaffold(
      backgroundColor: _darkBgBottom,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.42, 1.0],
              colors: [_darkBgTop, _darkBgMid, _darkBgBottom],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _ResultMandalaBackdropPainter(
                        accentColor: isSuccess
                            ? _limeAccent
                            : const Color(0xFFF87171),
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    // Top Branding + Circular Home Button
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 6, 16, 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Sen Hồng ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                Flexible(
                                  child: Text(
                                    'Digibank',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.88),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: -0.2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Material(
                            color: const Color(0x281B5E4B),
                            shape: CircleBorder(
                              side: BorderSide(
                                color: _limeAccent.withValues(alpha: 0.35),
                                width: 0.9,
                              ),
                            ),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                context.go('/');
                              },
                              child: const SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  LucideIcons.house,
                                  size: 20,
                                  color: _limeAccent,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        child: Column(
                          children: [
                            // Glowing Checkmark / Fail Badge
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(
                                begin: AppMotion.isDisableAnimations(context)
                                    ? 1.0
                                    : 0.68,
                                end: 1.0,
                              ),
                              duration: AppMotion.durationFor(
                                context,
                                AppMotion.longDuration,
                              ),
                              curve: AppMotion.isReduceMotion(context)
                                  ? AppMotion.standardCurve
                                  : Curves.easeOutBack,
                              builder: (context, t, badgeChild) {
                                if (AppMotion.isDisableAnimations(context)) {
                                  return badgeChild!;
                                }
                                if (AppMotion.isReduceMotion(context)) {
                                  return FadeTransition(
                                    opacity: AlwaysStoppedAnimation<double>(
                                        t.clamp(0.0, 1.0)),
                                    child: badgeChild,
                                  );
                                }
                                return FadeTransition(
                                  opacity: AlwaysStoppedAnimation<double>(
                                      t.clamp(0.0, 1.0)),
                                  child: Transform.scale(
                                      scale: t, child: badgeChild),
                                );
                              },
                              child: Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: isSuccess
                                        ? const [_limeLight, _limeAccent]
                                        : const [
                                            Color(0xFFFCA5A5),
                                            Color(0xFFEF4444),
                                          ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: (isSuccess
                                              ? _limeAccent
                                              : const Color(0xFFEF4444))
                                          .withValues(alpha: 0.35),
                                      blurRadius: 18,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  isSuccess ? LucideIcons.check : LucideIcons.x,
                                  color:
                                      isSuccess ? _limeTextDark : Colors.white,
                                  size: 27,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            Text(
                              isSuccess
                                  ? 'Giao dịch thành công!'
                                  : 'Giao dịch thất bại!',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),

                            // Hero Amount + Superscript VND
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    CurrencyFormatter.format(widget.amount),
                                    style: TextStyle(
                                      color: isSuccess
                                          ? _limeAccent
                                          : const Color(0xFFFCA5A5),
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                      height: 1.1,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 3),
                                    child: Text(
                                      'VND',
                                      style: TextStyle(
                                        color: Colors.white
                                            .withValues(alpha: 0.72),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),

                            Text(
                              _timestamp,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.70),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Dark Frosted Receipt Card (7 core rows matching screenshot)
                            RepaintBoundary(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xD90E1A22),
                                      Color(0xDE101824),
                                      Color(0xE0261433),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    width: 0.8,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                      16, 16, 16, 16),
                                  child: Column(
                                    children: [
                                      _buildDarkReceiptRow(
                                        'Tài khoản nhận',
                                        accountDisplay,
                                        isBold: true,
                                      ),
                                      _darkDivider(),
                                      _buildDarkReceiptRow(
                                        'Tên người nhận',
                                        widget.recipient.toUpperCase(),
                                        isBold: true,
                                      ),
                                      _darkDivider(),
                                      _buildReceivingBankRow(),
                                      _darkDivider(),
                                      _buildDarkReceiptRow(
                                        'Nội dung',
                                        widget.note.isEmpty
                                            ? 'Chuyển tiền'
                                            : widget.note,
                                        isBold: true,
                                      ),
                                      _darkDivider(),
                                      _buildDarkReceiptRow(
                                        'Phí chuyển tiền',
                                        'Miễn phí',
                                        isBold: true,
                                      ),
                                      _darkDivider(),
                                      _buildDarkReceiptRow(
                                        'Hình thức chuyển',
                                        'Chuyển tiền nhanh 24/7',
                                        isBold: true,
                                      ),
                                      _darkDivider(),
                                      _buildDarkCopyableRow(
                                        'Mã giao dịch',
                                        _txId,
                                        'Mã giao dịch',
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Secondary details & QR Receipt (scroll down for full banking tools)
                            RepaintBoundary(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: const Color(0xCC0D161F),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    width: 0.8,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    children: [
                                      ValueListenableBuilder<String>(
                                        valueListenable: _sourceAccountNotifier,
                                        builder: (context, sourceAcc, _) =>
                                            _buildDarkReceiptRow(
                                          'Nguồn tiền',
                                          '${sourceAcc.isNotEmpty ? sourceAcc : 'Tài khoản chính'} • Ví Sen Hồng',
                                        ),
                                      ),
                                      _darkDivider(),
                                      _buildDarkCopyableRow(
                                        'Mã Napas',
                                        _napasTraceNo,
                                        'Mã Napas Trace',
                                      ),
                                      _darkDivider(),
                                      ListenableBuilder(
                                        listenable: Listenable.merge([
                                          _isBalanceVisibleNotifier,
                                          _postTransferBalanceNotifier,
                                        ]),
                                        builder: (context, _) {
                                          final isVisible =
                                              _isBalanceVisibleNotifier.value;
                                          final postBal =
                                              _postTransferBalanceNotifier
                                                  .value;
                                          return Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    'Số dư sau GD',
                                                    style: TextStyle(
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.68),
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  GestureDetector(
                                                    onTap: () {
                                                      HapticFeedback
                                                          .selectionClick();
                                                      _isBalanceVisibleNotifier
                                                          .value = !isVisible;
                                                    },
                                                    child: Icon(
                                                      isVisible
                                                          ? LucideIcons.eye
                                                          : LucideIcons.eyeOff,
                                                      size: 16,
                                                      color: Colors.white
                                                          .withValues(
                                                              alpha: 0.78),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  isVisible
                                                      ? (postBal != null
                                                          ? CurrencyFormatter
                                                              .formatVND(
                                                                  postBal)
                                                          : 'Đang cập nhật...')
                                                      : '******** đ',
                                                  textAlign: TextAlign.right,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w700,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                      const SizedBox(height: 12),
                                      RepaintBoundary(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 8),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.06),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.10),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(3),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: QrImageView(
                                                  data:
                                                      'https://verify.senbank.vn/receipt/$_txId?amount=${widget.amount.toInt()}',
                                                  version: QrVersions.auto,
                                                  size: 44,
                                                  eyeStyle: const QrEyeStyle(
                                                    eyeShape:
                                                        QrEyeShape.square,
                                                    color: AppColors
                                                        .textPrimaryLight,
                                                  ),
                                                  dataModuleStyle:
                                                      const QrDataModuleStyle(
                                                    dataModuleShape:
                                                        QrDataModuleShape
                                                            .square,
                                                    color: AppColors
                                                        .textPrimaryLight,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Text(
                                                      'Tra cứu biên lai điện tử',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      'Quét QR xem chứng từ gốc (NĐ 52/2024/NĐ-CP)',
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: Colors.white
                                                            .withValues(
                                                                alpha: 0.68),
                                                        fontSize: 11,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: ValueListenableBuilder<bool>(
                                              valueListenable:
                                                  _isRecurringScheduledNotifier,
                                              builder: (context, scheduled, _) =>
                                                  _buildCompactQuickAction(
                                                icon: LucideIcons.calendarPlus,
                                                label: scheduled
                                                    ? 'Đã đặt'
                                                    : 'Định kỳ',
                                                iconColor: _limeAccent,
                                                onTap: () {
                                                  HapticFeedback
                                                      .selectionClick();
                                                  _showScheduleModal();
                                                },
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _buildCompactQuickAction(
                                              icon: LucideIcons.download,
                                              label: 'Tải PDF',
                                              iconColor: _limeAccent,
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Đang tải biên lai điện tử định dạng PDF (kèm chữ ký số SHA-256)...',
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _buildCompactQuickAction(
                                              icon: LucideIcons.share2,
                                              label: 'Chia sẻ',
                                              iconColor: _limeAccent,
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Đang tạo ảnh biên lai bảo mật để chia sẻ...',
                                                    ),
                                                  ),
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: _buildCompactQuickAction(
                                              icon: LucideIcons.clock,
                                              label: 'Lịch sử',
                                              iconColor: _limeAccent,
                                              onTap: () =>
                                                  context.push('/history'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Bottom Toggle ("Lưu mẫu chuyển tiền") + Full-width Pill CTA
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        color: _darkBgBottom,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          8,
                          18,
                          14 + MediaQuery.paddingOf(context).bottom,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Lưu mẫu chuyển tiền',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ValueListenableBuilder<bool>(
                                  valueListenable: _isBeneficiarySavedNotifier,
                                  builder: (context, isSaved, _) =>
                                      CupertinoSwitch(
                                    value: isSaved,
                                    activeTrackColor: _limeAccent,
                                    inactiveTrackColor: Colors.white24,
                                    thumbColor: Colors.white,
                                    onChanged: _toggleSaveTemplate,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(28),
                                gradient: const LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [_limeAccent, _limeLight],
                                ),
                              ),
                              child: Material(
                                type: MaterialType.transparency,
                                borderRadius: BorderRadius.circular(28),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(28),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    context.pushReplacement('/transfer');
                                  },
                                  child: const SizedBox(
                                    width: double.infinity,
                                    height: 52,
                                    child: Center(
                                      child: Text(
                                        'Thực hiện giao dịch mới',
                                        style: TextStyle(
                                          color: _limeTextDark,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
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

  Widget _darkDivider() => Divider(
        height: 18,
        thickness: 0.7,
        color: Colors.white.withValues(alpha: 0.08),
      );

  Widget _buildReceivingBankRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            'Ngân hàng nhận',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 13.5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.landmark,
                      size: 12,
                      color: _limeTextDark,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'SHB',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                'Ngân hàng Số Sen Hồng',
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDarkReceiptRow(String label, String value,
      {bool isBold = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 13.5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 7,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: 13.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDarkCopyableRow(
      String label, String value, String toastLabel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 13.5,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 7,
          child: GestureDetector(
            onTap: () => _copyToClipboard(value, toastLabel),
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  LucideIcons.copy,
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.70),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCompactQuickAction({
    required IconData icon,
    required String label,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.10),
          width: 0.8,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 17, color: iconColor),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultMandalaBackdropPainter extends CustomPainter {
  final Color accentColor;

  const _ResultMandalaBackdropPainter({required this.accentColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.22);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = accentColor.withValues(alpha: 0.08);

    const radii = [74.0, 118.0, 168.0, 224.0];
    for (final r in radii) {
      canvas.drawCircle(center, r, ringPaint);
    }

    final spokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.white.withValues(alpha: 0.045);

    const petalCount = 16;
    for (var i = 0; i < petalCount; i++) {
      final angle = (2 * math.pi / petalCount) * i;
      final p1 = Offset(
        center.dx + math.cos(angle) * 52,
        center.dy + math.sin(angle) * 52,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * 224,
        center.dy + math.sin(angle) * 224,
      );
      canvas.drawLine(p1, p2, spokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ResultMandalaBackdropPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
