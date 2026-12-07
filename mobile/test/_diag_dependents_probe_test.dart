import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/dio_client.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_theme.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';

const _validJwt =
    'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJ1c2VyLTEiLCJleHAiOjk5OTk5OTk5OTl9.sig';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Probe SoftStaggerEntrance/SoftPressScale/AnimatedServiceIcon & SoftRevealPanel',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{
      AppConstants.keyAccessToken: _validJwt,
      AppConstants.keyUserId: 'user-1',
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('ekyc_sdk/nfc'), (_) async => false);
    await AppSecureStorage.safeWriteBatch(AppSecureStorage.instance, {
      AppConstants.keyAccessToken: _validJwt,
      AppConstants.keyUserId: 'user-1',
    });
    AppSession.unlocked = true;

    await AppThemeNotifier.init();

    final errors = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      errors.add(d.exceptionAsString());
      print('PROBE ERR: ${d.exceptionAsString()}\n${d.stack.toString().split('\n').take(12).join('\n')}');
    };
    addTearDown(() => FlutterError.onError = prev);

    // Test 1: SoftStaggerEntrance + SoftPressScale + AnimatedServiceIcon inside ListView
    // when TickerMode / disableAnimations / Theme flips at exact completion frame + unmount!
    final ticker = ValueNotifier<bool>(true);
    final showChild = ValueNotifier<bool>(true);
    final expanded = ValueNotifier<bool>(false);
    final disableAnim = ValueNotifier<bool>(false);

    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        theme: AppTheme.glassTheme,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: ValueListenableBuilder<bool>(
            valueListenable: disableAnim,
            builder: (context, dis, _) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: dis),
              child: ValueListenableBuilder<bool>(
                valueListenable: ticker,
                builder: (context, tik, _) => TickerMode(
                  enabled: tik,
                  child: ValueListenableBuilder<bool>(
                    valueListenable: showChild,
                    builder: (context, show, _) => Scaffold(
                      body: show
                          ? ListView.builder(
                              itemCount: 12,
                              itemBuilder: (_, i) => i == 11
                                  ? ValueListenableBuilder<bool>(
                                      valueListenable: expanded,
                                      builder: (_, exp, __) => SoftRevealPanel(
                                        visible: exp,
                                        contentKey: const ValueKey('reveal'),
                                        child: const SizedBox(height: 120, child: Text('Expanded')),
                                      ),
                                    )
                                  : SoftStaggerEntrance(
                                      index: i,
                                      child: SoftPressScale(
                                        child: Container(
                                          height: 80,
                                          color: Theme.of(context).colorScheme.surface,
                                          child: AnimatedServiceIcon(
                                            entranceGleam: true,
                                            ambientPulse: true,
                                            child: Builder(
                                              builder: (c) {
                                                // Subtree reads multiple InheritedWidgets!
                                                Theme.of(c);
                                                MediaQuery.of(c);
                                                TickerMode.of(c);
                                                return Text('Tile $i');
                                              },
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Pump partway through stagger, flip expand, flip ticker & disableAnimations, unmount!
    await tester.pump(const Duration(milliseconds: 100));
    expanded.value = true;
    await tester.pump(const Duration(milliseconds: 50));
    disableAnim.value = true;
    ticker.value = false;
    await tester.pump(const Duration(milliseconds: 50));
    disableAnim.value = false;
    ticker.value = true;
    await tester.pump(const Duration(milliseconds: 300));
    showChild.value = false;
    await tester.pump(const Duration(milliseconds: 50));

    // Re-show and trigger RenderAnimatedSize during disableAnimations
    showChild.value = true;
    await tester.pump(const Duration(milliseconds: 50));
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pump(const Duration(milliseconds: 50));
    expanded.value = false;
    await tester.pump(const Duration(milliseconds: 16));
    expanded.value = true;
    disableAnim.value = true;
    await tester.pump(const Duration(milliseconds: 16));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 50));

    print('Errors caught: ${errors.length}');
    expect(errors.where((e) => e.contains('_dependents')), isEmpty);
  });
}
