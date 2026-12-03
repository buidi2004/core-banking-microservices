import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/widgets/van_so_games.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/widgets/van_so_painters.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_destination_carousel.dart';

import '../../widgets/glass_back_button.dart';

enum _GameCategory {
  all('Tất cả (8)'),
  iching('Quẻ Dịch'),
  wheel('Vòng Quay'),
  numbers('Quay Số'),
  dice('Xúc Xắc'),
  bamboo('Xin Xăm'),
  envelope('Lì Xì'),
  cards('Thẻ Bài'),
  tree('Cây Lộc');

  const _GameCategory(this.label);
  final String label;
}

/// Màn hình Vận Số & Phong Thủy Tài Lộc - Xem ngày hoàng đạo, giờ tài lộc,
/// bản mệnh hợp số đẹp & đấu trường 8 trò chơi may mắn tương tác 3D.
class VanSoScreen extends StatefulWidget {
  const VanSoScreen({super.key});

  @override
  State<VanSoScreen> createState() => _VanSoScreenState();
}

class _VanSoScreenState extends State<VanSoScreen>
    with SingleTickerProviderStateMixin {
  int _selectedBirthYear = 1992;
  int _luckPoints = 0;
  int _gamesPlayed = 0;
  _GameCategory _selectedCategory = _GameCategory.all;

  // Kim la bàn vật lý SpringSimulation hướng Tài Thần (Chính Đông = pi/2)
  late final AnimationController _compassCtrl = AnimationController.unbounded(
    vsync: this,
    value: math.pi * 0.5,
  );
  double _compassTargetAngle = math.pi * 0.5;
  bool _initialCompassAnimated = false;

  final List<int> _years = List.generate(45, (i) => 1970 + i);
  static const _quickYears = [1988, 1990, 1992, 1995, 1998, 2000];

  static const _canList = [
    'Canh',
    'Tân',
    'Nhâm',
    'Quý',
    'Giáp',
    'Ất',
    'Bính',
    'Đinh',
    'Mậu',
    'Kỷ',
  ];
  static const _chiList = [
    'Thân',
    'Dậu',
    'Tuất',
    'Hợi',
    'Tý',
    'Sửu',
    'Dần',
    'Mão',
    'Thìn',
    'Tỵ',
    'Ngọ',
    'Mùi',
  ];

  final Map<int, Map<String, dynamic>> _menhData = {
    1988: {
      'canChi': 'Mậu Thìn',
      'menh': 'Đại Lâm Mộc',
      'numbers': '3, 4, 1',
      'colors': 'Xanh lục, Xanh lam',
      'element': 'Mộc',
    },
    1989: {
      'canChi': 'Kỷ Tỵ',
      'menh': 'Đại Lâm Mộc',
      'numbers': '3, 4, 1',
      'colors': 'Xanh lục, Đen',
      'element': 'Mộc',
    },
    1990: {
      'canChi': 'Canh Ngọ',
      'menh': 'Lộ Bàng Thổ',
      'numbers': '2, 5, 8, 9',
      'colors': 'Vàng, Nâu, Đỏ',
      'element': 'Thổ',
    },
    1991: {
      'canChi': 'Tân Mùi',
      'menh': 'Lộ Bàng Thổ',
      'numbers': '2, 5, 8, 9',
      'colors': 'Vàng, Nâu, Cam',
      'element': 'Thổ',
    },
    1992: {
      'canChi': 'Nhâm Thân',
      'menh': 'Kiếm Phong Kim',
      'numbers': '6, 7, 2, 8',
      'colors': 'Trắng, Xám, Vàng',
      'element': 'Kim',
    },
    1993: {
      'canChi': 'Quý Dậu',
      'menh': 'Kiếm Phong Kim',
      'numbers': '6, 7, 2, 8',
      'colors': 'Trắng, Ánh kim',
      'element': 'Kim',
    },
    1994: {
      'canChi': 'Giáp Tuất',
      'menh': 'Sơn Đầu Hỏa',
      'numbers': '9, 3, 4',
      'colors': 'Đỏ, Tím, Xanh lá',
      'element': 'Hỏa',
    },
    1995: {
      'canChi': 'Ất Hợi',
      'menh': 'Sơn Đầu Hỏa',
      'numbers': '9, 3, 4',
      'colors': 'Đỏ, Hồng, Xanh lá',
      'element': 'Hỏa',
    },
    1996: {
      'canChi': 'Bính Tý',
      'menh': 'Giản Hạ Thủy',
      'numbers': '1, 6, 7',
      'colors': 'Xanh dương, Trắng, Đen',
      'element': 'Thủy',
    },
    1997: {
      'canChi': 'Đinh Sửu',
      'menh': 'Giản Hạ Thủy',
      'numbers': '1, 6, 7',
      'colors': 'Xanh biển, Trắng bạc',
      'element': 'Thủy',
    },
    1998: {
      'canChi': 'Mậu Dần',
      'menh': 'Thành Đầu Thổ',
      'numbers': '2, 5, 8, 9',
      'colors': 'Nâu đất, Vàng kim',
      'element': 'Thổ',
    },
    1999: {
      'canChi': 'Kỷ Mão',
      'menh': 'Thành Đầu Thổ',
      'numbers': '2, 5, 8, 9',
      'colors': 'Vàng sẫm, Đỏ nhạt',
      'element': 'Thổ',
    },
    2000: {
      'canChi': 'Canh Thìn',
      'menh': 'Bạch Lạp Kim',
      'numbers': '6, 7, 2, 8',
      'colors': 'Trắng, Ghi xám',
      'element': 'Kim',
    },
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialCompassAnimated) {
      _initialCompassAnimated = true;
      if (!AppMotion.isReduceMotion(context)) {
        _compassCtrl.value = -math.pi * 0.85;
        _compassCtrl.animateWith(
          SpringSimulation(
            AppMotion.gentleSpring,
            _compassCtrl.value,
            _compassTargetAngle,
            2.4,
          ),
        );
      }
    }
  }

  Map<String, dynamic> _resolveMenhInfo(int year) {
    final exact = _menhData[year];
    if (exact != null) return exact;

    final canChi = '${_canList[year % 10]} ${_chiList[year % 12]}';
    final napAmBucket = ((year - 1924) ~/ 2) % 5;
    switch (napAmBucket) {
      case 0:
        return {
          'canChi': canChi,
          'menh': 'Hải Trung Kim',
          'numbers': '6, 7, 2, 8',
          'colors': 'Trắng, Vàng ánh kim',
          'element': 'Kim',
        };
      case 1:
        return {
          'canChi': canChi,
          'menh': 'Lư Trung Hỏa',
          'numbers': '9, 3, 4',
          'colors': 'Đỏ, Cam, Xanh lá',
          'element': 'Hỏa',
        };
      case 2:
        return {
          'canChi': canChi,
          'menh': 'Đại Lâm Mộc',
          'numbers': '3, 4, 1',
          'colors': 'Xanh lục, Xanh dương',
          'element': 'Mộc',
        };
      case 3:
        return {
          'canChi': canChi,
          'menh': 'Lộ Bàng Thổ',
          'numbers': '2, 5, 8, 9',
          'colors': 'Vàng đất, Nâu trầm',
          'element': 'Thổ',
        };
      default:
        return {
          'canChi': canChi,
          'menh': 'Giản Hạ Thủy',
          'numbers': '1, 6, 7',
          'colors': 'Xanh biển, Bạc trắng',
          'element': 'Thủy',
        };
    }
  }

  String get _luckRankLabel {
    if (_luckPoints >= 250) return 'Đại Cát Vượng Tài';
    if (_luckPoints >= 140) return 'Hưng Thịnh';
    if (_luckPoints >= 50) return 'Tài Lộc Khởi Sắc';
    return 'Khai Mở Vận Khí';
  }

  IconData get _luckRankIcon {
    if (_luckPoints >= 250) return CupertinoIcons.sun_max_fill;
    if (_luckPoints >= 140) return CupertinoIcons.sparkles;
    if (_luckPoints >= 50) return CupertinoIcons.star_fill;
    return CupertinoIcons.flame_fill;
  }

  @override
  void dispose() {
    _compassCtrl.dispose();
    super.dispose();
  }

  void _spinCompass() {
    HapticFeedback.selectionClick();
    if (AppMotion.isDisableAnimations(context) ||
        AppMotion.isReduceMotion(context)) {
      _compassTargetAngle += math.pi * 2;
      _compassCtrl.value = _compassTargetAngle;
      return;
    }
    _compassTargetAngle += math.pi * 2;
    _compassCtrl.animateWith(
      SpringSimulation(
        AppMotion.gentleSpring,
        _compassCtrl.value,
        _compassTargetAngle,
        4.2,
      ),
    );
  }

  void _onGameReward(int points) {
    setState(() {
      _luckPoints += points;
      _gamesPlayed += 1;
    });
  }

  void _openLuckyAccount() {
    context.push('/lucky-account');
  }

  bool _shouldShowGame(_GameCategory category) {
    return _selectedCategory == _GameCategory.all ||
        _selectedCategory == category;
  }

  @override
  Widget build(BuildContext context) {
    final info = _resolveMenhInfo(_selectedBirthYear);
    final luckyDigits = info['numbers'] as String;
    final elementName = info['element'] as String;
    final reduce = AppMotion.isReduceMotion(context);
    final switchDur = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFFFFDF9),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFFDF9),
        elevation: 0,
        leading: GlassBackButton(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.maybePop(context);
          },
        ),
        title: Text(
          'Vận Số & Phong Thủy',
          style: AppTypography.titleMedium(
            color: AppColors.textPrimaryLight,
          ).copyWith(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: SoftPressScale(
              onTap: _spinCompass,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFF59E0B),
                    width: 0.6,
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      CupertinoIcons.sun_max_fill,
                      size: 14,
                      color: Color(0xFF92400E),
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Hoàng Đạo',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Lớp ánh sáng nền tinh tế phía sau các thẻ kính (không chặn touch/semantics)
          const Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: _AmbientPhongThuyAura(),
              ),
            ),
          ),
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Card Khí vận hôm nay dùng Kính Mờ 3 lớp (SoftFrostedGlassPanel)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: SoftFrostedGlassPanel(
                    blurSigma: 14,
                    tintColor: const Color(0xEBFFFFFF),
                    borderColor: const Color(0xCCFFFFFF),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'LỊCH VẠN NIÊN HÔM NAY',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF92400E),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Ngày Bính Thìn • Tháng Mậu Tuất',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimaryLight,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Semantics(
                              button: true,
                              label: 'Xoay la bàn hướng Tài Thần',
                              child: SoftPressScale(
                                onTap: _spinCompass,
                                spring: AppMotion.bouncySpring,
                                child: AnimatedBuilder(
                                  animation: _compassCtrl,
                                  builder: (context, _) {
                                    return RepaintBoundary(
                                      child: SizedBox(
                                        width: 52,
                                        height: 52,
                                        child: CustomPaint(
                                          painter: FengShuiCompassPainter(
                                            needleAngleRadians:
                                                _compassCtrl.value,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 0.88),
                          duration: AppMotion.durationFor(
                            context,
                            const Duration(milliseconds: 900),
                            reduced: AppMotion.fadeDuration,
                          ),
                          curve: AppMotion.enterCurve,
                          builder: (context, val, _) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Khí vận tài lộc',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSecondaryLight,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        '${(val * 100).round()}/100 • Đại Cát',
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: Color(0xFF166534),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: LinearProgressIndicator(
                                    value: val,
                                    minHeight: 7,
                                    backgroundColor: const Color(0xFFF1F5F9),
                                    valueColor:
                                        const AlwaysStoppedAnimation<Color>(
                                      Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                        const Divider(height: 22),
                        _buildFengShuiRow(
                          'Trực ngày',
                          'Trực Khai (Rất tốt cho mở hàng, khai trương, mở sổ tiết kiệm)',
                        ),
                        const SizedBox(height: 8),
                        _buildFengShuiRow(
                          'Giờ tốt xuất tiền',
                          'Thìn (7-9h), Tỵ (9-11h), Thân (15-17h), Dậu (17-19h)',
                        ),
                        const SizedBox(height: 8),
                        _buildFengShuiRow(
                          'Hướng đón Tài Thần',
                          'Chính Đông (Chạm la bàn phía trên để hiệu chỉnh)',
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Khối Tra cứu Cung Mệnh & Con số tài lộc theo năm sinh
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.06),
                        width: 0.6,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AnimatedSwitcher(
                              duration: switchDur,
                              switchInCurve: AppMotion.enterCurve,
                              transitionBuilder: (w, anim) => reduce
                                  ? FadeTransition(opacity: anim, child: w)
                                  : ScaleTransition(
                                      scale: anim,
                                      child: FadeTransition(
                                          opacity: anim, child: w),
                                    ),
                              child: SizedBox(
                                key: ValueKey(elementName),
                                width: 34,
                                height: 34,
                                child: CustomPaint(
                                  painter: ElementEmblemPainter(
                                    element: elementName,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Bản Mệnh & Số Tài Lộc',
                                style: AppTypography.titleSmall(
                                  color: AppColors.textPrimaryLight,
                                ).copyWith(fontWeight: FontWeight.w700),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: DropdownButton<int>(
                                value: _selectedBirthYear,
                                underline: const SizedBox(),
                                isDense: true,
                                style: const TextStyle(
                                  fontFamily: 'Be Vietnam Pro',
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                  color: AppColors.textPrimaryLight,
                                ),
                                items: _years
                                    .map(
                                      (y) => DropdownMenuItem(
                                        value: y,
                                        child: Text('$y'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    HapticFeedback.selectionClick();
                                    setState(() => _selectedBirthYear = val);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: _quickYears.map((y) {
                              final active = y == _selectedBirthYear;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: SoftPressScale(
                                  child: InkWell(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedBirthYear = y);
                                    },
                                    borderRadius: BorderRadius.circular(999),
                                    child: AnimatedContainer(
                                      duration: AppMotion.durationFor(
                                        context,
                                        AppMotion.fadeDuration,
                                      ),
                                      curve: AppMotion.standardCurve,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? SenThemeTokens.of(context)
                                                .chipSelectedBg
                                            : const Color(0xFFF8FAFC),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: active
                                              ? SenThemeTokens.of(context)
                                                  .chipSelectedBorder
                                              : const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      child: Text(
                                        '$y',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: active
                                              ? SenThemeTokens.of(context)
                                                  .chipSelectedFg
                                              : AppColors.textSecondaryLight,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        AnimatedSwitcher(
                          duration: switchDur,
                          switchInCurve: AppMotion.enterCurve,
                          switchOutCurve: AppMotion.exitCurve,
                          transitionBuilder: (w, anim) => reduce
                              ? FadeTransition(opacity: anim, child: w)
                              : FadeTransition(
                                  opacity: anim,
                                  child: SlideTransition(
                                    position: Tween<Offset>(
                                      begin: const Offset(0, 0.05),
                                      end: Offset.zero,
                                    ).animate(anim),
                                    child: w,
                                  ),
                                ),
                          child: Container(
                            key: ValueKey(_selectedBirthYear),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Can Chi / Ngũ Hành',
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.bodySmall(
                                          color: AppColors.textSecondaryLight,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        '${info['canChi']} • Mệnh ${info['menh']}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimaryLight,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.right,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Con số tài lộc hợp mệnh',
                                        style: AppTypography.bodySmall(
                                          color: AppColors.textSecondaryLight,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          luckyDigits,
                                          style: const TextStyle(
                                            fontFamily: 'Be Vietnam Pro',
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: Color(0xFF78350F),
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 16),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  runSpacing: 8,
                                  children: [
                                    SizedBox(
                                      width: 170,
                                      child: Text(
                                        'Màu sắc may mắn sinh tài',
                                        style: AppTypography.bodySmall(
                                          color: AppColors.textSecondaryLight,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      info['colors'] as String,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimaryLight,
                                        fontSize: 12,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.right,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: SoftPressScale(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                _openLuckyAccount();
                              },
                              icon: const Icon(CupertinoIcons.sparkles,
                                  size: 16),
                              label: const Text('Mở tài khoản số đẹp hợp mệnh'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: SenThemeTokens.of(context)
                                    .buttonOutlinedFg,
                                side: BorderSide(
                                  color: SenThemeTokens.of(context)
                                      .buttonOutlinedBorder,
                                ),
                                minimumSize: const Size.fromHeight(46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Thanh Tích Lộc Kính Mờ (SoftFrostedGlassPanel) & Bộ lọc 8 trò chơi
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SoftFrostedGlassPanel(
                        borderRadius: 18,
                        blurSigma: 12,
                        tintColor: SenThemeTokens.of(context)
                            .buttonSecondaryBg
                            .withValues(alpha: 0.92),
                        opaqueFallbackColor:
                            SenThemeTokens.of(context).buttonSecondaryBg,
                        borderColor: SenThemeTokens.of(context)
                            .brandPrimary
                            .withValues(alpha: 0.25),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: AppMorphIcon(
                                icon: _luckRankIcon,
                                size: 20,
                                color: const Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Đấu Trường Trò Chơi May Mắn',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimaryLight,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$_luckRankLabel • $_gamesPlayed lượt chơi hôm nay',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: SenThemeTokens.of(context)
                                          .brandPrimaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TweenAnimationBuilder<int>(
                              tween: IntTween(begin: 0, end: _luckPoints),
                              duration: AppMotion.durationFor(
                                context,
                                AppMotion.longDuration,
                              ),
                              curve: AppMotion.enterCurve,
                              builder: (context, pts, _) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: SenThemeTokens.of(context)
                                          .brandPrimary
                                          .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    '$pts Lộc',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: SenThemeTokens.of(context)
                                          .brandPrimaryText,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: _GameCategory.values.map((cat) {
                            final selected = _selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: SoftPressScale(
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedCategory = cat);
                                    },
                                    borderRadius: BorderRadius.circular(999),
                                    child: AnimatedContainer(
                                      duration: AppMotion.durationFor(
                                        context,
                                        AppMotion.fadeDuration,
                                      ),
                                      curve: AppMotion.standardCurve,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? SenThemeTokens.of(context)
                                                .chipSelectedBg
                                            : Colors.white,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color: selected
                                              ? SenThemeTokens.of(context)
                                                  .chipSelectedBorder
                                              : const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Text(
                                        cat.label,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? SenThemeTokens.of(context)
                                                  .chipSelectedFg
                                              : AppColors.textPrimaryLight,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Danh sách 8 trò chơi tương tác (lazy SliverList giữ state khi cuộn)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    if (_shouldShowGame(_GameCategory.iching)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('iching-${_selectedCategory.name}'),
                        index: 0,
                        child: IChingCoinTossCard(
                          onRewardPoints: _onGameReward,
                          onOpenLuckyAccount: _openLuckyAccount,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.wheel)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('wheel-${_selectedCategory.name}'),
                        index: 1,
                        child: LuckyWheelGameCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.numbers)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('numbers-${_selectedCategory.name}'),
                        index: 2,
                        child: LuckySlotNumbersCard(
                          menhLuckyDigits: luckyDigits,
                          onRewardPoints: _onGameReward,
                          onOpenLuckyAccount: _openLuckyAccount,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.dice)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('dice-${_selectedCategory.name}'),
                        index: 3,
                        child: ElementDiceGameCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.bamboo)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('bamboo-${_selectedCategory.name}'),
                        index: 4,
                        child: BambooFortuneTubeCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.envelope)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('envelope-${_selectedCategory.name}'),
                        index: 5,
                        child: LuckyEnvelopeGameCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.cards)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('cards-${_selectedCategory.name}'),
                        index: 6,
                        child: TarotFlipCardsGameCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_shouldShowGame(_GameCategory.tree)) ...[
                      SoftStaggerEntrance(
                        key: ValueKey('tree-${_selectedCategory.name}'),
                        index: 7,
                        child: GoldenTreeShakeCard(
                          onRewardPoints: _onGameReward,
                        ),
                      ),
                    ],
                  ]),
                ),
              ),

              // Carousel điểm đến Việt Nam nằm gọn phía dưới khu trò chơi
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: VietnamDestinationCarousel(),
                ),
              ),

              // Đệm 110dp chống cấn Bottom Bar
              const SliverToBoxAdapter(
                child: SizedBox(height: 110),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFengShuiRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondaryLight,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimaryLight,
            ),
          ),
        ),
      ],
    );
  }
}

/// Quầng sáng dịu nhẹ làm nền cho hiệu ứng kính mờ quang học `SoftFrostedGlassPanel`.
class _AmbientPhongThuyAura extends StatelessWidget {
  const _AmbientPhongThuyAura();

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: -70,
          right: -60,
          width: 240,
          height: 240,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFFDE68A).withValues(alpha: 0.42),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 260,
          left: -80,
          width: 220,
          height: 220,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFBFDBFE).withValues(alpha: 0.35),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
