import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/main.dart';
import 'package:sen_hong_bank/presentation/routes/smooth_page_transitions_builder.dart';
import 'package:sen_hong_bank/presentation/screens/auth/login_screen.dart';
import 'package:sen_hong_bank/presentation/screens/auth/otp_verification_screen.dart';
import 'package:sen_hong_bank/presentation/screens/cards/cards_screen.dart';
import 'package:sen_hong_bank/presentation/screens/home/home_screen.dart';
import 'package:sen_hong_bank/presentation/screens/more/more_screen.dart';
import 'package:sen_hong_bank/presentation/screens/promotions/promotions_screen.dart';
import 'package:sen_hong_bank/presentation/screens/splash/splash_screen.dart';
import 'package:sen_hong_bank/presentation/screens/transfer/transfer_result_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_hint_ticker.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_tab_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/border_beam.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';
import 'package:sen_hong_bank/presentation/widgets/theme_mesh_background.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AnimatedServiceIcon & Motion Effects Tests', () {
    testWidgets(
      'AnimatedServiceIcon wraps existing PNG asset and plays all semantic motions on tap',
      (tester) async {
        for (final motion in ServiceIconMotion.values) {
          var tapped = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: InkWell(
                    onTap: () => tapped++,
                    child: AnimatedServiceIcon(
                      motion: motion,
                      child: Image.asset(
                        'assets/images/service-icons/transfer.png',
                        width: 48,
                        height: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          await tester.tap(find.byType(AnimatedServiceIcon));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 180));
          await tester.pumpAndSettle();

          expect(tapped, equals(1));
          expect(find.byType(Image), findsOneWidget);
        }
      },
    );

    testWidgets(
      'AnimatedServiceIcon entranceGleam runs ShaderMask once then removes it when settled',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: AnimatedServiceIcon(
                  entranceGleam: true,
                  child: Icon(LucideIcons.sparkles, size: 32),
                ),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 220));
        expect(find.byType(ShaderMask), findsOneWidget);

        await tester.pumpAndSettle();
        expect(find.byType(ShaderMask), findsNothing);
      },
    );

    testWidgets(
      'AnimatedServiceIcon ambientPulse pauses under reduceMotion and TickerMode off',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: AnimatedServiceIcon(
                    ambientPulse: true,
                    entranceGleam: true,
                    child: Icon(LucideIcons.gift, size: 28),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(find.byType(ShaderMask), findsNothing);
        expect(find.byIcon(LucideIcons.gift), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: TickerMode(
                enabled: false,
                child: Center(
                  child: AnimatedServiceIcon(
                    ambientPulse: true,
                    child: Icon(LucideIcons.gift, size: 28),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(LucideIcons.gift), findsOneWidget);
      },
    );

    testWidgets(
      'SoftPressScale cancels compression when pointer drags beyond scroll slop',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Center(
                child: SoftPressScale(
                  child: SizedBox(width: 120, height: 60, child: Text('Tile')),
                ),
              ),
            ),
          ),
        );

        final gesture =
            await tester.startGesture(tester.getCenter(find.text('Tile')));
        await tester.pump(const Duration(milliseconds: 110));
        await gesture.moveBy(const Offset(0, -30));
        await tester.pumpAndSettle();
        await gesture.up();
        await tester.pumpAndSettle();

        expect(find.text('Tile'), findsOneWidget);
      },
    );

    testWidgets(
      'SoftFrostedGlassPanel switches to opaque fallback without BackdropFilter in High Contrast',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(highContrast: true),
            child: MaterialApp(
              home: Scaffold(
                body: SoftFrostedGlassPanel(
                  child: Text('High Contrast Glass'),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(BackdropFilter), findsNothing);
        expect(find.text('High Contrast Glass'), findsOneWidget);
      },
    );

    testWidgets(
      'BorderBeam, AnimatedTabIcon, ChatbotLottieAvatar, and AnimatedHintTicker respect Reduce Motion',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    BorderBeam(child: Text('Static Beam')),
                    AnimatedTabIcon(
                      icon: LucideIcons.house,
                      isSelected: true,
                      color: Colors.blue,
                      tabType: AnimatedTabType.home,
                    ),
                    ChatbotLottieAvatar(size: 56),
                    AnimatedHintTicker(hints: ['Hint 1', 'Hint 2']),
                  ],
                ),
              ),
            ),
          ),
        );

        // If BorderBeam or ChatbotLottieAvatar leaked an active repeat ticker under
        // disableAnimations, pumpAndSettle would time out.
        await tester.pumpAndSettle();

        final lottie = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
        expect(lottie.animate, isFalse);
        expect(lottie.repeat, isFalse);
        expect(find.text('Static Beam'), findsOneWidget);
      },
    );

    testWidgets(
      'Core screens render attached AnimatedServiceIcon widgets cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AnimatedServiceIcon), findsAtLeastNWidgets(14));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const MaterialApp(home: CardsScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AnimatedServiceIcon), findsAtLeastNWidgets(5));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const MaterialApp(home: PromotionsScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AnimatedServiceIcon), findsAtLeastNWidgets(8));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const MaterialApp(home: MoreScreen()));
        await tester.pumpAndSettle();
        expect(find.byType(AnimatedServiceIcon), findsAtLeastNWidgets(10));
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          const MaterialApp(
            home: TransferResultScreen(
              recipient: 'NGUYEN VAN A',
              amount: 250000,
              note: 'Test transfer',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(LucideIcons.check), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(AnimatedServiceIcon), findsAtLeastNWidgets(6));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppPageTransitions.appEntryReveal keeps LiquidGlass subtree unwrapped from FadeTransition',
      (tester) async {
        final router = GoRouter(
          initialLocation: '/splash',
          routes: [
            GoRoute(
              path: '/splash',
              builder: (_, __) => const Scaffold(body: Text('Splash')),
            ),
            GoRoute(
              path: '/entry',
              pageBuilder: (_, state) => AppPageTransitions.appEntryReveal(
                key: state.pageKey,
                child: const Scaffold(
                  body: GlassCard(child: Text('Entered App')),
                ),
              ),
            ),
          ],
        );

        await tester.pumpWidget(
          LiquidGlassWidgets.wrap(
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        router.go('/entry');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        // GlassCard không bị bọc dưới FadeTransition hay ScaleTransition (tránh saveLayer/resample)
        final fadeOverGlass = find.ancestor(
          of: find.byType(GlassCard),
          matching: find.byType(FadeTransition),
        );
        expect(fadeOverGlass, findsNothing);
        final scaleOverGlass = find.ancestor(
          of: find.byType(GlassCard),
          matching: find.byType(ScaleTransition),
        );
        expect(scaleOverGlass, findsNothing);

        await tester.pumpAndSettle();
        expect(find.text('Entered App'), findsOneWidget);
      },
    );

    testWidgets(
      'SoftStaggerEntrance settles cleanly without leaving residual Opacity/FadeTransition wrappers',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SoftStaggerEntrance(
                index: 1,
                child: Text('Settled Card'),
              ),
            ),
          ),
        );

        await tester.pump();
        expect(find.byType(FadeTransition), findsWidgets);

        await tester.pumpAndSettle();
        expect(find.text('Settled Card'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(SoftStaggerEntrance),
            matching: find.byType(FadeTransition),
          ),
          findsNothing,
        );
      },
    );

    testWidgets(
      'LoginScreen hydrates masked returning user on frame 0 from L1 cache without layout flash',
      (tester) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async => null,
        );
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            null,
          );
        });

        await AppSecureStorage.safeWriteBatch(
          AppSecureStorage.instance,
          const {
            AppConstants.keyPhoneNumber: '0901234567',
            AppConstants.keyFullName: 'NGUYEN VAN B',
          },
        );
        addTearDown(
          () => AppSecureStorage.safeDeleteAll(AppSecureStorage.instance),
        );

        await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
        // Frame 0 ngay lập tức hiển thị tên tài khoản từ L1 RAM cache, không nháy form người mới
        expect(find.text('Xin chào,'), findsOneWidget);
        expect(find.text('NGUYEN VAN B'), findsOneWidget);
        expect(find.text('Chào mừng bạn,'), findsNothing);
      },
    );

    testWidgets(
      'SenHongApp disables root background TickerMode while SplashScreen is active',
      (tester) async {
        await tester.pumpWidget(const SenHongApp());
        final bgFinder = find.byType(ThemeMeshBackground, skipOffstage: false);
        expect(bgFinder, findsOneWidget);
        final tickerAncestor = find.ancestor(
          of: bgFinder,
          matching: find.byType(TickerMode, skipOffstage: false),
        );
        expect(tickerAncestor, findsAtLeastNWidgets(1));
        final tickerMode = tester.widget<TickerMode>(tickerAncestor.first);
        expect(tickerMode.enabled, isFalse);

        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      },
    );

    test(
      'AppSecureStorage.safeRead skips repeat platform IPC for known missing keys',
      () async {
        var readCount = 0;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
          (call) async {
            if (call.method == 'read') readCount++;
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

        await AppSecureStorage.safeDeleteAll(AppSecureStorage.instance);
        await AppSecureStorage.safeRead(
          AppSecureStorage.instance,
          key: 'missing_key_probe',
        );
        await AppSecureStorage.safeRead(
          AppSecureStorage.instance,
          key: 'missing_key_probe',
        );
        expect(readCount, equals(1));
      },
    );

    testWidgets(
        'AppThemeState equality prevents redundant notifier emissions and prewarmShader is safe',
        (tester) async {
      const a = AppThemeState();
      const b = AppThemeState();
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.copyWith(useMeshBackground: true), isNot(equals(a)));

      await tester.runAsync(() async {
        await expectLater(ThemeMeshBackground.prewarmShader(), completes);
        await expectLater(SplashScreen.prewarmShader(), completes);
      });

      await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, equals(const Color(0xFFF4F8FF)));
      expect(scaffold.backgroundColor!.computeLuminance(), greaterThan(0.85));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });

    testWidgets(
      'OtpVerificationScreen hides registration steps when non-register and switches channels cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          const MaterialApp(
            home: OtpVerificationScreen(
              phone: '0901234567',
              email: 'test@senbank.vn',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Xác thực OTP'), findsOneWidget);
        expect(find.text('Nhập mã OTP'), findsOneWidget);
        expect(find.text('Gửi tới test@senbank.vn'), findsOneWidget);
        expect(find.text('Tạo PIN'), findsNothing);
        expect(find.text('Nhận cuộc gọi OTP'), findsNothing);

        await tester.tap(find.text('Smart OTP'));
        await tester.pumpAndSettle();
        expect(find.text('Nhập mã từ Smart OTP trên thiết bị'), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: OtpVerificationScreen(
              phone: '0901234567',
              extra: {'password': 'secret', 'fullName': 'Test'},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Tạo PIN'), findsOneWidget);
      },
    );

    testWidgets(
      'SoftPressScale + SoftStaggerEntrance + AnimatedServiceIcon trigger onTap on very first tap even across frames',
      (tester) async {
        var pressTaps = 0;
        var staggerTaps = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  SoftPressScale(
                    child: Material(
                      child: InkWell(
                        onTap: () => pressTaps++,
                        child: const SizedBox(
                          width: 120,
                          height: 60,
                          child: Center(
                            child: AnimatedServiceIcon(
                              child: Text('First Tap Card'),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SoftStaggerEntrance(
                    index: 0,
                    child: SoftPressScale(
                      child: Material(
                        child: InkWell(
                          onTap: () => staggerTaps++,
                          child: const SizedBox(
                            width: 120,
                            height: 60,
                            child: Center(child: Text('Stagger Tap Card')),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        // Hold pointer down across multiple animation frames before lifting
        final g1 = await tester.startGesture(
          tester.getCenter(find.text('First Tap Card')),
        );
        await tester.pump(const Duration(milliseconds: 45));
        await g1.up();
        await tester.pumpAndSettle();
        expect(pressTaps, equals(1));

        // Tap while SoftStaggerEntrance transitions from animating -> completed
        await tester.pump(const Duration(milliseconds: 350));
        final g2 = await tester.startGesture(
          tester.getCenter(find.text('Stagger Tap Card')),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await g2.up();
        await tester.pumpAndSettle();
        expect(staggerTaps, equals(1));
      },
    );
  });
}
