import 'dart:async' show unawaited;
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'core/constants/app_constants.dart';
import 'core/network/dio_client.dart';
import 'core/network/push_notification_service.dart';
import 'core/storage/app_secure_storage.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_theme_notifier.dart';
import 'core/theme/hero_banner_notifier.dart';
import 'core/theme/login_background_notifier.dart';
import 'core/utils/navigation_utils.dart';
import 'presentation/routes/app_router.dart';
import 'presentation/screens/splash/splash_screen.dart';
import 'presentation/widgets/floating_notification_hud.dart';
import 'presentation/widgets/theme_mesh_background.dart';
import 'presentation/widgets/user_avatar_widget.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Giới hạn ImageCache RAM (mặc định Flutter 100 MB / 1000 ảnh -> 48 MB / 80 ảnh)
  // giúp giảm RSS trên máy Android thật khi cuộn nhiều banner/avatar.
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 48 << 20
    ..maximumSize = 80;

  // Chỉ nạp đồng bộ những thành phần bắt buộc cho frame 0 (Splash + Theme + Auth cache)
  // để hiển thị Splash Screen ngay lập tức; các service & shader khác nạp song song
  // ngay sau frame đầu tiên trong _initBackgroundServices().
  await Future.wait([
    AppThemeNotifier.init(),
    AppSecureStorage.safeReadMany(
      AppSecureStorage.instance,
      const [
        AppConstants.keyAccessToken,
        AppConstants.keyPhoneNumber,
        AppConstants.keyFullName,
        'biometric_saved_password',
        AppConstants.keyUserId,
        AppConstants.keyWalletId,
        'device_id',
      ],
    ),
    LiquidGlassWidgets.initialize(enablePerformanceMonitor: false),
    SplashScreen.prewarmShader(),
  ]);

  // Khởi chạy ứng dụng ngay lập tức để render Splash Screen hoa sen nở không độ trễ
  runApp(
    LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      // Tự động điều chỉnh trần chất lượng (premium -> standard) nếu GPU thiết bị
      // vượt ngưỡng frame budget, giữ sàn standard để không rớt về BackdropFilter.
      adaptiveQuality: true,
      adaptiveConfig: const GlassAdaptiveScopeConfig(
        minQuality: GlassQuality.standard,
        maxQuality: GlassQuality.premium,
        frostStep: true,
        allowStepUp: false,
      ),
      theme: AppTheme.glassTheme,
      child: const SenHongApp(),
    ),
  );

  // Nạp cấu hình gateway, avatar/banner, shader nền, và FCM ngầm sau frame đầu tiên
  _initBackgroundServices();
}

void _initBackgroundServices() {
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future.wait([
      DioClient.initSavedGateway(),
      UserAvatarNotifier.init(),
      HeroBannerNotifier.init(),
      LoginBackgroundNotifier.init(),
      ThemeMeshBackground.prewarmShader(),
    ]);
    // Kiểm tra/đồng bộ endpoint ngầm sau khi đã nạp gateway đã lưu
    unawaited(DioClient.syncGatewayInBackground());
    // Không xin quyền hệ thống tại đây để tránh làm phiền người dùng lúc mở app
    // Quyền hệ thống sẽ được xin sau khi người dùng hoàn tất đăng nhập hoặc đăng ký
    try {
      await PushNotificationService().initialize();
    } catch (e) {
      debugPrint('Không thể khởi tạo PushNotificationService: $e');
    }
  });
}

class SenHongApp extends StatefulWidget {
  const SenHongApp({super.key});

  @override
  State<SenHongApp> createState() => _SenHongAppState();
}

@immutable
class _RouteVisualState {
  const _RouteVisualState({
    required this.path,
    required this.hasActiveTransition,
  });

  final String path;
  final bool hasActiveTransition;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _RouteVisualState &&
          other.path == path &&
          other.hasActiveTransition == hasActiveTransition;

  @override
  int get hashCode => Object.hash(path, hasActiveTransition);
}

class _SenHongAppState extends State<SenHongApp> with WidgetsBindingObserver {
  final ValueNotifier<bool> _isBackgroundedNotifier =
      ValueNotifier<bool>(false);
  bool? _lastLightSurface;
  late final ValueNotifier<_RouteVisualState> _routeVisualStateNotifier;
  bool _routeSyncScheduled = false;

  _RouteVisualState _readRouteVisualState() {
    final path = resolveTopRouteUri(appRouter).path;
    return _RouteVisualState(
      path: path.isEmpty ? '/' : path,
      hasActiveTransition: rootTransitionObserver.hasActiveTransition.value,
    );
  }

  @override
  void initState() {
    super.initState();
    _routeVisualStateNotifier =
        ValueNotifier<_RouteVisualState>(_readRouteVisualState());
    appRouter.routerDelegate.addListener(_onRouteChanged);
    rootTransitionObserver.hasActiveTransition.addListener(_onRouteChanged);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Giải mã sẵn ảnh nền kính, logo sen 3D và banner với đúng ResizeImage key
      // khớp cacheWidth/cacheHeight của widget đích để chuyển màn không bị khựng.
      precacheImage(
        const ResizeImage(
          AssetImage('assets/images/glass_background_pattern.webp'),
          width: 720,
        ),
        context,
      );
      precacheImage(
        const ResizeImage(
          AssetImage('assets/icons/senbank_lotus_isolated.png'),
          width: 384,
          height: 384,
        ),
        context,
      );
      final heroSource = HeroBannerNotifier.bannerNotifier.value.source;
      if (heroSource.startsWith('assets/')) {
        precacheImage(
          ResizeImage(AssetImage(heroSource), width: 1080),
          context,
        );
      }
      // Nền đăng nhập khác nền kính hoa sen: nạp sẵn đúng cacheWidth: 1280
      final loginBgSource =
          LoginBackgroundNotifier.backgroundNotifier.value.source;
      if (loginBgSource.startsWith('assets/') &&
          loginBgSource != LoginBackgroundNotifier.glassLotusAssetPath) {
        precacheImage(
          ResizeImage(AssetImage(loginBgSource), width: 1280),
          context,
        );
      }
    });
  }

  void _onRouteChanged() {
    if (!mounted) return;
    final nextState = _readRouteVisualState();
    if (nextState == _routeVisualStateNotifier.value) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_routeSyncScheduled) return;
      _routeSyncScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _routeSyncScheduled = false;
        if (!mounted) return;
        final resolved = _readRouteVisualState();
        if (resolved != _routeVisualStateNotifier.value) {
          _routeVisualStateNotifier.value = resolved;
        }
      });
    } else {
      _routeVisualStateNotifier.value = nextState;
    }
  }

  @override
  void dispose() {
    appRouter.routerDelegate.removeListener(_onRouteChanged);
    rootTransitionObserver.hasActiveTransition.removeListener(_onRouteChanged);
    WidgetsBinding.instance.removeObserver(this);
    _routeVisualStateNotifier.dispose();
    _isBackgroundedNotifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Apple Financial Security: Khi người dùng vuốt mở App Switcher hoặc khóa màn hình,
    // tự động che mờ (Privacy Blur) toàn bộ nội dung số dư và giao dịch tài chính.
    final shouldBlur = state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused;
    if (shouldBlur != _isBackgroundedNotifier.value && mounted) {
      _isBackgroundedNotifier.value = shouldBlur;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppThemeState>(
      valueListenable: AppThemeNotifier.themeNotifier,
      builder: (context, themeState, _) {
        final tokens = themeState.tokens;
        final lightTokens = themeState.isDarkMode
            ? themeState.preset.tokens.copyWith(
                buttonFinish: themeState.buttonFinish,
              )
            : tokens;
        final darkTokens = tokens.isDark ? tokens : tokens.forDarkMode();
        return MaterialApp.router(
          title: 'Sen Hồng Bank',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.buildLightTheme(lightTokens),
          darkTheme: AppTheme.buildDarkTheme(darkTokens),
          themeMode: themeState.isDarkMode ? ThemeMode.dark : ThemeMode.light,
          themeAnimationDuration: const Duration(milliseconds: 420),
          themeAnimationCurve: Curves.easeInOutCubic,
          locale: const Locale('vi', 'VN'),
          supportedLocales: const [Locale('vi', 'VN')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          routerConfig: appRouter,
          scrollBehavior: const SmoothFintechScrollBehavior(),
          builder: (context, child) {
            final appOverlay = GlobalFloatingNotificationOverlay(
              child: Material(
                type: MaterialType.transparency,
                child: child ?? const SizedBox.shrink(),
              ),
            );
            return ValueListenableBuilder<_RouteVisualState>(
              valueListenable: _routeVisualStateNotifier,
              child: appOverlay,
              builder: (context, visualState, overlayChild) {
                final routePath = visualState.path;
                final isLoginRoute = routePath.startsWith('/auth/login');
                final isSplashRoute = routePath == '/splash';
                final lightSurface = !themeState.isDarkMode &&
                    routePath != '/' &&
                    routePath != '/scan-qr' &&
                    !isLoginRoute;
                // SplashScreen, LoginScreen, ScanQR và MainTabsScreen đều tự
                // vẽ nền toàn màn hình (shader/gradient/mesh/camera riêng) nên
                // tạm dừng ticker & ẩn nền gốc để tránh chạy trùng GPU layer/shader.
                // Không ẩn khi còn animation pop/vuốt-back đang chạy để tránh hở
                // nền đen #000000 dưới các màn hình dùng Scaffold trong suốt.
                final hasOwnFullBackground = isSplashRoute ||
                    isLoginRoute ||
                    routePath == '/scan-qr' ||
                    routePath == '/' ||
                    routePath == '/cards' ||
                    routePath.startsWith('/promotions') ||
                    routePath == '/more';
                final hideAppBackground =
                    hasOwnFullBackground && !visualState.hasActiveTransition;
                final overlayStyle = SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness:
                      lightSurface ? Brightness.dark : Brightness.light,
                  statusBarBrightness:
                      lightSurface ? Brightness.light : Brightness.dark,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness:
                      (isLoginRoute || themeState.isDarkMode)
                          ? Brightness.light
                          : Brightness.dark,
                  systemNavigationBarDividerColor: Colors.transparent,
                  systemNavigationBarContrastEnforced: false,
                );
                if (_lastLightSurface != lightSurface) {
                  _lastLightSurface = lightSurface;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      SystemChrome.setSystemUIOverlayStyle(overlayStyle);
                    }
                  });
                }

                return AnnotatedRegion<SystemUiOverlayStyle>(
                  value: overlayStyle,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Ảnh nền tách thành const widget riêng bọc RepaintBoundary —
                      // chỉ hiện và chạy ticker ở các route cần nền chung.
                      Offstage(
                        offstage: hideAppBackground,
                        child: TickerMode(
                          enabled: !hideAppBackground,
                          child: const RepaintBoundary(child: _AppBackground()),
                        ),
                      ),
                      // Các màn hình hiển thị đè lên trên ảnh nền kèm Thông báo nổi toàn app
                      overlayChild!,
                      // Apple Privacy Protection Blur Screen (App Switcher)
                      ValueListenableBuilder<bool>(
                        valueListenable: _isBackgroundedNotifier,
                        builder: (context, isBackgrounded, _) {
                          if (!isBackgrounded) return const SizedBox.shrink();
                          return RepaintBoundary(
                            child: ClipRect(
                              child: BackdropFilter(
                                filter:
                                    ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                                child: Container(
                                  color: Colors.white.withOpacity(0.88),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 72,
                                          height: 72,
                                          decoration: BoxDecoration(
                                            color: tokens.brandPrimary
                                                .withOpacity(0.1),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            CupertinoIcons.lock_fill,
                                            size: 40,
                                            color: tokens.brandPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          'Bảo Mật Ngân Hàng Số',
                                          style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                            color: tokens.brandPrimaryDark,
                                            decoration: TextDecoration.none,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        const Text(
                                          'Dữ liệu giao dịch được mã hóa an toàn',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textSecondaryLight,
                                            decoration: TextDecoration.none,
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
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Widget ảnh nền toàn màn hình — tách riêng và dùng const
/// để Flutter không tạo lại mỗi lần builder của MaterialApp.router chạy.
class _AppBackground extends StatelessWidget {
  const _AppBackground();

  @override
  Widget build(BuildContext context) {
    return const ThemeMeshBackground();
  }
}

/// Tùy chỉnh hiệu ứng cuộn mượt mà chuẩn ngân hàng cao cấp,
/// sử dụng BouncingScrollPhysics loại bỏ hoàn toàn hiện tượng khựng cứng/clamping giật cục
class SmoothFintechScrollBehavior extends MaterialScrollBehavior {
  const SmoothFintechScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}
