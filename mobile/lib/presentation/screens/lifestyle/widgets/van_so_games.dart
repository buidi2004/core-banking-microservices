import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sen_hong_bank/core/theme/app_colors.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/screens/lifestyle/widgets/van_so_painters.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';

/// Khung thẻ thống nhất theo chuẩn Taste Skill Flutter (viền 0.6dp, bóng mờ dịu,
/// hỗ trợ lớp phủ hạt FortuneParticleBurst khi thắng/kết thúc lượt chơi).
class GameArenaCardShell extends StatelessWidget {
  const GameArenaCardShell({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.child,
    this.badgeText,
    this.badgeBgColor = const Color(0xFFF1F5F9),
    this.badgeTextColor = AppColors.textSecondaryLight,
    this.particleBurst,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;
  final Widget child;
  final String? badgeText;
  final Color badgeBgColor;
  final Color badgeTextColor;
  final Widget? particleBurst;

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.isReduceMotion(context);
    final badgeDur = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.06),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.06),
                            width: 0.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Icon(icon, size: 20, color: iconColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppTypography.titleSmall(
                                color: AppColors.textPrimaryLight,
                              ).copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              description,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (badgeText != null) ...[
                        const SizedBox(width: 8),
                        AnimatedSwitcher(
                          duration: badgeDur,
                          transitionBuilder: (w, anim) {
                            if (reduce) {
                              return FadeTransition(opacity: anim, child: w);
                            }
                            return FadeTransition(
                              opacity: anim,
                              child: ScaleTransition(
                                scale: Tween<double>(begin: 0.9, end: 1.0)
                                    .animate(anim),
                                child: w,
                              ),
                            );
                          },
                          child: Container(
                            key: ValueKey(badgeText),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBgColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badgeText!,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: badgeTextColor,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),
                  child,
                ],
              ),
            ),
            if (particleBurst != null && !reduce)
              Positioned.fill(child: particleBurst!),
          ],
        ),
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 1. GIEO QUẺ KINH DỊCH 3D (Quỹ đạo nẩy 2 nhịp tiếp đất, giảm tốc xoay
///    `easeOutCubic`, bóng đổ co giãn, `AppMorphIcon` & tuân thủ Reduce Motion).
/// ---------------------------------------------------------------------------
class IChingCoinTossCard extends StatefulWidget {
  const IChingCoinTossCard({
    super.key,
    required this.onRewardPoints,
    required this.onOpenLuckyAccount,
  });

  final void Function(int points) onRewardPoints;
  final VoidCallback onOpenLuckyAccount;

  @override
  State<IChingCoinTossCard> createState() => _IChingCoinTossCardState();
}

class _IChingCoinTossCardState extends State<IChingCoinTossCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _tossCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1350),
  );
  late final AnimationController _hexagramCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  final math.Random _rng = math.Random();
  List<bool> _coinHeads = const [true, true, true];
  List<bool> _hexagramLines = const [true, true, true, true, true, true];
  int _tossCount = 0;
  int _seed = 1;
  String _fortuneTitle = 'Quẻ Thuần Càn (Nguyên Hanh Lợi Trinh)';
  String _fortuneRank = 'Đại Cát • 96/100';
  String _fortuneAdvice =
      'Thời vận hanh thông, công việc làm ăn gặp quý nhân phù trợ. Rất thích hợp để mở tài khoản mới, ký kết hợp đồng thương mại lớn hoặc mở rộng quy mô kinh doanh.';

  static const _fortunes = [
    (
      title: 'Quẻ Thuần Càn (Đại Cát Đại Lợi)',
      rank: 'Đại Cát • 98/100',
      lines: [true, true, true, true, true, true],
      advice:
          'Vận khí cực thịnh, tiền tài sinh sôi nảy nở. Thích hợp xuất tiền đầu tư sinh lời và mở rộng kinh doanh.',
    ),
    (
      title: 'Quẻ Địa Thiên Thái (Thông Suốt Hanh Thông)',
      rank: 'Thượng Cát • 94/100',
      lines: [true, true, true, false, false, false],
      advice:
          'Thượng hạ hòa mục, tài lộc tự tìm đến cửa. Những kế hoạch tài chính đã ấp ủ nay là thời cơ vàng để khởi động.',
    ),
    (
      title: 'Quẻ Hỏa Thiên Đại Hữu (Của Cải Dồi Dào)',
      rank: 'Đại Cát • 95/100',
      lines: [true, true, true, true, false, true],
      advice:
          'Tài khí ngập tràn, được sự tín nhiệm lớn từ đối tác. Nên duy trì chữ tín và tích lũy tiết kiệm bền vững.',
    ),
    (
      title: 'Quẻ Thủy Địa Tỷ (Gắn Kết Thân Tình)',
      rank: 'Thượng Cát • 91/100',
      lines: [false, false, false, false, true, false],
      advice:
          'Kinh doanh nhờ bạn bè, đối tác đắc lực hỗ trợ. Thuận lợi cho việc hùn vốn đầu tư cùng người đồng hành.',
    ),
    (
      title: 'Quẻ Phong Lôi Ích (Gia Tăng Tài Lộc)',
      rank: 'Đại Cát • 93/100',
      lines: [true, false, false, false, true, true],
      advice:
          'Thời điểm thuận lợi để mở sổ tiết kiệm, cơ cấu danh mục chi tiêu và đón nhận nguồn thu mới bất ngờ.',
    ),
  ];

  bool get _isTossing => _tossCtrl.isAnimating;

  @override
  void dispose() {
    _tossCtrl.dispose();
    _hexagramCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  double _bounceElevation(double local) {
    if (local <= 0.0 || local >= 1.0) return 0.0;
    if (local < 0.72) {
      return math.sin((local / 0.72) * math.pi);
    }
    if (local < 0.88) {
      return 0.24 * math.sin(((local - 0.72) / 0.16) * math.pi);
    }
    return 0.08 * math.sin(((local - 0.88) / 0.12) * math.pi);
  }

  Future<void> _tossCoins() async {
    if (_isTossing) return;
    HapticFeedback.heavyImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    if (!disable) {
      _tossCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 1350);
      setState(() {});
      await _tossCtrl.forward(from: 0);
      if (!mounted) return;
    }

    final nextCoins = List.generate(3, (_) => _rng.nextBool());
    final res = _fortunes[_rng.nextInt(_fortunes.length)];
    setState(() {
      _tossCount++;
      _seed += 7;
      _coinHeads = nextCoins;
      _hexagramLines = res.lines;
      _fortuneTitle = res.title;
      _fortuneRank = res.rank;
      _fortuneAdvice = res.advice;
    });
    HapticFeedback.mediumImpact();
    if (disable) {
      _hexagramCtrl.value = 1.0;
    } else {
      _hexagramCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 780);
      _hexagramCtrl.forward(from: 0);
      if (!reduce) {
        _burstCtrl.forward(from: 0);
      }
    }
    widget.onRewardPoints(25);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);
    final switchDur = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return GameArenaCardShell(
      icon: CupertinoIcons.sparkles,
      iconColor: const Color(0xFFB45309),
      title: 'Gieo Quẻ Tài Lộc Hôm Nay',
      description: 'Tung 3 đồng xu cổ xoay 3D & giải mã 6 hào Kinh Dịch.',
      badgeText: 'Lần gieo: $_tossCount',
      badgeBgColor: const Color(0xFFF1F5F9),
      badgeTextColor: AppColors.textMutedLight,
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.34),
        haloColor: const Color(0xFFF59E0B),
        particles: FortuneParticleBurst.generate(seed: _seed, count: 32),
      ),
      child: Column(
        children: [
          SoftPressScale(
            enabled: !_isTossing,
            onTap: _tossCoins,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB).withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.25),
                ),
              ),
              child: AnimatedBuilder(
                animation: _tossCtrl,
                builder: (context, _) {
                  final raw = _tossCtrl.value;
                  return Row(
                    children: List.generate(3, (idx) {
                      final local =
                          ((raw - idx * 0.065) / 0.87).clamp(0.0, 1.0);
                      final heightFactor =
                          reduce ? 0.0 : _bounceElevation(local);
                      final arcLift = -38.0 * heightFactor;
                      final rotEase = Curves.easeOutCubic.transform(local);
                      final rotX = reduce ? 0.0 : rotEase * math.pi * (4 + idx);
                      final rotY = reduce ? 0.0 : rotEase * math.pi * 2;
                      final scale = 1.0 + 0.16 * heightFactor;
                      final shadowScale = 1.0 - 0.45 * heightFactor;
                      final showingHeads = !reduce && local > 0 && local < 0.92
                          ? ((rotX / math.pi).floor() % 2 == 0)
                          : _coinHeads[idx];

                      return Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.translate(
                              offset: Offset(0, arcLift),
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0018)
                                  ..rotateX(rotX)
                                  ..rotateY(rotY)
                                  ..scaleByDouble(scale, scale, 1.0, 1.0),
                                child: RepaintBoundary(
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: CustomPaint(
                                      painter: AncientCoinPainter(
                                        isHeads: showingHeads,
                                        isAnimating: _isTossing,
                                        shimmerPhase: rotEase,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: 36 * shadowScale,
                              height: 5,
                              decoration: BoxDecoration(
                                color: const Color(0xFF92400E).withValues(
                                  alpha: (0.18 * shadowScale).clamp(0.04, 0.2),
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              showingHeads ? 'Ngửa • Dương' : 'Sấp • Âm',
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.5,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 56,
                  height: 68,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
                    ),
                  ),
                  child: AnimatedBuilder(
                    animation: _hexagramCtrl,
                    builder: (context, _) {
                      final p =
                          _hexagramCtrl.isAnimating ? _hexagramCtrl.value : 1.0;
                      return CustomPaint(
                        painter: IChingHexagramPainter(
                          lines: _hexagramLines,
                          revealProgress: p,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: switchDur,
                    switchInCurve: AppMotion.enterCurve,
                    switchOutCurve: AppMotion.exitCurve,
                    transitionBuilder: (w, anim) {
                      if (reduce) {
                        return FadeTransition(opacity: anim, child: w);
                      }
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.06),
                            end: Offset.zero,
                          ).animate(anim),
                          child: w,
                        ),
                      );
                    },
                    child: Column(
                      key: ValueKey('$_fortuneTitle-$_tossCount'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFEF3C7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _fortuneRank,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF78350F),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _fortuneTitle,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _fortuneAdvice,
                          style: AppTypography.bodySmall(
                            color: AppColors.textSecondaryLight,
                          ).copyWith(height: 1.42),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SoftPressScale(
                  enabled: !_isTossing,
                  child: FilledButton.icon(
                    onPressed: _isTossing ? null : _tossCoins,
                    icon: AppMorphIcon(
                      icon: _isTossing
                          ? CupertinoIcons.hourglass
                          : CupertinoIcons.sparkles,
                      size: 17,
                      color: SenThemeTokens.of(context).resolvedElevatedFg,
                    ),
                    label: Text(
                      _isTossing
                          ? 'Đang gieo quẻ...'
                          : 'Chạm để Gieo quẻ Tài Lộc',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          SenThemeTokens.of(context).resolvedElevatedBg,
                      foregroundColor:
                          SenThemeTokens.of(context).resolvedElevatedFg,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SoftPressScale(
                  child: OutlinedButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      widget.onOpenLuckyAccount();
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          SenThemeTokens.of(context).buttonOutlinedFg,
                      side: BorderSide(
                        color: SenThemeTokens.of(context).buttonOutlinedBorder,
                      ),
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'STK hợp quẻ',
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 2. VÒNG QUAY TÀI LỘC 8 CUNG (Giảm tốc nhung 3.0s Cubic(0.08, 0.90, 0.14, 1),
///    kim nẩy mềm & hỗ trợ Reduce Motion).
/// ---------------------------------------------------------------------------
class LuckyWheelGameCard extends StatefulWidget {
  const LuckyWheelGameCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<LuckyWheelGameCard> createState() => _LuckyWheelGameCardState();
}

class _LuckyWheelGameCardState extends State<LuckyWheelGameCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _spinCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  static const _velvetCurve = Cubic(0.08, 0.90, 0.14, 1.0);

  final math.Random _rng = math.Random();
  double _startAngle = 0.0;
  double _targetAngle = 0.0;
  int _lastSliceTick = -1;
  int _seed = 101;
  WheelSliceData? _wonSlice;

  static const _slices = <WheelSliceData>[
    WheelSliceData(
      label: 'ĐẠI CÁT',
      subtitle: 'Khí vận đỉnh cao',
      bgColor: Color(0xFFFEF3C7),
      textColor: Color(0xFF78350F),
      points: 88,
      advice: 'Hôm nay làm việc lớn đều thuận buồm xuôi gió, tài lộc rực rỡ.',
    ),
    WheelSliceData(
      label: 'PHÁT TÀI',
      subtitle: 'Tài lộc gõ cửa',
      bgColor: Color(0xFFEFF6FF),
      textColor: Color(0xFF1E3A8A),
      points: 68,
      advice: 'Thích hợp giao dịch chuyển khoản, tích lũy tiết kiệm sinh lời.',
    ),
    WheelSliceData(
      label: 'QUÝ NHÂN',
      subtitle: 'Gặp người trợ lực',
      bgColor: Color(0xFFF0FDF4),
      textColor: Color(0xFF14532D),
      points: 55,
      advice: 'Mở rộng kết nối hôm nay sẽ gặp người đồng hành đáng tin cậy.',
    ),
    WheelSliceData(
      label: 'HANH THÔNG',
      subtitle: 'Mọi sự suôn sẻ',
      bgColor: Color(0xFFFFFFFF),
      textColor: Color(0xFF0F172A),
      points: 45,
      advice: 'Công việc trôi chảy không vướng mắc, tinh thần sáng suốt.',
    ),
    WheelSliceData(
      label: 'LỘC VÀNG',
      subtitle: 'Phú quý tích tụ',
      bgColor: Color(0xFFFFFBEB),
      textColor: Color(0xFF92400E),
      points: 79,
      advice: 'Giữ kỷ luật chi tiêu, lộc nhỏ gom thành khoản tích sản lớn.',
    ),
    WheelSliceData(
      label: 'BÌNH AN',
      subtitle: 'Tâm an vạn sự lành',
      bgColor: Color(0xFFF0FDFA),
      textColor: Color(0xFF0F766E),
      points: 39,
      advice: 'Ngày đẹp để giữ nhịp sống cân bằng và chăm sóc gia đình.',
    ),
    WheelSliceData(
      label: 'THỊNH VƯỢNG',
      subtitle: 'Kinh doanh phát đạt',
      bgColor: Color(0xFFEFF6FF),
      textColor: Color(0xFF00478F),
      points: 86,
      advice: 'Thuận lợi mở tài khoản số đẹp hoặc ký kết thỏa thuận mới.',
    ),
    WheelSliceData(
      label: 'KHAI VẬN',
      subtitle: 'Khởi sắc rạng ngời',
      bgColor: Color(0xFFF8FAFC),
      textColor: Color(0xFF1E293B),
      points: 50,
      advice: 'Khởi đầu mới ngay hôm nay mang lại nhiều cơ hội bất ngờ.',
    ),
  ];

  bool get _isSpinning => _spinCtrl.isAnimating;

  double get _currentAngle {
    final curved = _velvetCurve.transform(_spinCtrl.value);
    return _startAngle + (_targetAngle - _startAngle) * curved;
  }

  @override
  void initState() {
    super.initState();
    _spinCtrl.addListener(_onSpinTick);
  }

  void _onSpinTick() {
    final sweep = (math.pi * 2) / _slices.length;
    final tickIdx = ((_currentAngle + sweep / 2) / sweep).floor();
    if (tickIdx != _lastSliceTick && _isSpinning) {
      _lastSliceTick = tickIdx;
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _spinCtrl.removeListener(_onSpinTick);
    _spinCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  Future<void> _spinWheel() async {
    if (_isSpinning) return;
    HapticFeedback.mediumImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    final winnerIdx = _rng.nextInt(_slices.length);
    final sweep = (math.pi * 2) / _slices.length;
    final currentMod = _targetAngle % (math.pi * 2);
    final desiredMod = (-winnerIdx * sweep) % (math.pi * 2);
    var delta = desiredMod - currentMod;
    if (delta <= 0) delta += math.pi * 2;
    final extraTurns = reduce ? 0.0 : (5 + _rng.nextInt(3)) * math.pi * 2;

    if (disable) {
      setState(() {
        _startAngle = _targetAngle + delta;
        _targetAngle = _startAngle;
        _wonSlice = _slices[winnerIdx];
        _seed += 13;
      });
      _spinCtrl.value = 1.0;
      HapticFeedback.heavyImpact();
      widget.onRewardPoints(_slices[winnerIdx].points);
      return;
    }

    _spinCtrl.duration =
        reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 3000);
    setState(() {
      _startAngle = _targetAngle;
      _targetAngle = _targetAngle + extraTurns + delta;
      _lastSliceTick = -1;
    });

    await _spinCtrl.forward(from: 0);
    if (!mounted) return;

    final won = _slices[winnerIdx];
    setState(() {
      _wonSlice = won;
      _seed += 13;
    });
    HapticFeedback.heavyImpact();
    if (!reduce) {
      _burstCtrl.forward(from: 0);
    }
    widget.onRewardPoints(won.points);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return GameArenaCardShell(
      icon: CupertinoIcons.circle_grid_hex_fill,
      iconColor: SenThemeTokens.of(context).brandPrimary,
      title: 'Vòng Quay Tài Lộc 8 Cung',
      description:
          'Quay vòng bát giác quán tính để đón lộc khí & lời chúc vàng.',
      badgeText: _wonSlice != null ? '+${_wonSlice!.points} Lộc' : '8 Cung',
      badgeBgColor: const Color(0xFFFEF3C7),
      badgeTextColor: const Color(0xFF78350F),
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.36),
        haloColor: const Color(0xFFF59E0B),
        particles: FortuneParticleBurst.generate(seed: _seed, count: 34),
      ),
      child: Column(
        children: [
          Center(
            child: SizedBox(
              width: 242,
              height: 254,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    top: 14,
                    child: AnimatedBuilder(
                      animation: _spinCtrl,
                      builder: (context, _) {
                        return RepaintBoundary(
                          child: SizedBox(
                            width: 232,
                            height: 232,
                            child: CustomPaint(
                              painter: LuckyWheelPainter(
                                slices: _slices,
                                rotationRadians: _currentAngle,
                                isSpinning: _isSpinning,
                                pulsePhase: _spinCtrl.value,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 0,
                    child: AnimatedBuilder(
                      animation: _spinCtrl,
                      builder: (context, _) {
                        final sweep = (math.pi * 2) / _slices.length;
                        final phase = (_currentAngle % sweep) / sweep;
                        final speedFactor = _isSpinning
                            ? Curves.easeOut.transform(1.0 - _spinCtrl.value)
                            : 0.0;
                        final tilt =
                            -math.sin(phase * math.pi) * 0.30 * speedFactor;
                        return SizedBox(
                          width: 24,
                          height: 28,
                          child: CustomPaint(
                            painter: WheelPointerPainter(tiltRadians: tilt),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 105,
                    child: SoftPressScale(
                      enabled: !_isSpinning,
                      onTap: _spinWheel,
                      pressedScale: 0.90,
                      spring: AppMotion.bouncySpring,
                      child: Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        child: Text(
                          _isSpinning ? '...' : 'QUAY',
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SoftRevealPanel(
            visible: _wonSlice != null && !_isSpinning,
            contentKey: ValueKey('${_wonSlice?.label}-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      '${_wonSlice?.label ?? ''} • ${_wonSlice?.subtitle ?? ''}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF78350F),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _wonSlice?.advice ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SoftPressScale(
              enabled: !_isSpinning,
              child: FilledButton.icon(
                onPressed: _isSpinning ? null : _spinWheel,
                icon: const Icon(CupertinoIcons.arrow_2_circlepath, size: 17),
                label: Text(
                  _isSpinning ? 'Vòng quay đang chạy...' : 'Quay Vòng Tài Lộc',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor:
                      SenThemeTokens.of(context).resolvedElevatedBg,
                  foregroundColor:
                      SenThemeTokens.of(context).resolvedElevatedFg,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 3. QUAY SỐ MAY MẮN - LỒNG CẦU SLOT REEL MỀM MẠI (Tối ưu `child` caching,
///    không tạo `AnimatedContainer` thừa bên trong `AnimatedBuilder`).
/// ---------------------------------------------------------------------------
class LuckySlotNumbersCard extends StatefulWidget {
  const LuckySlotNumbersCard({
    super.key,
    required this.menhLuckyDigits,
    required this.onRewardPoints,
    required this.onOpenLuckyAccount,
  });

  final String menhLuckyDigits;
  final void Function(int points) onRewardPoints;
  final VoidCallback onOpenLuckyAccount;

  @override
  State<LuckySlotNumbersCard> createState() => _LuckySlotNumbersCardState();
}

class _LuckySlotNumbersCardState extends State<LuckySlotNumbersCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final List<AnimationController> _reelCtrls = [
    AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900)),
    AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1320)),
    AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1740)),
  ];
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  final math.Random _rng = math.Random();
  List<int> _numbers = const [];
  bool _isRolling = false;
  int _seed = 201;

  static const _drumEdgeOverlays = Stack(
    children: [
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: 12,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x8CE2E8F0), Colors.transparent],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 0,
        left: 0,
        right: 0,
        height: 12,
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0x8CE2E8F0), Colors.transparent],
              ),
            ),
          ),
        ),
      ),
    ],
  );

  Set<String> get _menhDigitSet => widget.menhLuckyDigits
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet();

  bool _matchesMenh(int n) {
    final s = n.toString().padLeft(2, '0');
    return _menhDigitSet.any((d) => s.contains(d));
  }

  @override
  void dispose() {
    for (final c in _reelCtrls) {
      c.dispose();
    }
    _burstCtrl.dispose();
    super.dispose();
  }

  Future<void> _spinReels() async {
    if (_isRolling) return;
    HapticFeedback.mediumImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    final picked = <int>{};
    while (picked.length < 3) {
      picked.add(_rng.nextInt(99) + 1);
    }
    final targetNumbers = picked.toList()..sort();

    if (disable) {
      final matchCount = targetNumbers.where(_matchesMenh).length;
      setState(() {
        _isRolling = false;
        _numbers = targetNumbers;
        _seed += 11;
      });
      HapticFeedback.lightImpact();
      widget.onRewardPoints(15 + matchCount * 15);
      return;
    }

    for (var i = 0; i < _reelCtrls.length; i++) {
      _reelCtrls[i].duration = reduce
          ? AppMotion.fadeDuration
          : Duration(milliseconds: 900 + i * 420);
    }

    setState(() {
      _isRolling = true;
      _numbers = targetNumbers;
    });

    final futures = <Future<void>>[];
    for (var i = 0; i < _reelCtrls.length; i++) {
      futures.add(
        _reelCtrls[i].forward(from: 0).then((_) {
          if (mounted) HapticFeedback.lightImpact();
        }),
      );
    }
    await Future.wait(futures);
    if (!mounted) return;

    final matchCount = targetNumbers.where(_matchesMenh).length;
    setState(() {
      _isRolling = false;
      _seed += 11;
    });
    if (matchCount > 0 && !reduce) {
      HapticFeedback.heavyImpact();
      _burstCtrl.forward(from: 0);
    }
    widget.onRewardPoints(15 + matchCount * 15);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);
    final matchCount = _numbers.where(_matchesMenh).length;

    return GameArenaCardShell(
      icon: CupertinoIcons.number_square_fill,
      iconColor: SenThemeTokens.of(context).brandPrimary,
      title: 'Quay số may mắn',
      description: 'Lồng cầu Slot 3 trục cuộn số & đối chiếu cung Bản Mệnh.',
      badgeText: matchCount > 0 ? 'Khớp $matchCount số Mệnh' : '01–99',
      badgeBgColor:
          matchCount > 0 ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
      badgeTextColor: matchCount > 0
          ? const Color(0xFF166534)
          : AppColors.textSecondaryLight,
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.42),
        haloColor: const Color(0xFF10B981),
        particles: FortuneParticleBurst.generate(seed: _seed, count: 28),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Colors.black.withValues(alpha: 0.06),
                width: 0.6,
              ),
            ),
            child: Row(
              children: List.generate(3, (idx) {
                final hasNum = idx < _numbers.length;
                final finalVal = hasNum ? _numbers[idx] : 0;
                final isMatched =
                    !_isRolling && hasNum && _matchesMenh(finalVal);

                return Expanded(
                  child: Center(
                    child: AnimatedBuilder(
                      animation: _reelCtrls[idx],
                      child: _drumEdgeOverlays,
                      builder: (context, staticOverlays) {
                        final t = _reelCtrls[idx].value;
                        final spinningNow =
                            !reduce && _reelCtrls[idx].isAnimating;
                        final steps =
                            Curves.easeOutCubic.transform(t) * (18 + idx * 5);
                        final stepIndex = steps.floor();
                        final frac = steps - stepIndex;
                        final currentVal = spinningNow
                            ? ((finalVal + stepIndex * 3) % 99) + 1
                            : finalVal;
                        final nextVal = spinningNow
                            ? ((finalVal + (stepIndex + 1) * 3) % 99) + 1
                            : finalVal;

                        final settleScale =
                            !reduce && !spinningNow && hasNum && t > 0
                                ? 1.0 + 0.06 * math.sin((1.0 - t) * math.pi)
                                : 1.0;

                        return Transform.scale(
                          scale: settleScale,
                          child: SizedBox(
                            width: 72,
                            height: 76,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: isMatched
                                      ? const [
                                          Color(0xFFFFFBEB),
                                          Color(0xFFFEF3C7),
                                        ]
                                      : const [
                                          Color(0xFFFFFFFF),
                                          Color(0xFFF1F5F9),
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isMatched
                                      ? const Color(0xFFD97706)
                                      : const Color(0xFFCBD5E1),
                                  width: isMatched ? 1.6 : 1.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: isMatched
                                        ? const Color(0xFFD97706)
                                            .withValues(alpha: 0.16)
                                        : Colors.black.withValues(alpha: 0.04),
                                    blurRadius: isMatched ? 10 : 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (spinningNow) ...[
                                      Transform.translate(
                                        offset: Offset(0, frac * 48),
                                        child: Text(
                                          currentVal.toString().padLeft(2, '0'),
                                          style: TextStyle(
                                            fontFamily: 'Be Vietnam Pro',
                                            fontSize: 23,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.textPrimaryLight
                                                .withValues(
                                              alpha:
                                                  (1.0 - frac).clamp(0.15, 1.0),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Transform.translate(
                                        offset: Offset(0, (frac - 1.0) * 48),
                                        child: Text(
                                          nextVal.toString().padLeft(2, '0'),
                                          style: TextStyle(
                                            fontFamily: 'Be Vietnam Pro',
                                            fontSize: 23,
                                            fontWeight: FontWeight.w800,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.textPrimaryLight
                                                .withValues(
                                              alpha: frac.clamp(0.15, 1.0),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ] else
                                      Text(
                                        hasNum
                                            ? finalVal
                                                .toString()
                                                .padLeft(2, '0')
                                            : '—',
                                        style: TextStyle(
                                          fontFamily: 'Be Vietnam Pro',
                                          fontSize: 23,
                                          fontWeight: FontWeight.w800,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: isMatched
                                              ? const Color(0xFF78350F)
                                              : AppColors.textPrimaryLight,
                                        ),
                                      ),
                                    if (staticOverlays != null)
                                      Positioned.fill(child: staticOverlays),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              }),
            ),
          ),
          SoftRevealPanel(
            visible: !_isRolling && _numbers.isNotEmpty,
            contentKey: ValueKey('${_numbers.join("-")}-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    matchCount > 0
                        ? CupertinoIcons.checkmark_seal_fill
                        : CupertinoIcons.sparkles,
                    size: 15,
                    color: matchCount > 0
                        ? const Color(0xFF166534)
                        : SenThemeTokens.of(context).brandPrimary,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      matchCount > 0
                          ? 'Khớp $matchCount số Bản Mệnh (${widget.menhLuckyDigits})'
                          : 'Bộ số may mắn: ${_numbers.map((e) => e.toString().padLeft(2, '0')).join(' - ')}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: matchCount > 0
                            ? const Color(0xFF166534)
                            : AppColors.textSecondaryLight,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SoftPressScale(
                  enabled: !_isRolling,
                  child: OutlinedButton.icon(
                    onPressed: _isRolling ? null : _spinReels,
                    icon: const Icon(CupertinoIcons.shuffle, size: 17),
                    label: Text(
                      _isRolling ? 'Đang quay cầu...' : 'Quay số',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          SenThemeTokens.of(context).buttonOutlinedFg,
                      side: BorderSide(
                        color: SenThemeTokens.of(context).buttonOutlinedBorder,
                      ),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ),
              AnimatedSize(
                duration: AppMotion.durationFor(
                  context,
                  AppMotion.standardDuration,
                ),
                curve: AppMotion.enterCurve,
                child: (_numbers.isNotEmpty && !_isRolling)
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: SoftPressScale(
                          child: OutlinedButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              widget.onOpenLuckyAccount();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF78350F),
                              minimumSize: const Size(88, 46),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Tìm STK',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 4. XÚC XẮC NGŨ HÀNH 3D (Nẩy 2 nhịp êm ái, bóng đổ mềm theo độ cao &
///    tuân thủ Reduce Motion).
/// ---------------------------------------------------------------------------
class ElementDiceGameCard extends StatefulWidget {
  const ElementDiceGameCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<ElementDiceGameCard> createState() => _ElementDiceGameCardState();
}

class _ElementDiceGameCardState extends State<ElementDiceGameCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _rollCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  final math.Random _rng = math.Random();
  List<int> _diceValues = const [];
  int _seed = 301;

  bool get _isRolling => _rollCtrl.isAnimating;

  static const _elementAccents = <Color>[
    Color(0xFF0052A3), // Thủy
    Color(0xFF15803D), // Mộc
    Color(0xFF92400E), // Thổ
  ];
  static const _elementNames = <String>['Thủy', 'Mộc', 'Thổ'];

  @override
  void dispose() {
    _rollCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  double _diceBounce(double t) {
    if (t <= 0.0 || t >= 1.0) return 0.0;
    if (t < 0.70) return math.sin((t / 0.70) * math.pi);
    if (t < 0.88) return 0.25 * math.sin(((t - 0.70) / 0.18) * math.pi);
    return 0.08 * math.sin(((t - 0.88) / 0.12) * math.pi);
  }

  Future<void> _rollDice() async {
    if (_isRolling) return;
    HapticFeedback.selectionClick();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    if (!disable) {
      _rollCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 1100);
      setState(() {});
      await _rollCtrl.forward(from: 0);
      if (!mounted) return;
    }

    final rolled = List.generate(3, (_) => _rng.nextInt(6) + 1);
    setState(() {
      _diceValues = rolled;
      _seed += 9;
    });
    HapticFeedback.mediumImpact();

    final uniqueCount = rolled.toSet().length;
    if (uniqueCount <= 2 && !reduce) {
      _burstCtrl.forward(from: 0);
    }
    widget.onRewardPoints(uniqueCount == 1 ? 60 : (uniqueCount == 2 ? 30 : 15));
  }

  String _comboLabel(List<int> vals) {
    if (vals.isEmpty) return '';
    final unique = vals.toSet().length;
    final total = vals.fold<int>(0, (s, v) => s + v);
    if (unique == 1) return 'Tam Hoa Đồng Quý • Đại Cát!';
    if (unique == 2) return 'Song Lộc Tương Phùng!';
    if (total >= 11) return 'Thế Tài Vượng ($total điểm)';
    return 'Thế Khởi Sắc An Bình ($total điểm)';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);
    final total = _diceValues.fold<int>(0, (sum, value) => sum + value);
    final unique = _diceValues.toSet().length;

    return GameArenaCardShell(
      icon: Icons.casino_outlined,
      iconColor: const Color(0xFF0F766E),
      title: 'Xúc xắc ngũ hành',
      description: 'Lắc 3 viên xúc xắc 3D xem Tam Hoa, Song Lộc & tổng điểm.',
      badgeText: _diceValues.isNotEmpty ? 'Tổng: $total' : 'Ngũ Hành',
      badgeBgColor: const Color(0xFFF0FDFA),
      badgeTextColor: const Color(0xFF0F766E),
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.40),
        haloColor: const Color(0xFF0F766E),
        particles: FortuneParticleBurst.generate(seed: _seed, count: 28),
      ),
      child: Column(
        children: [
          SoftPressScale(
            enabled: !_isRolling,
            onTap: _rollDice,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDFA),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFF99F6E4),
                ),
              ),
              child: AnimatedBuilder(
                animation: _rollCtrl,
                builder: (context, _) {
                  final t = _rollCtrl.value;
                  final decay = 1.0 - Curves.easeIn.transform(t);
                  return Row(
                    children: List.generate(3, (index) {
                      final hasValue = index < _diceValues.length;
                      final rollingVal =
                          ((Curves.easeOutCubic.transform(t) * 14).floor() +
                                      index * 2) %
                                  6 +
                              1;
                      final displayVal = (!reduce && _isRolling)
                          ? rollingVal
                          : (hasValue ? _diceValues[index] : 0);
                      final bounceH =
                          (!reduce && _isRolling) ? _diceBounce(t) : 0.0;
                      final jumpY = -24.0 * bounceH;
                      final shakeX = (!reduce && _isRolling)
                          ? math.sin(t * math.pi * (8 + index)) * 6.0 * decay
                          : 0.0;
                      final tiltZ = (!reduce && _isRolling)
                          ? math.sin(t * math.pi * 6 + index) * 0.34 * decay
                          : 0.0;
                      final shadowScale = 1.0 - 0.4 * bounceH;

                      return Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Transform.translate(
                              offset: Offset(shakeX, jumpY),
                              child: Transform.rotate(
                                angle: tiltZ,
                                child: RepaintBoundary(
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: CustomPaint(
                                      painter: Dice3DPainter(
                                        value: displayVal,
                                        accentColor: _elementAccents[index],
                                        isPlaceholder: !_isRolling && !hasValue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: 34 * shadowScale,
                              height: 4.5,
                              decoration: BoxDecoration(
                                color: _elementAccents[index].withValues(
                                  alpha: (0.16 * shadowScale).clamp(0.04, 0.2),
                                ),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _elementNames[index],
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _elementAccents[index],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  );
                },
              ),
            ),
          ),
          SoftRevealPanel(
            visible: _diceValues.isNotEmpty && !_isRolling,
            contentKey: ValueKey('${_diceValues.join("-")}-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: unique <= 2
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _comboLabel(_diceValues),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: unique <= 2
                        ? const Color(0xFF78350F)
                        : AppColors.textPrimaryLight,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SoftPressScale(
              enabled: !_isRolling,
              child: OutlinedButton.icon(
                onPressed: _isRolling ? null : _rollDice,
                icon: const Icon(Icons.casino_outlined, size: 18),
                label: Text(
                  _isRolling ? 'Đang lắc xúc xắc…' : 'Lắc xúc xắc',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F766E),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 5. XIN XĂM ỐNG TRE TÀI LỘC (Rung tắt dần mềm, phóng thẻ xăm `easeOutBack`).
/// ---------------------------------------------------------------------------
class BambooFortuneTubeCard extends StatefulWidget {
  const BambooFortuneTubeCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<BambooFortuneTubeCard> createState() => _BambooFortuneTubeCardState();
}

class _BambooFortuneTubeCardState extends State<BambooFortuneTubeCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _shakeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1450),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );

  final math.Random _rng = math.Random();
  int _seed = 401;
  _BambooSlip? _drawnSlip;

  static const _slips = <_BambooSlip>[
    _BambooSlip(
      number: 18,
      rank: 'Thượng Thượng Cát',
      poem: 'Xuân sang hoa nở rộ cành vàng\nTài lộc tự nhiên đến ngập tràn',
      meaning:
          'Thuận lợi ký kết hợp đồng, thu hồi công nợ và khởi đầu kế hoạch tiết kiệm dài hạn.',
      points: 50,
    ),
    _BambooSlip(
      number: 26,
      rank: 'Thượng Cát',
      poem:
          'Gió thuận buồm căng vượt biển khơi\nQuý nhân tương trợ bước lên ngôi',
      meaning:
          'Có người tin cậy gợi mở cơ hội mới. Nên quyết đoán nắm bắt trong khung giờ hoàng đạo.',
      points: 40,
    ),
    _BambooSlip(
      number: 39,
      rank: 'Thượng Cát',
      poem:
          'Tích tiểu thành đại tựa dòng sông\nKiên tâm giữ chữ tín hanh thông',
      meaning:
          'Tài chính ổn định và tăng trưởng đều đặn. Phù hợp chia nhỏ ngân sách để đầu tư an toàn.',
      points: 35,
    ),
    _BambooSlip(
      number: 52,
      rank: 'Trung Bình Cát',
      poem: 'Mây tan trăng sáng chiếu sân đình\nBình tâm suy xét ắt yên bình',
      meaning:
          'Tránh vội vàng chi tiêu lớn theo cảm xúc; giữ vững nhịp độ hiện tại sẽ sinh lộc bền.',
      points: 25,
    ),
    _BambooSlip(
      number: 68,
      rank: 'Đại Cát Phát Lộc',
      poem: 'Lộc phát song hành mở cửa son\nGia đạo bình an phúc mãi còn',
      meaning:
          'Số 68 tượng trưng cho Lộc Phát. Ngày cực đẹp để mở tài khoản số đẹp hoặc gửi lộc đầu năm.',
      points: 68,
    ),
  ];

  bool get _isShaking => _shakeCtrl.isAnimating;

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  Future<void> _shakeTube() async {
    if (_isShaking) return;
    HapticFeedback.mediumImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    if (!disable) {
      _shakeCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 1450);
      setState(() {});
      await _shakeCtrl.forward(from: 0);
      if (!mounted) return;
    }

    final slip = _slips[_rng.nextInt(_slips.length)];
    setState(() {
      _drawnSlip = slip;
      _seed += 17;
    });
    HapticFeedback.heavyImpact();
    if (!reduce) {
      _burstCtrl.forward(from: 0);
    }
    widget.onRewardPoints(slip.points);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);

    return GameArenaCardShell(
      icon: CupertinoIcons.wand_stars,
      iconColor: const Color(0xFF92400E),
      title: 'Xin xăm ống tre tài lộc',
      description:
          'Lắc ống xăm truyền thống rút thẻ vàng nhận quẻ thơ đầu ngày.',
      badgeText:
          _drawnSlip != null ? 'Xăm #${_drawnSlip!.number}' : 'Truyền thống',
      badgeBgColor: const Color(0xFFFEF3C7),
      badgeTextColor: const Color(0xFF78350F),
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.35),
        haloColor: const Color(0xFFD97706),
        particles: FortuneParticleBurst.generate(seed: _seed, count: 26),
      ),
      child: Column(
        children: [
          Center(
            child: SoftPressScale(
              enabled: !_isShaking,
              onTap: _shakeTube,
              child: AnimatedBuilder(
                animation: _shakeCtrl,
                builder: (context, _) {
                  final t = _shakeCtrl.value;
                  final shakePhase = (t / 0.64).clamp(0.0, 1.0);
                  final decay = Curves.easeOut.transform(1.0 - shakePhase);
                  final angle = (!reduce && _isShaking && t < 0.64)
                      ? math.sin(shakePhase * math.pi * 9) * 0.22 * decay
                      : 0.0;
                  final rawEject = _isShaking
                      ? ((t - 0.56) / 0.44).clamp(0.0, 1.0)
                      : (_drawnSlip != null ? 1.0 : 0.0);
                  final eject = reduce
                      ? rawEject
                      : Curves.easeOutBack.transform(rawEject).clamp(0.0, 1.12);

                  return Transform.rotate(
                    angle: angle,
                    alignment: Alignment.bottomCenter,
                    child: RepaintBoundary(
                      child: SizedBox(
                        width: 120,
                        height: 124,
                        child: CustomPaint(
                          painter: BambooTubePainter(
                            stickEjectProgress: eject,
                            drawnNumber: _drawnSlip?.number,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SoftRevealPanel(
            visible: _drawnSlip != null && !_isShaking,
            contentKey: ValueKey('${_drawnSlip?.number}-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFD97706).withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      'Xăm Số ${_drawnSlip?.number ?? 0} • ${_drawnSlip?.rank ?? ''}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF78350F),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _drawnSlip?.poem ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontStyle: FontStyle.italic,
                        height: 1.45,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _drawnSlip?.meaning ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SoftPressScale(
              enabled: !_isShaking,
              child: OutlinedButton.icon(
                onPressed: _isShaking ? null : _shakeTube,
                icon: const Icon(CupertinoIcons.sparkles, size: 17),
                label: Text(
                  _isShaking ? 'Đang lắc ống xăm...' : 'Lắc ống xăm',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF92400E),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BambooSlip {
  const _BambooSlip({
    required this.number,
    required this.rank,
    required this.poem,
    required this.meaning,
    required this.points,
  });

  final int number;
  final String rank;
  final String poem;
  final String meaning;
  final int points;
}

/// ---------------------------------------------------------------------------
/// 6. MỞ BAO LÌ XÌ KHAI VẬN (Nhấn nhún Spring, nắp mở mượt & tuân thủ Reduce Motion).
/// ---------------------------------------------------------------------------
class LuckyEnvelopeGameCard extends StatefulWidget {
  const LuckyEnvelopeGameCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<LuckyEnvelopeGameCard> createState() => _LuckyEnvelopeGameCardState();
}

class _LuckyEnvelopeGameCardState extends State<LuckyEnvelopeGameCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _openCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  final math.Random _rng = math.Random();
  int? _openedIndex;
  int _seed = 501;

  List<({String tag, String prize, int points, String note})> _envelopes = [
    (
      tag: 'Lộc Xuân',
      prize: '+68 Điểm Lộc',
      points: 68,
      note: 'Vận may bất ngờ ghé thăm từ một cuộc hẹn hoặc giao dịch sáng nay.',
    ),
    (
      tag: 'Phúc Đầy',
      prize: '+88 Điểm Lộc',
      points: 88,
      note:
          'Cung Tài Bạch rực sáng, thích hợp trích 10% thu nhập vào hũ tiết kiệm.',
    ),
    (
      tag: 'Tài Vượng',
      prize: '+39 Điểm Lộc',
      points: 39,
      note: 'Thần Tài nhỏ mang đến tâm thái tự tin và quyết định sáng suốt.',
    ),
  ];

  @override
  void dispose() {
    _openCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  void _pickEnvelope(int index) {
    if (_openedIndex != null) return;
    HapticFeedback.heavyImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    setState(() {
      _openedIndex = index;
      _seed += 19;
    });
    if (disable) {
      _openCtrl.value = 1.0;
    } else {
      _openCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 620);
      _openCtrl.forward(from: 0);
      if (!reduce) {
        _burstCtrl.forward(from: 0);
      }
    }
    widget.onRewardPoints(_envelopes[index].points);
  }

  void _reshuffle() {
    HapticFeedback.selectionClick();
    final copy = List.of(_envelopes)..shuffle(_rng);
    setState(() {
      _envelopes = copy;
      _openedIndex = null;
    });
    _openCtrl.reset();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);
    final opacityDur = AppMotion.durationFor(
      context,
      AppMotion.standardDuration,
      reduced: AppMotion.fadeDuration,
    );

    return GameArenaCardShell(
      icon: CupertinoIcons.gift_fill,
      iconColor: const Color(0xFFB91C1C),
      title: 'Mở bao lì xì khai vận',
      description: 'Chọn một phong bao đỏ để bật nắp đón lộc bất ngờ.',
      badgeText: _openedIndex != null ? 'Đã mở' : '3 Bao Lộc',
      badgeBgColor: const Color(0xFFFEF2F2),
      badgeTextColor: const Color(0xFFB91C1C),
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.42),
        haloColor: const Color(0xFFDC2626),
        particles: FortuneParticleBurst.generate(
          seed: _seed,
          count: 30,
          palette: const [
            Color(0xFFF59E0B),
            Color(0xFFDC2626),
            Color(0xFFFDE68A),
            Color(0xFFFB7185),
          ],
        ),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(3, (i) {
              final env = _envelopes[i];
              final isSelected = _openedIndex == i;
              final isOther = _openedIndex != null && !isSelected;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i == 2 ? 0 : 10),
                  child: AnimatedBuilder(
                    animation: _openCtrl,
                    builder: (context, child) {
                      final openT = isSelected ? _openCtrl.value : 0.0;
                      final scale = (!reduce && isSelected)
                          ? 1.0 + 0.06 * math.sin(openT * math.pi)
                          : 1.0;

                      return AnimatedOpacity(
                        duration: opacityDur,
                        curve: AppMotion.standardCurve,
                        opacity: isOther ? 0.52 : 1.0,
                        child: Transform.scale(
                          scale: scale,
                          child: SoftPressScale(
                            enabled: _openedIndex == null,
                            onTap: () => _pickEnvelope(i),
                            child: Semantics(
                              button: true,
                              label: 'Mở bao ${env.tag}',
                              child: Container(
                                height: 112,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF991B1B),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Stack(
                                  children: [
                                    Positioned.fill(
                                      child: CustomPaint(
                                        painter: RedEnvelopePainter(
                                          isOpened: isSelected,
                                          openProgress: openT,
                                        ),
                                      ),
                                    ),
                                    if (child != null)
                                      Positioned.fill(child: child),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 54, 6, 8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isSelected || isOther ? env.prize : env.tag,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFFFFFBEB),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          SoftRevealPanel(
            visible: _openedIndex != null,
            contentKey: ValueKey('env-$_openedIndex-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFECACA),
                      ),
                    ),
                    child: Text(
                      _openedIndex != null
                          ? '${_envelopes[_openedIndex!].prize}: ${_envelopes[_openedIndex!].note}'
                          : '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF7F1D1D),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SoftPressScale(
                      child: OutlinedButton.icon(
                        onPressed: _reshuffle,
                        icon: const Icon(CupertinoIcons.refresh, size: 16),
                        label: const Text(
                          'Tráo lại 3 bao lì xì mới',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB91C1C),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 7. RÚT THẺ THÔNG ĐIỆP 3D FLIP (`Curves.easeInOutCubic`, `AppMorphIcon`
///    & chuyển mượt sang cross-fade khi bật Reduce Motion).
/// ---------------------------------------------------------------------------
class TarotFlipCardsGameCard extends StatefulWidget {
  const TarotFlipCardsGameCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<TarotFlipCardsGameCard> createState() => _TarotFlipCardsGameCardState();
}

class _TarotFlipCardsGameCardState extends State<TarotFlipCardsGameCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final List<AnimationController> _flipCtrls = List.generate(
    3,
    (_) => AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    ),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

  final math.Random _rng = math.Random();
  int? _selectedIdx;
  int _seed = 601;

  static const _deck = <({String title, String message, IconData icon})>[
    (
      title: 'Khởi Sắc',
      message: 'Một khởi đầu mới đang chờ bạn. Hãy bắt đầu từ việc nhỏ nhất.',
      icon: CupertinoIcons.sunrise_fill,
    ),
    (
      title: 'Kiên Định',
      message:
          'Kiên nhẫn và kỷ luật sẽ giúp bạn nhìn ra cơ hội tài chính phù hợp.',
      icon: CupertinoIcons.compass_fill,
    ),
    (
      title: 'Đồng Hành',
      message:
          'Một cuộc trò chuyện chân thành hôm nay có thể mở ra hướng đi mới.',
      icon: CupertinoIcons.person_2_fill,
    ),
    (
      title: 'Minh Tâm',
      message:
          'Giữ tâm trí tĩnh lặng trước quyết định lớn sẽ mang lại kết quả mỹ mãn.',
      icon: CupertinoIcons.sparkles,
    ),
    (
      title: 'Tích Lũy',
      message:
          'Khoản tiết kiệm nhỏ đều đặn hôm nay là nền tảng vững cho ngày mai.',
      icon: CupertinoIcons.shield_lefthalf_fill,
    ),
    (
      title: 'Vượng Lộc',
      message:
          'Năng lượng tích cực thu hút quý nhân và vận hội tài lộc đến gần.',
      icon: CupertinoIcons.sun_max_fill,
    ),
  ];

  late List<({String title, String message, IconData icon})> _hand =
      _deck.take(3).toList();

  @override
  void dispose() {
    for (final c in _flipCtrls) {
      c.dispose();
    }
    _burstCtrl.dispose();
    super.dispose();
  }

  void _flipCard(int index) {
    HapticFeedback.selectionClick();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    if (_flipCtrls[index].value < 0.5) {
      if (disable) {
        _flipCtrls[index].value = 1.0;
      } else {
        _flipCtrls[index].duration =
            reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 720);
        _flipCtrls[index].forward();
        if (!reduce) {
          _burstCtrl.forward(from: 0);
        }
      }
      widget.onRewardPoints(20);
    }
    setState(() {
      _selectedIdx = index;
      _seed += 5;
    });
  }

  void _reshuffleDeck() {
    HapticFeedback.lightImpact();
    for (final c in _flipCtrls) {
      c.reset();
    }
    final shuffled = List.of(_deck)..shuffle(_rng);
    setState(() {
      _hand = shuffled.take(3).toList();
      _selectedIdx = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final tokens = SenThemeTokens.of(context);
    final reduce = AppMotion.isReduceMotion(context);

    return GameArenaCardShell(
      icon: CupertinoIcons.square_stack_3d_up_fill,
      iconColor: tokens.brandPrimary,
      title: 'Rút thẻ thông điệp',
      description: 'Chạm lật thẻ 3D để nhận thông điệp dẫn lối hôm nay.',
      badgeText: _selectedIdx != null ? _hand[_selectedIdx!].title : '3D Flip',
      badgeBgColor: tokens.buttonSecondaryBg,
      badgeTextColor: tokens.brandPrimaryText,
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.42),
        haloColor: tokens.brandPrimary,
        particles: FortuneParticleBurst.generate(seed: _seed, count: 24),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(3, (index) {
              final card = _hand[index];
              final isSelected = _selectedIdx == index;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index == 2 ? 0 : 10),
                  child: AnimatedBuilder(
                    animation: _flipCtrls[index],
                    builder: (context, _) {
                      final curved = Curves.easeInOutCubic
                          .transform(_flipCtrls[index].value);
                      final angle = reduce ? 0.0 : curved * math.pi;
                      final showFront =
                          reduce ? curved >= 0.5 : angle >= math.pi / 2;
                      final liftScale = reduce
                          ? 1.0
                          : 1.0 + 0.08 * math.sin(curved * math.pi);
                      final liftY =
                          reduce ? 0.0 : -5.0 * math.sin(curved * math.pi);

                      return SoftPressScale(
                        onTap: () => _flipCard(index),
                        child: Semantics(
                          button: true,
                          label: 'Rút thẻ ${index + 1}',
                          child: Transform.translate(
                            offset: Offset(0, liftY),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.identity()
                                ..setEntry(3, 2, 0.0014)
                                ..rotateY(angle)
                                ..scaleByDouble(
                                  liftScale,
                                  liftScale,
                                  1.0,
                                  1.0,
                                ),
                              child: showFront
                                  ? Transform(
                                      alignment: Alignment.center,
                                      transform: Matrix4.identity()
                                        ..rotateY(reduce ? 0.0 : math.pi),
                                      child: Container(
                                        height: 112,
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? tokens.buttonSecondaryBg
                                              : const Color(0xFFF8FAFC),
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: isSelected
                                                ? tokens.brandPrimary
                                                : const Color(0xFFCBD5E1),
                                            width: isSelected ? 1.5 : 1.0,
                                          ),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            AppMorphIcon(
                                              icon: card.icon,
                                              size: 22,
                                              color: tokens.brandPrimary,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              card.title,
                                              textAlign: TextAlign.center,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color:
                                                    AppColors.textPrimaryLight,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                  : Container(
                                      height: 112,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF5F8FC),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: const Color(0xFFCBD5E1),
                                        ),
                                      ),
                                      child: Stack(
                                        children: [
                                          const Positioned.fill(
                                            child: CustomPaint(
                                              painter: CardBackPatternPainter(),
                                            ),
                                          ),
                                          Align(
                                            alignment: Alignment.bottomCenter,
                                            child: Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              child: Text(
                                                'Thẻ ${index + 1}',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors
                                                      .textPrimaryLight,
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
                      );
                    },
                  ),
                ),
              );
            }),
          ),
          SoftRevealPanel(
            visible: _selectedIdx != null,
            contentKey: ValueKey('card-$_selectedIdx-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F8FC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.05),
                      ),
                    ),
                    child: Text(
                      _selectedIdx != null
                          ? '${_hand[_selectedIdx!].title}: ${_hand[_selectedIdx!].message}'
                          : '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.42,
                        color: AppColors.textPrimaryLight,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SoftPressScale(
                      child: OutlinedButton.icon(
                        onPressed: _reshuffleDeck,
                        icon: const Icon(CupertinoIcons.shuffle, size: 16),
                        label: const Text(
                          'Xáo lại bộ thẻ mới',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.buttonOutlinedFg,
                          side: BorderSide(color: tokens.buttonOutlinedBorder),
                          minimumSize: const Size.fromHeight(44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ---------------------------------------------------------------------------
/// 8. RUNG CÂY MAI KIM TIỀN HÁI LỘC (Nhún cành êm ái, cánh hoa bay lượn &
///    tuân thủ Reduce Motion).
/// ---------------------------------------------------------------------------
class GoldenTreeShakeCard extends StatefulWidget {
  const GoldenTreeShakeCard({super.key, required this.onRewardPoints});

  final void Function(int points) onRewardPoints;

  @override
  State<GoldenTreeShakeCard> createState() => _GoldenTreeShakeCardState();
}

class _GoldenTreeShakeCardState extends State<GoldenTreeShakeCard>
    with TickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final AnimationController _shakeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1280),
  );
  late final AnimationController _burstCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  final math.Random _rng = math.Random();
  int _seed = 701;
  ({String title, String note, int points})? _harvested;

  static const _harvestPool = <({String title, String note, int points})>[
    (
      title: 'Lộc Kim Tiền +75',
      note:
          'Nhánh mai nở rộ báo hiệu dòng tiền phụ trợ và khoản thưởng bất ngờ.',
      points: 75,
    ),
    (
      title: 'Lộc Quý Nhân +55',
      note: 'Có người sẵn sàng sẻ chia kinh nghiệm quý giá trong công việc.',
      points: 55,
    ),
    (
      title: 'Lộc Phú Quý +90',
      note:
          'Đại cát khai hoa! Thích hợp gửi tiết kiệm tích lũy sinh lời đều đặn.',
      points: 90,
    ),
    (
      title: 'Lộc Bình An +45',
      note:
          'Gia đạo hòa thuận, tâm an trí sáng giúp mọi quyết định tài chính chuẩn xác.',
      points: 45,
    ),
  ];

  bool get _isShaking => _shakeCtrl.isAnimating;

  @override
  void dispose() {
    _shakeCtrl.dispose();
    _burstCtrl.dispose();
    super.dispose();
  }

  Future<void> _shakeTree() async {
    if (_isShaking) return;
    HapticFeedback.mediumImpact();
    final disable = AppMotion.isDisableAnimations(context);
    final reduce = AppMotion.isReduceMotion(context);

    if (!disable) {
      _shakeCtrl.duration =
          reduce ? AppMotion.fadeDuration : const Duration(milliseconds: 1280);
      setState(() {});
      await _shakeCtrl.forward(from: 0);
      if (!mounted) return;
    }

    final reward = _harvestPool[_rng.nextInt(_harvestPool.length)];
    setState(() {
      _harvested = reward;
      _seed += 23;
    });
    HapticFeedback.heavyImpact();
    if (!reduce) {
      _burstCtrl.forward(from: 0);
    }
    widget.onRewardPoints(reward.points);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final reduce = AppMotion.isReduceMotion(context);

    return GameArenaCardShell(
      icon: CupertinoIcons.tree,
      iconColor: const Color(0xFF15803D),
      title: 'Rung cây mai kim tiền',
      description: 'Chạm cây mai vàng để rung nhánh hái bao lộc đầu ngày.',
      badgeText: _harvested != null ? '+${_harvested!.points} Lộc' : 'Mới',
      badgeBgColor: const Color(0xFFDCFCE7),
      badgeTextColor: const Color(0xFF166534),
      particleBurst: FortuneParticleBurst(
        progress: _burstCtrl,
        origin: const Offset(0.5, 0.34),
        haloColor: const Color(0xFFF59E0B),
        particles: FortuneParticleBurst.generate(
          seed: _seed,
          count: 34,
          palette: const [
            Color(0xFFF59E0B),
            Color(0xFFFBBF24),
            Color(0xFFDC2626),
            Color(0xFF10B981),
          ],
        ),
      ),
      child: Column(
        children: [
          Center(
            child: SoftPressScale(
              enabled: !_isShaking,
              onTap: _shakeTree,
              child: AnimatedBuilder(
                animation: _shakeCtrl,
                builder: (context, _) {
                  final t = _shakeCtrl.value;
                  final decay = Curves.easeOut.transform(1.0 - t);
                  final sway = (!reduce && _isShaking)
                      ? math.sin(t * math.pi * 7) * 0.14 * decay
                      : 0.0;
                  final drop = _isShaking
                      ? ((t - 0.32) / 0.68).clamp(0.0, 1.0)
                      : (_harvested != null ? 1.0 : 0.0);

                  return RepaintBoundary(
                    child: SizedBox(
                      width: 146,
                      height: 128,
                      child: CustomPaint(
                        painter: GoldenTreePainter(
                          swayRadians: sway,
                          dropProgress: drop,
                          hasHarvested: _harvested != null && !_isShaking,
                          petalDrift: (!reduce && _isShaking) ? t : 0.0,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          SoftRevealPanel(
            visible: _harvested != null && !_isShaking,
            contentKey: ValueKey('${_harvested?.title}-$_seed'),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFBBF7D0),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      _harvested?.title ?? '',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF166534),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _harvested?.note ?? '',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: AppColors.textSecondaryLight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: SoftPressScale(
              enabled: !_isShaking,
              child: OutlinedButton.icon(
                onPressed: _isShaking ? null : _shakeTree,
                icon: const Icon(CupertinoIcons.sparkles, size: 17),
                label: Text(
                  _isShaking ? 'Đang rung cây hái lộc...' : 'Rung cây hái lộc',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF15803D),
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
