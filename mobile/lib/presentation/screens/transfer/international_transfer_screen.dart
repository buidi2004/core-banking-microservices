import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/constants/backend_capabilities.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/fx_remittance_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/feature_unavailable.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';

import '../../widgets/glass_back_button.dart';

/// Màn hình Chuyển tiền quốc tế SWIFT đa ngoại tệ (USD, EUR, JPY, KRW, SGD...)
class InternationalTransferScreen extends StatefulWidget {
  const InternationalTransferScreen({super.key});

  @override
  State<InternationalTransferScreen> createState() =>
      _InternationalTransferScreenState();
}

class _InternationalTransferScreenState
    extends State<InternationalTransferScreen> {
  final TextEditingController _amountForeignCtrl =
      TextEditingController(text: '1000');
  final TextEditingController _swiftCtrl =
      TextEditingController(text: 'CHASUS33');
  final TextEditingController _bankNameCtrl =
      TextEditingController(text: 'JPMorgan Chase Bank, N.A.');
  final TextEditingController _accountCtrl =
      TextEditingController(text: 'US98234819230182');
  final TextEditingController _recipientNameCtrl =
      TextEditingController(text: 'JOHNATHAN DOE');

  int _selectedCountryIndex = 0;
  int _selectedPurposeIndex = 0;
  bool _submitting = false;

  late List<Map<String, dynamic>> _countries = [
    {
      'country': 'Hoa Kỳ (Mỹ)',
      'countryCode': 'US',
      'currency': 'USD',
      'flag': '🇺🇸',
      'rate': 25450.0,
      'swift': 'CHASUS33',
      'bank': 'JPMorgan Chase Bank, N.A.',
      'account': 'US98234819230182',
    },
    {
      'country': 'Nhật Bản',
      'countryCode': 'JP',
      'currency': 'JPY',
      'flag': '🇯🇵',
      'rate': 165.2,
      'swift': 'BOTKJPJT',
      'bank': 'MUFG Bank, Ltd.',
      'account': '0123456789',
    },
    {
      'country': 'Hàn Quốc',
      'countryCode': 'KR',
      'currency': 'KRW',
      'flag': '🇰🇷',
      'rate': 18.5,
      'swift': 'KOEXKRSE',
      'bank': 'KEB Hana Bank',
      'account': '110223344556',
    },
    {
      'country': 'Châu Âu (EU)',
      'countryCode': 'DE',
      'currency': 'EUR',
      'flag': '🇪🇺',
      'rate': 27200.0,
      'swift': 'BNPAFRPP',
      'bank': 'BNP Paribas',
      'account': 'DE89370400440532013000',
    },
    {
      'country': 'Vương Quốc Anh',
      'countryCode': 'GB',
      'currency': 'GBP',
      'flag': '🇬🇧',
      'rate': 32150.0,
      'swift': 'BARCGB22',
      'bank': 'Barclays Bank PLC',
      'account': 'GB29NWBK60161331926819',
    },
    {
      'country': 'Singapore',
      'countryCode': 'SG',
      'currency': 'SGD',
      'flag': '🇸🇬',
      'rate': 19120.0,
      'swift': 'DBSSSGSG',
      'bank': 'DBS Bank Ltd',
      'account': '6012345678',
    },
    {
      'country': 'Úc (Australia)',
      'countryCode': 'AU',
      'currency': 'AUD',
      'flag': '🇦🇺',
      'rate': 16650.0,
      'swift': 'CTBAAU2S',
      'bank': 'Commonwealth Bank of Australia',
      'account': '06200012345678',
    },
  ];

  final List<String> _purposes = const [
    'Chi phí học tập & du học',
    'Trợ cấp cho thân nhân',
    'Khám chữa bệnh quốc tế',
    'Công tác / Du lịch nước ngoài',
    'Thanh toán chuyển nhượng',
  ];

  static const List<String> _purposeCodes = [
    'STUDY',
    'FAMILY_SUPPORT',
    'MEDICAL',
    'BUSINESS_TRAVEL',
    'TRANSFER',
  ];

  @override
  void initState() {
    super.initState();
  }

  Future<void> _loadLiveFxRates() async {
    try {
      final liveRates = await FxRemittanceRemoteDataSource().getRates();
      if (!mounted || liveRates.isEmpty) return;
      final byCurr = <String, Map<String, dynamic>>{
        for (final r in liveRates) (r['currency'] ?? '').toString().toUpperCase(): r,
      };
      setState(() {
        _countries = _countries.map((c) {
          final code = (c['currency'] ?? '').toString().toUpperCase();
          final live = byCurr[code];
          if (live == null) return c;
          final sell = double.tryParse((live['sellRateVnd'] ?? '').toString());
          return {
            ...c,
            if (sell != null && sell > 0) 'rate': sell,
            if ((live['defaultSwift'] ?? '').toString().isNotEmpty) 'swift': live['defaultSwift'],
            if ((live['defaultBankName'] ?? '').toString().isNotEmpty) 'bank': live['defaultBankName'],
          };
        }).toList();
      });
    } catch (_) {
      // Giữ bảng tỷ giá tham khảo cục bộ khi chưa kết nối gateway.
    }
  }

  @override
  void dispose() {
    _amountForeignCtrl.dispose();
    _swiftCtrl.dispose();
    _bankNameCtrl.dispose();
    _accountCtrl.dispose();
    _recipientNameCtrl.dispose();
    super.dispose();
  }

  void _onCountryChanged(int index) {
    HapticFeedback.selectionClick();
    final c = _countries[index];
    final currentAcc = _accountCtrl.text.trim();
    final isPresetAcc = currentAcc.isEmpty ||
        _countries.any((item) => item['account'] == currentAcc);
    setState(() {
      _selectedCountryIndex = index;
      _swiftCtrl.text = c['swift'] as String;
      _bankNameCtrl.text = c['bank'] as String;
      if (isPresetAcc && c['account'] != null) {
        _accountCtrl.text = c['account'] as String;
      }
    });
    _loadLiveFxRates();
  }

  double get _foreignAmount =>
      double.tryParse(_amountForeignCtrl.text.replaceAll(',', '')) ?? 0;
  double get _rate => _countries[_selectedCountryIndex]['rate'] as double;
  double get _vndTotal => _foreignAmount * _rate;

  void _submitTransfer() {
    HapticFeedback.mediumImpact();
    // BE chưa có API SWIFT (BE-CAP-INTERNATIONAL-TRANSFER=false): chặn gửi lệnh
    // thay vì báo "thành công" giả như trước.
    if (!BackendCapabilities.internationalTransfer) {
      showFeatureUnavailable(
        context,
        feature: 'Chuyển tiền quốc tế SWIFT',
        reason:
            'Lệnh điện chuyển tiền quốc tế (SWIFT đa ngoại tệ) đang được triển khai trên Core Banking. Vui lòng thử lại sau.',
      );
      return;
    }
    if (_recipientNameCtrl.text.trim().isEmpty ||
        _accountCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng điền đủ Tên người nhận và Số tài khoản/IBAN'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final curr = (_countries[_selectedCountryIndex]['currency'] ?? 'USD').toString();
    final country = (_countries[_selectedCountryIndex]['country'] ?? '').toString();
    final countryCode = (_countries[_selectedCountryIndex]['countryCode'] ?? 'US').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final modalTokens = SenThemeTokens.of(ctx);
        bool isSending = false;
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Xác nhận điện chuyển tiền SWIFT',
                style: TextStyle(
                  color: Color(0xFF0F172A),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    _confirmRow('Quốc gia đến', country),
                    const Divider(height: 16),
                    _confirmRow('Số tiền chuyển', '$_foreignAmount $curr',
                        isBold: true),
                    const Divider(height: 16),
                    _confirmRow('Tỷ giá áp dụng',
                        '1 $curr = ${CurrencyFormatter.formatVND(_rate)}'),
                    const Divider(height: 16),
                    _confirmRow(
                        'Quy đổi VND', CurrencyFormatter.formatVND(_vndTotal),
                        isBold: true, color: modalTokens.brandPrimaryText),
                    const Divider(height: 16),
                    _confirmRow(
                        'Người nhận', _recipientNameCtrl.text.toUpperCase()),
                    const Divider(height: 16),
                    _confirmRow('Mục đích', _purposes[_selectedPurposeIndex]),
                    const Divider(height: 16),
                    _confirmRow('Phí dịch vụ SWIFT', '120.000 đ'),
                  ],
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  errorText!,
                  style: const TextStyle(color: Color(0xFFDC2626), fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: modalTokens.resolvedElevatedBg,
                    foregroundColor: modalTokens.resolvedElevatedFg,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: (isSending || _submitting)
                      ? null
                      : () async {
                          setModalState(() {
                            isSending = true;
                            errorText = null;
                          });
                          setState(() => _submitting = true);
                          try {
                            final ds = FxRemittanceRemoteDataSource();
                            final quote = await ds.createQuote(
                              currency: curr,
                              foreignAmount: _foreignAmount,
                            );
                            final transfer = await ds.submitSwiftTransfer(
                              quoteId: quote['id']?.toString(),
                              currency: curr,
                              foreignAmount: _foreignAmount,
                              beneficiaryName: _recipientNameCtrl.text,
                              beneficiaryAccount: _accountCtrl.text,
                              swiftCode: _swiftCtrl.text,
                              bankName: _bankNameCtrl.text,
                              countryCode: countryCode,
                              purpose: _purposeCodes[_selectedPurposeIndex],
                            );
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (!mounted) return;
                            safePopOrGo(context);
                            final mt103 = (transfer['mt103Ref'] ?? '').toString();
                            final txStatus = (transfer['status'] ?? '').toString().toUpperCase();
                            final isHold = txStatus == 'COMPLIANCE_HOLD';
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(isHold
                                    ? 'Lệnh SWIFT $mt103 đang chờ bộ phận AML/Compliance rà soát.'
                                    : 'Đã gửi điện SWIFT $mt103 ($_foreignAmount $curr) thành công!'),
                                backgroundColor: isHold ? const Color(0xFFD97706) : const Color(0xFF14B885),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          } catch (e) {
                            if (ctx.mounted) {
                              setModalState(() {
                                isSending = false;
                                errorText = extractErrorMessage(e);
                              });
                            }
                          } finally {
                            if (mounted) {
                              setState(() => _submitting = false);
                            }
                          }
                        },
                  child: Text(
                      isSending ? 'Đang gửi điện SWIFT...' : 'Xác nhận & Gửi điện',
                      style:
                          const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        );
      },
    );
  }

  Widget _confirmRow(String label, String value,
      {bool isBold = false, Color? color}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              color: color ?? const Color(0xFF0F172A),
              fontSize: 13.5,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final cur = _countries[_selectedCountryIndex];

    return Scaffold(
      backgroundColor:
          tokens.isDark ? Colors.transparent : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Chuyển tiền quốc tế',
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thẻ chọn Quốc gia đến & Ngoại tệ
            Text(
              'Chọn quốc gia thụ hưởng',
              style: TextStyle(
                color: tokens.isDark
                    ? tokens.pageTextPrimary
                    : const Color(0xFF1E293B),
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _countries.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (ctx, idx) {
                  final c = _countries[idx];
                  final isSelected = _selectedCountryIndex == idx;
                  return InkWell(
                    onTap: () => _onCountryChanged(idx),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      width: 130,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? SenThemeTokens.of(ctx)
                                .brandPrimary
                                .withValues(alpha: tokens.isDark ? 0.18 : 0.08)
                            : (tokens.isDark
                                ? tokens.cardElevatedSurface
                                : Colors.white),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? SenThemeTokens.of(ctx).brandPrimary
                              : (tokens.isDark
                                  ? tokens.cardBorder
                                  : const Color(0xFFE2E8F0)),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Text(c['flag'] as String,
                                  style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 6),
                              Text(
                                c['currency'] as String,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: isSelected
                                      ? tokens.brandPrimaryText
                                      : tokens.pageTextPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            c['country'] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: tokens.pageTextSecondary, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),

            // Nhập số tiền ngoại tệ & tính quy đổi VND
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: tokens.isDark ? tokens.cardSurface : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: tokens.isDark
                      ? tokens.cardBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Số tiền cần chuyển (${cur['currency']})',
                    style:
                        TextStyle(color: tokens.pageTextSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _amountForeignCtrl,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: tokens.pageTextPrimary,
                          ),
                          decoration: const InputDecoration(
                              filled: false,
                              fillColor: Colors.transparent,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              disabledBorder: InputBorder.none,
                              isDense: true),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: tokens.isDark
                              ? tokens.cardElevatedSurface
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          cur['currency'] as String,
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: tokens.pageTextPrimary),
                        ),
                      ),
                    ],
                  ),
                  Divider(height: 20, color: tokens.subtleDivider),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Tổng quy đổi (tỷ giá ước tính):',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: tokens.pageTextSecondary, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _amountForeignCtrl,
                          builder: (context, _, __) => Text(
                            CurrencyFormatter.formatVND(_vndTotal),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: tokens.brandPrimaryText,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Mục đích chuyển tiền
            Text(
              'Mục đích chuyển tiền',
              style: TextStyle(
                color: tokens.isDark
                    ? tokens.pageTextPrimary
                    : const Color(0xFF1E293B),
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color:
                    tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: tokens.isDark
                      ? tokens.cardBorder
                      : const Color(0xFFE2E8F0),
                ),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _selectedPurposeIndex,
                  isExpanded: true,
                  dropdownColor: tokens.sheetSurface,
                  items: List.generate(_purposes.length, (i) {
                    return DropdownMenuItem(
                      value: i,
                      child: Text(_purposes[i],
                          style: TextStyle(
                              fontSize: 14, color: tokens.pageTextPrimary)),
                    );
                  }),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedPurposeIndex = val);
                    }
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Thông tin ngân hàng & người nhận
            Text(
              'Thông tin ngân hàng thụ hưởng & người nhận',
              style: TextStyle(
                color: tokens.isDark
                    ? tokens.pageTextPrimary
                    : const Color(0xFF1E293B),
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            _inputBox('Mã SWIFT / BIC', _swiftCtrl),
            const SizedBox(height: 10),
            _inputBox('Tên ngân hàng thụ hưởng', _bankNameCtrl),
            const SizedBox(height: 10),
            _inputBox('Số tài khoản / IBAN', _accountCtrl),
            const SizedBox(height: 10),
            _inputBox(
                'Họ tên người nhận (VIẾT HOA KHÔNG DẤU)', _recipientNameCtrl),
            const SizedBox(height: 26),

            // Nút tiếp tục
            SenPrimaryButton(
              icon: CupertinoIcons.paperplane_fill,
              label: 'Tiếp tục chuyển tiền quốc tế',
              onPressed: _submitTransfer,
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }

  Widget _inputBox(String label, TextEditingController ctrl) {
    final tokens = SenThemeTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: tokens.isDark ? tokens.cardElevatedSurface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tokens.isDark ? tokens.cardBorder : const Color(0xFFE2E8F0),
        ),
      ),
      child: TextField(
        controller: ctrl,
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: tokens.pageTextSecondary, fontSize: 13),
          filled: false,
          fillColor: Colors.transparent,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
        style: TextStyle(
            color: tokens.pageTextPrimary,
            fontSize: 14.5,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
