import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/auth/register_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('LoginScreen cards use bottom bar Liquid Glass settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: LoginScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final containers =
        tester.widgetList<GlassContainer>(find.byType(GlassContainer)).toList();
    expect(containers, hasLength(2));
    for (final c in containers) {
      expect(c.quality, GlassQuality.premium);
      expect(c.useOwnLayer, isTrue);
      expect(c.settings, kGlassCardClearMaterial);
    }
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('RegisterScreen cards use bottom bar Liquid Glass settings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: RegisterScreen(termsAccepted: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final containers =
        tester.widgetList<GlassContainer>(find.byType(GlassContainer)).toList();
    expect(containers, hasLength(2));
    for (final c in containers) {
      expect(c.quality, GlassQuality.premium);
      expect(c.useOwnLayer, isTrue);
      expect(c.settings, kGlassClearMaterial);
    }
  });
}
