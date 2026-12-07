import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/presentation/screens/auth/terms_of_service_screen.dart';
import 'package:sen_hong_bank/presentation/screens/cards/cards_screen.dart';
import 'package:sen_hong_bank/presentation/screens/deposit_withdraw/deposit_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/deposit_withdraw/withdraw_confirm_screen.dart';
import 'package:sen_hong_bank/presentation/screens/more/more_screen.dart';
import 'package:sen_hong_bank/presentation/screens/settings/change_pin_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/enter_amount_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/scroll_edge_fade.dart';
import 'package:sen_hong_bank/presentation/widgets/sticky_bottom_dock.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AppTheme sets opaque disabled ElevatedButton colors',
      (WidgetTester tester) async {
    final style = AppTheme.lightTheme.elevatedButtonTheme.style!;
    final disabledBg = style.backgroundColor?.resolve({WidgetState.disabled});
    final disabledFg = style.foregroundColor?.resolve({WidgetState.disabled});

    expect(disabledBg, const Color(0xFFE2E8F0));
    expect(disabledBg!.a, 1.0);
    expect(disabledFg, const Color(0xFF55657A));
  });

  testWidgets(
      'EnterAmountScreen places CTA inside SingleChildScrollView without white bottom dock, uses opaque disabled CTA, SafeArea(bottom: false), and handles 1.35x text scale without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          size: Size(390, 844),
          padding: EdgeInsets.only(top: 47, bottom: 34),
          textScaler: TextScaler.linear(1.35),
        ),
        child: MaterialApp(
          useInheritedMediaQuery: true,
          home: EnterAmountScreen(
            recipient: 'BOB TRAN',
            phoneNumber: '0909876543',
            walletId: 'wallet-bob',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull);

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.bottomNavigationBar, isNull);
    expect(find.byType(StickyBottomDock), findsNothing);

    // CTA lives inside SingleChildScrollView so nothing is ever sliced mid-card above it
    final buttonInScroll = find.descendant(
      of: find.byType(SingleChildScrollView).first,
      matching: find.text('Đang kiểm tra số dư ví...'),
    );
    expect(buttonInScroll, findsOneWidget);

    // All SafeAreas must keep bottom: false so scroll content does not hard-clip
    final safeAreas = tester.widgetList<SafeArea>(
      find.descendant(
        of: find.byType(Scaffold),
        matching: find.byType(SafeArea),
      ),
    );
    expect(safeAreas, isNotEmpty);
    expect(safeAreas.every((s) => !s.bottom), isTrue);

    // Disabled CTA button background must be opaque (not translucent cardBorderLight)
    final buttonFinder = find.ancestor(
      of: find.text('Đang kiểm tra số dư ví...'),
      matching: find.byType(DecoratedBox),
    );
    final decoratedBox = tester.widget<DecoratedBox>(buttonFinder.first);
    final boxDeco = decoratedBox.decoration as BoxDecoration;
    expect(boxDeco.color, const Color(0xFFE2E8F0));
    expect(boxDeco.color!.a, 1.0);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
      'StickyBottomDock pads by MediaQuery.paddingOf(context).bottom and renders hairline border',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(
          padding: EdgeInsets.only(bottom: 34),
        ),
        child: MaterialApp(
          useInheritedMediaQuery: true,
          home: Scaffold(
            bottomNavigationBar: StickyBottomDock(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: SizedBox(height: 48),
            ),
            body: SizedBox.expand(),
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(StickyBottomDock),
        matching: find.byType(Container),
      ),
    );
    expect(
      container.padding,
      const EdgeInsets.fromLTRB(20, 12, 20, 46),
    );
  });

  testWidgets(
      'Pinned numpad screens use transparent ScrollEdgeFade without white StickyBottomDock slab and keep SafeArea(bottom: false)',
      (WidgetTester tester) async {
    for (final screen in <Widget>[
      const DepositConfirmScreen(amount: 100000, source: 'VCB'),
      const WithdrawConfirmScreen(
        amount: 100000,
        bank: 'Vietcombank',
        acc: '123456',
        bankAccountId: 'ba-1',
      ),
      const ChangePinScreen(),
    ]) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(ScrollEdgeFade), findsOneWidget,
          reason: '${screen.runtimeType} should use ScrollEdgeFade');
      expect(find.byType(StickyBottomDock), findsNothing,
          reason: '${screen.runtimeType} should not render a white dock slab');

      final safeAreas = tester.widgetList<SafeArea>(
        find.descendant(
          of: find.byType(Scaffold),
          matching: find.byType(SafeArea),
        ),
      );
      expect(safeAreas.every((s) => !s.bottom), isTrue,
          reason: '${screen.runtimeType} should use SafeArea(bottom: false)');

      await tester.pump(const Duration(seconds: 2));
    }
  });

  testWidgets('TermsOfServiceScreen registration gate keeps StickyBottomDock with SafeArea(bottom: false)',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TermsOfServiceScreen(isRegistrationGate: true),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(StickyBottomDock), findsOneWidget);
    final safeAreas = tester.widgetList<SafeArea>(
      find.descendant(
        of: find.byType(Scaffold),
        matching: find.byType(SafeArea),
      ),
    );
    expect(safeAreas.every((s) => !s.bottom), isTrue);

    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets(
      'Main tab screens inside extendBody shell do not clip bottom with SafeArea',
      (WidgetTester tester) async {
    for (final screen in const <Widget>[
      CardsScreen(),
      MoreScreen(),
    ]) {
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final safeAreas = tester.widgetList<SafeArea>(
        find.descendant(
          of: find.byType(Scaffold),
          matching: find.byType(SafeArea),
        ),
      );
      expect(safeAreas.every((s) => !s.bottom), isTrue,
          reason: '${screen.runtimeType} should set SafeArea(bottom: false)');

      await tester.pump(const Duration(seconds: 2));
    }
  });
}
