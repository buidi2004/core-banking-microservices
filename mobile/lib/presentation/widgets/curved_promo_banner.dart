import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_carousel_widget/flutter_carousel_widget.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/sen_theme_tokens.dart';
import '../../data/datasources/remote/promotion_remote_datasource.dart';
import 'banner_image_helper.dart';
import 'sen_skeleton.dart';

/// Mô tả một banner khuyến mãi (nội dung từ Backend /promotions/campaigns)
class _PromoData {
  final String badgeText;
  final String title;
  final String highlightValue;
  final String buttonText;
  final String route;
  final String imageAsset;
  final String fallbackAsset;
  final String category;
  final String placement;

  const _PromoData({
    required this.badgeText,
    required this.title,
    required this.highlightValue,
    required this.buttonText,
    required this.route,
    required this.imageAsset,
    required this.fallbackAsset,
    required this.category,
    required this.placement,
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

class _CurvedPromoBannerState extends State<CurvedPromoBanner>
    with WidgetsBindingObserver {
  // Nội dung banner được tải động từ Backend (/promotions/campaigns) — KHÔNG dùng dữ liệu cứng
  List<_PromoData> _promos = [];
  bool _loadingPromos = true;
  bool _lifecycleResumed = true;

  static const Map<String, Map<String, Object>> _campaignVisuals = {
    'deposit': {
      'asset': 'assets/images/banners/clean_visa_banner.webp',
    },
    'referral': {
      'asset': 'assets/images/banners/vietnam_halong_bay.jpg',
    },
    'savings': {
      'asset': 'assets/images/banners/clean_stellar_banner.webp',
    },
    'bills': {
      'asset': 'assets/images/banners/clean_jcb_banner.webp',
    },
    'p2p': {
      'asset': 'assets/images/banners/vietnam_phu_quoc.jpg',
    },
    'default': {
      'asset': 'assets/images/banners/clean_visa_banner.webp',
    },
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PromotionRemoteDataSource.campaignsRevision.addListener(_onCampaignsChanged);
    final cached = PromotionRemoteDataSource.cachedCampaignsSync;
    if (cached != null) {
      _promos = _mapCampaigns(cached);
      _loadingPromos = false;
    } else {
      _loadCampaignPromos();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final resumed = state == AppLifecycleState.resumed;
    if (resumed == _lifecycleResumed) return;
    _lifecycleResumed = resumed;
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PromotionRemoteDataSource.campaignsRevision.removeListener(_onCampaignsChanged);
    super.dispose();
  }

  void _onCampaignsChanged() {
    if (!mounted) return;
    _loadCampaignPromos(forceRefresh: true);
  }

  List<_PromoData> _mapCampaigns(List<Map<String, dynamic>> list) {
    return list.map(_campaignToPromo).where((p) {
      if (widget.onlyCategory != null && p.category != widget.onlyCategory) {
        return false;
      }
      if (widget.isDiagonalSlanted) {
        return p.placement == 'ALL' ||
            p.placement == 'HOME_SLANTED' ||
            p.placement == 'HOME_CAROUSEL';
      }
      return p.placement == 'ALL' || p.placement == 'HOME_CAROUSEL';
    }).toList();
  }

  Future<void> _loadCampaignPromos({bool forceRefresh = false}) async {
    try {
      final list = await PromotionRemoteDataSource()
          .getCampaigns(forceRefresh: forceRefresh);
      if (!mounted) return;
      final mapped = _mapCampaigns(list);
      setState(() {
        _promos = mapped;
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
    final category = ((c['category'] as String?) ??
            (rules['category'] as String?) ??
            (c['type'] as String? ?? ''))
        .toLowerCase();
    final visual = _campaignVisuals[category] ?? _campaignVisuals['default']!;
    final fallbackAsset = visual['asset'] as String;
    final rawImageUrl = ((c['imageUrl'] as String?) ??
            (rules['imagePath'] as String?) ??
            '')
        .trim();
    final imageAsset = rawImageUrl.isNotEmpty ? rawImageUrl : fallbackAsset;
    final reward = (c['rewardAmount'] as num?)?.toInt() ?? 0;
    final rewardText = reward >= 1000000
        ? 'THƯỞNG ${(reward / 1000000).toStringAsFixed(1)} TRIỆU'
        : reward > 0
            ? 'THƯỞNG ${(reward / 1000).round()}K'
            : 'ƯU ĐÃI THẬT';
    final badgeRaw = (c['badgeText'] as String?) ??
        (rules['badge'] as String?) ??
        (c['type'] as String? ?? 'SEN HỒNG');
    final buttonRaw = (c['buttonText'] as String?) ??
        (rules['buttonText'] as String?) ??
        'KHÁM PHÁ';
    final routeRaw = (c['targetRoute'] as String?) ??
        (rules['route'] as String?) ??
        '/promotions';
    final placementRaw =
        ((c['placement'] as String?) ?? 'ALL').trim().toUpperCase();

    return _PromoData(
      badgeText: badgeRaw.trim().isNotEmpty
          ? badgeRaw.trim().toUpperCase()
          : 'SEN HỒNG',
      title: ((c['name'] as String?) ?? '').toUpperCase(),
      highlightValue: rewardText,
      buttonText: buttonRaw.trim().isNotEmpty
          ? buttonRaw.trim().toUpperCase()
          : 'KHÁM PHÁ',
      route: routeRaw.trim().isNotEmpty ? routeRaw.trim() : '/promotions',
      imageAsset: imageAsset,
      fallbackAsset: fallbackAsset,
      category: category,
      placement: placementRaw.isNotEmpty ? placementRaw : 'ALL',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingPromos) {
      return SenBannerSkeleton(
        height: widget.isDiagonalSlanted ? 148 : 180,
        margin: widget.isDiagonalSlanted
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(16, 4, 16, 12),
      );
    }
    if (_promos.isEmpty) {
      return const SizedBox.shrink();
    }
    if (widget.isDiagonalSlanted) {
      _PromoData? slantedPromo;
      for (final p in _promos) {
        if (p.placement == 'HOME_SLANTED') {
          slantedPromo = p;
          break;
        }
      }
      return _buildDiagonalSlantedBanner(context, slantedPromo);
    }
    return _buildAutoRunningBanner(context);
  }

  Widget _buildAutoRunningBanner(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    final hasMultiple = _promos.length > 1;
    return FlutterCarousel.builder(
      itemCount: _promos.length,
      itemBuilder: (context, index, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
          child: _buildSinglePromoCard(context, _promos[index]),
        );
      },
      height: 180,
      viewportFraction: hasMultiple ? 0.86 : 0.92,
      infinite: hasMultiple,
      padEnds: true,
      effect: const CarouselEffect.enlarge(factor: 0.08),
      indicator: CarouselIndicator(
        painter: CircularSlideIndicator(
          style: SlideIndicatorStyle(
            activeColor: tokens.brandPrimary,
            inactiveColor: const Color(0xCCFFFFFF),
            radius: 3,
            spacing: 8,
            animated: true,
          ),
        ),
        placement: CarouselIndicatorPlacement.overlay,
        alignment: Alignment.bottomRight,
        margin: const EdgeInsets.fromLTRB(0, 0, 14, 22),
      ),
      autoPlay: (hasMultiple &&
              _lifecycleResumed &&
              TickerMode.of(context) &&
              !AppMotion.isReduceMotion(context))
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
    final tokens = SenThemeTokens.of(context);

    void handlePromoTap() {
      if (widget.onRegisterTap != null) {
        widget.onRegisterTap!();
      } else {
        navigateBannerRoute(context, promo.route);
      }
    }

    const cardRadius = BorderRadius.all(Radius.circular(20));
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: promo.title.isNotEmpty ? promo.title : 'Banner khuyến mãi',
        child: Container(
          height: 164,
          decoration: BoxDecoration(
            color: tokens.meshColors[1],
            borderRadius: cardRadius,
            boxShadow: [
              BoxShadow(
                color: tokens.buttonShadow.withValues(alpha: 0.12),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: cardRadius,
            border: Border.all(
              color: Colors.black.withValues(alpha: 0.06),
              width: 0.6,
            ),
          ),
          child: ClipRRect(
            borderRadius: cardRadius,
            child: Stack(
              children: [
                // Hiển thị toàn bộ ảnh banner sạch từ Web CMS (không chữ, không lớp phủ mờ)
                Positioned.fill(
                  child: buildBannerImage(
                    promo.imageAsset,
                    fallbackAsset: promo.fallbackAsset,
                    fit: BoxFit.cover,
                    alignment: Alignment.center,
                    cacheWidth: 900,
                  ),
                ),
                Positioned.fill(
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: cardRadius,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      borderRadius: cardRadius,
                      onTap: handlePromoTap,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Bố cục Ghép ảnh chéo (Diagonal Slanted Composite Banner)
  /// Hỗ trợ hiển thị campaign có `placement == 'HOME_SLANTED'` hoặc giữ giao diện mặc định khi có dữ liệu
  Widget _buildDiagonalSlantedBanner(BuildContext context, [_PromoData? slantedPromo]) {
    final tokens = SenThemeTokens.of(context);
    final badgeLabel = slantedPromo?.badgeText ?? 'ƯU ĐÃI ĐẶC QUYỀN';
    final titleLabel = slantedPromo?.title ?? 'GÓI TIẾT KIỆM';
    final highlightPill = slantedPromo != null
        ? slantedPromo.highlightValue.replaceFirst('THƯỞNG ', '')
        : '100K';
    final ctaLabel = slantedPromo?.buttonText ?? 'ĐĂNG KÝ NGAY';
    final imageSrc = slantedPromo?.imageAsset ?? 'assets/images/banners/slanted_travel_photo.jpg';
    void handleSlantedTap() {
      if (slantedPromo != null) {
        navigateBannerRoute(context, slantedPromo.route);
      } else {
        widget.onRegisterTap?.call();
      }
    }

    const slantedRadius = BorderRadius.all(Radius.circular(22));
    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: handleSlantedTap,
        child: Container(
          height: 136,
          decoration: BoxDecoration(
            borderRadius: slantedRadius,
            gradient: LinearGradient(
              colors: [
                tokens.meshColors[0],
                tokens.meshColors[1],
                Color.lerp(
                  tokens.meshColors[2],
                  tokens.brandPrimaryLight,
                  0.14,
                )!,
                Color.lerp(
                  tokens.meshColors[2],
                  tokens.accentGlow,
                  0.28,
                )!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: tokens.buttonShadow.withValues(alpha: 0.16),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: slantedRadius,
            border: Border.all(
              color: tokens.buttonOutlinedBorder.withValues(alpha: 0.28),
              width: 0.9,
            ),
          ),
          child: ClipRRect(
            borderRadius: slantedRadius,
            child: Stack(
              children: [
              // 1. Dải sóng chéo nền (Diagonal Wave Streaks) đồng bộ chủ đề
              Positioned.fill(
                child: CustomPaint(
                  painter: _DiagonalWaveBackgroundPainter(
                    accentColor: tokens.brandPrimary,
                    glowColor: tokens.accentGlow,
                  ),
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
                          buildBannerImage(
                            imageSrc,
                            fallbackAsset: 'assets/images/banners/slanted_travel_photo.jpg',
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
                              child: Text(
                                'DU LỊCH HÈ',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                  color: tokens.brandPrimaryText,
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
                            color: tokens.buttonOutlinedBorder
                                .withValues(alpha: 0.30),
                            width: 0.7,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(CupertinoIcons.gift_fill,
                                color: tokens.brandPrimaryText, size: 11),
                            const SizedBox(width: 3),
                            Text(
                              badgeLabel,
                              style: TextStyle(
                                color: tokens.brandPrimaryText,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),

                      // Tiêu đề: GÓI TIẾT KIỆM hoặc từ campaign HOME_SLANTED
                      Text(
                        titleLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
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
                            decoration: tokens.primaryButtonDecoration(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              highlightPill,
                              style: TextStyle(
                                color: tokens.primaryButtonForeground(),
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
                                color: tokens.buttonOutlinedBorder
                                    .withValues(alpha: 0.35),
                                width: 0.6,
                              ),
                            ),
                            child: Text(
                              'ƯU ĐÃI',
                              style: TextStyle(
                                color: tokens.brandPrimaryText,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 5),

                      // Nút ĐĂNG KÝ NGAY
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: handleSlantedTap,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: tokens.primaryButtonDecoration(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                ctaLabel,
                                style: TextStyle(
                                  color: tokens.primaryButtonForeground(),
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                CupertinoIcons.arrow_right,
                                size: 9.5,
                                color: tokens.primaryButtonForeground(),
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
      ),
    );
  }
}

/// CustomPainter vẽ các dải sóng và vệt sáng chéo cho banner ghép ảnh chéo theo chủ đề
class _DiagonalWaveBackgroundPainter extends CustomPainter {
  final Color accentColor;
  final Color glowColor;

  const _DiagonalWaveBackgroundPainter({
    required this.accentColor,
    required this.glowColor,
  });

  static final Paint _paint1 = Paint()
    ..color = Colors.white.withValues(alpha: 0.40)
    ..style = PaintingStyle.fill;
  static final Paint _paint2 = Paint()
    ..color = Colors.white.withValues(alpha: 0.55)
    ..style = PaintingStyle.fill;
  static final Paint _circlePaint = Paint()..style = PaintingStyle.fill;
  static final Paint _glowPaint = Paint()..style = PaintingStyle.fill;

  @override
  void paint(Canvas canvas, Size size) {
    final path1 = Path()
      ..moveTo(0, size.height * 0.3)
      ..lineTo(size.width * 0.85, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.7)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path1, _paint1);

    final path2 = Path()
      ..moveTo(size.width * 0.25, size.height)
      ..lineTo(size.width * 0.95, size.height * 0.25)
      ..lineTo(size.width, size.height * 0.35)
      ..lineTo(size.width * 0.45, size.height)
      ..close();
    canvas.drawPath(path2, _paint2);

    _circlePaint.color = accentColor.withValues(alpha: 0.09);
    canvas.drawCircle(
        Offset(size.width * 0.15, size.height * 0.85), 55, _circlePaint);

    _glowPaint.color = glowColor.withValues(alpha: 0.10);
    canvas.drawCircle(
        Offset(size.width * 0.78, size.height * 0.18), 42, _glowPaint);
  }

  @override
  bool shouldRepaint(covariant _DiagonalWaveBackgroundPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.glowColor != glowColor;
}
