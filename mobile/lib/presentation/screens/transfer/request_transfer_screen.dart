import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/money_request_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/router_tile.dart';
import '../../widgets/glass_back_button.dart';

class RequestTransferScreen extends StatefulWidget {
  const RequestTransferScreen({super.key});

  @override
  State<RequestTransferScreen> createState() => _RequestTransferScreenState();
}

class _RequestTransferScreenState extends State<RequestTransferScreen> {
  final TextEditingController _targetCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  bool _isGroupSplit = false;
  int _splitMemberCount = 3;
  bool _isSubmitting = false;

  final List<int> _quickAmounts = [
    50000,
    100000,
    200000,
    500000,
    1000000,
    2000000
  ];

  double _eachPersonAmount(String amountText) {
    final total = double.tryParse(amountText) ?? 0;
    return _isGroupSplit && _splitMemberCount > 0
        ? (total / _splitMemberCount)
        : total;
  }

  @override
  void dispose() {
    _targetCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleCreateRequest() async {
    if (_isSubmitting) return;

    final total = double.tryParse(_amountCtrl.text) ?? 0;
    if (total < 10000) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Số tiền yêu cầu tối thiểu là 10.000đ'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (total > 50000000) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Số tiền yêu cầu tối đa cho mỗi giao dịch là 50.000.000đ'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final target = _targetCtrl.text.trim();
    if (target.isEmpty) {
      HapticFeedback.vibrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập số điện thoại hoặc người nhận'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    BuildContext? loadingDialogCtx;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        loadingDialogCtx = ctx;
        return PopScope(
          canPop: false,
          child: Center(
            child: CircularProgressIndicator(
              color: SenThemeTokens.of(ctx).accentGlow,
            ),
          ),
        );
      },
    );

    try {
      final perPerson = _eachPersonAmount(_amountCtrl.text);
      await MoneyRequestRemoteDataSource().create(
        payerUserId: target,
        amount: _isGroupSplit ? perPerson : total,
        message: _noteCtrl.text.isNotEmpty
            ? _noteCtrl.text
            : (_isGroupSplit ? 'Chia tiền nhóm' : 'Yêu cầu chuyển tiền'),
      );
      if (loadingDialogCtx != null && loadingDialogCtx!.mounted) {
        Navigator.of(loadingDialogCtx!).pop();
      }
    } catch (error) {
      // Lỗi thật: đóng loading, báo lỗi và DỪNG — không được rơi xuống
      // khối "Đã tạo yêu cầu!" phía dưới.
      if (loadingDialogCtx != null && loadingDialogCtx!.mounted) {
        Navigator.of(loadingDialogCtx!).pop();
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Không tạo được yêu cầu: ${extractErrorMessage(error)}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }

    if (!mounted) return;
    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(
        text: 'https://senbank.vn/pay-request?target=$target&amount=$total'));

    showDialog(
      context: context,
      builder: (ctx) {
        final dialogTokens = SenThemeTokens.of(ctx);
        return AlertDialog(
          backgroundColor: AppColors.surfaceLight,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(CupertinoIcons.checkmark_seal_fill,
                  color: AppColors.successTextLight),
              SizedBox(width: 8),
              Expanded(
                child: Text('Đã tạo yêu cầu!',
                    style: TextStyle(
                        color: AppColors.textPrimaryLight,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isGroupSplit
                    ? 'Yêu cầu chia tiền nhóm ($_splitMemberCount người, mỗi người ${CurrencyFormatter.formatVND(_eachPersonAmount(_amountCtrl.text))}) đã được khởi tạo.'
                    : 'Yêu cầu chuyển ${CurrencyFormatter.formatVND(total)} đã gửi tới $target.',
                style: const TextStyle(
                    color: AppColors.textSecondaryLight, height: 1.4),
              ),
              const SizedBox(height: 16),
              Center(
                child: Icon(CupertinoIcons.qrcode,
                    color: dialogTokens.brandPrimaryText, size: 80),
              ),
              const SizedBox(height: 8),
              const Center(
                child: Text('Đã sao chép link thanh toán vào bộ nhớ đệm',
                    style: TextStyle(
                        fontSize: 12, color: AppColors.textMutedLight)),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/transfer');
                }
              },
              child: Text('Đóng',
                  style: TextStyle(
                      color: dialogTokens.brandPrimaryText,
                      fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Yêu Cầu Chuyển Tiền / Chia Tiền'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
        actions: [
          IconButton(
            tooltip: 'Mã QR của tôi',
            icon:
                Icon(CupertinoIcons.qrcode, color: tokens.brandPrimaryText),
            onPressed: () => context.push('/my-qr'),
          ),
          IconButton(
            tooltip: 'Chuyển tiền',
            icon: Icon(CupertinoIcons.paperplane_fill,
                color: tokens.brandPrimaryText),
            onPressed: () => context.push('/transfer'),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Segmented Choice: Cá nhân / Chia nhóm (vỏ kính HIG + tương phản đạt WCAG AA)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.borderLight,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    _buildModeSegment(
                      label: 'Nhắc nợ cá nhân',
                      isSelected: !_isGroupSplit,
                      tokens: tokens,
                      onTap: () {
                        if (_isGroupSplit) {
                          HapticFeedback.selectionClick();
                          setState(() => _isGroupSplit = false);
                        }
                      },
                    ),
                    const SizedBox(width: 4),
                    _buildModeSegment(
                      label: 'Chia tiền nhóm',
                      isSelected: _isGroupSplit,
                      tokens: tokens,
                      onTap: () {
                        if (!_isGroupSplit) {
                          HapticFeedback.selectionClick();
                          setState(() => _isGroupSplit = true);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              if (!_isGroupSplit) ...[
                Text('Người trả tiền (SĐT hoặc Tên)',
                    style: AppTypography.titleMedium(
                        color: AppColors.textPrimaryLight)),
                const SizedBox(height: 8),
                TextField(
                  controller: _targetCtrl,
                  style: const TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    prefixIcon: Icon(CupertinoIcons.person_fill,
                        color: tokens.brandPrimaryText),
                    hintText: 'Nhập số điện thoại người cần nhắc nợ',
                    hintStyle: const TextStyle(color: AppColors.textMutedLight),
                    filled: true,
                    fillColor: AppColors.surfaceLight,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide:
                            const BorderSide(color: AppColors.borderLight)),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide:
                            const BorderSide(color: AppColors.borderLight)),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide(
                            color: tokens.brandPrimary, width: 1.5)),
                  ),
                ),
                const SizedBox(height: 18),
              ] else ...[
                Text('Số người cùng chia (bao gồm cả bạn)',
                    style: AppTypography.titleMedium(
                        color: AppColors.textPrimaryLight)),
                const SizedBox(height: 8),
                GlassCard(
                  quality: GlassQuality.standard,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('$_splitMemberCount người',
                            style: AppTypography.titleMedium(
                                    color: tokens.brandPrimaryText)
                                .copyWith(fontWeight: FontWeight.bold)),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(CupertinoIcons.minus_circle_fill,
                                  color: AppColors.textSecondaryLight),
                              onPressed: _splitMemberCount > 2
                                  ? () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _splitMemberCount--);
                                    }
                                  : null,
                            ),
                            IconButton(
                              icon: Icon(CupertinoIcons.plus_circle_fill,
                                  color: tokens.brandPrimaryText),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                setState(() => _splitMemberCount++);
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              Text('Tổng số tiền cần nhận',
                  style: AppTypography.titleMedium(
                      color: AppColors.textPrimaryLight)),
              const SizedBox(height: 8),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                style: AppTypography.displaySmall(color: tokens.brandPrimaryText)
                    .copyWith(fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  suffixText: 'đ',
                  suffixStyle: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontSize: 24,
                      fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                          color: tokens.brandPrimary, width: 1.5)),
                ),
              ),

              // Dynamic Vietnamese Words for Amount & Limits
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _amountCtrl,
                builder: (context, value, _) {
                  final amt = double.tryParse(value.text) ?? 0;
                  final words = CurrencyFormatter.toVietnameseWords(amt);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (words.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'Bằng chữ: $words đồng',
                            style: AppTypography.bodySmall(
                                    color: tokens.brandPrimaryText)
                                .copyWith(
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            Icon(
                              amt < 10000 || amt > 50000000
                                  ? CupertinoIcons.exclamationmark_circle_fill
                                  : CupertinoIcons.checkmark_seal_fill,
                              size: 13,
                              color: amt < 10000 || amt > 50000000
                                  ? AppColors.warningText
                                  : AppColors.emeraldGreenLight,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Hạn mức yêu cầu: 10.000đ - 50.000.000đ / giao dịch',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: amt < 10000 || amt > 50000000
                                      ? AppColors.warningText
                                      : AppColors.textMutedLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 12),

              // Quick Amount Chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickAmounts.map((amt) {
                  return ActionChip(
                    label: Text(CurrencyFormatter.formatVND(amt)),
                    backgroundColor: AppColors.surfaceLight,
                    labelStyle: const TextStyle(
                        color: AppColors.textPrimaryLight,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                    side: const BorderSide(color: AppColors.borderLight),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _amountCtrl.text = amt.toString();
                    },
                  );
                }).toList(),
              ),

              if (_isGroupSplit) ...[
                const SizedBox(height: 14),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _amountCtrl,
                  builder: (context, value, _) {
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.emeraldGreen.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: AppColors.emeraldGreen.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Mỗi người cần trả:',
                              style: AppTypography.bodyMedium(
                                  color: AppColors.textPrimaryLight)),
                          Text(
                            CurrencyFormatter.formatVND(
                                _eachPersonAmount(value.text)),
                            style: AppTypography.titleMedium(
                                    color: AppColors.successTextLight)
                                .copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],

              const SizedBox(height: 18),
              Text('Nội dung / Lời nhắn',
                  style: AppTypography.titleMedium(
                      color: AppColors.textPrimaryLight)),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                style: const TextStyle(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  prefixIcon: Icon(CupertinoIcons.chat_bubble_text_fill,
                      color: tokens.brandPrimaryText),
                  hintText: 'Nhập lý do nhắc nợ / chia tiền',
                  hintStyle: const TextStyle(color: AppColors.textMutedLight),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide:
                          const BorderSide(color: AppColors.borderLight)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(
                          color: tokens.brandPrimary, width: 1.5)),
                ),
              ),

              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.resolvedElevatedBg,
                    foregroundColor: tokens.resolvedElevatedFg,
                  ),
                  onPressed: _isSubmitting ? null : _handleCreateRequest,
                  child: _isSubmitting
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: tokens.resolvedElevatedFg, strokeWidth: 2))
                      : Text(_isGroupSplit
                          ? 'Tạo liên kết chia tiền nhóm'
                          : 'Gửi yêu cầu chuyển tiền'),
                ),
              ),

              const SizedBox(height: 20),

              // Router Hub Card (bọc RepaintBoundary)
              RepaintBoundary(
                child: GlassCard(
                  quality: GlassQuality.standard,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    children: [
                      RouterTile(
                        icon: CupertinoIcons.paperplane_fill,
                        label: 'Chuyển tiền trực tiếp ví & liên ngân hàng',
                        onTap: () => context.push('/transfer'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      RouterTile(
                        icon: CupertinoIcons.qrcode,
                        label: 'Lấy mã VietQR cá nhân nhận tiền chuyển khoản',
                        onTap: () => context.push('/my-qr'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      RouterTile(
                        icon: CupertinoIcons.qrcode_viewfinder,
                        label: 'Quét mã QR bạn bè để nhận diện tài khoản',
                        onTap: () => context.push('/scan-qr'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      RouterTile(
                        icon: CupertinoIcons.person_2_fill,
                        label: 'Danh bạ người thụ hưởng đã lưu',
                        onTap: () => context.push('/beneficiaries'),
                      ),
                      const Divider(
                          height: 1,
                          indent: 40,
                          color: AppColors.cardBorderLight),
                      RouterTile(
                        icon: CupertinoIcons.clock_fill,
                        label: 'Xem lịch sử các yêu cầu nhận & chuyển tiền',
                        onTap: () => context.push('/history'),
                      ),
                    ],
                  ),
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

  Widget _buildModeSegment({
    required String label,
    required bool isSelected,
    required SenThemeTokens tokens,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? tokens.chipSelectedBg : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: isSelected
                ? Border.all(color: tokens.chipSelectedBorder, width: 0.8)
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected
                  ? tokens.chipSelectedFg
                  : AppColors.textPrimaryLight,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
