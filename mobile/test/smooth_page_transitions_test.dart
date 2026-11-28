import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_branch_container.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'SmoothFintechPageTransitionsBuilder tái sử dụng SlideTransition và không bọc FadeTransition lên GlassBackButton',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final rootKey = GlobalKey<NavigatorState>();
    final router = GoRouter(
      navigatorKey: rootKey,
      initialLocation: '/first',
      routes: [
        GoRoute(
          path: '/first',
          builder: (_, __) => const Scaffold(
            body: Center(child: Text('Trang 1')),
          ),
        ),
        GoRoute(
          parentNavigatorKey: rootKey,
          path: '/second',
          builder: (_, __) => Scaffold(
            appBar: AppBar(
              leading: const GlassBackButton(),
              title: const Text('Trang 2'),
            ),
            body: const Center(child: Text('Nội dung trang 2')),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();

    router.push('/second');
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));

    final slideFrame1 = tester.widgetList<SlideTransition>(
      find.byType(SlideTransition),
    ).toList();
    expect(slideFrame1, isNotEmpty);

    await tester.pump(const Duration(milliseconds: 16));
    final slideFrame2 = tester.widgetList<SlideTransition>(
      find.byType(SlideTransition),
    ).toList();

    // Tái sử dụng chính xác cùng Animation/CurvedAnimation instance giữa các frame animation
    expect(slideFrame2.length, slideFrame1.length);
    for (var i = 0; i < slideFrame1.length; i++) {
      expect(
        identical(slideFrame1[i].position, slideFrame2[i].position),
        isTrue,
      );
    }

    // GlassBackButton không bị bọc dưới FadeTransition (tránh GPU saveLayer qua BackdropFilter)
    final backFadeAncestors = find.ancestor(
      of: find.byType(GlassBackButton),
      matching: find.byType(FadeTransition),
    );
    expect(backFadeAncestors, findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('Nội dung trang 2'), findsOneWidget);

    // Chạm GlassBackButton quay lại Trang 1 mượt mà
    await tester.tap(find.byType(GlassBackButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    final popFrame1 = tester.widgetList<SlideTransition>(
      find.byType(SlideTransition),
    ).toList();
    await tester.pump(const Duration(milliseconds: 16));
    final popFrame2 = tester.widgetList<SlideTransition>(
      find.byType(SlideTransition),
    ).toList();
    expect(popFrame2.length, popFrame1.length);
    for (var i = 0; i < popFrame1.length; i++) {
      expect(
        identical(popFrame1[i].position, popFrame2[i].position),
        isTrue,
      );
    }

    await tester.pumpAndSettle();
    expect(find.text('Trang 1'), findsOneWidget);
  });

  test('AppSecureStorage.isKeyKnown và readCached trả về đồng bộ sau khi nạp L1 cache',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        if (call.method == 'read') return 'token_abc';
        return null;
      },
    );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
        null,
      );
    });

    const storage = FlutterSecureStorage();
    await AppSecureStorage.safeDeleteAll(storage);
    expect(AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken), isFalse);

    final val = await AppSecureStorage.safeRead(
      storage,
      key: AppConstants.keyAccessToken,
    );
    expect(val, 'token_abc');
    expect(AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken), isTrue);
    expect(AppSecureStorage.readCached(AppConstants.keyAccessToken), 'token_abc');
  });

  testWidgets(
      'AnimatedBranchContainer chỉ build tab khi được truy cập và giữ state với RepaintBoundary',
      (WidgetTester tester) async {
    var tab0Builds = 0;
    var tab1Builds = 0;
    var tab2Builds = 0;

    Widget buildShell(int index) {
      return MaterialApp(
        home: AnimatedBranchContainer(
          currentIndex: index,
          children: [
            Builder(builder: (_) {
              tab0Builds++;
              return const Text('Tab 0');
            }),
            Builder(builder: (_) {
              tab1Builds++;
              return const Text('Tab 1');
            }),
            Builder(builder: (_) {
              tab2Builds++;
              return const Text('Tab 2');
            }),
          ],
        ),
      );
    }

    await tester.pumpWidget(buildShell(0));
    expect(tab0Builds, 1);
    expect(tab1Builds, 0);
    expect(tab2Builds, 0);

    await tester.pumpWidget(buildShell(1));
    expect(tab1Builds, 1);
    expect(tab2Builds, 0);
    expect(find.byType(RepaintBoundary), findsWidgets);
  });
}
