import 'package:sen_hong_bank/presentation/widgets/vietnam_destination_carousel.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/core/utils/currency_formatter.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/lifestyle_vas_remote_datasource.dart';

import '../../widgets/glass_back_button.dart';

/// Màn hình Vé máy bay đối tác iMedia - Đặt vé máy bay nội địa & quốc tế giá tốt
class ImediaFlightScreen extends StatefulWidget {
  const ImediaFlightScreen({super.key});

  @override
  State<ImediaFlightScreen> createState() => _ImediaFlightScreenState();
}

class _ImediaFlightScreenState extends State<ImediaFlightScreen> {
  bool _addInsurance = true;
  bool _addExtraBaggage = false;

  late List<Map<String, dynamic>> _deals = [
    {
      'airline': 'Vietnam Airlines',
      'route': 'TP.HCM ➔ Phú Quốc (PQC)',
      'code': 'VN-1823',
      'depart': '07:15',
      'price': 890000,
      'discount': '-15%',
    },
    {
      'airline': 'Singapore Airlines',
      'route': 'TP.HCM ➔ Singapore (SIN)',
      'code': 'SQ-173',
      'depart': '12:20',
      'price': 2350000,
      'discount': '-10%',
    },
    {
      'airline': 'Vietjet Air',
      'route': 'Hà Nội ➔ Đà Nẵng (DAD)',
      'code': 'VJ-512',
      'depart': '16:40',
      'price': 690000,
      'discount': '-20%',
    },
    {
      'airline': 'All Nippon Airways (ANA)',
      'route': 'Hà Nội ➔ Tokyo (NRT)',
      'code': 'NH-898',
      'depart': '23:30',
      'price': 6800000,
      'discount': '-5%',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadLiveDeals();
  }

  Future<void> _loadLiveDeals() async {
    try {
      final rows = await LifestyleVasRemoteDataSource().getFlightDeals();
      if (!mounted || rows.isEmpty) return;
      setState(() {
        _deals = rows.map((p) {
          final meta = Map<String, dynamic>.from((p['metadata'] as Map?) ?? {});
          return {
            'airline': (meta['airline'] ?? p['name'] ?? 'iMedia Partner').toString(),
            'route': (meta['route'] ?? p['name'] ?? '').toString(),
            'code': (p['sku'] ?? '').toString(),
            'depart': (meta['depart'] ?? '08:00').toString(),
            'price': (p['priceVnd'] as num?)?.toInt() ?? 0,
            'discount': (meta['discount'] ?? '-10%').toString(),
          };
        }).toList();
      });
    } catch (_) {
      // Giữ danh mục mặc định khi offline hoặc chạy widget test.
    }
  }

  void _bookDeal(Map<String, dynamic> deal) {
    HapticFeedback.mediumImpact();
    int total = deal['price'] as int;
    if (_addInsurance) total += 55000;
    if (_addExtraBaggage) total += 180000;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        bool isBooking = false;
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFDF9),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Icon(CupertinoIcons.paperplane_fill,
                  size: 54, color: SenThemeTokens.of(ctx).brandPrimary),
              const SizedBox(height: 12),
              Text(
                'ĐẶT VÉ QUA iMEDIA',
                style: AppTypography.titleMedium(
                  color: const Color(0xFF1E293B),
                ).copyWith(fontWeight: FontWeight.w700, fontSize: 17),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Colors.black.withOpacity(0.06), width: 0.5),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Chặng bay', deal['route'] as String),
                    const Divider(height: 16),
                    _buildSummaryRow('Hãng / Chuyến bay',
                        '${deal['airline']} (${deal['code']})'),
                    const Divider(height: 16),
                    _buildSummaryRow('Giờ cất cánh', deal['depart'] as String),
                    if (_addInsurance) ...[
                      const Divider(height: 16),
                      _buildSummaryRow('Bảo hiểm trễ chuyến', '55.000 đ'),
                    ],
                    if (_addExtraBaggage) ...[
                      const Divider(height: 16),
                      _buildSummaryRow('Hành lý thêm 20kg', '180.000 đ'),
                    ],
                    const Divider(height: 16),
                    _buildSummaryRow(
                      'Tổng thanh toán',
                      '${CurrencyFormatter.format(total)} đ',
                      isHighlight: true,
                    ),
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
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isBooking ? null : () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            SenThemeTokens.of(ctx).buttonOutlinedFg,
                        side: BorderSide(
                            color: SenThemeTokens.of(ctx).buttonOutlinedBorder),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text('Hủy'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: isBooking
                          ? null
                          : () async {
                              setModalState(() {
                                isBooking = true;
                                errorText = null;
                              });
                              try {
                                final res = await LifestyleVasRemoteDataSource().bookFlight(
                                  sku: (deal['code'] ?? '').toString(),
                                  addInsurance: _addInsurance,
                                  addExtraBaggage: _addExtraBaggage,
                                );
                                if (ctx.mounted) Navigator.pop(ctx);
                                if (!mounted) return;
                                HapticFeedback.heavyImpact();
                                final orderCode = (res['orderCode'] ?? '').toString();
                                final fulfillment = (res['fulfillment'] as Map?) ?? {};
                                final pnr = (fulfillment['pnr'] ?? '').toString();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'Đặt vé iMedia thành công! Mã đơn $orderCode${pnr.isNotEmpty ? ' • PNR $pnr' : ''}'),
                                    backgroundColor: const Color(0xFF059669),
                                  ),
                                );
                              } catch (e) {
                                if (ctx.mounted) {
                                  setModalState(() {
                                    isBooking = false;
                                    errorText = extractErrorMessage(e);
                                  });
                                }
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor:
                            SenThemeTokens.of(ctx).resolvedElevatedBg,
                        foregroundColor:
                            SenThemeTokens.of(ctx).resolvedElevatedFg,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      child: Text(isBooking ? 'Đang xuất vé...' : 'Thanh toán an toàn',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        );
      },
    );
  }

  Widget _buildSummaryRow(String title, String val,
      {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title,
            style: AppTypography.bodySmall(color: const Color(0xFF64748B))),
        Text(
          val,
          style: TextStyle(
            fontFamily: 'Be Vietnam Pro',
            fontFeatures: const [FontFeature.tabularFigures()],
            fontSize: isHighlight ? 15 : 13,
            fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w600,
            color: isHighlight
                ? SenThemeTokens.of(context).brandPrimaryText
                : const Color(0xFF1E293B),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return Scaffold(
      backgroundColor:
          tokens.isDark ? Colors.transparent : const Color(0xFFFFFDF9),
      appBar: AppBar(
        backgroundColor:
            tokens.isDark ? Colors.transparent : const Color(0xFFFFFDF9),
        elevation: 0,
        leading: GlassBackButton(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.maybePop(context);
          },
        ),
        title: Text(
          'Vé máy bay',
          style: AppTypography.titleMedium(
            color: tokens.isDark
                ? tokens.pageTextPrimary
                : const Color(0xFF1E293B),
          ).copyWith(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: tokens.isDark
                  ? tokens.cardElevatedSurface
                  : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: tokens.isDark
                      ? tokens.cardBorder
                      : Colors.black.withOpacity(0.06),
                  width: 0.5),
            ),
            child: Text(
              'iMedia Travel',
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: tokens.isDark
                      ? tokens.pageTextSecondary
                      : const Color(0xFF334155)),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: VietnamDestinationCarousel()),
          // Banner ưu đãi độc quyền đối tác iMedia
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: tokens.isDark ? tokens.cardSurface : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: tokens.isDark
                          ? tokens.cardBorder
                          : Colors.black.withOpacity(0.06),
                      width: 0.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black
                          .withOpacity(tokens.isDark ? 0.22 : 0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: tokens.buttonSecondaryBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(CupertinoIcons.ticket_fill,
                          color: tokens.brandPrimary, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ƯU ĐÃI ĐỘC QUYỀN iMEDIA',
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: tokens.brandPrimaryText),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Giảm ngay tới 20% các chặng bay hot',
                            style: AppTypography.titleSmall(
                                    color: tokens.isDark
                                        ? tokens.pageTextPrimary
                                        : const Color(0xFF1E293B))
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Áp dụng cho mọi chủ tài khoản Sen Hồng Bank',
                            style: TextStyle(
                                fontSize: 11, color: tokens.pageTextSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Lựa chọn tiện ích bổ trợ
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: tokens.isDark ? tokens.cardSurface : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                      color: tokens.isDark
                          ? tokens.cardBorder
                          : Colors.black.withOpacity(0.06),
                      width: 0.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tiện ích chuyến bay cộng thêm',
                      style: AppTypography.bodySmall(
                              color: tokens.isDark
                                  ? tokens.pageTextPrimary
                                  : const Color(0xFF1E293B))
                          .copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Material(
                      color: Colors.transparent,
                      child: CheckboxListTile(
                        value: _addInsurance,
                        onChanged: (val) =>
                            setState(() => _addInsurance = val ?? false),
                        title: Text(
                            'Bảo hiểm trễ chuyến bay iMedia Care (+55.000 đ)',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tokens.pageTextPrimary)),
                        subtitle: Text(
                            'Tự động bồi thường 500.000 đ/giờ trễ vào tài khoản',
                            style: TextStyle(
                                fontSize: 11, color: tokens.pageTextSecondary)),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: CheckboxListTile(
                        value: _addExtraBaggage,
                        onChanged: (val) =>
                            setState(() => _addExtraBaggage = val ?? false),
                        title: Text(
                            'Mua thêm 20kg hành lý ký gửi (+180.000 đ)',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: tokens.pageTextPrimary)),
                        subtitle: Text(
                            'Tiết kiệm 40% so với mua trực tiếp tại quầy sân bay',
                            style: TextStyle(
                                fontSize: 11, color: tokens.pageTextSecondary)),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Danh sách chặng bay giá tốt iMedia
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text(
                'Top chặng bay giá tốt nhất trong tuần',
                style: AppTypography.bodyMedium(
                        color: tokens.isDark
                            ? tokens.pageTextPrimary
                            : const Color(0xFF1E293B))
                    .copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final deal = _deals[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color:
                            tokens.isDark ? tokens.cardSurface : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: tokens.isDark
                                ? tokens.cardBorder
                                : Colors.black.withOpacity(0.06),
                            width: 0.5),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                      deal['route'] as String,
                                      style: AppTypography.bodyMedium(
                                              color: tokens.isDark
                                                  ? tokens.pageTextPrimary
                                                  : const Color(0xFF1E293B))
                                          .copyWith(
                                              fontWeight: FontWeight.w800),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: tokens.isDark
                                            ? const Color(0xFF3A0C12)
                                            : const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        deal['discount'] as String,
                                        style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: tokens.isDark
                                                ? const Color(0xFFFF858C)
                                                : const Color(0xFFDC2626)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${deal['airline']} • Chuyến ${deal['code']} • Khởi hành ${deal['depart']}',
                                  style: AppTypography.bodySmall(
                                      color: tokens.pageTextSecondary),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${CurrencyFormatter.format(deal['price'])} đ',
                                style: TextStyle(
                                  fontFamily: 'Be Vietnam Pro',
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: tokens.isDark
                                      ? const Color(0xFFFF858C)
                                      : const Color(0xFFDC2626),
                                ),
                              ),
                              const SizedBox(height: 6),
                              FilledButton(
                                onPressed: () => _bookDeal(deal),
                                style: FilledButton.styleFrom(
                                  backgroundColor: SenThemeTokens.of(context)
                                      .resolvedElevatedBg,
                                  foregroundColor: SenThemeTokens.of(context)
                                      .resolvedElevatedFg,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                ),
                                child: const Text('Đặt vé',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
                childCount: _deals.length,
              ),
            ),
          ),

          // Đệm 110dp chống cấn Bottom Bar
          const SliverToBoxAdapter(
            child: SizedBox(height: 110),
          ),
        ],
      ),
    );
  }
}
