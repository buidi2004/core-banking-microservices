import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_carousel_widget/flutter_carousel_widget.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../data/datasources/remote/promotion_remote_datasource.dart';

/// Mô tả một banner khuyến mãi (nội dung từ Backend /promotions/campaigns)
class _PromoData {
  final String badgeText;
  final IconData badgeIcon;
  final String title;
  final String highlightValue;
  final String highlightText;
  final String buttonText;
  final List<Color> gradientColors;
  final Color shadowColor;
  final String route;
  final String imageAsset;
  final Color accentColor;
  final String category;

  const _PromoData({
    required this.badgeText,
    required this.badgeIcon,
    required this.title,
    required this.highlightValue,
    required this.highlightText,
    required this.buttonText,
    required this.gradientColors,
    required this.shadowColor,
    required this.route,
    required this.imageAsset,
    required this.accentColor,
    required this.category,
  });
}

/// Banner quảng cáo có góc bo cong nghệ thuật ("Bẻ cong ảnh dưới" & "Ghép ảnh chéo")
/// Tự động chạy các quảng cáo thương hiệu thời trang & phong cách sống luân phiên
class CurvedPromoBanner extends StatefulWidget {
  final VoidCallback? onRegisterTap;
  final bool isDiagonalSlanted;

  /// Chỉ hiển thị banner của một category (deposit/referral/savings/bills/p2p).
  /// Để null để chạy toàn bộ campaign từ Backend.
  final String? onlyCategory;

  const CurvedPromoBanner({
    super.key,
    this.onRegisterTap,
    this.isDiagonalSlanted = false,
    this.onlyCategory,
  });

  @override
  State<CurvedPromoBanner> createState() => _CurvedPromoBannerState();
}

class _CurvedPromoBannerState extends State<CurvedPromoBanner> {
  // Nội dung banner được tải động từ Backend (/promotions/campaigns) — KHÔNG dùng dữ liệu cứng
  List<_PromoData> _promos = [];
  bool _loadingPromos = true;

  static const Map<String, Map<String, Object>> _campaignVisuals = {
    'deposit': {
      'asset': 'assets/images/banners/clean_visa_banner.png',
      'accent': Color(0xFF38BDF8),
    },
    'referral': {
      'asset': 'assets/images/banners/vietnam_halong_bay.jpg',
      'accent': Color(0xFF2DD4BF),
    },
    'savings': {
      'asset': 'assets/images/banners/clean_stellar_banner.png',
      'accent': Color(0xFFF59E0B),
    },
    'bills': {
      'asset': 'assets/images/banners/clean_jcb_banner.png',
      'accent': Color(0xFF60A5FA),
    },
    'p2p': {
      'asset': 'assets/images/banners/vietnam_phu_quoc.jpg',
      'accent': Color(0xFFA78BFA),
    },
    'default': {
      'asset': 'assets/images/banners/clean_visa_banner.png',
      'accent': Color(0xFFF2B84B),
    },
  };

  @override
  void initState() {
    super.initState();
    _loadCampaignPromos();
  }

  Future<void> _loadCampaignPromos() async {
    try {
      final list = await PromotionRemoteDataSource().getCampaigns();
      if (!mounted) return;
      final mapped = list.map(_campaignToPromo).toList();
      setState(() {
        _promos = widget.onlyCategory == null
            ? mapped
            : mapped.where((p) => p.category == widget.onlyCategory).toList();
        _loadingPromos = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPromos = false);
    }
  }

  Map<String, dynamic> _parseRulesJson(dynamic raw) {
    if (raw is! String || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  _PromoData _campaignToPromo(Map<String, dynamic> c) {
    final rules = _parseRulesJson(c['rulesJson']);
    final category =
        ((rules['category'] as String?) ?? (c['type'] as String? ?? ''))
            .toLowerCase();
    final visual = _campaignVisuals[category] ?? _campaignVisuals['default']!;
    final reward = (c['rewardAmount'] as num?)?.toInt() ?? 0;
    final rewardText = reward >= 1000000
        ? 'THƯỞNG ${(reward / 1000000).toStringAsFixed(1)} TRIỆU'
        : reward > 0
            ? 'THƯỞNG ${(reward / 1000).round()}K'
            : 'ƯU ĐÃI THẬT';
    return _PromoData(
      badgeText: ((rules['badge'] as String?) ?? (c['type'] as String? ?? 'SEN HỒNG'))
          .toUpperCase(),
      badgeIcon: CupertinoIcons.rosette,
      title: ((c['name'] as String?) ?? '').toUpperCase(),
      highlightValue: rewardText,
      highlightText: 'TỪ SEN HỒNG BANK',
      buttonText: ((rules['buttonText'] as String?) ?? 'KHÁM PHÁ').toUpperCase(),
      gradientColors: const [
        Color(0xFFF7FBFF),
        Color(0xF2E6F3FF),
        Color(0x99CBE8FF),
        Color(0x00E0F2FE),
      ],
      shadowColor: AppColors.primary,
      route: (rules['route'] as String?) ?? '/promotions',
      imageAsset: visual['asset'] as String,
      accentColor: visual['accent'] as Color,
      category: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingPromos || _promos.isEmpty) {
      return const SizedBox.shrink();
    }
    if (widget.isDiagonalSlanted) {
      return _buildDiagonalSlantedBanner(context);
    }
    return _buildAutoRunningBanner(context);
  }

  Widget _buildAutoRunningBanner(BuildContext context) {
    return FlutterCarousel.builder(
      itemCount: _promos.length,
      itemBuilder: (context, index, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: _buildSinglePromoCard(context, _promos[index]),
        );
      },
      height: 164,
      viewportFraction: 0.86,
      infinite: true,
      padEnds: true,
      effect: const CarouselEffect.enlarge(factor: 0.08),
      indicator: const CarouselIndicator(
        painter: CircularSlideIndicator(
          style: SlideIndicatorStyle(
            activeColor: AppColors.primary,
            inactiveColor: Color(0xCCFFFFFF),
            radius: 3,
            spacing: 8,
            animated: true,
          ),
        ),
        placement: CarouselIndicatorPlacement.overlay,
        alignment: Alignment.bottomRight,
        margin: EdgeInsets.fromLTRB(0, 0, 14, 10),
      ),
      autoPlay: TickerMode.of(context)
          ? const CarouselAutoPlay(
              interval: Duration(seconds: 4),
              duration: Duration(milliseconds: 650),
              curve: Curves.easeInOutCubic,
            )
          : null,
      edgeAlignment: CarouselEdgeAlignment.center,
    );
  }

  Widget _buildSinglePromoCard(BuildContext context, _PromoData promo) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 164,
        decoration: BoxDecoration(
          color: const Color(0xFFF2F9FF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Colors.white.withOpacity(0.95),
            width: 0.9,
          ),
          boxShadow: [
            BoxShadow(
              color: promo.shadowColor.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            // 1. Ảnh minh họa sản phẩm ngân hàng bên phải
            Positioned.fill(
              child: Image.asset(
                promo.imageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                cacheWidth: 900,
              ),
            ),

            // 2. Lớp phủ trắng ánh xanh trời sáng tinh khiết bên trái tan mượt sang phải
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      promo.gradientColors[0],
                      promo.gradientColors[1],
                      promo.gradientColors[2],
                      promo.gradientColors[3],
                    ],
                    stops: const [0.0, 0.48, 0.74, 1.0],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
              ),
            ),

            // Ánh sáng xanh nhạt nhẹ đồng bộ thương hiệu
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      Colors.white.withOpacity(0.08),
                      Colors.transparent,
                      const Color(0xFFE0F2FE).withOpacity(0.25),
                    ],
                  ),
                ),
              ),
            ),

            // 4. Nội dung chính bên trái
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Tag huy hiệu trắng sáng viền xanh mảnh
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.95),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.primary.withOpacity(0.22),
                              width: 0.7,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(promo.badgeIcon,
                                  color: AppColors.primary, size: 10),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  promo.badgeText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 5),

                        // Tiêu đề chương trình ưu đãi rõ nét trên nền sáng
                        Text(
                          promo.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textPrimaryLight,
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.3,
                          ),
                        ),

                        const SizedBox(height: 4),

                        // Dòng phụ: Huy hiệu xanh nổi bật + chữ xanh rõ nét
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                promo.highlightValue,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                promo.highlightText,
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 7),

                        // Nút hành động (SĂN DEAL NGAY, MỞ THẺ NGAY...)
                        InkWell(
                          onTap: () {
                            if (widget.onRegisterTap != null) {
                              widget.onRegisterTap!();
                            } else {
                              context.push(promo.route);
                            }
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      promo.buttonText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.primary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  const Icon(
                                    CupertinoIcons.arrow_right,
                                    size: 10,
                                    color: AppColors.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Khoảng đệm bên phải (flex 5) để ảnh người thật thời trang hiển thị tự nhiên
                  const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  /// Bố cục Ghép ảnh chéo (Diagonal Slanted Composite Banner)
  /// Khớp chính xác góc nghiêng, dải màu teal-yellow và ảnh ghép chéo người thật du lịch
  Widget _buildDiagonalSlantedBanner(BuildContext context) {
    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 136,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [
              Color(0xFFF6FBFF),
              Color(0xFFE6F3FF),
              Color(0xFFCCE7FF),
              Color(0xFF93D5FF),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: AppColors.infoBorder, width: 0.9),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Stack(
          children: [
            // 1. Dải sóng chéo nền (Diagonal Wave Streaks)
            Positioned.fill(
              child: CustomPaint(
                painter: _DiagonalWaveBackgroundPainter(),
              ),
            ),

            // 2. ẢNH GHÉP CHÉO BÊN PHẢI (Diagonal Photo Card - Người thật du lịch nghỉ dưỡng)
            Positioned(
              right: -10,
              top: -8,
              bottom: -12,
              child: Transform.rotate(
                angle: -0.18,
                child: Container(
                  width: 120,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white,
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        blurRadius: 12,
                        offset: const Offset(-2, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/banners/slanted_travel_photo.jpg',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                          cacheWidth: 420,
                        ),
                        // Gradient trắng xanh nhẹ ở đáy ảnh
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: 38,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.transparent,
                                  Colors.white.withOpacity(0.82),
                                ],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                        // Huy hiệu tag du lịch hè
                        Positioned(
                          bottom: 6,
                          left: 6,
                          right: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.92),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'DU LỊCH HÈ',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                                color: AppColors.brandBlue,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // 3. NỘI DUNG CHÉO BÊN TRÁI (Slanted Typography & Yellow 100K Badge)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 85, 10),
              child: Transform.rotate(
                angle: -0.05,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Badge nhỏ trên đỉnh
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.92),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.infoBorder,
                          width: 0.7,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(CupertinoIcons.gift_fill,
                              color: AppColors.primary, size: 11),
                          SizedBox(width: 3),
                          Text(
                            'ƯU ĐÃI ĐẶC QUYỀN',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),

                    // Tiêu đề: GÓI TIẾT KIỆM rõ nét trên nền sáng
                    const Text(
                      'GÓI TIẾT KIỆM',
                      style: TextStyle(
                        color: AppColors.textPrimaryLight,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),

                    // Dòng huy hiệu: 100K ƯU ĐÃI
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppColors.primary,
                                AppColors.bottomBarOcean,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            '100K',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.92),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppColors.infoBorder,
                              width: 0.6,
                            ),
                          ),
                          child: const Text(
                            'ƯU ĐÃI',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 5),

                    // Nút ĐĂNG KÝ NGAY
                    InkWell(
                      onTap: widget.onRegisterTap,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.18),
                              blurRadius: 5,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'ĐĂNG KÝ NGAY',
                              style: TextStyle(
                                color: AppColors.brandBlue,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                              ),
                            ),
                            SizedBox(width: 3),
                            Icon(
                              CupertinoIcons.arrow_right,
                              size: 9.5,
                              color: AppColors.brandBlue,
                            ),
                          ],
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
      ),
    );
  }
}

/// CustomPainter vẽ các dải sóng và vệt sáng chéo cho banner ghép ảnh chéo
class _DiagonalWaveBackgroundPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = Colors.white.withOpacity(0.40)
      ..style = PaintingStyle.fill;

    final path1 = Path();
    path1.moveTo(0, size.height * 0.3);
    path1.lineTo(size.width * 0.85, 0);
    path1.lineTo(size.width, 0);
    path1.lineTo(size.width, size.height * 0.7);
    path1.lineTo(0, size.height);
    path1.close();
    canvas.drawPath(path1, paint1);

    final paint2 = Paint()
      ..color = Colors.white.withOpacity(0.55)
      ..style = PaintingStyle.fill;

    final path2 = Path();
    path2.moveTo(size.width * 0.25, size.height);
    path2.lineTo(size.width * 0.95, size.height * 0.25);
    path2.lineTo(size.width, size.height * 0.35);
    path2.lineTo(size.width * 0.45, size.height);
    path2.close();
    canvas.drawPath(path2, paint2);

    final circlePaint = Paint()
      ..color = AppColors.primary.withOpacity(0.08)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
        Offset(size.width * 0.15, size.height * 0.85), 55, circlePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
