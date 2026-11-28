import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'VietnamHeroHeader renders bell and search action buttons with Liquid Glass matching bottom bar',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    var notificationTapped = 0;
    var searchTapped = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: VietnamHeroHeader(
              balance: 12580000,
              isHidden: false,
              unreadCount: 3,
              displayName: 'BUI GIA BAO',
              accountNumber: '0987654321',
              onToggleVisibility: () {},
              onNotificationTap: () => notificationTapped++,
              onSearchTap: () => searchTapped++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final glassButtons =
        tester.widgetList<GlassButton>(find.byType(GlassButton)).toList();
    expect(glassButtons, hasLength(2));

    for (final button in glassButtons) {
      expect(button.width, 44);
      expect(button.height, 44);
      expect(button.shape, isA<LiquidOval>());
      expect(button.quality, GlassQuality.premium);
      expect(button.useOwnLayer, isTrue);
      expect(button.settings?.bodyMode, GlassBodyMode.clear);
      expect(button.settings?.frost, 0);
      expect(button.settings?.frostOpacity, 0);
      expect(button.settings?.glassColor, const Color(0x4DFBFBFF));
    }

    expect(find.byIcon(CupertinoIcons.bell_fill), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.search), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.byIcon(CupertinoIcons.bell_fill));
    await tester.pump();
    await tester.tap(find.byIcon(CupertinoIcons.search));
    await tester.pump();

    expect(notificationTapped, 1);
    expect(searchTapped, 1);
  });
}
