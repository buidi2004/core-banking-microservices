import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/theme/app_motion.dart';

/// ShimmerEffect lượng tử hóa bước chuyển động (~24 bước/giây) và cache [Paint]/[Shader]
/// theo `(step, rect, textDirection)` để tránh cấp phát `LinearGradient.createShader`
/// liên tục 60–120 lần/giây trên màn hình tần số quét cao.
class SenCachedShimmerEffect extends PaintingEffect {
  SenCachedShimmerEffect({
    Color baseColor = SenSkeletonTheme.baseColor,
    Color highlightColor = SenSkeletonTheme.highlightColor,
    AlignmentGeometry begin = const AlignmentDirectional(-1.0, -0.3),
    AlignmentGeometry end = const AlignmentDirectional(1.0, 0.3),
    super.duration = const Duration(milliseconds: 1400),
    this.quantizeSteps = 32,
  })  : _delegate = ShimmerEffect(
          baseColor: baseColor,
          highlightColor: highlightColor,
          begin: begin,
          end: end,
          duration: duration,
        ),
        super(lowerBound: -0.5, upperBound: 1.5);

  SenCachedShimmerEffect._fromDelegate(
    this._delegate, {
    required this.quantizeSteps,
  }) : super(
          lowerBound: _delegate.lowerBound,
          upperBound: _delegate.upperBound,
          reverse: _delegate.reverse,
          duration: _delegate.duration,
        );

  final ShimmerEffect _delegate;
  final int quantizeSteps;

  int? _lastStep;
  Rect? _lastRect;
  TextDirection? _lastDirection;
  Paint? _cachedPaint;

  @override
  Paint createPaint(double t, Rect rect, TextDirection? textDirection) {
    final step = (t * quantizeSteps).round();
    if (_cachedPaint != null &&
        _lastStep == step &&
        _lastRect == rect &&
        _lastDirection == textDirection) {
      return _cachedPaint!;
    }
    final quantizedT = step / quantizeSteps;
    final paint = _delegate.createPaint(quantizedT, rect, textDirection);
    _lastStep = step;
    _lastRect = rect;
    _lastDirection = textDirection;
    _cachedPaint = paint;
    return paint;
  }

  @override
  PaintingEffect lerp(PaintingEffect? other, double t) {
    final otherEffect = other is SenCachedShimmerEffect ? other._delegate : other;
    final lerped = _delegate.lerp(otherEffect, t);
    if (lerped is ShimmerEffect) {
      return SenCachedShimmerEffect._fromDelegate(
        lerped,
        quantizeSteps: quantizeSteps,
      );
    }
    return lerped;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SenCachedShimmerEffect &&
          _delegate == other._delegate &&
          quantizeSteps == other.quantizeSteps;

  @override
  int get hashCode => Object.hash(_delegate, quantizeSteps);
}

/// Bộ màu & hiệu ứng Skeleton Shimmer thống nhất toàn app Sen Hồng Bank.
///
/// Tự động bọc [RepaintBoundary] và tắt animation khi:
/// - Người dùng bật Reduce Motion / Disable Animations
/// - Widget nằm ngoài màn hình (`TickerMode.of(context) == false`, vd: tab ẩn)
abstract final class SenSkeletonTheme {
  static const Color baseColor = Color(0xFFE4E9F1);
  static const Color highlightColor = Color(0xFFF7F9FC);
  static const Color staticColor = Color(0xFFE8EDF3);

  static final SenCachedShimmerEffect shimmerEffect = SenCachedShimmerEffect();

  static final SenCachedShimmerEffect heroShimmerEffect =
      SenCachedShimmerEffect(
    baseColor: Colors.white.withValues(alpha: 0.25),
    highlightColor: Colors.white.withValues(alpha: 0.58),
  );

  static const SolidColorEffect solidEffect = SolidColorEffect(
    color: staticColor,
  );

  static final SolidColorEffect heroSolidEffect = SolidColorEffect(
    color: Colors.white.withValues(alpha: 0.30),
  );

  static PaintingEffect resolveEffect(BuildContext context) {
    return AppMotion.shouldAnimateAmbient(context) ? shimmerEffect : solidEffect;
  }

  static PaintingEffect resolveHeroEffect(BuildContext context) {
    return AppMotion.shouldAnimateAmbient(context)
        ? heroShimmerEffect
        : heroSolidEffect;
  }
}

/// Wrapper [Skeletonizer] chuẩn hiệu năng cho Sen Hồng Bank.
///
/// - Dùng [SenSkeleton] để tự skeletonize UI thật.
/// - Dùng [SenSkeleton.zone] khi cây con chỉ gồm các [Bone] tường minh (bỏ qua
///   duyệt & cắt text metrics của toàn cây widget mỗi frame).
class SenSkeleton extends StatelessWidget {
  const SenSkeleton({
    super.key,
    required this.child,
    this.enabled = true,
    this.ignoreContainers = false,
    this.ignorePointers = true,
    this.containersColor,
    this.enableSwitchAnimation = false,
    this.effect,
  }) : _isZone = false;

  const SenSkeleton.zone({
    super.key,
    required this.child,
    this.enabled = true,
    this.ignoreContainers = false,
    this.ignorePointers = true,
    this.containersColor,
    this.enableSwitchAnimation = false,
    this.effect,
  }) : _isZone = true;

  final Widget child;
  final bool enabled;
  final bool ignoreContainers;
  final bool ignorePointers;
  final Color? containersColor;
  final bool enableSwitchAnimation;
  final PaintingEffect? effect;
  final bool _isZone;

  @override
  Widget build(BuildContext context) {
    final resolvedEffect = effect ?? SenSkeletonTheme.resolveEffect(context);
    final switchAnim =
        enableSwitchAnimation && !AppMotion.isDisableAnimations(context);

    final skeleton = _isZone
        ? Skeletonizer.zone(
            enabled: enabled,
            effect: resolvedEffect,
            ignoreContainers: ignoreContainers,
            ignorePointers: ignorePointers,
            containersColor: containersColor,
            enableSwitchAnimation: switchAnim,
            switchAnimationConfig: const SwitchAnimationConfig(
              duration: Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
            ),
            child: child,
          )
        : Skeletonizer(
            enabled: enabled,
            effect: resolvedEffect,
            ignoreContainers: ignoreContainers,
            ignorePointers: ignorePointers,
            containersColor: containersColor,
            enableSwitchAnimation: switchAnim,
            switchAnimationConfig: const SwitchAnimationConfig(
              duration: Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
            ),
            child: child,
          );

    if (!enabled) return skeleton;
    return RepaintBoundary(child: skeleton);
  }
}

/// Phiên bản Sliver dùng trong [CustomScrollView].
class SenSliverSkeleton extends StatelessWidget {
  const SenSliverSkeleton({
    super.key,
    required this.sliver,
    this.enabled = true,
    this.ignoreContainers = false,
    this.ignorePointers = true,
    this.containersColor,
  }) : _isZone = false;

  const SenSliverSkeleton.zone({
    super.key,
    required this.sliver,
    this.enabled = true,
    this.ignoreContainers = false,
    this.ignorePointers = true,
    this.containersColor,
  }) : _isZone = true;

  final Widget sliver;
  final bool enabled;
  final bool ignoreContainers;
  final bool ignorePointers;
  final Color? containersColor;
  final bool _isZone;

  @override
  Widget build(BuildContext context) {
    final effect = SenSkeletonTheme.resolveEffect(context);
    return _isZone
        ? SliverSkeletonizer.zone(
            enabled: enabled,
            effect: effect,
            ignoreContainers: ignoreContainers,
            ignorePointers: ignorePointers,
            containersColor: containersColor,
            child: sliver,
          )
        : SliverSkeletonizer(
            enabled: enabled,
            effect: effect,
            ignoreContainers: ignoreContainers,
            ignorePointers: ignorePointers,
            containersColor: containersColor,
            child: sliver,
          );
  }
}

Widget _buildListRowCard({
  required int index,
  required bool hasLeadingCircle,
  required bool hasSubtitle,
  required bool hasTrailing,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.90),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: const Color(0xFFE5EAF0),
        width: 0.8,
      ),
    ),
    child: Row(
      children: [
        if (hasLeadingCircle) ...[
          const Bone.circle(size: 44),
          const SizedBox(width: 12),
        ] else ...[
          const Bone.square(
            size: 44,
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Bone.text(
                words: index.isEven ? 3 : 2,
                fontSize: 14,
              ),
              if (hasSubtitle) ...[
                const SizedBox(height: 8),
                const Bone.text(
                  words: 4,
                  fontSize: 11.5,
                ),
              ],
            ],
          ),
        ),
        if (hasTrailing) ...[
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Bone.text(words: 1, fontSize: 14),
              SizedBox(height: 6),
              Bone.text(words: 1, fontSize: 10.5),
            ],
          ),
        ],
      ],
    ),
  );
}

/// Placeholder danh sách dạng card (Giao dịch, Thông báo, Thụ hưởng, Thiết bị, Hóa đơn).
class SenListSkeleton extends StatelessWidget {
  const SenListSkeleton({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 120),
    this.hasTrailing = true,
    this.hasSubtitle = true,
    this.hasLeadingCircle = true,
    this.itemSpacing = 12,
    this.shrinkWrap = false,
    this.physics,
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;
  final bool hasTrailing;
  final bool hasSubtitle;
  final bool hasLeadingCircle;
  final double itemSpacing;
  final bool shrinkWrap;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: physics ?? const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, __) => SizedBox(height: itemSpacing),
        itemBuilder: (_, index) => _buildListRowCard(
          index: index,
          hasLeadingCircle: hasLeadingCircle,
          hasSubtitle: hasSubtitle,
          hasTrailing: hasTrailing,
        ),
      ),
    );
  }
}

/// Placeholder danh sách dạng Sliver lười tải (tránh `shrinkWrap: true` trong CustomScrollView).
class SenSliverListSkeleton extends StatelessWidget {
  const SenSliverListSkeleton({
    super.key,
    this.itemCount = 4,
    this.padding = EdgeInsets.zero,
    this.hasTrailing = true,
    this.hasSubtitle = true,
    this.hasLeadingCircle = true,
    this.itemSpacing = 12,
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;
  final bool hasTrailing;
  final bool hasSubtitle;
  final bool hasLeadingCircle;
  final double itemSpacing;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: padding,
      sliver: SenSliverSkeleton.zone(
        enabled: true,
        sliver: SliverList.separated(
          itemCount: itemCount,
          separatorBuilder: (_, __) => SizedBox(height: itemSpacing),
          itemBuilder: (_, index) => _buildListRowCard(
            index: index,
            hasLeadingCircle: hasLeadingCircle,
            hasSubtitle: hasSubtitle,
            hasTrailing: hasTrailing,
          ),
        ),
      ),
    );
  }
}

/// Placeholder banner ưu đãi (CurvedPromoBanner / Hero Carousel).
class SenBannerSkeleton extends StatelessWidget {
  const SenBannerSkeleton({
    super.key,
    this.height = 180,
    this.margin = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    this.borderRadius = 22,
  });

  final double height;
  final EdgeInsetsGeometry margin;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: Padding(
        padding: margin,
        child: Container(
          height: height,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: const Color(0xFFE5EAF0),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Bone(
                    width: 84,
                    height: 22,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  const Bone.circle(size: 32),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Bone.text(words: 3, fontSize: 16),
                  const SizedBox(height: 8),
                  const Bone.text(words: 5, fontSize: 12),
                  const SizedBox(height: 12),
                  Bone(
                    width: 106,
                    height: 30,
                    borderRadius: BorderRadius.circular(15),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder bộ thẻ (Thẻ ngân hàng, Sổ tiết kiệm, Gói vay, Hạng KYC).
class SenCardsSkeleton extends StatelessWidget {
  const SenCardsSkeleton({
    super.key,
    this.cardCount = 3,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 100),
    this.heroCardHeight = 168,
  });

  final int cardCount;
  final EdgeInsetsGeometry padding;
  final double heroCardHeight;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        children: [
          Container(
            height: heroCardHeight,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE5EAF0)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Bone.text(words: 2, fontSize: 15),
                    Bone.circle(size: 32),
                  ],
                ),
                Spacer(),
                Bone.text(words: 3, fontSize: 22),
                Spacer(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Bone.text(words: 2, fontSize: 12),
                    Bone.text(words: 1, fontSize: 12),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          for (int i = 0; i < cardCount; i++) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAF0)),
              ),
              child: const Row(
                children: [
                  Bone.square(
                    size: 46,
                    borderRadius: BorderRadius.all(Radius.circular(14)),
                  ),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Bone.text(words: 3, fontSize: 14),
                        SizedBox(height: 8),
                        Bone.text(words: 4, fontSize: 11.5),
                      ],
                    ),
                  ),
                  SizedBox(width: 10),
                  Bone.text(words: 1, fontSize: 13),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Placeholder màn hình Hồ sơ / Giấy tờ / Giới thiệu / Tổng hợp chi tiết.
class SenDetailPageSkeleton extends StatelessWidget {
  const SenDetailPageSkeleton({
    super.key,
    this.showAvatarHeader = true,
    this.sectionCount = 3,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 48),
  });

  final bool showAvatarHeader;
  final int sectionCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        children: [
          if (showAvatarHeader) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE5EAF0)),
              ),
              child: const Row(
                children: [
                  Bone.circle(size: 64),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Bone.text(words: 2, fontSize: 17),
                        SizedBox(height: 8),
                        Bone.text(words: 3, fontSize: 12.5),
                        SizedBox(height: 8),
                        Bone.text(words: 2, fontSize: 11.5),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          for (int s = 0; s < sectionCount; s++) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAF0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Bone.text(words: 2, fontSize: 14),
                  const SizedBox(height: 14),
                  for (int r = 0; r < 3; r++) ...[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Bone.text(words: 2, fontSize: 12.5),
                        Bone.text(words: 2, fontSize: 12.5),
                      ],
                    ),
                    if (r < 2) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

/// Placeholder danh sách nút gạt (Cài đặt thông báo / Bảo mật).
class SenToggleListSkeleton extends StatelessWidget {
  const SenToggleListSkeleton({
    super.key,
    this.itemCount = 6,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 40),
  });

  final int itemCount;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.90),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE5EAF0)),
          ),
          child: Row(
            children: [
              const Bone.circle(size: 38),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(words: 3, fontSize: 14),
                    SizedBox(height: 6),
                    Bone.text(words: 5, fontSize: 11.5),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Bone(
                width: 46,
                height: 26,
                borderRadius: BorderRadius.circular(13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Placeholder khung QR cá nhân.
class SenQrSkeleton extends StatelessWidget {
  const SenQrSkeleton({super.key, this.size = 210});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Bone.square(
            size: size,
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          const SizedBox(height: 12),
          const Bone.text(words: 3, fontSize: 12),
        ],
      ),
    );
  }
}

/// Placeholder gọn cho 1 cụm thẻ/section inline (dùng trong màn hình đang có sẵn form).
class SenInlineCardSkeleton extends StatelessWidget {
  const SenInlineCardSkeleton({
    super.key,
    this.rows = 2,
    this.padding = const EdgeInsets.symmetric(vertical: 12),
  });

  final int rows;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SenSkeleton.zone(
      enabled: true,
      child: Padding(
        padding: padding,
        child: Column(
          children: [
            for (int i = 0; i < rows; i++) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5EAF0)),
                ),
                child: const Row(
                  children: [
                    Bone.circle(size: 40),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Bone.text(words: 2, fontSize: 14),
                          SizedBox(height: 6),
                          Bone.text(words: 4, fontSize: 11.5),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < rows - 1) const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
