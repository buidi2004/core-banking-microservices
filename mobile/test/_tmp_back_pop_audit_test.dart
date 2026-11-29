// FILE TẠM — audit hiệu năng push/pop, sẽ xoá sau khi chẩn đoán xong.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/settings_screen.dart';
import 'package:sen_hong_bank/presentation/screens/shell/main_tabs_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';

class _PlainPage extends StatelessWidget {
  const _PlainPage({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(label), leading: const GlassBackButton()),
      body: ListView.builder(
        itemCount: 30,
        itemBuilder: (_, i) => ListTile(title: Text('$label item $i')),
      ),
    );
  }
}

void _mockPlugins() {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async => null,
  );
}

Future<List<double>> _pumpFrames(WidgetTester tester, int frames) async {
  final out = <double>[];
  for (var i = 0; i < frames; i++) {
    final sw = Stopwatch()..start();
    await tester.pump(const Duration(milliseconds: 16));
    sw.stop();
    out.add(sw.elapsedMicroseconds / 1000.0);
  }
  return out;
}

String _fmt(List<double> xs) =>
    xs.map((x) => x.toStringAsFixed(1).padLeft(6)).join(' ');

Future<void> _logRebuilds(Future<void> Function() body,
    {required String title}) async {
  final lines = <String>[];
  final oldPrint = debugPrint;
  final oldFlag = debugPrintRebuildDirtyWidgets;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null) lines.add(message);
  };
  debugPrintRebuildDirtyWidgets = true;
  try {
    await body();
  } finally {
    debugPrint = oldPrint;
    debugPrintRebuildDirtyWidgets = oldFlag;
  }
  final counts = <String, int>{};
  for (final l in lines) {
    final m = RegExp(r'Rebuilde?i?(?:ng|t) ([A-Za-z_<>][A-Za-z0-9_<>, ]*)').firstMatch(l);
    var key = (m?.group(1) ?? l).trim();
    if (key.contains('Focus')) key = 'Focus* (all Focus widgets)';
    counts[key] = (counts[key] ?? 0) + 1;
  }
  for (final l in lines.take(40)) {
    // ignore: avoid_print
    print('   RAW| ${l.split('\n').first}');
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  // ignore: avoid_print
  print('=== $title: ${lines.length} widget rebuilds, '
      '${counts.length} types');
  for (final e in sorted.take(14)) {
    // ignore: avoid_print
    print('   ${e.value.toString().padLeft(5)}  ${e.key}');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AUDIT pop shell thật: Home -> Settings -> back',
      (tester) async {
    _mockPlugins();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final root = GlobalKey<NavigatorState>();
    final router = GoRouter(
      navigatorKey: root,
      initialLocation: '/',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => MainTabsScreen(navigationShell: shell),
          branches: [
            StatefulShellBranch(routes: [
              GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
            ]),
          ],
        ),
        GoRoute(
          parentNavigatorKey: root,
          path: '/settings',
          builder: (_, __) => const SettingsScreen(),
        ),
      ],
    );

    FlutterError.onError = (d) {}; // màn hình thật gọi API -> bỏ qua lỗi mạng
    await tester.pumpWidget(MaterialApp.router(
      theme: AppTheme.lightTheme,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    ));
    await _pumpFrames(tester, 30);

    for (final phase in ['push', 'pop']) {
      if (phase == 'push') {
        await _logRebuilds(() async {
          router.push('/settings');
          await tester.pump(const Duration(milliseconds: 16));
        }, title: 'SHELL push frame#0');
        await _pumpFrames(tester, 60);
      } else {
        for (var i = 0; i < 3; i++) {
          await _logRebuilds(() async {
            if (i == 0) router.pop();
            await tester.pump(const Duration(milliseconds: 16));
          }, title: 'SHELL pop frame#$i');
        }
        await _pumpFrames(tester, 20);
        for (var i = 0; i < 2; i++) {
          await _logRebuilds(() async {
            await tester.pump(const Duration(milliseconds: 16));
          }, title: 'SHELL pop tail frame#$i (frame 23,24)');
        }
      }
    }
  });

  for (final variant in [
    ('custom SmoothFintech', AppTheme.lightTheme),
    ('default Zoom (Material)', AppTheme.lightTheme.copyWith(
        pageTransitionsTheme: const PageTransitionsTheme(builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
        }))),
  ]) {
    testWidgets('AUDIT baseline plain->plain | ${variant.$1}', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final root = GlobalKey<NavigatorState>();
      final router = GoRouter(
        navigatorKey: root,
        initialLocation: '/a',
        routes: [
          GoRoute(path: '/a', builder: (_, __) => const _PlainPage(label: 'A')),
          GoRoute(
              parentNavigatorKey: root,
              path: '/b',
              builder: (_, __) => const _PlainPage(label: 'B')),
        ],
      );
      await tester.pumpWidget(MaterialApp.router(
        theme: variant.$2,
        routerConfig: router,
      ));
      await _pumpFrames(tester, 10);
      router.push('/b');
      final push = await _pumpFrames(tester, 24);
      await _pumpFrames(tester, 30);
      final pop = <double>[];
      SlideTransition? sA, sB;
      for (var i = 0; i < 24; i++) {
        if (i == 5) {
          final slides = tester.widgetList<SlideTransition>(
              find.byType(SlideTransition)).toList();
          sA = slides.isNotEmpty ? slides.first : null;
        }
        if (i == 6 && sA != null) {
          final slides = tester.widgetList<SlideTransition>(
              find.byType(SlideTransition)).toList();
          sB = slides.isNotEmpty ? slides.first : null;
          // ignore: avoid_print
          print('IDENTITY probe: identical=${identical(sA, sB)} '
              'count=${slides.length}');
        }
        final logged = i < 3 || i == 18 || i == 19;
        final sw = Stopwatch()..start();
        if (logged) {
          await _logRebuilds(() async {
            if (i == 0) router.pop();
            await tester.pump(const Duration(milliseconds: 16));
          }, title: '${variant.$1} pop frame#$i');
        } else {
          if (i == 0) router.pop();
          await tester.pump(const Duration(milliseconds: 16));
        }
        sw.stop();
        pop.add(sw.elapsedMicroseconds / 1000.0);
      }
      // ignore: avoid_print
      print('[${variant.$1}] PUSH ms/frame: ${_fmt(push)}');
      // ignore: avoid_print
      print('[${variant.$1}] POP(with logging overhead): '
          '${_fmt(pop.sublist(0, 24))}');
    });
  }
}
