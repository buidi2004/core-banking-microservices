import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/utils/display_name_sanitizer.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_theme_presets.dart';
import 'package:sen_hong_bank/core/theme/app_typography.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/remote/profile_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/promotion_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/wallet_remote_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/notification_remote_datasource.dart';
import 'package:flutter/rendering.dart';
import 'package:sen_hong_bank/presentation/screens/home/notifications_screen.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/curved_promo_banner.dart';
import 'package:sen_hong_bank/presentation/widgets/home_promo_popup.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';
import 'package:sen_hong_bank/presentation/widgets/sen_hong_smart_sliver_app_bar.dart';
import 'package:sen_hong_bank/presentation/widgets/smart_search_modal_sheet.dart';
import 'package:sen_hong_bank/presentation/widgets/vietnam_hero_header.dart';
import 'package:sen_hong_bank/presentation/widgets/chatbot_lottie_avatar.dart';
import 'package:flutter/services.dart';

/// HomeScreen được tối ưu theo chuẩn:
/// - Apple HIG Touch Targets (44dp+)
/// - Fintech Anti-slop (bỏ muddy shadows, dùng hairline borders)
/// - Tabular Figures cho số tiền
/// - Haptic Feedback phù hợp với từng interaction
/// - Loading skeleton states
/// - Accessibility (WCAG AA contrast)
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.showPromoPopupOnEnter,
  });

  /// Tùy chọn ghi đè việc tự bật popup quảng bá khi vào Trang chủ (dùng cho test).
  final bool? showPromoPopupOnEnter;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<_HeroHeaderData> _heroDataNotifier =
      ValueNotifier<_HeroHeaderData>(
    const _HeroHeaderData(isLoadingBalance: true),
  );
  StreamSubscription? _notifSub;
  Timer? _refreshTimer;
  Timer? _notifPrefetchTimer;
  Timer? _promoPopupTimer;
  bool _promoPopupTriggered = false;
  late ScrollController _scrollController;
  final ValueNotifier<bool> _showScrollToTopNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isFloatingBarDismissedNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _isScrollingNotifier = ValueNotifier<bool>(false);

  /// Animation trượt cho thanh công cụ thông minh (chỉ hiện khi vuốt ngón tay xuống)
  AnimationController? _floatingBarController;
  Animation<Offset>? _floatingBarAnimation;
  bool _isFloatingBarVisible = false;

  void _initFloatingBar() {
    _floatingBarController ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addStatusListener((status) {
        final isDismissed = status == AnimationStatus.dismissed;
        if (_isFloatingBarDismissedNotifier.value != isDismissed) {
          _isFloatingBarDismissedNotifier.value = isDismissed;
        }
      });
    _floatingBarAnimation ??= Tween<Offset>(
      begin: const Offset(0, -1.2), // Giấu hoàn toàn ở phía trên màn hình
      end: Offset.zero, // Trượt xuống vị trí hiển thị
    ).animate(CurvedAnimation(
      parent: _floatingBarController!,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    ));
  }

  final List<Map<String, dynamic>> _quickServices = const [
    {
      'label': 'Chuyển tiền',
      'route': '/transfer',
      'surface': Color(0xFFDDF7FB),
      'art': 'assets/images/service-icons/transfer.png',
      'motion': ServiceIconMotion.tiltRight,
    },
    {
      'label': 'Nạp ĐT',
      'route': '/bills/phone-recharge',
      'surface': Color(0xFFE0FAF5),
      'art': 'assets/images/service-icons/phone-topup.png',
      'motion': ServiceIconMotion.pulsePop,
    },
    {
      'label': 'Điện nước',
      'route': '/bills',
      'surface': Color(0xFFDDF8F8),
      'art': 'assets/images/service-icons/bill-payment.png',
      'motion': ServiceIconMotion.bounceLift,
    },
    {
      'label': 'Tiết kiệm',
      'route': '/bills/savings',
      'surface': Color(0xFFE9F1FF),
      'art': 'assets/images/service-icons/savings.png',
      'motion': ServiceIconMotion.coinSpin,
    },
    {
      'label': 'Vay nhanh',
      'route': '/bills/quick-loan',
      'surface': Color(0xFFE0F9EE),
      'art': 'assets/images/service-icons/quick-loan.png',
      'motion': ServiceIconMotion.flightTakeoff,
    },
    {
      'label': 'Vietlott',
      'route': '/bills/lottery',
      'surface': Color(0xFFEAF2FF),
      'art': 'assets/images/service-icons/vietlott.png',
      'motion': ServiceIconMotion.coinSpin,
    },
  ];

  final List<Map<String, dynamic>> _lifestyleServices = const [
    {
      'label': 'Vua xổ số',
      'route': '/vua-xo-so',
      'art': 'assets/images/service-icons/01_vua_xo_so.png',
      'motion': ServiceIconMotion.coinSpin,
    },
    {
      'label': 'Vé số\nVietlott',
      'route': '/vietlott',
      'art': 'assets/images/service-icons/02_ve_so_vietlott.png',
      'motion': ServiceIconMotion.coinSpin,
    },
    {
      'label': 'Data 4G\nNạp tiền',
      'route': '/data-topup',
      'art': 'assets/images/service-icons/03_data_4g_nap_tien.png',
      'motion': ServiceIconMotion.pulsePop,
    },
    {
      'label': 'Vé máy bay\nSố',
      'route': '/digital-flight',
      'art': 'assets/images/service-icons/04_ve_may_bay_so.png',
      'motion': ServiceIconMotion.flightTakeoff,
    },
    {
      'label': 'Vé máy bay',
      'route': '/imedia-flight',
      'art': 'assets/images/service-icons/05_ve_may_bay.png',
      'motion': ServiceIconMotion.flightTakeoff,
    },
    {
      'label': 'Data 4G/Thẻ\ngame',
      'route': '/game-cards',
      'art': 'assets/images/service-icons/06_data_4g_the_game.png',
      'motion': ServiceIconMotion.tiltRight,
    },
    {
      'label': 'Vận số',
      'route': '/van-so',
      'art': 'assets/images/service-icons/07_van_so.png',
      'motion': ServiceIconMotion.coinSpin,
    },
    {
      'label': 'Xem thêm\ndịch vụ',
      'route': '/all-services',
      'art': 'assets/images/service-icons/08_xem_them_dich_vu.png',
      'motion': ServiceIconMotion.bounceLift,
    },
  ];

  String _serviceLabel(Map<String, dynamic> item) =>
      item['label'] as String? ?? 'Dịch vụ';

  String _serviceRoute(Map<String, dynamic> item) =>
      item['route'] as String? ?? '/more';

  Color _serviceSurface(Map<String, dynamic> item, SenThemeTokens tokens) {
    final base = item['surface'] as Color? ?? Colors.white;
    if (tokens.isDark) {
      return Color.lerp(const Color(0xE0140E11), tokens.buttonSecondaryBg, 0.35)!;
    }
    if (tokens.presetId == AppThemePresets.defaultPresetId) return base;
    return Color.lerp(base, tokens.buttonSecondaryBg, 0.82)!;
  }

  Widget _serviceArtwork(
    Map<String, dynamic> item,
    double size, {
    bool entranceGleam = false,
    int gleamDelayMs = 0,
  }) {
    final motion =
        item['motion'] as ServiceIconMotion? ?? ServiceIconMotion.bounceLift;
    final artPath = item['art'] as String?;
    final Widget rawArtwork;
    if (artPath == null || artPath.isEmpty) {
      rawArtwork = Icon(
        item['icon'] as IconData? ?? CupertinoIcons.square_grid_2x2,
        color: SenThemeTokens.of(context).brandPrimaryDark,
        size: size * 0.62,
      );
    } else {
      final cachedPx = (size * 3).round();
      rawArtwork = Image.asset(
        artPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        cacheWidth: cachedPx,
        cacheHeight: cachedPx,
      );
    }
    return AnimatedServiceIcon(
      motion: motion,
      entranceGleam: entranceGleam,
      entranceGleamDelayMs: gleamDelayMs,
      child: rawArtwork,
    );
  }

  static const BorderRadius _quickServiceCardRadius =
      BorderRadius.all(Radius.circular(28));

  Widget _buildQuickServiceCardShell({
    required Map<String, dynamic> item,
    required int entranceIndex,
    required double pressedScale,
    required double shadowBlur,
    required double shadowOffsetY,
    required Widget child,
    double? height,
  }) {
    final tokens = SenThemeTokens.of(context);
    final isDefaultTheme =
        !tokens.isDark && tokens.presetId == AppThemePresets.defaultPresetId;
    final borderColor = tokens.isDark
        ? Colors.white.withValues(alpha: 0.16)
        : (isDefaultTheme
            ? Colors.white.withValues(alpha: 0.95)
            : Color.lerp(
                Colors.white,
                tokens.buttonOutlinedBorder,
                0.25,
              )!);
    final shadowColor = tokens.isDark
        ? tokens.brandPrimary.withValues(alpha: 0.22)
        : (isDefaultTheme
            ? const Color(0xFF17324D).withValues(alpha: 0.10)
            : tokens.brandPrimaryDark.withValues(alpha: 0.12));

    // Đặt boxShadow trên Container ngoài thay vì Ink để tránh _RenderInkFeatures
    // cắt vuông shadow (clipRect), đồng thời đồng bộ borderRadius 28 cho Material/InkWell.
    return SoftStaggerEntrance(
      index: entranceIndex,
      slideOffset: 10.0,
      child: SoftPressScale(
        pressedScale: pressedScale,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: _serviceSurface(item, tokens),
            borderRadius: _quickServiceCardRadius,
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: shadowBlur,
                offset: Offset(0, shadowOffsetY),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: _quickServiceCardRadius,
            border: Border.all(
              color: borderColor,
              width: 1.2,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: _quickServiceCardRadius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                _pushRoute(_serviceRoute(item));
              },
              borderRadius: _quickServiceCardRadius,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedServiceCard(Map<String, dynamic> item, int index) {
    return Expanded(
      child: _buildQuickServiceCardShell(
        item: item,
        entranceIndex: index,
        pressedScale: 0.965,
        shadowBlur: 16,
        shadowOffsetY: 7,
        height: 116,
        child: Stack(
          children: [
            Positioned(
              left: 14,
              top: 14,
              right: 68,
              child: Text(
                _serviceLabel(item),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.titleSmall(
                  color: SenThemeTokens.of(context).pageTextPrimary,
                ).copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 1,
              child: _serviceArtwork(
                item,
                88,
                entranceGleam: true,
                gleamDelayMs: index * 110,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServiceTile(Map<String, dynamic> item, int index) {
    return _buildQuickServiceCardShell(
      item: item,
      entranceIndex: index + 2,
      pressedScale: 0.955,
      shadowBlur: 14,
      shadowOffsetY: 6,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _serviceArtwork(
              item,
              48,
            ),
            const SizedBox(height: 2),
            Text(
              _serviceLabel(item),
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall(
                color: SenThemeTokens.of(context).isDark
                    ? Colors.white
                    : const Color(0xFF061F42),
              ).copyWith(fontSize: 12, fontWeight: FontWeight.w600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLifestyleItem(Map<String, dynamic> item, int index) {
    final tokens = SenThemeTokens.of(context);
    final isDefaultTheme = tokens.presetId == AppThemePresets.defaultPresetId;
    final label = item['label'] as String;
    final art = item['art'] as String;
    final route = item['route'] as String;
    final motion =
        item['motion'] as ServiceIconMotion? ?? ServiceIconMotion.bounceLift;
    return SoftStaggerEntrance(
      index: index % 4,
      slideOffset: 8.0,
      child: SoftPressScale(
        pressedScale: 0.93,
        spring: AppMotion.bouncySpring,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              _pushRoute(route);
            },
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.max,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 54,
                    height: 54,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: tokens.isDark
                            ? tokens.tileIconPlate
                            : (isDefaultTheme
                                ? const Color(0xFFF7F9FC)
                                : Color.lerp(
                                    const Color(0xFFF7F9FC),
                                    tokens.buttonSecondaryBg,
                                    0.50,
                                  )!),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                          color: tokens.isDark
                              ? tokens.tileIconBorder
                              : (isDefaultTheme
                                  ? const Color(0xFFE8EDF3)
                                  : Color.lerp(
                                      const Color(0xFFE8EDF3),
                                      tokens.buttonOutlinedBorder,
                                      0.24,
                                    )!),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: AnimatedServiceIcon(
                          motion: motion,
                          entranceGleam: false,
                          child: Image.asset(
                            art,
                            fit: BoxFit.contain,
                            cacheWidth: 132,
                            cacheHeight: 132,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  SizedBox(
                    height: 28,
                    child: Center(
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodySmall(
                          color: tokens.isDark
                              ? Colors.white
                              : const Color(0xFF1E293B),
                        ).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLifestyleServicesSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Mua sắm - Giải trí - Đầu tư',
                  style: AppTypography.titleMedium(
                    color: SenThemeTokens.of(context).isDark
                        ? Colors.white
                        : const Color(0xFF1E293B),
                  ).copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.lightImpact();
                  _pushRoute('/all-services');
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Xem tất cả',
                          style: AppTypography.bodySmall(
                            color: SenThemeTokens.of(context).brandPrimaryText,
                          ).copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          CupertinoIcons.chevron_right,
                          size: 12,
                          color: SenThemeTokens.of(context).brandPrimaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 10,
              crossAxisSpacing: 6,
              mainAxisExtent: 98,
            ),
            itemCount: _lifestyleServices.length,
            itemBuilder: (context, index) =>
                _buildLifestyleItem(_lifestyleServices[index], index),
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _initFloatingBar();

    _scrollController = ScrollController()
      ..addListener(() {
        final offset = _scrollController.offset;
        final direction = _scrollController.position.userScrollDirection;

        final shouldShowScrollToTop = offset > 300;
        if (shouldShowScrollToTop != _showScrollToTopNotifier.value) {
          _showScrollToTopNotifier.value = shouldShowScrollToTop;
        }

        // Quy tắc hiển thị thanh công cụ thông minh:
        // 1. Khi ở đầu trang (offset <= 80): Luôn ẩn để giữ nguyên vẹn VietnamHeroHeader
        if (offset <= 80) {
          if (_isFloatingBarVisible) {
            _isFloatingBarVisible = false;
            _floatingBarController?.reverse();
          }
        }
        // 2. KHI DÙNG TAY VUỐT MÀN LÊN (ScrollDirection.reverse):
        //    Thanh công cụ trượt xuống hiện ra ở mép trên màn hình
        else if (direction == ScrollDirection.reverse) {
          if (!_isFloatingBarVisible) {
            _isFloatingBarVisible = true;
            _floatingBarController?.forward();
          }
        }
        // 3. Khi vuốt màn xuống / cuộn ngược về đỉnh (ScrollDirection.forward):
        //    Thanh công cụ tự động trượt lên ẩn đi
        else if (direction == ScrollDirection.forward) {
          if (_isFloatingBarVisible) {
            _isFloatingBarVisible = false;
            _floatingBarController?.reverse();
          }
        }
      });
    _loadAllData();
    _listenRealtime();
    _notifPrefetchTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted && AppSession.unlocked) {
        unawaited(NotificationsScreen.prefetchBalanceNotifications());
      }
    });
    _schedulePromoPopupIfNeeded();
  }

  bool get _shouldShowPromoPopup =>
      !_promoPopupTriggered &&
      (widget.showPromoPopupOnEnter ??
          (AppSession.unlocked && !AppSession.homePromoPopupShown));

  void _schedulePromoPopupIfNeeded() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_shouldShowPromoPopup || !TickerMode.of(context)) {
        return;
      }
      if (AppMotion.isDisableAnimations(context)) {
        _presentPromoPopup();
        return;
      }
      _promoPopupTimer?.cancel();
      _promoPopupTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) {
          _presentPromoPopup();
        }
      });
    });
  }

  void _presentPromoPopup() {
    if (!mounted || !_shouldShowPromoPopup || !TickerMode.of(context)) {
      return;
    }
    _promoPopupTriggered = true;
    if (widget.showPromoPopupOnEnter == null) {
      AppSession.homePromoPopupShown = true;
    }
    unawaited(
      showHomePromoPopup(
        context,
        onActionTap: _onPromoPopupActionTap,
      ),
    );
  }

  void _onPromoPopupActionTap() {
    if (!mounted) return;
    GoRouter.maybeOf(context)?.push('/imedia-flight');
  }

  /// Điều hướng an toàn tránh push trùng lặp nếu màn hiện tại đang chuyển trang,
  /// nhưng không nuốt cú chạm hợp lệ đầu tiên.
  void _pushRoute(String route) {
    if (!mounted) return;
    final modalRoute = ModalRoute.of(context);
    if (modalRoute != null && !modalRoute.isCurrent) return;
    context.push(route);
  }

  /// Khi có biến động số dư realtime, cập nhật lạc quan từ payload nếu có
  /// và gộp/throttle làm mới số dư + unread count theo batch 550ms để tránh
  /// gọi API chồng chéo và rebuild Home liên tục khi có nhiều event dồn dập.
  final Set<String> _recentRealtimeTxIds = <String>{};
  Future<void>? _walletRefreshInFlight;
  Future<void>? _unreadRefreshInFlight;

  void _listenRealtime() {
    _notifSub = RealtimeNotificationService().notificationStream.listen((payload) {
      if (!mounted) return;
      final txId = (payload['transactionId'] ?? payload['id'] ?? '').toString();
      if (txId.isNotEmpty && !_recentRealtimeTxIds.add(txId)) {
        return;
      }
      if (_recentRealtimeTxIds.length > 50) {
        _recentRealtimeTxIds.remove(_recentRealtimeTxIds.first);
      }

      // Cập nhật lạc quan số dư tức thì từ payload nếu backend đã gửi kèm
      final rawNewBalance = payload['newBalance'];
      final parsedNewBalance = rawNewBalance is num
          ? rawNewBalance.toDouble()
          : double.tryParse(rawNewBalance?.toString() ?? '');
      if (parsedNewBalance != null) {
        _heroDataNotifier.value = _heroDataNotifier.value.copyWith(
          balance: parsedNewBalance,
          isLoadingBalance: false,
        );
      }

      _refreshTimer?.cancel();
      _refreshTimer = Timer(const Duration(milliseconds: 550), () {
        if (mounted) {
          _loadWallet();
          _loadUnreadNotifications();
        }
      });
    });
  }

  @override
  void dispose() {
    _floatingBarController?.dispose();
    _heroDataNotifier.dispose();
    _showScrollToTopNotifier.dispose();
    _isFloatingBarDismissedNotifier.dispose();
    _isScrollingNotifier.dispose();
    _refreshTimer?.cancel();
    _notifPrefetchTimer?.cancel();
    _promoPopupTimer?.cancel();
    _notifSub?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  bool _hasInitializedOnce = false;

  Future<void> _loadAllData() async {
    if (_hasInitializedOnce) {
      PromotionRemoteDataSource.invalidateCampaignsCache();
    }
    _hasInitializedOnce = true;
    await Future.wait([
      _loadProfile(),
      _loadWallet(),
      _loadUnreadNotifications(),
    ]);
  }

  Future<void> _loadUnreadNotifications() {
    return _unreadRefreshInFlight ??= _runLoadUnreadNotifications().whenComplete(() {
      _unreadRefreshInFlight = null;
    });
  }

  Future<void> _runLoadUnreadNotifications() async {
    try {
      final count = await NotificationRemoteDataSource().getUnreadCount();
      if (mounted) {
        _heroDataNotifier.value =
            _heroDataNotifier.value.copyWith(unreadNotifCount: count);
      }
    } catch (_) {}
  }

  Future<void> _loadProfile() async {
    try {
      const storage = AppSecureStorage.instance;
      final savedPhone = await AppSecureStorage.safeRead(
        storage,
        key: AppConstants.keyPhoneNumber,
      );
      final savedName = DisplayNameSanitizer.clean(
        await AppSecureStorage.safeRead(
          storage,
          key: AppConstants.keyFullName,
        ),
      );
      if (mounted && (savedPhone != null || savedName.isNotEmpty)) {
        _heroDataNotifier.value = _heroDataNotifier.value.copyWith(
          accountNumber:
              (savedPhone != null && savedPhone.isNotEmpty) ? savedPhone : null,
          displayName: savedName.isNotEmpty ? savedName : null,
        );
      }

      final profile = await ProfileRemoteDataSource().getMe();
      if (!mounted) return;
      final fullName = DisplayNameSanitizer.clean(
        profile['fullName'] as String?,
      );
      final phone = profile['phoneNumber'] as String?;
      _heroDataNotifier.value = _heroDataNotifier.value.copyWith(
        displayName: fullName.isNotEmpty ? fullName : null,
        accountNumber: (phone != null && phone.isNotEmpty) ? phone : null,
      );
    } catch (_) {}
  }

  Future<void> _loadWallet() {
    return _walletRefreshInFlight ??= _runLoadWallet().whenComplete(() {
      _walletRefreshInFlight = null;
    });
  }

  Future<void> _runLoadWallet() async {
    try {
      final wallet = await WalletRemoteDataSource().getMyWallet();
      if (mounted) {
        _heroDataNotifier.value = _heroDataNotifier.value.copyWith(
          balance: wallet.balance,
          overdraftLimit: wallet.overdraftLimit,
          isLoadingBalance: false,
        );
      }
    } catch (_) {
      if (mounted && _heroDataNotifier.value.isLoadingBalance) {
        _heroDataNotifier.value =
            _heroDataNotifier.value.copyWith(isLoadingBalance: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            RefreshIndicator(
              onRefresh: _loadAllData,
              color: SenThemeTokens.of(context).brandPrimary,
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollStartNotification) {
                    if (!_isScrollingNotifier.value) {
                      _isScrollingNotifier.value = true;
                    }
                  } else if (notification is ScrollEndNotification) {
                    if (_isScrollingNotifier.value) {
                      _isScrollingNotifier.value = false;
                    }
                  }
                  return false;
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(
                      decelerationRate: ScrollDecelerationRate.fast,
                    ),
                  ),
                  slivers: [
                    // 1+2. Header Lễ Hội SenBank + Dịch vụ nổi bật gối nhẹ lên đáy hero
                    // Đặt chung trong 1 Stack/Sliver để vùng gối -24dp lên "Chuyển tiền" &
                    // "Nạp ĐT" vẫn nằm trọn trong vùng hit-test của Sliver (không bị dead-zone).
                    SliverToBoxAdapter(
                      child: Builder(
                        builder: (context) {
                          final heroHeight =
                              VietnamHeroHeader.headerHeightFor(context);
                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              RepaintBoundary(
                                child: ValueListenableBuilder<_HeroHeaderData>(
                                  valueListenable: _heroDataNotifier,
                                  builder: (context, hero, _) {
                                    return VietnamHeroHeader(
                                      balance: hero.balance,
                                      isHidden: hero.hideBalance,
                                      isBalanceLoading: hero.isLoadingBalance,
                                      overdraftLimit: hero.overdraftLimit,
                                      unreadCount: hero.unreadNotifCount,
                                      onToggleVisibility: () {
                                        HapticFeedback.selectionClick();
                                        _heroDataNotifier.value =
                                            hero.copyWith(
                                          hideBalance: !hero.hideBalance,
                                        );
                                      },
                                      onNotificationTap: () {
                                        HapticFeedback.lightImpact();
                                        _pushRoute('/notifications');
                                      },
                                      onSearchTap: () {
                                        HapticFeedback.lightImpact();
                                        showSmartSearchModalSheet(context);
                                      },
                                      onTransfer: () {
                                        HapticFeedback.mediumImpact();
                                        _pushRoute('/transfer');
                                      },
                                      onDeposit: () {
                                        HapticFeedback.mediumImpact();
                                        _pushRoute('/deposit');
                                      },
                                      onWithdraw: () {
                                        HapticFeedback.mediumImpact();
                                        _pushRoute('/withdraw');
                                      },
                                      onProfileTap: () {
                                        HapticFeedback.selectionClick();
                                        _pushRoute('/profile');
                                      },
                                      displayName: hero.displayName,
                                      accountNumber: hero.accountNumber,
                                    );
                                  },
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  16,
                                  (heroHeight - 24).clamp(0.0, double.infinity),
                                  16,
                                  10,
                                ),
                                child: RepaintBoundary(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          _buildFeaturedServiceCard(
                                              _quickServices[0], 0),
                                          const SizedBox(width: 10),
                                          _buildFeaturedServiceCard(
                                              _quickServices[1], 1),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      GridView.builder(
                                        shrinkWrap: true,
                                        clipBehavior: Clip.none,
                                        padding: EdgeInsets.zero,
                                        physics:
                                            const NeverScrollableScrollPhysics(),
                                        gridDelegate:
                                            const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 4,
                                          mainAxisSpacing: 10,
                                          crossAxisSpacing: 10,
                                          mainAxisExtent: 104,
                                        ),
                                        itemCount: _quickServices.length - 2,
                                        itemBuilder: (context, index) =>
                                            _buildServiceTile(
                                                _quickServices[index + 2],
                                                index),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),

                    // Banner Promotion đầu tiên - điều hướng theo từng campaign từ Web CMS
                    const SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(0, 8, 0, 2),
                          child: CurvedPromoBanner(),
                        ),
                      ),
                    ),

                    // Cụm 8 biểu tượng dịch vụ "Mua sắm - Giải trí - Đầu tư" nằm ngay dưới thanh Banner Carousel
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: _buildLifestyleServicesSection(),
                      ),
                    ),

                    // Bottom Curved Promo & Feature Banner thứ hai - hiển thị ngay (không fade-in để tránh lỗi không hiển thị)
                    SliverToBoxAdapter(
                      child: RepaintBoundary(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                          child: CurvedPromoBanner(
                            isDiagonalSlanted: true,
                            onRegisterTap: () {
                              HapticFeedback.lightImpact();
                              _pushRoute('/promotions');
                            },
                          ),
                        ),
                      ),
                    ),

                    // Đệm khoảng trống đáy bảo toàn không bị che khuất bởi Floating Liquid Glass Bottom Bar
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 110 + MediaQuery.paddingOf(context).bottom,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Thanh công cụ thông minh tự động trượt xuống CHỈ KHI vuốt ngón tay xuống.
            // Tắt TickerMode & Offstage khi ẩn hoàn toàn để dừng BorderBeam + HintTicker off-screen.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ValueListenableBuilder<bool>(
                valueListenable: _isFloatingBarDismissedNotifier,
                builder: (context, isDismissed, child) {
                  return Offstage(
                    offstage: isDismissed,
                    child: TickerMode(
                      enabled: !isDismissed,
                      child: child!,
                    ),
                  );
                },
                child: SlideTransition(
                  position: _floatingBarAnimation!,
                  child: SenHongSmartHeaderBar(
                    onNotificationTap: () {
                      HapticFeedback.lightImpact();
                      _pushRoute('/notifications');
                    },
                    onMenuTap: () {
                      HapticFeedback.selectionClick();
                      _pushRoute('/more');
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        // Nút scroll-to-top với hiệu ứng fade-in & Floating AI Assistant Widget
        floatingActionButton: RepaintBoundary(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: 110 + MediaQuery.paddingOf(context).bottom,
              right: 4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _showScrollToTopNotifier,
                  builder: (context, showScrollToTop, _) {
                    final reduce = AppMotion.isReduceMotion(context);
                    return AnimatedSwitcher(
                      duration: AppMotion.durationFor(
                        context,
                        AppMotion.fadeDuration,
                      ),
                      switchInCurve: AppMotion.enterCurve,
                      switchOutCurve: AppMotion.exitCurve,
                      transitionBuilder: (widget, anim) {
                        if (reduce) {
                          return FadeTransition(opacity: anim, child: widget);
                        }
                        return FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.85, end: 1.0)
                                .animate(anim),
                            child: widget,
                          ),
                        );
                      },
                      child: showScrollToTop
                          ? Column(
                              key: const ValueKey('scroll_top_visible'),
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FloatingActionButton.small(
                                  heroTag: 'fab_scroll_top',
                                  backgroundColor: SenThemeTokens.of(context)
                                      .buttonPrimaryBg
                                      .withOpacity(0.92),
                                  foregroundColor: SenThemeTokens.of(context)
                                      .buttonPrimaryFg,
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    _scrollController.animateTo(
                                      0,
                                      duration: AppMotion.durationFor(
                                        context,
                                        AppMotion.longDuration,
                                      ),
                                      curve: Curves.easeInOutCubic,
                                    );
                                  },
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(CupertinoIcons.arrow_up),
                                ),
                                const SizedBox(height: 10),
                              ],
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('scroll_top_hidden'),
                            ),
                    );
                  },
                ),
                // Nút Trợ lý AI Sen Hồng Floating Widget
                SoftPressScale(
                  pressedScale: 0.92,
                  spring: AppMotion.bouncySpring,
                  child: Tooltip(
                    message: 'Trợ lý AI Sen Hồng 24/7',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _pushRoute('/support/live-chat');
                        },
                        borderRadius: BorderRadius.circular(44),
                        child: SizedBox(
                          width: 86,
                          height: 86,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              ValueListenableBuilder<bool>(
                                valueListenable: _isScrollingNotifier,
                                child: const ChatbotLottieAvatar(
                                  size: 84,
                                  fit: BoxFit.contain,
                                  repeat: false,
                                ),
                                builder: (_, isScrolling, child) => TickerMode(
                                  enabled: !isScrolling,
                                  child: child!,
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 12,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF10B981),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.22),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

@immutable
class _HeroHeaderData {
  final bool hideBalance;
  final double balance;
  final double overdraftLimit;
  final String displayName;
  final String accountNumber;
  final int unreadNotifCount;
  final bool isLoadingBalance;

  const _HeroHeaderData({
    this.hideBalance = false,
    this.balance = 0,
    this.overdraftLimit = 0,
    this.displayName = '',
    this.accountNumber = '',
    this.unreadNotifCount = 0,
    this.isLoadingBalance = false,
  });

  _HeroHeaderData copyWith({
    bool? hideBalance,
    double? balance,
    double? overdraftLimit,
    String? displayName,
    String? accountNumber,
    int? unreadNotifCount,
    bool? isLoadingBalance,
  }) {
    return _HeroHeaderData(
      hideBalance: hideBalance ?? this.hideBalance,
      balance: balance ?? this.balance,
      overdraftLimit: overdraftLimit ?? this.overdraftLimit,
      displayName: displayName ?? this.displayName,
      accountNumber: accountNumber ?? this.accountNumber,
      unreadNotifCount: unreadNotifCount ?? this.unreadNotifCount,
      isLoadingBalance: isLoadingBalance ?? this.isLoadingBalance,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _HeroHeaderData &&
          hideBalance == other.hideBalance &&
          balance == other.balance &&
          overdraftLimit == other.overdraftLimit &&
          displayName == other.displayName &&
          accountNumber == other.accountNumber &&
          unreadNotifCount == other.unreadNotifCount &&
          isLoadingBalance == other.isLoadingBalance;

  @override
  int get hashCode => Object.hash(
        hideBalance,
        balance,
        overdraftLimit,
        displayName,
        accountNumber,
        unreadNotifCount,
        isLoadingBalance,
      );
}
