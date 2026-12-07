import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_skeleton.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';
import 'package:skeletonizer/skeletonizer.dart';

void main() {
  Widget wrapApp(
    Widget child, {
    bool disableAnimations = false,
    bool tickerEnabled = true,
  }) {
    return MediaQuery(
      data: MediaQueryData(
        size: const Size(412, 915),
        disableAnimations: disableAnimations,
      ),
      child: TickerMode(
        enabled: tickerEnabled,
        child: MaterialApp(
          theme: AppTheme.buildLightTheme(SenThemeTokens.classicSapphire),
          home: Scaffold(body: child),
        ),
      ),
    );
  }

  test('SenCachedShimmerEffect tái sử dụng Paint trong cùng bước lượng tử', () {
    final effect = SenCachedShimmerEffect(quantizeSteps: 20);
    const rect = Rect.fromLTWH(0, 0, 200, 40);

    final p1 = effect.createPaint(0.101, rect, TextDirection.ltr);
    final p2 = effect.createPaint(0.104, rect, TextDirection.ltr);
    final p3 = effect.createPaint(0.250, rect, TextDirection.ltr);

    expect(identical(p1, p2), isTrue);
    expect(identical(p1, p3), isFalse);
  });

  testWidgets('SenSkeleton dùng SenCachedShimmerEffect khi bật motion và SolidColorEffect khi tắt',
      (tester) async {
    await tester.pumpWidget(
      wrapApp(
        const SenSkeleton.zone(
          enabled: true,
          child: Bone.text(words: 2),
        ),
      ),
    );

    final animatedScope =
        tester.widget<SkeletonizerScope>(find.byType(SkeletonizerScope));
    expect(animatedScope.enabled, isTrue);
    expect(animatedScope.isZone, isTrue);
    expect(animatedScope.config.effect, isA<SenCachedShimmerEffect>());

    await tester.pumpWidget(
      wrapApp(
        const SenSkeleton.zone(
          enabled: true,
          child: Bone.text(words: 2),
        ),
        disableAnimations: true,
      ),
    );

    final staticScope =
        tester.widget<SkeletonizerScope>(find.byType(SkeletonizerScope));
    expect(staticScope.config.effect, isA<SolidColorEffect>());

    await tester.pumpWidget(
      wrapApp(
        const SenSkeleton.zone(
          enabled: true,
          child: Bone.text(words: 2),
        ),
        tickerEnabled: false,
      ),
    );

    final offscreenScope =
        tester.widget<SkeletonizerScope>(find.byType(SkeletonizerScope));
    expect(offscreenScope.config.effect, isA<SolidColorEffect>());
  });

  testWidgets('Các preset Skeleton và SenSliverListSkeleton render ổn định',
      (tester) async {
    for (final preset in const [
      SenListSkeleton(itemCount: 4),
      SenBannerSkeleton(),
      SenCardsSkeleton(cardCount: 2),
      SenDetailPageSkeleton(showAvatarHeader: true, sectionCount: 2),
      SenToggleListSkeleton(itemCount: 4),
      SenQrSkeleton(),
      SenInlineCardSkeleton(rows: 2),
    ]) {
      await tester.pumpWidget(wrapApp(preset, disableAnimations: true));
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(
      wrapApp(
        const CustomScrollView(
          slivers: [
            SenSliverListSkeleton(itemCount: 3),
          ],
        ),
        disableAnimations: true,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('VietnamHeroHeader cô lập RepaintBoundary khi loading và bỏ Skeletonizer khi xong',
      (tester) async {
    await tester.pumpWidget(
      wrapApp(
        SingleChildScrollView(
          child: VietnamHeroHeader(
            balance: 0,
            isHidden: false,
            isBalanceLoading: true,
            onToggleVisibility: () {},
          ),
        ),
        disableAnimations: true,
      ),
    );

    final scope =
        tester.widget<SkeletonizerScope>(find.byType(SkeletonizerScope));
    expect(scope.enabled, isTrue);
    expect(scope.isZone, isTrue);
    expect(
      find.ancestor(
        of: find.byType(SkeletonizerScope),
        matching: find.byType(RepaintBoundary),
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      wrapApp(
        SingleChildScrollView(
          child: VietnamHeroHeader(
            balance: 12580000,
            isHidden: false,
            isBalanceLoading: false,
            onToggleVisibility: () {},
          ),
        ),
        disableAnimations: true,
      ),
    );

    expect(find.byType(SkeletonizerScope), findsNothing);
    expect(find.text('12.580.000'), findsOneWidget);
  });
}
