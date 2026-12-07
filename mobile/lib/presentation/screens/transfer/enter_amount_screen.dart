import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import '../../widgets/glass_back_button.dart';

class _GreetingCardOption {
  final String title;
  final IconData icon;
  final String defaultNote;

  const _GreetingCardOption({
    required this.title,
    required this.icon,
    required this.defaultNote,
  });
}

class EnterAmountScreen extends StatefulWidget {
  final String recipient;
  final String? phoneNumber;
  final String? walletId;
  final double? initialAmount;
  final String? initialNote;

  const EnterAmountScreen({
    super.key,
    required this.recipient,
    this.phoneNumber,
    this.walletId,
    this.initialAmount,
    this.initialNote,
  });

  @override
  State<EnterAmountScreen> createState() => _EnterAmountScreenState();
}

class _WalletQuotaSnapshot {
  final double balance;
  final double dailyLimit;
  final double usedLimitToday;
  final bool isLoading;

  const _WalletQuotaSnapshot({
    this.balance = 0.0,
    this.dailyLimit = 50000000.0,
    this.usedLimitToday = 0.0,
    this.isLoading = true,
  });

  double get remainingLimit => (dailyLimit - usedLimitToday).clamp(0.0, dailyLimit);
}

class _EnterAmountScreenState extends State<EnterAmountScreen> {
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;
  final TextEditingController _aliasController = TextEditingController();

  late final ValueNotifier<double> _amountNotifier;
  final ValueNotifier<_WalletQuotaSnapshot> _walletNotifier =
      ValueNotifier<_WalletQuotaSnapshot>(const _WalletQuotaSnapshot());
  final ValueNotifier<int> _selectedCardIdxNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _saveBeneficiaryNotifier = ValueNotifier<bool>(false);

  final List<_GreetingCardOption> _greetingCards = const [
    _GreetingCardOption(
      title: 'Mặc định',
      icon: LucideIcons.banknote,
      defaultNote: 'Chuyen tien',
    ),
    _GreetingCardOption(
      title: 'Sinh Nhật',
      icon: LucideIcons.gift,
      defaultNote: 'Chuc mung sinh nhat! Tuoi moi van su nhu y',
    ),
    _GreetingCardOption(
      title: 'Cảm Ơn',
      icon: LucideIcons.heart,
      defaultNote: 'Cam on ban rat nhieu vi da giup do',
    ),
    _GreetingCardOption(
      title: 'Cafe / Ăn Trưa',
      icon: LucideIcons.coffee,
      defaultNote: 'Gui tien cafe an trua hom nay nhe',
    ),
    _GreetingCardOption(
      title: 'Khai Trương',
      icon: LucideIcons.store,
      defaultNote: 'Chuc mung khai truong hong phat tai loc',
    ),
    _GreetingCardOption(
      title: 'Tiền Nhà / Trọ',
      icon: LucideIcons.home,
      defaultNote: 'Gui tien thue nha thang nay',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: (widget.initialAmount != null && widget.initialAmount! > 0)
          ? widget.initialAmount!.toStringAsFixed(0)
          : '',
    );
    _noteController = TextEditingController(
      text: widget.initialNote ?? 'Chuyen tien',
    );
    _amountNotifier =
        ValueNotifier<double>(_parseAmount(_amountController.text));
    _amountController.addListener(_syncAmountFromController);
    _loadBalance();
  }

  void _syncAmountFromController() {
    final parsed = _parseAmount(_amountController.text);
    if (_amountNotifier.value != parsed) {
      _amountNotifier.value = parsed;
    }
  }

  Future<void> _loadBalance() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (mounted) {
        // Số dư khả dụng gồm hạn mức thấu chi (tính năng 4.1): balance + overdraftLimit
        _walletNotifier.value = _WalletQuotaSnapshot(
          balance: wallet.availableBalance,
          dailyLimit: wallet.dailyLimit > 0 ? wallet.dailyLimit : 50000000.0,
          usedLimitToday: wallet.dailySpent,
          isLoading: false,
        );
      }
    } catch (_) {
      if (mounted) {
        final cur = _walletNotifier.value;
        _walletNotifier.value = _WalletQuotaSnapshot(
          balance: cur.balance,
          dailyLimit: cur.dailyLimit,
          usedLimitToday: cur.usedLimitToday,
          isLoading: false,
        );
      }
    }
  }

  @override
  void dispose() {
    _amountController.removeListener(_syncAmountFromController);
    _amountController.dispose();
    _noteController.dispose();
    _aliasController.dispose();
    _amountNotifier.dispose();
    _walletNotifier.dispose();
    _selectedCardIdxNotifier.dispose();
    _saveBeneficiaryNotifier.dispose();
    super.dispose();
  }

  double _parseAmount(String text) {
    final clean = text.replaceAll(RegExp(r'[^0-9]'), '');
    return double.tryParse(clean) ?? 0.0;
  }

  void _addAmount(double add) {
    HapticFeedback.selectionClick();
    final current = _parseAmount(_amountController.text);
    final total = current + add;
    _amountController.text = total.toStringAsFixed(0);
  }

  void _selectCard(int idx) {
    HapticFeedback.selectionClick();
    _selectedCardIdxNotifier.value = idx;
    _noteController.text = _greetingCards[idx].defaultNote;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Nhập Số Tiền Chuyển'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.opaque,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(20, 10, 20, 32 + bottomInset),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Recipient Badge Card (tĩnh, bọc RepaintBoundary)
                RepaintBoundary(child: _buildRecipientCard()),
                const SizedBox(height: 18),

                // 2. Amount Input Card (TextField tĩnh, chi tiết bên dưới nghe ValueNotifier)
                RepaintBoundary(child: _buildAmountInputCard()),
                ListenableBuilder(
                  listenable:
                      Listenable.merge([_amountNotifier, _walletNotifier]),
                  builder: (context, _) {
                    final amountVal = _amountNotifier.value;
                    final w = _walletNotifier.value;
                    final remainingLimit = w.remainingLimit;
                    final isExceededBalance = !w.isLoading && amountVal > w.balance;
                    final isExceededLimit = amountVal > remainingLimit;
                    if (isExceededBalance) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: InlineWarningBanner(
                          title: 'Số dư khả dụng không đủ',
                          message:
                              'Số tiền chuyển (${CurrencyFormatter.formatVND(amountVal)}) vượt quá số dư ví hiện có (${CurrencyFormatter.formatVND(w.balance)}).',
                          type: AlertType.error,
                          actionLabel: 'Nạp tiền',
                          onAction: () => context.push('/deposit'),
                        ),
                      );
                    }
                    if (isExceededLimit) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: InlineWarningBanner(
                          title: 'Vượt hạn mức trong ngày',
                          message:
                              'Hạn mức giao dịch còn lại hôm nay là ${CurrencyFormatter.formatVND(remainingLimit)}. Vui lòng điều chỉnh số tiền.',
                          type: AlertType.warning,
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
                const SizedBox(height: 16),

                // 3. Quick Amount Chips
                _buildQuickAmountChips(),
                const SizedBox(height: 22),

                // 4. Greeting Card Theme Selector
                RepaintBoundary(child: _buildGreetingCardsSection()),
                const SizedBox(height: 22),

                // 5. Daily Limit Progress Card
                RepaintBoundary(
                  child: ValueListenableBuilder<_WalletQuotaSnapshot>(
                    valueListenable: _walletNotifier,
                    builder: (context, w, _) => _buildDailyLimitCard(w),
                  ),
                ),
                const SizedBox(height: 22),

                // 6. Note & Save Beneficiary Section
                _buildNoteAndBeneficiarySection(),
                const SizedBox(height: 22),

                // 7. Primary Submit CTA
                ListenableBuilder(
                  listenable:
                      Listenable.merge([_amountNotifier, _walletNotifier]),
                  builder: (context, _) => _buildSubmitButton(
                    _amountNotifier.value,
                    _walletNotifier.value,
                  ),
                ),
                const SizedBox(height: 18),

                // Guarantee & Security Notice
                _buildSecurityGuaranteeNotice(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecipientCard() {
    final tokens = SenThemeTokens.of(context);
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: tokens.buttonSecondaryBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: tokens.brandPrimary.withValues(alpha: 0.30),
                  width: 1,
                ),
              ),
              child: Icon(
                LucideIcons.userCheck,
                color: tokens.brandPrimaryText,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.recipient.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.phoneNumber != null && widget.phoneNumber!.isNotEmpty
                        ? 'SĐT: ${widget.phoneNumber} • Ví Sen Hồng'
                        : 'Ví Sen Hồng • Đã xác thực CCCD eKYC',
                    style: const TextStyle(
                      color: AppColors.textSecondaryLight,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.successBorder,
                  width: 0.8,
                ),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.badgeCheck,
                    color: AppColors.successTextLight,
                    size: 12,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'ĐÃ XÁC THỰC',
                    style: TextStyle(
                      color: AppColors.successTextLight,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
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

  Widget _buildAmountInputCard() {
    final tokens = SenThemeTokens.of(context);
    final amountTextField = IntrinsicWidth(
      child: TextField(
        controller: _amountController,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
        ],
        autofocus: true,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w900,
          color: AppColors.textPrimaryLight,
          fontFeatures: [
            FontFeature.tabularFigures(),
          ],
        ),
        decoration: const InputDecoration(
          hintText: '0',
          hintStyle: TextStyle(color: AppColors.textMutedLight),
          suffixText: ' đ',
          suffixStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondaryLight,
          ),
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
      ),
    );

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        child: Center(
          child: Column(
            children: [
              const Text(
                'Số tiền giao dịch',
                style: TextStyle(
                    color: AppColors.textSecondaryLight, fontSize: 13),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RepaintBoundary(child: amountTextField),
                    ValueListenableBuilder<double>(
                      valueListenable: _amountNotifier,
                      builder: (context, amountVal, _) {
                        if (amountVal <= 0) return const SizedBox.shrink();
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _amountController.clear();
                          },
                          child: Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.06),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              LucideIcons.x,
                              size: 13,
                              color: AppColors.textSecondaryLight,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              ListenableBuilder(
                listenable: Listenable.merge([_amountNotifier, _walletNotifier]),
                builder: (context, _) {
                  final amountVal = _amountNotifier.value;
                  final w = _walletNotifier.value;
                  return Column(
                    children: [
                      if (amountVal > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          CurrencyFormatter.formatVND(amountVal),
                          style: TextStyle(
                            color: tokens.brandPrimaryText,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'Bằng chữ: ${CurrencyFormatter.toVietnameseWords(amountVal)} đồng',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontStyle: FontStyle.italic,
                              color: AppColors.textSecondaryLight,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                      if (amountVal >= 10000000) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: tokens.buttonSecondaryBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: tokens.brandPrimary.withValues(alpha: 0.30),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.shieldCheck,
                                color: tokens.brandPrimaryText,
                                size: 16,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Theo QĐ 2345/QĐ-NHNN: Giao dịch từ 10.000.000 đ yêu cầu xác thực khuôn mặt sinh trắc học FaceID.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textPrimaryLight,
                                    fontWeight: FontWeight.w600,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            w.isLoading
                                ? 'Đang tải số dư...'
                                : 'Số dư khả dụng: ${CurrencyFormatter.formatVND(w.balance)}',
                            style: const TextStyle(
                              color: AppColors.textSecondaryLight,
                              fontSize: 12,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          if (amountVal > w.balance && !w.isLoading) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () => context.push('/deposit'),
                              child: Text(
                                'Nạp thêm',
                                style: TextStyle(
                                  color: tokens.brandPrimaryText,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (amountVal > w.balance && !w.isLoading) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.errorBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.errorBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                LucideIcons.alertTriangle,
                                color: AppColors.errorText,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Số tiền vượt quá số dư (${CurrencyFormatter.formatVND(w.balance)})',
                                  style: const TextStyle(
                                    color: AppColors.errorText,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAmountChips() {
    return ValueListenableBuilder<_WalletQuotaSnapshot>(
      valueListenable: _walletNotifier,
      builder: (context, w, _) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _buildQuickChip('+50.000', () => _addAmount(50000)),
          _buildQuickChip('+100.000', () => _addAmount(100000)),
          _buildQuickChip('+500.000', () => _addAmount(500000)),
          _buildQuickChip('+1.000.000', () => _addAmount(1000000)),
          _buildQuickChip('+2.000.000', () => _addAmount(2000000)),
          if (w.balance > 0)
            _buildQuickChip(
              'Tất cả số dư',
              () {
                HapticFeedback.selectionClick();
                _amountController.text = w.balance.toStringAsFixed(0);
              },
              isPrimaryAction: true,
            ),
        ],
      ),
    );
  }

  Widget _buildGreetingCardsSection() {
    final tokens = SenThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              LucideIcons.mail,
              color: tokens.brandPrimaryText,
              size: 16,
            ),
            const SizedBox(width: 6),
            const Expanded(
              child: Text(
                'Thiệp Chúc Mừng Điện Tử (E-Cards)',
                style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Chọn mẫu thiệp để người nhận bất ngờ khi mở biên lai chuyển khoản',
          style: TextStyle(color: AppColors.textSecondaryLight, fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<int>(
          valueListenable: _selectedCardIdxNotifier,
          builder: (context, selectedCardIdx, _) => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: List.generate(_greetingCards.length, (idx) {
                  final card = _greetingCards[idx];
                  final isSelected = selectedCardIdx == idx;
                  return GestureDetector(
                    onTap: () => _selectCard(idx),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: 104,
                      margin: EdgeInsets.only(
                          right: idx == _greetingCards.length - 1 ? 0 : 10),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? tokens.buttonSecondaryBg
                            : Colors.white.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? tokens.brandPrimaryDark
                              : Colors.black.withValues(alpha: 0.08),
                          width: isSelected ? 1.4 : 0.8,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? tokens.brandPrimaryText
                                      .withValues(alpha: 0.10)
                                  : AppColors.surfaceLight,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? tokens.brandPrimary
                                        .withValues(alpha: 0.35)
                                    : Colors.black.withValues(alpha: 0.06),
                                width: 0.6,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              card.icon,
                              color: isSelected
                                  ? tokens.brandPrimaryText
                                  : AppColors.textSecondaryLight,
                              size: 17,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            card.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isSelected
                                  ? tokens.brandPrimaryText
                                  : AppColors.textPrimaryLight,
                              fontSize: 11.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDailyLimitCard(_WalletQuotaSnapshot w) {
    final tokens = SenThemeTokens.of(context);
    final progress = (w.usedLimitToday / w.dailyLimit).clamp(0.0, 1.0);
    final barColor =
        progress >= 0.9 ? AppColors.warning : tokens.brandPrimary;
    final remainingLimit = w.remainingLimit;

    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.gauge,
                        color: tokens.brandPrimaryText,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Hạn mức chuyển khoản hôm nay',
                          style: TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(progress * 100).toInt()}%',
                  style: TextStyle(
                    color: tokens.brandPrimaryText,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: AppColors.borderLight,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
                minHeight: 5,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Đã dùng: ${CurrencyFormatter.formatVND(w.usedLimitToday)}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondaryLight,
                      fontSize: 12,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Còn lại: ${CurrencyFormatter.formatVND(remainingLimit)}',
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoteAndBeneficiarySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Note Input
        TextField(
          controller: _noteController,
          style: const TextStyle(
              color: AppColors.textPrimaryLight, fontSize: 13.5),
          decoration: InputDecoration(
            labelText: 'Lời nhắn / Nội dung chuyển tiền',
            labelStyle: const TextStyle(color: AppColors.textSecondaryLight),
            prefixIcon: const Icon(
              LucideIcons.fileText,
              color: AppColors.textSecondaryLight,
              size: 18,
            ),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.72),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: Colors.black.withValues(alpha: 0.12)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide:
                  BorderSide(color: Colors.black.withValues(alpha: 0.12)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: SenThemeTokens.of(context).brandPrimaryDark,
                  width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Save Beneficiary Switch (cô lập rebuild khi bật/tắt công tắc)
        RepaintBoundary(
          child: GlassCard(
            quality: GlassQuality.standard,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: ValueListenableBuilder<bool>(
                valueListenable: _saveBeneficiaryNotifier,
                builder: (context, saveBeneficiary, _) => Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.bookmark,
                                color:
                                    SenThemeTokens.of(context).brandPrimaryText,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Lưu vào Danh bạ Thụ hưởng',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AppColors.textPrimaryLight,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'Giúp chuyển nhanh 1-chạm cho các lần sau',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: AppColors.textSecondaryLight,
                                          fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        CupertinoSwitch(
                          value: saveBeneficiary,
                          activeTrackColor:
                              SenThemeTokens.of(context).brandPrimaryDark,
                          onChanged: (v) => _saveBeneficiaryNotifier.value = v,
                        ),
                      ],
                    ),
                    if (saveBeneficiary) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _aliasController,
                        style: const TextStyle(
                            color: AppColors.textPrimaryLight, fontSize: 12.5),
                        decoration: InputDecoration(
                          hintText:
                              'Nhập biệt danh gợi nhớ (ví dụ: Bạn Thân, Chủ Trọ...)',
                          hintStyle: const TextStyle(
                              color: AppColors.textMutedLight, fontSize: 12),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.55),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color: Colors.black.withValues(alpha: 0.12)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton(double amountVal, _WalletQuotaSnapshot w) {
    final remainingLimit = w.remainingLimit;
    final isExceededBalance = !w.isLoading && amountVal > w.balance;
    final isExceededLimit = amountVal > remainingLimit;
    final isEnabled = !w.isLoading &&
        amountVal > 0 &&
        !isExceededBalance &&
        !isExceededLimit;

    final tokens = SenThemeTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: DecoratedBox(
        decoration: tokens.primaryButtonDecoration(enabled: isEnabled),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.transparent,
            disabledBackgroundColor: Colors.transparent,
            shadowColor: Colors.transparent,
            foregroundColor: tokens.primaryButtonForeground(enabled: isEnabled),
            disabledForegroundColor:
                tokens.primaryButtonForeground(enabled: false),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
          ),
          onPressed: isEnabled
              ? () {
                  HapticFeedback.mediumImpact();
                  final params = <String, String>{
                    'recipient': widget.recipient,
                    'amount': amountVal.toStringAsFixed(0),
                    'note': _noteController.text,
                    if (widget.phoneNumber != null)
                      'phoneNumber': widget.phoneNumber!,
                    if (widget.walletId != null) 'walletId': widget.walletId!,
                    // Đồng bộ lựa chọn lưu danh bạ + biệt danh sang màn xác nhận
                    'saveBeneficiary':
                        _saveBeneficiaryNotifier.value ? 'true' : 'false',
                    if (_aliasController.text.trim().isNotEmpty)
                      'alias': _aliasController.text.trim(),
                  };
                  final uri =
                      Uri(path: '/transfer/confirm', queryParameters: params);
                  context.push(uri.toString());
                }
              : () {
                  HapticFeedback.vibrate();
                  if (w.isLoading) {
                    AppAlerts.showWarning(
                      context,
                      'Đang kiểm tra số dư ví. Vui lòng đợi trong giây lát.',
                      title: 'Đang tải dữ liệu',
                    );
                  } else if (isExceededBalance) {
                    AppAlerts.showError(
                      context,
                      'Số tiền chuyển vượt quá số dư khả dụng (${CurrencyFormatter.formatVND(w.balance)}). Vui lòng nạp thêm tiền.',
                      title: 'Số dư không đủ',
                      actionLabel: 'Nạp tiền',
                      onAction: () => context.push('/deposit'),
                    );
                  } else if (isExceededLimit) {
                    AppAlerts.showWarning(
                      context,
                      'Số tiền vượt hạn mức chuyển khoản tối đa trong ngày (${CurrencyFormatter.formatVND(remainingLimit)}).',
                      title: 'Vượt hạn mức ngày',
                    );
                  }
                },
          child: Text(
            w.isLoading
                ? 'Đang kiểm tra số dư ví...'
                : isExceededBalance
                    ? 'Số tiền vượt số dư khả dụng ví'
                    : isExceededLimit
                        ? 'Vượt hạn mức chuyển tiền ngày'
                        : 'Tiếp tục xác nhận giao dịch',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  Widget _buildSecurityGuaranteeNotice() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.08),
          width: 0.8,
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            LucideIcons.shieldCheck,
            color: AppColors.successTextLight,
            size: 18,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Cam kết chuyển mạch NAPAS 24/7 & Bảo mật đa tầng',
                  style: TextStyle(
                    color: AppColors.textPrimaryLight,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Giao dịch được mã hóa chuẩn PCI-DSS Level 1. Tiền về tài khoản người nhận trong 3 giây. Hoàn tiền tức thì 100% nếu có gián đoạn kết nối ngân hàng.',
                  style: TextStyle(
                    color: AppColors.textSecondaryLight,
                    fontSize: 10.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickChip(
    String label,
    VoidCallback onTap, {
    bool isPrimaryAction = false,
  }) {
    final tokens = SenThemeTokens.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: isPrimaryAction
                ? tokens.buttonSecondaryBg
                : Colors.white.withValues(alpha: 0.84),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isPrimaryAction
                  ? tokens.buttonOutlinedBorder.withValues(alpha: 0.45)
                  : AppColors.borderSubtle,
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: isPrimaryAction
                  ? tokens.buttonSecondaryFg
                  : AppColors.textPrimaryLight,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}
