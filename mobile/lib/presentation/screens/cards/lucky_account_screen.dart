import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/core/utils/navigation_utils.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_action_button.dart';

import '../../widgets/glass_back_button.dart';

/// Màn hình Mở tài khoản số đẹp VIP (Tứ quý, Lộc phát, Thần tài, Phong thủy)
class LuckyAccountScreen extends StatefulWidget {
  const LuckyAccountScreen({super.key});

  @override
  State<LuckyAccountScreen> createState() => _LuckyAccountScreenState();
}

class _LuckyAccountScreenState extends State<LuckyAccountScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  int _selectedCategoryIndex = 0;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  final List<String> _categories = const [
    'Tất cả',
    'Lộc Phát (68-86)',
    'Thần Tài (79-39)',
    'Tứ Quý',
    'Số Tiến (6789)',
    'Miễn phí 0đ',
  ];

  final List<Map<String, dynamic>> _allAccounts = const [
    {
      'account': '8888 6868 99',
      'category': 'Lộc Phát (68-86)',
      'tag': 'LỘC PHÁT VÀNG',
      'price': 1000000,
      'meaning': 'Đại phát trường tồn, kinh doanh hanh thông',
    },
    {
      'account': '6868 6868 68',
      'category': 'Lộc Phát (68-86)',
      'tag': 'SIÊU PHẨM VIP',
      'price': 5000000,
      'meaning': 'Lộc phát liên hoàn, phú quý vô tận',
    },
    {
      'account': '7979 7979 79',
      'category': 'Thần Tài (79-39)',
      'tag': 'ĐẠI THẦN TÀI',
      'price': 5000000,
      'meaning': 'Thần tài gõ cửa, tài vận thăng hoa',
    },
    {
      'account': '3939 7979 88',
      'category': 'Thần Tài (79-39)',
      'tag': 'THẦN TÀI NHỎ LỚN',
      'price': 500000,
      'meaning': 'May mắn kép, tiền tài gõ cửa',
    },
    {
      'account': '9999 9999 88',
      'category': 'Tứ Quý',
      'tag': 'BÁT QUÝ 9',
      'price': 10000000,
      'meaning': 'Cửu đỉnh vương quyền, trường thọ bất diệt',
    },
    {
      'account': '8888 8888 16',
      'category': 'Tứ Quý',
      'tag': 'TỨ QUÝ 8',
      'price': 3000000,
      'meaning': 'Toàn phát vinh hiển, tài lộc dồi dào',
    },
    {
      'account': '1234 5678 99',
      'category': 'Số Tiến (6789)',
      'tag': 'SẢNH TIẾN RỒNG',
      'price': 2000000,
      'meaning': 'Công danh thăng tiến không ngừng',
    },
    {
      'account': '0388 6868 00',
      'category': 'Miễn phí 0đ',
      'tag': 'ƯU ĐÃI SEN HỒNG',
      'price': 0,
      'meaning': 'Số đẹp tài lộc tặng riêng hội viên',
    },
    {
      'account': '0966 7979 01',
      'category': 'Miễn phí 0đ',
      'tag': 'ƯU ĐÃI SEN HỒNG',
      'price': 0,
      'meaning': 'Thần tài song hành phí 0 đồng',
    },
  ];

  List<Map<String, dynamic>> get _filteredAccounts {
    final cat = _categories[_selectedCategoryIndex];
    return _allAccounts.where((item) {
      final matchesCat = _selectedCategoryIndex == 0 ||
          (cat == 'Miễn phí 0đ'
              ? (item['price'] == 0)
              : item['category'] == cat);

      final cleanAcc = (item['account'] as String).replaceAll(' ', '');
      final matchesQuery = _searchQuery.isEmpty ||
          cleanAcc.contains(_searchQuery) ||
          (item['tag'] as String)
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());

      return matchesCat && matchesQuery;
    }).toList();
  }

  void _onRegisterAccount(Map<String, dynamic> item) {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ConfirmRegisterSheet(item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filteredAccounts;
    final tokens = SenThemeTokens.of(context);
    final vipTextAccent = tokens.buttonPrimaryFg.withValues(alpha: 0.85);

    return Scaffold(
      backgroundColor:
          tokens.isDark ? Colors.transparent : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(
          'Mở tài khoản số đẹp',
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
      body: Column(
        children: [
          // Banner giới thiệu
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: tokens.balanceCardGradient,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: tokens.buttonShadow.withValues(alpha: 0.22),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      CupertinoIcons.sparkles,
                      color: Color.lerp(tokens.accentGlow, Colors.white, 0.40)!,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tài khoản phong thủy & VIP',
                        style: TextStyle(
                          color: tokens.buttonPrimaryFg,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Miễn phí mở tài khoản theo ngày sinh & bộ số Lộc Phát. Kích hoạt tức thì.',
                  style: TextStyle(
                    color: vipTextAccent,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),

          // Ô tìm kiếm đuôi số mong muốn
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
              controller: _searchCtrl,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontSize: 14.5,
                fontWeight: FontWeight.w500,
              ),
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Nhập dãy số mong muốn (vd: 888, 6868)...',
                hintStyle:
                    const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                prefixIcon: const Icon(CupertinoIcons.search,
                    color: Color(0xFF64748B), size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(CupertinoIcons.xmark_circle_fill,
                            size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide:
                      BorderSide(color: tokens.brandPrimary, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Bộ lọc danh mục ngang
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, idx) {
                final isSelected = _selectedCategoryIndex == idx;
                return ChoiceChip(
                  label: Text(_categories[idx]),
                  selected: isSelected,
                  onSelected: (_) {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedCategoryIndex = idx);
                  },
                  selectedColor: tokens.buttonPrimaryBg,
                  backgroundColor: tokens.isDark
                      ? tokens.cardElevatedSurface
                      : Colors.white,
                  side: BorderSide(
                    color: isSelected
                        ? tokens.buttonPrimaryBg
                        : (tokens.isDark
                            ? tokens.cardBorder
                            : const Color(0xFFE2E8F0)),
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? tokens.buttonPrimaryFg
                        : (tokens.isDark
                            ? tokens.pageTextSecondary
                            : const Color(0xFF475569)),
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 12.5,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Danh sách các số tài khoản khả dụng
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(
                      'Không tìm thấy số phù hợp.\nVui lòng thử cụm số khác.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tokens.pageTextMuted, fontSize: 14),
                    ),
                  )
                : ListView.builder(
                    padding:
                        const EdgeInsets.only(left: 16, right: 16, bottom: 120),
                    physics: const BouncingScrollPhysics(),
                    itemCount: list.length,
                    itemBuilder: (ctx, idx) {
                      final item = list[idx];
                      final price = item['price'] as int;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: tokens.isDark
                              ? tokens.cardSurface
                              : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              color: tokens.isDark
                                  ? tokens.cardBorder
                                  : const Color(0xFFE2E8F0),
                              width: 0.8),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(
                                  tokens.isDark ? 0.20 : 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: price == 0
                                              ? const Color(0xFF14B885)
                                                  .withOpacity(0.12)
                                              : tokens.buttonSecondaryBg,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          item['tag'] as String,
                                          style: TextStyle(
                                            color: price == 0
                                                ? (tokens.isDark
                                                    ? const Color(0xFF34D399)
                                                    : const Color(0xFF0F766E))
                                                : tokens.brandPrimaryText,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item['account'] as String,
                                    style: TextStyle(
                                      color: tokens.pageTextPrimary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item['meaning'] as String,
                                    style: TextStyle(
                                        color: tokens.pageTextSecondary,
                                        fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  price == 0
                                      ? 'MIỄN PHÍ'
                                      : CurrencyFormatter.formatVND(price),
                                  style: TextStyle(
                                    color: price == 0
                                        ? const Color(0xFF14B885)
                                        : const Color(0xFFE11D48),
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: tokens.resolvedElevatedBg,
                                    foregroundColor: tokens.resolvedElevatedFg,
                                    minimumSize: const Size(88, 36),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    elevation: 0,
                                  ),
                                  onPressed: () => _onRegisterAccount(item),
                                  child: const Text(
                                    'Chọn số',
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmRegisterSheet extends StatelessWidget {
  final Map<String, dynamic> item;

  const _ConfirmRegisterSheet({required this.item});

  @override
  Widget build(BuildContext context) {
    final price = item['price'] as int;
    final tokens = SenThemeTokens.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      decoration: BoxDecoration(
        color: tokens.sheetSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
                color: tokens.isDark
                    ? Colors.white24
                    : const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Xác nhận mở tài khoản số đẹp',
            style: TextStyle(
              color: tokens.pageTextPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.isDark
                  ? tokens.cardElevatedSurface
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: tokens.isDark
                    ? tokens.cardBorder
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Column(
              children: [
                _row(context, 'Số tài khoản', item['account'] as String,
                    isBold: true),
                Divider(height: 18, color: tokens.subtleDivider),
                _row(context, 'Loại số', item['tag'] as String),
                Divider(height: 18, color: tokens.subtleDivider),
                _row(
                  context,
                  'Phí mở tài khoản',
                  price == 0
                      ? 'Miễn phí (0 đ)'
                      : CurrencyFormatter.formatVND(price),
                  color: price == 0
                      ? const Color(0xFF14B885)
                      : tokens.pageTextPrimary,
                  isBold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          SenPrimaryButton(
            label: 'Xác nhận đăng ký ngay',
            height: 50,
            borderRadius: 14,
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                      'Chúc mừng! Đã mở thành công tài khoản ${item['account']}'),
                  backgroundColor: SenThemeTokens.of(context).brandPrimaryDark,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String value,
      {bool isBold = false, Color? color}) {
    final tokens = SenThemeTokens.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(color: tokens.pageTextSecondary, fontSize: 13.5)),
        Text(
          value,
          style: TextStyle(
            color: color ?? tokens.pageTextPrimary,
            fontSize: 14,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
