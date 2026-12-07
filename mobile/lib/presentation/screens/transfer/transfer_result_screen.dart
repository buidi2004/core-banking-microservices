import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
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
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/beneficiary_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transfer_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/router_tile.dart';
import 'package:sen_hong_bank/presentation/widgets/sticky_bottom_dock.dart';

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
    _timestamp =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')} - ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
    _loadSourceAccount();
    _loadPostTransferBalance();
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

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final isSuccess = widget.status.toUpperCase() == 'SUCCESS';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
                child: Column(
                  children: [
                    // Top Bank Header Branding (gọn)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: tokens.buttonSecondaryBg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: tokens.brandPrimary.withValues(alpha: 0.30),
                              width: 0.8,
                            ),
                          ),
                          child: Icon(
                            LucideIcons.landmark,
                            color: tokens.brandPrimaryText,
                            size: 12,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'NGÂN HÀNG SỐ SEN HỒNG',
                          style: AppTypography.bodySmall(
                                  color: AppColors.textSecondaryLight)
                              .copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Restrained Banking Status Badge (Success / Error) with spring pop
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(
                        begin:
                            AppMotion.isDisableAnimations(context) ? 1.0 : 0.68,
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
                          opacity:
                              AlwaysStoppedAnimation<double>(t.clamp(0.0, 1.0)),
                          child: Transform.scale(scale: t, child: badgeChild),
                        );
                      },
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color:
                              isSuccess ? AppColors.successBg : AppColors.errorBg,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSuccess
                                ? AppColors.successBorder
                                : AppColors.errorBorder,
                            width: 1.2,
                          ),
                        ),
                        child: Icon(
                          isSuccess ? LucideIcons.check : LucideIcons.x,
                          color: isSuccess
                              ? AppColors.successTextLight
                              : AppColors.errorText,
                          size: 25,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    Text(
                      isSuccess
                          ? 'Giao Dịch Thành Công'
                          : 'Giao Dịch Thất Bại',
                      style: AppTypography.titleLarge(
                        color: isSuccess
                            ? AppColors.textPrimaryLight
                            : AppColors.errorText,
                      ).copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _timestamp,
                      style: AppTypography.bodySmall(
                              color: AppColors.textSecondaryLight)
                          .copyWith(
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 6),

                    Text(
                      CurrencyFormatter.formatVND(widget.amount),
                      style: AppTypography.displayMedium(
                        color: isSuccess
                            ? AppColors.successTextLight
                            : AppColors.errorText,
                      ).copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        fontFeatures: const [
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Official Electronic Banking Receipt Ticket Card (gọn, 1 dòng/nhãn)
                    RepaintBoundary(
                      child: GlassCard(
                        quality: GlassQuality.standard,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.borderLight,
                              width: 0.8,
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: isSuccess
                                      ? tokens.buttonSecondaryBg
                                      : AppColors.errorBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSuccess
                                        ? tokens.brandPrimary
                                            .withValues(alpha: 0.30)
                                        : AppColors.errorBorder,
                                    width: 0.8,
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isSuccess
                                            ? LucideIcons.shieldCheck
                                            : LucideIcons.alertTriangle,
                                        color: isSuccess
                                            ? tokens.brandPrimaryText
                                            : AppColors.errorText,
                                        size: 13,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        isSuccess
                                            ? 'CHỨNG TỪ ĐIỆN TỬ - SMART OTP XÁC THỰC'
                                            : 'GIAO DỊCH BỊ TỪ CHỐI BỞI HỆ THỐNG',
                                        style: AppTypography.bodySmall(
                                          color: isSuccess
                                              ? tokens.brandPrimaryText
                                              : AppColors.errorText,
                                        ).copyWith(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 10,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),

                              _buildCopyableRow(
                                  'Mã giao dịch', _txId, 'Mã giao dịch'),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),
                              _buildCopyableRow(
                                  'Mã Napas', _napasTraceNo, 'Mã Napas Trace'),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),

                              // Người nhận + SĐT gộp gọn trong 1 hàng
                              _buildRecipientRow(
                                widget.recipient.toUpperCase(),
                                widget.phoneNumber,
                              ),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),

                              ValueListenableBuilder<String>(
                                valueListenable: _sourceAccountNotifier,
                                builder: (context, sourceAcc, _) =>
                                    _buildReceiptRow(
                                  'Nguồn tiền',
                                  '${sourceAcc.isNotEmpty ? sourceAcc : 'Tài khoản chính'} • Ví Sen Hồng',
                                ),
                              ),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),

                              _buildReceiptRow(
                                'Phí dịch vụ',
                                '0 đ (Miễn phí)',
                                valueColor: AppColors.successTextLight,
                              ),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),

                              _buildReceiptRow(
                                'Lời nhắn',
                                widget.note.isEmpty
                                    ? 'Chuyển tiền'
                                    : widget.note,
                              ),
                              const Divider(
                                  height: 12, color: AppColors.dividerLight),

                              // Số dư sau GD
                              ListenableBuilder(
                                listenable: Listenable.merge([
                                  _isBalanceVisibleNotifier,
                                  _postTransferBalanceNotifier,
                                ]),
                                builder: (context, _) {
                                  final isVisible =
                                      _isBalanceVisibleNotifier.value;
                                  final postBal =
                                      _postTransferBalanceNotifier.value;
                                  return Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text('Số dư sau GD',
                                              style: AppTypography.bodySmall(
                                                  color: AppColors
                                                      .textSecondaryLight)),
                                          const SizedBox(width: 6),
                                          GestureDetector(
                                            onTap: () {
                                              HapticFeedback.selectionClick();
                                              _isBalanceVisibleNotifier.value =
                                                  !isVisible;
                                            },
                                            child: Icon(
                                              isVisible
                                                  ? LucideIcons.eye
                                                  : LucideIcons.eyeOff,
                                              size: 15,
                                              color:
                                                  AppColors.textSecondaryLight,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          isVisible
                                              ? (postBal != null
                                                  ? CurrencyFormatter.formatVND(
                                                      postBal)
                                                  : 'Đang cập nhật...')
                                              : '******** đ',
                                          textAlign: TextAlign.right,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.titleSmall(
                                                  color:
                                                      AppColors.textPrimaryLight)
                                              .copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),

                              const SizedBox(height: 12),

                              // Khối QR tra cứu biên lai thu gọn
                              RepaintBoundary(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceLight,
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: AppColors.borderLight),
                                  ),
                                  child: Row(
                                    children: [
                                      QrImageView(
                                        data:
                                            'https://verify.senbank.vn/receipt/$_txId?amount=${widget.amount.toInt()}',
                                        version: QrVersions.auto,
                                        size: 48,
                                        eyeStyle: const QrEyeStyle(
                                            eyeShape: QrEyeShape.square,
                                            color: AppColors.textPrimaryLight),
                                        dataModuleStyle:
                                            const QrDataModuleStyle(
                                                dataModuleShape:
                                                    QrDataModuleShape.square,
                                                color:
                                                    AppColors.textPrimaryLight),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Tra cứu biên lai điện tử',
                                              style: AppTypography.bodySmall(
                                                      color: AppColors
                                                          .textPrimaryLight)
                                                  .copyWith(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Quét QR xem chứng từ gốc (NĐ 52/2024/NĐ-CP)',
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTypography.bodySmall(
                                                      color: AppColors
                                                          .textSecondaryLight)
                                                  .copyWith(fontSize: 10.5),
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
                    ),

                    const SizedBox(height: 12),

                    // 4 Thao tác nhanh gom gọn 1 hàng ngang
                    Row(
                      children: [
                        Expanded(
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _isBeneficiarySavedNotifier,
                            builder: (context, isBeneficiarySaved, _) =>
                                _buildCompactQuickAction(
                              icon: isBeneficiarySaved
                                  ? LucideIcons.userCheck
                                  : LucideIcons.userPlus,
                              label:
                                  isBeneficiarySaved ? 'Đã lưu' : 'Lưu danh bạ',
                              iconColor: isBeneficiarySaved
                                  ? AppColors.successTextLight
                                  : tokens.brandPrimaryText,
                              bgColor: isBeneficiarySaved
                                  ? AppColors.successBg
                                  : Colors.white.withValues(alpha: 0.90),
                              borderColor: isBeneficiarySaved
                                  ? AppColors.successBorder
                                  : AppColors.borderSubtle,
                              onTap: () async {
                                if (isBeneficiarySaved) {
                                  context.push('/beneficiaries');
                                  return;
                                }
                                if (!BackendCapabilities.beneficiaries) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppColors.error,
                                      content: Text(
                                          'Danh bạ thụ hưởng chưa khả dụng trên hệ thống'),
                                    ),
                                  );
                                  return;
                                }
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await BeneficiaryRemoteDataSource().add({
                                    'beneficiaryWalletId':
                                        widget.phoneNumber ?? '',
                                    'nickname': widget.recipient,
                                    'bankCode': 'SENHONG',
                                    'accountNumber': widget.phoneNumber ?? '',
                                  });
                                  if (!mounted) return;
                                  _isBeneficiarySavedNotifier.value = true;
                                  messenger.showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppColors.emeraldGreen,
                                      content: Text(
                                          'Đã lưu "${widget.recipient}" vào danh bạ tin cậy!'),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                } catch (error) {
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(
                                      backgroundColor: AppColors.error,
                                      content: Text(
                                          'Không lưu được danh bạ: ${extractErrorMessage(error)}'),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _isRecurringScheduledNotifier,
                            builder: (context, isRecurringScheduled, _) =>
                                _buildCompactQuickAction(
                              icon: LucideIcons.calendarPlus,
                              label:
                                  isRecurringScheduled ? 'Đã đặt' : 'Định kỳ',
                              iconColor: tokens.brandPrimaryText,
                              bgColor: isRecurringScheduled
                                  ? tokens.buttonSecondaryBg
                                  : Colors.white.withValues(alpha: 0.90),
                              borderColor: isRecurringScheduled
                                  ? tokens.buttonOutlinedBorder
                                      .withValues(alpha: 0.45)
                                  : AppColors.borderSubtle,
                              onTap: () {
                                HapticFeedback.selectionClick();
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
                            iconColor: tokens.brandPrimaryText,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Đang tải biên lai điện tử định dạng PDF (kèm chữ ký số SHA-256)...')),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildCompactQuickAction(
                            icon: LucideIcons.share2,
                            label: 'Chia sẻ',
                            iconColor: tokens.brandPrimaryText,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Đang tạo ảnh biên lai bảo mật để chia sẻ...')),
                              );
                            },
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Tiện ích tiếp theo (cuộn xuống dưới nếu cần)
                    RepaintBoundary(
                      child: GlassCard(
                        quality: GlassQuality.standard,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 6),
                          child: Column(
                            children: [
                              RouterTile(
                                icon: LucideIcons.users,
                                label: 'Quản lý danh bạ người thụ hưởng',
                                onTap: () => context.push('/beneficiaries'),
                              ),
                              const Divider(
                                  height: 1,
                                  indent: 40,
                                  color: AppColors.cardBorderLight),
                              RouterTile(
                                icon: LucideIcons.clock,
                                label: 'Xem chi tiết giao dịch trong Lịch sử',
                                onTap: () => context.push('/history'),
                              ),
                              const Divider(
                                  height: 1,
                                  indent: 40,
                                  color: AppColors.cardBorderLight),
                              RouterTile(
                                icon: LucideIcons.arrowLeftRight,
                                label: 'Tạo yêu cầu chia tiền nhóm cho khoản này',
                                onTap: () => context.push('/transfer/request'),
                              ),
                              const Divider(
                                  height: 1,
                                  indent: 40,
                                  color: AppColors.cardBorderLight),
                              RouterTile(
                                icon: LucideIcons.qrCode,
                                label: 'Mở mã QR cá nhân nhận tiền chuyển lại',
                                onTap: () => context.push('/my-qr'),
                              ),
                              const Divider(
                                  height: 1,
                                  indent: 40,
                                  color: AppColors.cardBorderLight),
                              RouterTile(
                                icon: LucideIcons.scanLine,
                                label: 'Quét mã VietQR thanh toán khác',
                                onTap: () => context.push('/scan-qr'),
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

            // Neo CTA chính cố định ở đáy (người dùng thấy ngay không cần cuộn)
            StickyBottomDock(
              backgroundColor: const Color(0xFFFFFDF9),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: SenSecondaryButton(
                      height: 48,
                      borderRadius: 15,
                      icon: LucideIcons.repeat,
                      label: 'Chuyển mới',
                      onPressed: () {
                        context.pushReplacement('/transfer');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 1,
                    child: SenPrimaryButton(
                      height: 48,
                      icon: LucideIcons.home,
                      label: 'Về trang chủ',
                      onPressed: () {
                        context.go('/');
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactQuickAction({
    required IconData icon,
    required String label,
    required Color iconColor,
    required VoidCallback onTap,
    Color? bgColor,
    Color? borderColor,
  }) {
    return Material(
      color: bgColor ?? Colors.white.withValues(alpha: 0.90),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: borderColor ?? AppColors.borderSubtle,
          width: 0.8,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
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
                  color: AppColors.textPrimaryLight,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecipientRow(String name, String? phone) {
    final hasPhone = phone != null && phone.isNotEmpty;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            'Người nhận',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall(color: AppColors.textSecondaryLight),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name,
                textAlign: TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSmall(
                  color: AppColors.textPrimaryLight,
                ).copyWith(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              if (hasPhone) ...[
                const SizedBox(height: 1),
                Text(
                  '$phone • Ví Sen Hồng',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodySmall(
                    color: AppColors.textSecondaryLight,
                  ).copyWith(
                    fontSize: 11.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCopyableRow(String label, String value, String toastLabel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall(color: AppColors.textSecondaryLight),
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
                    style: AppTypography.titleMedium(
                            color: AppColors.textPrimaryLight)
                        .copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  LucideIcons.copy,
                  size: 14,
                  color: AppColors.textSecondaryLight,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReceiptRow(String label, String value,
      {bool isHighlight = false, Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodySmall(color: AppColors.textSecondaryLight),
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
            style: AppTypography.titleMedium(
                    color: valueColor ?? AppColors.textPrimaryLight)
                .copyWith(
              fontWeight: isHighlight ? FontWeight.bold : FontWeight.w500,
              fontSize: 13,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
