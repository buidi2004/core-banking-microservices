import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/bank_account_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/transaction_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';
import 'package:sen_hong_bank/presentation/widgets/app_bar_seam_fade.dart';
import '../../widgets/glass_back_button.dart';
import '../../widgets/sen_skeleton.dart';

class DepositScreen extends StatefulWidget {
  const DepositScreen({super.key});

  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends State<DepositScreen> {
  final TextEditingController _amountCtrl =
      TextEditingController(text: '500000');
  int _selectedSource = 0;
  int _selectedDepositMethod =
      0; // 0: Thẻ liên kết, 1: VietQR Napas, 2: Cây CDM 24/7
  bool _isLoading = true;
  bool _isSubmitting = false;

  double _dailyLimit = 500000000;
  double _usedLimitToday = 0;

  final List<double> _quickAmounts = [
    100000,
    200000,
    500000,
    1000000,
    2000000,
    5000000
  ];

  List<Map<String, String>> _sources = [
    {
      'bank': 'Vietcombank',
      'num': '*8899',
      'type': 'Tài khoản liên kết chính chủ (Miễn phí)',
      'logo': 'VCB',
    },
  ];

  List<Map<String, dynamic>> _recentDeposits = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadLinkedSources(),
      _loadRecentDeposits(),
      _loadWalletLimits(),
    ]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadWalletLimits() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (!mounted) return;
      setState(() {
        _dailyLimit = wallet.dailyLimit > 0 ? wallet.dailyLimit : 50000000.0;
        _usedLimitToday = wallet.dailySpent;
      });
    } catch (_) {}
  }

  Future<void> _loadLinkedSources() async {
    try {
      final accounts = await BankAccountRemoteDataSource().getAccounts();
      if (!mounted || accounts.isEmpty) return;

      final mapped = accounts.map((acc) {
        final bankCode = acc['bankCode']?.toString() ?? 'NGANHANG';
        final accNum = acc['accountNumber']?.toString() ?? '';
        final masked = accNum.length > 4
            ? '*${accNum.substring(accNum.length - 4)}'
            : accNum;
        return {
          'bank': bankCode,
          'num': masked,
          'type': 'Tài khoản liên kết chính chủ (Miễn phí)',
          'logo': bankCode.length > 4
              ? bankCode.substring(0, 4).toUpperCase()
              : bankCode.toUpperCase(),
        };
      }).toList();
      setState(() => _sources = mapped);
    } catch (_) {
      // Keep the safe default source if linked accounts cannot be loaded.
    }
  }

  Future<void> _loadRecentDeposits() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      final txs = await TransactionRemoteDataSource().getTransactions(
        walletId: wallet.walletId,
        type: 'DEPOSIT',
        size: 5,
      );
      if (!mounted) return;

      final deposits = txs.map((tx) {
        final bankName = tx['bankCode']?.toString() ?? 'Ngân hàng liên kết';
        final acc = tx['counterpartyAccount']?.toString() ?? '';
        final maskedAcc =
            acc.length > 4 ? '(*${acc.substring(acc.length - 4)})' : acc;
        return {
          'bank': maskedAcc.isNotEmpty ? '$bankName $maskedAcc' : bankName,
          'amount': ((tx['amount'] as num?)?.toDouble() ?? 0.0).abs(),
          'time': tx['date']?.toString() ?? 'Gần đây',
          'status': 'Nạp thành công',
        };
      }).toList();
      setState(() => _recentDeposits = deposits);
    } catch (_) {
      // Recent history is optional; the deposit form remains usable.
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final darkSurface =
        Color.lerp(const Color(0xFF0B1322), tokens.brandPrimaryDark, 0.34)!;
    final brightAccent = Color.lerp(tokens.accentGlow, Colors.white, 0.35)!;
    final remainingLimit =
        (_dailyLimit - _usedLimitToday).clamp(0.0, _dailyLimit);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        leading: const GlassBackButton(),
        title: const Text('Nạp Tiền Vào Ví'),
        backgroundColor: Colors.transparent,
        flexibleSpace: const AppBarSeamFade(),
      ),
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          behavior: HitTestBehavior.opaque,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(
              20,
              10,
              20,
              40 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Daily Limit Gauge Card
                _buildDailyLimitCard(remainingLimit, darkSurface),
                const SizedBox(height: 18),

                // 2. Deposit Methods Selector (3 Methods)
                _buildDepositMethodSelector(tokens, darkSurface),
                const SizedBox(height: 20),

                // Method-specific Content
                if (_selectedDepositMethod == 0) ...[
                  // Method 1: Nạp từ Ngân hàng liên kết
                  _buildAmountInputCard(tokens),
                  const SizedBox(height: 20),
                  _buildSourcesSection(tokens),
                  const SizedBox(height: 22),
                  _buildSubmitButton(),
                ] else if (_selectedDepositMethod == 1) ...[
                  // Method 2: Nạp qua VietQR Napas 24/7
                  _buildVietQrDepositCard(tokens, darkSurface, brightAccent),
                ] else ...[
                  // Method 3: Nạp tiền mặt tại cây CDM 24/7
                  _buildCdmDepositCard(tokens, darkSurface, brightAccent),
                ],

                const SizedBox(height: 24),

                // 3. Rewards Banner
                _buildDepositRewardBanner(tokens),
                const SizedBox(height: 22),

                // 4. Policy & Zero Fee Table
                _buildFeePolicyTable(darkSurface, brightAccent),
                const SizedBox(height: 22),

                // 5. Recent Deposits Log
                _buildRecentDepositsLog(tokens),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDailyLimitCard(double remainingLimit, Color darkSurface) {
    final progress = (_usedLimitToday / _dailyLimit).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: darkSurface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: AppColors.emeraldGreen.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(CupertinoIcons.checkmark_seal_fill,
                        color: AppColors.emeraldGreenLight, size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'HẠN MỨC NẠP TIỀN TRONG NGÀY',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.emeraldGreenLight,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Còn: ${CurrencyFormatter.formatVND(remainingLimit)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.emeraldGreen),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Đã nạp: 10.000.000 đ',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tối đa: 50.000.000 đ/ngày',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDepositMethodSelector(SenThemeTokens tokens, Color darkSurface) {
    final methods = [
      {
        'title': 'Thẻ Liên Kết',
        'sub': '1-Chạm tức thì',
        'icon': CupertinoIcons.creditcard_fill,
      },
      {
        'title': 'Mã VietQR 24/7',
        'sub': 'Từ mọi app ngân hàng',
        'icon': CupertinoIcons.qrcode_viewfinder,
      },
      {
        'title': 'Cây CDM 24/7',
        'sub': 'Nộp tiền mặt tự động',
        'icon': CupertinoIcons.building_2_fill,
      },
    ];

    return Row(
      children: List.generate(methods.length, (idx) {
        final isSelected = _selectedDepositMethod == idx;
        final m = methods[idx];
        return Expanded(
          child: GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedDepositMethod = idx);
            },
            child: Container(
              margin: EdgeInsets.only(
                left: idx == 0 ? 0 : 4,
                right: idx == methods.length - 1 ? 0 : 4,
              ),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? tokens.chipSelectedBg
                    : darkSurface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSelected
                      ? tokens.chipSelectedBorder
                      : Colors.white.withValues(alpha: 0.1),
                  width: isSelected ? 1.8 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(m['icon'] as IconData,
                      color: isSelected ? tokens.chipSelectedFg : Colors.white,
                      size: 22),
                  const SizedBox(height: 6),
                  Text(
                    m['title'] as String,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isSelected ? tokens.chipSelectedFg : Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    m['sub'] as String,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isSelected
                          ? tokens.chipSelectedFg.withValues(alpha: 0.84)
                          : Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildAmountInputCard(SenThemeTokens tokens) {
    return GlassCard(
      quality: GlassQuality.standard,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập số tiền cần nạp',
              style:
                  TextStyle(color: AppColors.textSecondaryLight, fontSize: 13),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                color: AppColors.textPrimaryLight,
                fontSize: 28,
                fontWeight: FontWeight.w900,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                suffixIcon: _amountCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(CupertinoIcons.clear_circled_solid,
                            color: AppColors.textSecondaryLight, size: 20),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _amountCtrl.clear());
                        },
                      )
                    : null,
                suffixText: ' đ',
                suffixStyle: TextStyle(
                  color: tokens.brandPrimaryText,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.9),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.borderLight),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.borderLight),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide:
                      BorderSide(color: tokens.brandPrimary, width: 1.5),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _amountCtrl,
              builder: (context, value, _) {
                final amt = double.tryParse(value.text) ?? 0;
                final words = CurrencyFormatter.toVietnameseWords(amt);
                if (words.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Bằng chữ: $words',
                    style: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontStyle: FontStyle.italic,
                      fontSize: 12,
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _quickAmounts.map((amt) {
                return ActionChip(
                  label: Text(
                    CurrencyFormatter.formatVND(amt),
                    style: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(
                      color: tokens.brandPrimary.withValues(alpha: 0.25)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _amountCtrl.text = amt.toInt().toString());
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourcesSection(SenThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'Chọn tài khoản nguồn tiền',
                style: TextStyle(
                  color: AppColors.textPrimaryLight,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => context.push('/bank-cards'),
              child: Row(
                children: [
                  Icon(CupertinoIcons.plus_circle,
                      color: tokens.brandPrimaryText, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    'Thêm liên kết',
                    style: TextStyle(
                      color: tokens.brandPrimaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...List.generate(_sources.length, (idx) {
          final s = _sources[idx];
          final isSelected = _selectedSource == idx;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: isSelected
                  ? Border.all(color: tokens.brandPrimaryDark, width: 1.8)
                  : null,
            ),
            child: GlassCard(
              quality: GlassQuality.standard,
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedSource = idx);
                  },
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: tokens.brandPrimary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        s['logo']!,
                        style: TextStyle(
                          color: tokens.brandPrimaryText,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    '${s['bank']} (${s['num']})',
                    style: const TextStyle(
                      color: AppColors.textPrimaryLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    s['type']!,
                    style: const TextStyle(
                        color: AppColors.textSecondaryLight, fontSize: 12),
                  ),
                  trailing: Icon(
                    isSelected
                        ? CupertinoIcons.checkmark_circle_fill
                        : CupertinoIcons.circle,
                    color: isSelected
                        ? tokens.brandPrimaryText
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return SenPrimaryButton(
      label: 'Tiếp tục xác nhận nạp tiền',
      isLoading: _isSubmitting,
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
      onPressed: _isSubmitting
          ? null
          : () async {
              // MOB-007: BE chưa có API nạp tiền user-level (BE-REQ-06).
              if (!BackendCapabilities.deposit) {
                await showFeatureUnavailable(
                  context,
                  feature: 'Nạp tiền vào ví',
                  reason:
                      'Tính năng nạp tiền đang được hoàn thiện. Vui lòng thử lại sau.',
                );
                return;
              }
              final amt = double.tryParse(_amountCtrl.text) ?? 0;
              if (amt < 10000) {
                HapticFeedback.vibrate();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Số tiền nạp tối thiểu là 10.000đ'),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }
              if (amt > _dailyLimit) {
                HapticFeedback.vibrate();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Số tiền nạp vượt quá hạn mức tối đa trong ngày (${CurrencyFormatter.formatVND(_dailyLimit)})'),
                    backgroundColor: AppColors.error,
                  ),
                );
                return;
              }

              setState(() => _isSubmitting = true);
              HapticFeedback.mediumImpact();

              final source = _sources.isNotEmpty
                  ? _sources[_selectedSource]['bank']!
                  : 'Ngân hàng liên kết';
              final uri = Uri(
                path: '/deposit/confirm',
                queryParameters: {
                  'amount': amt.toString(),
                  'source': source,
                },
              );
              await context.push(uri.toString());
              if (mounted) setState(() => _isSubmitting = false);
            },
    );
  }

  Widget _buildVietQrDepositCard(
      SenThemeTokens tokens, Color darkSurface, Color brightAccent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: darkSurface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: tokens.accentGlow.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          const Text(
            'Nạp Tiền Bằng Chuyển Khoản VietQR 24/7',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Mở bất kỳ ứng dụng ngân hàng nào (Techcombank, Vietinbank, MB, ACB...) quét mã QR dưới đây để tiền về ví ngay tức thì.',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: Colors.white60, fontSize: 11.5, height: 1.35),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(CupertinoIcons.qrcode,
                size: 160, color: tokens.brandPrimaryDark),
          ),
          const SizedBox(height: 16),
          _buildCopyRow(
              'Ngân hàng thụ hưởng', 'SenBank (NH Số Sen Hồng)', brightAccent),
          const Divider(color: Colors.white10),
          _buildCopyRow('Số tài khoản ảo', '9988 2026 8888', brightAccent),
          const Divider(color: Colors.white10),
          _buildCopyRow(
              'Tên người thụ hưởng', 'SENBANK - VÍ ĐIỆN TỬ', brightAccent),
          const Divider(color: Colors.white10),
          _buildCopyRow(
              'Nội dung chuyển khoản', 'NAP SEN 0912345678', brightAccent),
        ],
      ),
    );
  }

  Widget _buildCopyRow(String label, String value, Color brightAccent) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: value));
                  HapticFeedback.selectionClick();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppColors.emeraldGreen,
                      content: Text('Đã sao chép "$value"!'),
                    ),
                  );
                },
                child: Icon(CupertinoIcons.doc_on_clipboard,
                    color: brightAccent, size: 14),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCdmDepositCard(
      SenThemeTokens tokens, Color darkSurface, Color brightAccent) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: darkSurface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(20),
        border:
            Border.all(color: tokens.accentGlow.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.building_2_fill,
                  color: brightAccent, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Mạng Lưới Nộp Tiền Mặt Tự Động (CDM 24/7)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Quý khách có thể nộp tiền mặt trực tiếp vào ví SenBank tại các máy CDM 24/7 không cần chờ giờ làm việc:',
            style:
                TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.4),
          ),
          const SizedBox(height: 14),
          _buildCdmItem(
            'CDM Hoàn Kiếm 24/7',
            'Số 22 Phố Hàng Bài, Q. Hoàn Kiếm, Hà Nội (Cách 1.2 km)',
            brightAccent,
          ),
          const SizedBox(height: 8),
          _buildCdmItem(
            'CDM Sen Hồng Tower',
            'Tầng 1 Tòa nhà Sen Hồng, 54 Liễu Giai, Ba Đình, Hà Nội',
            brightAccent,
          ),
          const SizedBox(height: 8),
          _buildCdmItem(
            'CDM Bến Thành Sài Gòn',
            '128 Lê Lợi, Phường Bến Thành, Quận 1, TP. Hồ Chí Minh',
            brightAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildCdmItem(String name, String address, Color brightAccent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(CupertinoIcons.location_solid, color: brightAccent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                Text(
                  address,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDepositRewardBanner(SenThemeTokens tokens) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [tokens.balanceCardColors[0], tokens.balanceCardColors[1]],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: tokens.accentGlow.withValues(alpha: 0.35)),
      ),
      child: const Row(
        children: [
          Icon(CupertinoIcons.sparkles, color: Colors.white, size: 24),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TÍCH ĐIỂM SENPOINTS KHI NẠP TỪ 500.000Đ',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Nhận ngay 500 SenPoints đổi voucher Highland Coffee, vé xem phim CGV.',
                  style: TextStyle(color: Colors.white70, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFeePolicyTable(Color darkSurface, Color brightAccent) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: darkSurface.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chính Sách Biểu Phí & Thời Gian Xử Lý',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 10),
          _buildPolicyRow('Phí nạp tiền từ ngân hàng', '0 đ (Miễn phí 100%)',
              AppColors.emeraldGreenLight),
          const Divider(color: Colors.white10),
          _buildPolicyRow(
              'Thời gian ghi có số dư', 'Tức thì (< 3 giây)', brightAccent),
          const Divider(color: Colors.white10),
          _buildPolicyRow(
              'Số tiền nạp tối thiểu', '10.000 đ / giao dịch', Colors.white),
          const Divider(color: Colors.white10),
          _buildPolicyRow(
              'Số tiền nạp tối đa', '50.000.000 đ / ngày', Colors.white),
        ],
      ),
    );
  }

  Widget _buildPolicyRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          flex: 5,
          child: Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRecentDepositsLog(SenThemeTokens tokens) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Lịch Sử Nạp Tiền Gần Đây',
          style: TextStyle(
            color: AppColors.textPrimaryLight,
            fontWeight: FontWeight.bold,
            fontSize: 13.5,
          ),
        ),
        const SizedBox(height: 10),
        if (_isLoading)
          const SenInlineCardSkeleton(
            rows: 2,
            padding: EdgeInsets.symmetric(vertical: 6),
          )
        else if (_recentDeposits.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Center(
              child: Text(
                'Chưa có lịch sử nạp tiền gần đây.',
                style: TextStyle(
                    color: AppColors.textSecondaryLight, fontSize: 12),
              ),
            ),
          )
        else
          ..._recentDeposits.map((item) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              child: GlassCard(
                quality: GlassQuality.standard,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.emeraldGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(CupertinoIcons.arrow_down_circle_fill,
                            color: AppColors.successTextLight, size: 18),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['bank'] as String,
                              style: const TextStyle(
                                color: AppColors.textPrimaryLight,
                                fontWeight: FontWeight.bold,
                                fontSize: 12.5,
                              ),
                            ),
                            Text(
                              item['time'] as String,
                              style: const TextStyle(
                                  color: AppColors.textSecondaryLight,
                                  fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '+${CurrencyFormatter.formatVND((item['amount'] as num?)?.toDouble() ?? 0.0)}',
                            style: const TextStyle(
                              color: AppColors.successTextLight,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                          const Text(
                            'Thành công',
                            style: TextStyle(
                              color: AppColors.successTextLight,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}
