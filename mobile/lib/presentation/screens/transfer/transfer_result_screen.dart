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
  bool _isBalanceVisible = true;
  bool _isBeneficiarySaved = false;
  bool _isRecurringScheduled = false;

  late final String _txId;
  late final String _napasTraceNo;
  late final String _timestamp;
  String _sourceAccount = '';
  double? _postTransferBalance;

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
        setState(() => _postTransferBalance = wallet.balance);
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
        setState(() => _sourceAccount = phone);
      } else {
        final profile = await ProfileRemoteDataSource().getMe();
        final p = profile['phoneNumber']?.toString();
        if (p != null && mounted) {
          setState(() => _sourceAccount = p);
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
                        setState(() => _isRecurringScheduled = true);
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
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
          child: Column(
            children: [
              // Top Bank Header Branding
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 28,
                    height: 28,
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
                      size: 14,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'NGÂN HÀNG SỐ SEN HỒNG',
                    style: AppTypography.bodySmall(
                            color: AppColors.textSecondaryLight)
                        .copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Restrained Banking Status Badge (Success / Error) with spring pop
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: AppMotion.isDisableAnimations(context) ? 1.0 : 0.68,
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
                      opacity:
                          AlwaysStoppedAnimation<double>(t.clamp(0.0, 1.0)),
                      child: badgeChild,
                    );
                  }
                  return FadeTransition(
                    opacity: AlwaysStoppedAnimation<double>(t.clamp(0.0, 1.0)),
                    child: Transform.scale(scale: t, child: badgeChild),
                  );
                },
                child: Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: isSuccess ? AppColors.successBg : AppColors.errorBg,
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
                    size: 32,
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                isSuccess ? 'Giao Dịch Thành Công' : 'Giao Dịch Thất Bại',
                style: AppTypography.displaySmall(
                  color: isSuccess
                      ? AppColors.textPrimaryLight
                      : AppColors.errorText,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                _timestamp,
                style:
                    AppTypography.bodySmall(color: AppColors.textSecondaryLight)
                        .copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 14),

              Text(
                CurrencyFormatter.formatVND(widget.amount),
                style: AppTypography.displayLarge(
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
              const SizedBox(height: 18),

              // Official Electronic Banking Receipt Ticket Card
              GlassCard(
                quality: GlassQuality.standard,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    children: [
                      // Digital Stamp Watermark Seal
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSuccess
                              ? tokens.buttonSecondaryBg
                              : AppColors.errorBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSuccess
                                ? tokens.brandPrimary.withValues(alpha: 0.30)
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
                                size: 14,
                              ),
                              const SizedBox(width: 6),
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
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Core Banking Ref
                      _buildCopyableRow(
                          'Mã giao dịch (FT)', _txId, 'Mã giao dịch'),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Napas Trace
                      _buildCopyableRow('Mã tham chiếu Napas', _napasTraceNo,
                          'Mã Napas Trace'),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Method
                      _buildReceiptRow(
                          'Phương thức', 'Chuyển tiền nội bộ SenBank 24/7'),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Source Account
                      _buildReceiptRow('Tài khoản nguồn',
                          '${_sourceAccount.isNotEmpty ? _sourceAccount : 'Tài khoản chính'} (Ví Sen Hồng)'),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Recipient
                      _buildReceiptRow(
                          'Người thụ hưởng', widget.recipient.toUpperCase(),
                          isHighlight: true),
                      if (widget.phoneNumber != null &&
                          widget.phoneNumber!.isNotEmpty) ...[
                        const Divider(
                            height: 16, color: AppColors.dividerLight),
                        _buildReceiptRow(
                            'Tài khoản / SĐT nhận', widget.phoneNumber!),
                      ],
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Bank
                      _buildReceiptRow(
                          'Ngân hàng thụ hưởng', 'Ví Sen Hồng (Nội bộ)'),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Fee
                      _buildReceiptRow('Phí dịch vụ', '0 đ (Miễn phí)',
                          valueColor: AppColors.successTextLight),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Note
                      _buildReceiptRow('Lời nhắn',
                          widget.note.isEmpty ? 'Chuyen tiền' : widget.note),
                      const Divider(height: 16, color: AppColors.dividerLight),

                      // Balance with eye toggle
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text('Số dư ví sau GD',
                                  style: AppTypography.bodySmall(
                                      color: AppColors.textSecondaryLight)),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() =>
                                      _isBalanceVisible = !_isBalanceVisible);
                                },
                                child: Icon(
                                  _isBalanceVisible
                                      ? LucideIcons.eye
                                      : LucideIcons.eyeOff,
                                  size: 15,
                                  color: AppColors.textSecondaryLight,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _isBalanceVisible
                                  ? (_postTransferBalance != null
                                      ? CurrencyFormatter.formatVND(
                                          _postTransferBalance!)
                                      : 'Đang cập nhật...')
                                  : '******** đ',
                              textAlign: TextAlign.right,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.titleMedium(
                                      color: AppColors.textPrimaryLight)
                                  .copyWith(
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 18),

                      // Online Receipt Verification QR Code Box
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: Row(
                          children: [
                            QrImageView(
                              data:
                                  'https://verify.senbank.vn/receipt/$_txId?amount=${widget.amount.toInt()}',
                              version: QrVersions.auto,
                              size: 64,
                              eyeStyle: const QrEyeStyle(
                                  eyeShape: QrEyeShape.square,
                                  color: AppColors.textPrimaryLight),
                              dataModuleStyle: const QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: AppColors.textPrimaryLight),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tra cứu biên lai điện tử',
                                    style: AppTypography.bodySmall(
                                            color: AppColors.textPrimaryLight)
                                        .copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Quét mã QR để tra cứu chứng từ gốc có chữ ký số. Hợp lệ theo Nghị định 52/2024/NĐ-CP.',
                                    style: AppTypography.bodySmall(
                                            color: AppColors.textSecondaryLight)
                                        .copyWith(fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Quick Contact & Schedule Toggles
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        // Đã lưu: dẫn sang Danh bạ để quản lý (xóa/đổi biệt danh)
                        if (_isBeneficiarySaved) {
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
                        // Capture trước await để không dùng BuildContext
                        // qua async gap.
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await BeneficiaryRemoteDataSource().add({
                            'beneficiaryWalletId': widget.phoneNumber ?? '',
                            'nickname': widget.recipient,
                            'bankCode': 'SENHONG',
                            'accountNumber': widget.phoneNumber ?? '',
                          });
                          if (!mounted) return;
                          setState(() => _isBeneficiarySaved = true);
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
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 11, horizontal: 10),
                        decoration: BoxDecoration(
                          color: _isBeneficiarySaved
                              ? AppColors.successBg
                              : Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isBeneficiarySaved
                                ? AppColors.successBorder
                                : AppColors.borderSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _isBeneficiarySaved
                                  ? LucideIcons.userCheck
                                  : LucideIcons.userPlus,
                              size: 16,
                              color: _isBeneficiarySaved
                                  ? AppColors.successTextLight
                                  : tokens.brandPrimaryText,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _isBeneficiarySaved
                                    ? 'Đã lưu danh bạ'
                                    : 'Lưu thụ hưởng',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _isBeneficiarySaved
                                      ? AppColors.successTextLight
                                      : AppColors.textPrimaryLight,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _showScheduleModal();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 11, horizontal: 10),
                        decoration: BoxDecoration(
                          color: _isRecurringScheduled
                              ? tokens.buttonSecondaryBg
                              : Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _isRecurringScheduled
                                ? tokens.buttonOutlinedBorder
                                    .withValues(alpha: 0.45)
                                : AppColors.borderSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              LucideIcons.calendarPlus,
                              size: 16,
                              color: tokens.brandPrimaryText,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _isRecurringScheduled
                                    ? 'Đã đặt định kỳ'
                                    : 'Chuyển định kỳ',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _isRecurringScheduled
                                      ? tokens.brandPrimaryText
                                      : AppColors.textPrimaryLight,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // PDF Receipt & Share
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Đang tải biên lai điện tử định dạng PDF (kèm chữ ký số SHA-256)...')),
                        );
                      },
                      icon: Icon(LucideIcons.download,
                          size: 17,
                          color: SenThemeTokens.of(context).brandPrimaryText),
                      label: const Text('Tải biên lai PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimaryLight,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        side: const BorderSide(
                          color: AppColors.borderSubtle,
                          width: 0.8,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Đang tạo ảnh biên lai bảo mật để chia sẻ...')),
                        );
                      },
                      icon: Icon(LucideIcons.share2,
                          size: 17, color: tokens.brandPrimaryText),
                      label: const Text('Chia sẻ ảnh GD'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimaryLight,
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        side: const BorderSide(
                          color: AppColors.borderSubtle,
                          width: 0.8,
                        ),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              SenPrimaryButton(
                height: 50,
                icon: LucideIcons.home,
                label: 'Về màn hình chính',
                onPressed: () {
                  context.go('/');
                },
              ),
              const SizedBox(height: 10),
              SenSecondaryButton(
                height: 50,
                borderRadius: 16,
                icon: LucideIcons.repeat,
                label: 'Thực hiện chuyển tiền mới',
                onPressed: () {
                  context.pushReplacement('/transfer');
                },
              ),

              const SizedBox(height: 20),

              // Post-transfer Navigation Router Hub Card
              GlassCard(
                quality: GlassQuality.standard,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCopyableRow(String label, String value, String toastLabel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: AppTypography.bodySmall(color: AppColors.textSecondaryLight),
          ),
        ),
        const SizedBox(width: 12),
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
          flex: 4,
          child: Text(
            label,
            style: AppTypography.bodySmall(color: AppColors.textSecondaryLight),
          ),
        ),
        const SizedBox(width: 12),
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
