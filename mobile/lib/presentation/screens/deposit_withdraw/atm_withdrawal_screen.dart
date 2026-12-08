import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';

import '../../widgets/glass_back_button.dart';

/// Màn hình Rút tiền ATM không cần thẻ qua Mã bí mật & QR Code
class AtmWithdrawalScreen extends StatefulWidget {
  const AtmWithdrawalScreen({super.key});

  @override
  State<AtmWithdrawalScreen> createState() => _AtmWithdrawalScreenState();
}

class _AtmWithdrawalScreenState extends State<AtmWithdrawalScreen> {
  final TextEditingController _amountCtrl = TextEditingController();
  double? _availableBalance;
  bool _isLoading = true;
  String? _balanceError;
  int _selectedPresetIndex = 1;

  final List<int> _presetAmounts = const [
    500000,
    1000000,
    2000000,
    3000000,
    5000000,
  ];

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadBalance() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _balanceError = null;
      });
    }
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (mounted) {
        setState(() {
          _availableBalance = wallet.availableBalance;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _availableBalance = null;
        _balanceError = 'Không tải được số dư ví. Hãy thử tải lại.';
        _isLoading = false;
      });
    }
  }

  void _onPresetSelected(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedPresetIndex = index;
      _amountCtrl.text = _presetAmounts[index].toString();
    });
  }

  void _createWithdrawalCode() {
    HapticFeedback.mediumImpact();
    final balance = _availableBalance;
    if (_isLoading || balance == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(_balanceError ?? 'Đang tải số dư ví, vui lòng thử lại.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final amt =
        double.tryParse(_amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
            0;
    if (amt < 50000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Số tiền rút tối thiểu là 50.000 đ'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (amt > balance) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Số dư ví không đủ để thực hiện giao dịch'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showFeatureUnavailable(
      context,
      feature: 'Rút tiền ATM không cần thẻ',
      reason:
          'Ứng dụng chưa kết nối dịch vụ phát hành mã rút tiền ATM từ ngân hàng. Chưa thể tạo mã hoặc xác nhận giao dịch tại ATM.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor:
          tokens.isDark ? Colors.transparent : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Rút tiền ATM không cần thẻ',
          style: TextStyle(
            color: tokens.isDark
                ? tokens.pageTextPrimary
                : const Color(0xFF1E293B),
            fontSize: 17.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        backgroundColor: tokens.isDark ? Colors.transparent : Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: GlassBackButton(onTap: () => safePopOrGo(context)),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thẻ số dư nguồn tiền
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: tokens.isDark
                      ? [
                          tokens.cardSurface,
                          tokens.cardElevatedSurface,
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.96),
                          tokens.meshColors[1],
                        ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                    color: tokens.isDark
                        ? tokens.cardBorder
                        : tokens.brandPrimary.withValues(alpha: 0.25),
                    width: 1.0),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: tokens.isDark
                        ? Colors.black.withValues(alpha: 0.25)
                        : tokens.buttonShadow.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Nguồn tiền rút',
                        style: TextStyle(
                            color: tokens.pageTextSecondary, fontSize: 13),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: tokens.isDark
                              ? const Color(0xFF0E2920)
                              : AppColors.successBg,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: tokens.isDark
                                ? const Color(0xFF34D399)
                                    .withValues(alpha: 0.4)
                                : AppColors.successBorder,
                          ),
                        ),
                        child: Text(
                          'Ví Sen Hồng',
                          style: TextStyle(
                            color: tokens.isDark
                                ? const Color(0xFF34D399)
                                : AppColors.successText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_isLoading)
                    Text(
                      'Đang tải số dư…',
                      style: TextStyle(
                          color: tokens.pageTextSecondary, fontSize: 15),
                    )
                  else if (_availableBalance != null)
                    Text(
                      CurrencyFormatter.formatVND(_availableBalance!),
                      style: TextStyle(
                        color: tokens.pageTextPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _balanceError ?? 'Không tải được số dư ví',
                            style: const TextStyle(
                              color: AppColors.errorText,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: tokens.brandPrimaryText,
                          ),
                          onPressed: _loadBalance,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Nhập số tiền rút
            Text(
              'Số tiền cần rút tại cây ATM',
              style: TextStyle(
                color: tokens.isDark
                    ? tokens.pageTextPrimary
                    : const Color(0xFF1E293B),
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: tokens.isDark
                    ? tokens.cardElevatedSurface
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: tokens.isDark
                      ? tokens.cardBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      style: TextStyle(
                        color: tokens.pageTextPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      decoration: InputDecoration(
                        filled: false,
                        fillColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        hintText: '0',
                        hintStyle: TextStyle(color: tokens.pageTextMuted),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _selectedPresetIndex = -1;
                        });
                      },
                    ),
                  ),
                  Text(
                    'VND',
                    style: TextStyle(
                      color: tokens.pageTextSecondary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Các mốc tiền gợi ý
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: List.generate(_presetAmounts.length, (idx) {
                final isSelected = _selectedPresetIndex == idx;
                return ChoiceChip(
                  label: Text(CurrencyFormatter.formatVND(_presetAmounts[idx])),
                  selected: isSelected,
                  onSelected: (_) => _onPresetSelected(idx),
                  selectedColor: tokens.chipSelectedBg,
                  backgroundColor: tokens.isDark
                      ? tokens.cardElevatedSurface
                      : Colors.white,
                  checkmarkColor: tokens.chipSelectedFg,
                  side: BorderSide(
                    color: isSelected
                        ? tokens.chipSelectedBorder
                        : (tokens.isDark
                            ? tokens.cardBorder
                            : const Color(0xFFE2E8F0)),
                    width: isSelected ? 1.5 : 1,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? tokens.chipSelectedFg
                        : (tokens.isDark
                            ? tokens.pageTextSecondary
                            : const Color(0xFF475569)),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13,
                  ),
                );
              }),
            ),
            const SizedBox(height: 26),

            // Hướng dẫn 3 bước rút tiền tại cây ATM
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tokens.isDark ? tokens.cardSurface : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: tokens.isDark
                        ? tokens.cardBorder
                        : const Color(0xFFE2E8F0),
                    width: 0.8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(CupertinoIcons.info_circle_fill,
                          color: tokens.brandPrimaryText, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Cách rút tiền tại cây ATM',
                        style: TextStyle(
                          color: tokens.isDark
                              ? tokens.pageTextPrimary
                              : const Color(0xFF1E293B),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildStepRow(1,
                      'Đến bất kỳ cây ATM nào của Sen Hồng hoặc liên minh Napas.',
                      tokens: tokens),
                  const SizedBox(height: 10),
                  _buildStepRow(2,
                      'Bấm phím "Rút tiền không dùng thẻ" hoặc "Rút tiền bằng QR".',
                      tokens: tokens),
                  const SizedBox(height: 10),
                  _buildStepRow(3,
                      'Nhập mã giao dịch 6 số hoặc quét mã QR trên màn hình ATM để nhận tiền.',
                      tokens: tokens),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Nút Tạo mã rút tiền
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: tokens.resolvedElevatedBg,
                  foregroundColor: tokens.resolvedElevatedFg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 0,
                ),
                onPressed: _isLoading || _availableBalance == null
                    ? null
                    : _createWithdrawalCode,
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(CupertinoIcons.qrcode, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Kiểm tra hỗ trợ rút tiền ATM',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 120), // Đệm đáy theo chuẩn Taste Skill
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow(int number, String text, {required SenThemeTokens tokens}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tokens.buttonSecondaryBg,
            shape: BoxShape.circle,
          ),
          child: Text(
            '$number',
            style: TextStyle(
              color: tokens.buttonSecondaryFg,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: tokens.pageTextSecondary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
