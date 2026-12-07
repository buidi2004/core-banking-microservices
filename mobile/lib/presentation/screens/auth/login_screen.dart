import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:local_auth/local_auth.dart';
import 'package:sen_hong_bank/core/constants/app_constants.dart';
import 'package:sen_hong_bank/core/network/permission_service.dart';
import 'package:sen_hong_bank/core/network/push_notification_service.dart';
import 'package:sen_hong_bank/core/network/realtime_notification_service.dart';
import 'package:sen_hong_bank/core/storage/app_secure_storage.dart';
import 'package:sen_hong_bank/core/storage/app_session.dart';
import 'package:sen_hong_bank/core/theme/app_motion.dart';
import 'package:sen_hong_bank/core/theme/app_theme_notifier.dart';
import 'package:sen_hong_bank/core/theme/custom_media_image_helper.dart';
import 'package:sen_hong_bank/core/theme/login_background_notifier.dart';
import 'package:sen_hong_bank/core/theme/sen_theme_tokens.dart';
import 'package:sen_hong_bank/data/datasources/auth_local_datasource.dart';
import 'package:sen_hong_bank/data/datasources/remote/api_response.dart';
import 'package:sen_hong_bank/data/datasources/remote/auth_remote_datasource.dart';
import 'package:sen_hong_bank/presentation/widgets/animated_service_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/app_alerts.dart';
import 'package:sen_hong_bank/presentation/widgets/app_morph_icon.dart';
import 'package:sen_hong_bank/presentation/widgets/crimson_aura_background.dart';
import 'package:sen_hong_bank/presentation/widgets/glass_back_button.dart';
import 'package:sen_hong_bank/presentation/widgets/motion_effects.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------- Bảng màu giao diện Đăng nhập ----------
const Color _kMuted = Color(0xFFE6DEFB);
const Color _kNavy = Color(0xFF0B0F5C);
Color _w(double o) => Color.fromRGBO(255, 255, 255, o);

class LoginScreen extends StatefulWidget {
  /// Callback tùy chọn phục vụ kiểm thử chọn ảnh tùy chỉnh ngay trên màn Đăng nhập.
  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  const LoginScreen({
    super.key,
    this.imagePickerOverride,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final ValueNotifier<bool> _obscurePasswordNotifier =
      ValueNotifier<bool>(true);
  final ValueNotifier<bool> _rememberMeNotifier = ValueNotifier<bool>(true);
  bool _isMaskedUser = false;
  String _accountName = '';
  final ValueNotifier<bool> _isLoadingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> _phoneErrorNotifier =
      ValueNotifier<String?>(null);
  final ValueNotifier<String?> _passwordErrorNotifier =
      ValueNotifier<String?>(null);
  final LocalAuthentication _localAuth = LocalAuthentication();
  final ValueNotifier<bool> _hasSavedBiometricNotifier =
      ValueNotifier<bool>(false);
  SharedPreferences? _prefs;

  Future<SharedPreferences> _getPrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  String _resolveDeviceId(SharedPreferences prefs) {
    final existing = AppSecureStorage.readCached('device_id') ??
        prefs.getString('device_id');
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final generated = 'flutter-${DateTime.now().millisecondsSinceEpoch}';
    unawaited(prefs.setString('device_id', generated));
    unawaited(AppSecureStorage.safeWrite(
      AppSecureStorage.instance,
      key: 'device_id',
      value: generated,
    ));
    return generated;
  }

  @override
  void initState() {
    super.initState();
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
    // Nạp đồng bộ trạng thái tài khoản đã lưu từ L1 RAM cache ngay frame đầu
    // để màn hình Đăng nhập không bị giật layout khi chuyển từ Splash sang.
    final cachedPhone =
        AppSecureStorage.readCached(AppConstants.keyPhoneNumber);
    final cachedName = AppSecureStorage.readCached(AppConstants.keyFullName);
    if (cachedPhone != null && cachedPhone.isNotEmpty) {
      _phoneController.text = cachedPhone;
      _isMaskedUser = true;
      _accountName = (cachedName != null && cachedName.isNotEmpty)
          ? cachedName
          : 'Quý khách';
    }
    _loadSavedUser();
  }

  Future<void> _loadSavedUser() async {
    try {
      const storage = AppSecureStorage.instance;
      final results = await Future.wait<Object?>([
        AppSecureStorage.safeReadMany(storage, const [
          AppConstants.keyPhoneNumber,
          AppConstants.keyFullName,
          'biometric_saved_password',
          AppConstants.keyAccessToken,
          AppConstants.keyUserId,
          AppConstants.keyWalletId,
          'device_id',
        ]),
        _getPrefs(),
      ]);
      final cached = results[0] as Map<String, String?>;
      final prefs = results[1] as SharedPreferences;
      _prefs = prefs;

      final savedPhone = cached[AppConstants.keyPhoneNumber];
      final savedName = cached[AppConstants.keyFullName];
      final savedPassword = cached['biometric_saved_password'];
      final existingToken = cached[AppConstants.keyAccessToken];

      final prefPhone = prefs.getString('bio_saved_phone');
      final prefPwdEncoded = prefs.getString('bio_saved_pwd');
      String? fallbackPassword;
      if (prefPwdEncoded != null && prefPwdEncoded.isNotEmpty) {
        try {
          fallbackPassword = utf8.decode(base64Decode(prefPwdEncoded));
        } catch (_) {}
      }

      final effectivePhone = (savedPhone != null && savedPhone.isNotEmpty)
          ? savedPhone
          : prefPhone;
      final effectivePassword =
          (savedPassword != null && savedPassword.isNotEmpty)
              ? savedPassword
              : fallbackPassword;

      final hasToken = existingToken != null && existingToken.isNotEmpty;
      final hasPassword =
          effectivePassword != null && effectivePassword.isNotEmpty;

      if (effectivePhone != null && effectivePhone.isNotEmpty) {
        if (_phoneController.text != effectivePhone) {
          _phoneController.text = effectivePhone;
        }
        final resolvedName = (savedName != null && savedName.isNotEmpty)
            ? savedName
            : 'Quý khách';
        if (mounted && (!_isMaskedUser || _accountName != resolvedName)) {
          setState(() {
            _isMaskedUser = true;
            _accountName = resolvedName;
          });
        }

        // Trì hoãn IPC kiểm tra sinh trắc học sang sau frame đầu để tránh chặn hiệu ứng chuyển màn.
        if (hasToken || hasPassword) {
          WidgetsBinding.instance.endOfFrame.then((_) async {
            if (!mounted) return;
            try {
              final checks = await Future.wait<bool>([
                _localAuth.canCheckBiometrics,
                _localAuth.isDeviceSupported(),
              ]);
              if (mounted && (checks[0] || checks[1])) {
                _hasSavedBiometricNotifier.value = true;
              }
            } catch (_) {}
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _login() async {
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;
    if (phone.isEmpty || password.isEmpty) {
      _phoneErrorNotifier.value =
          phone.isEmpty ? 'Vui lòng nhập số điện thoại' : null;
      _passwordErrorNotifier.value =
          password.isEmpty ? 'Vui lòng nhập mật khẩu' : null;
      return;
    }
    if (_phoneErrorNotifier.value != null ||
        _passwordErrorNotifier.value != null) {
      _phoneErrorNotifier.value = null;
      _passwordErrorNotifier.value = null;
    }
    _isLoadingNotifier.value = true;
    try {
      final prefs = await _getPrefs();
      final deviceId = _resolveDeviceId(prefs);
      final local = AuthLocalDataSourceImpl(prefs: prefs);
      await AuthRemoteDataSource(local: local).login(
        phoneNumber: phone,
        password: password,
        deviceId: deviceId,
      );

      const storage = AppSecureStorage.instance;
      if (_rememberMeNotifier.value) {
        final encodedPwd = base64Encode(utf8.encode(password));
        await Future.wait([
          AppSecureStorage.safeWriteBatch(storage, {
            AppConstants.keyPhoneNumber: phone,
            'biometric_saved_password': password,
            AppConstants.keyBiometricEnabled: 'true',
          }),
          prefs.setString('bio_saved_phone', phone),
          prefs.setString('bio_saved_pwd', encodedPwd),
          prefs.setBool('bio_enabled', true),
        ]);
      } else {
        await Future.wait([
          AppSecureStorage.safeDeleteMany(storage, const [
            AppConstants.keyPhoneNumber,
            AppConstants.keyFullName,
            'biometric_saved_password',
            AppConstants.keyBiometricEnabled,
          ]),
          prefs.remove('bio_saved_phone'),
          prefs.remove('bio_saved_pwd'),
          prefs.remove('bio_enabled'),
        ]);
      }

      final accessToken =
          AppSecureStorage.readCached(AppConstants.keyAccessToken) ??
              await local.getAccessToken();
      if (accessToken != null && accessToken.isNotEmpty) {
        unawaited(RealtimeNotificationService().connect(
          walletId: AppSecureStorage.readCached(AppConstants.keyWalletId),
          userId: AppSecureStorage.readCached(AppConstants.keyUserId),
          accessToken: accessToken,
        ));
      }

      unawaited(_requestPostLoginPermissions());

      AppSession.unlocked = true;
      if (mounted) context.go('/');
    } catch (error) {
      if (mounted) {
        AppAlerts.showError(
          context,
          extractErrorMessage(error),
          title: 'Đăng nhập không thành công',
        );
      }
    } finally {
      if (mounted) _isLoadingNotifier.value = false;
    }
  }

  Future<void> _requestPostLoginPermissions() async {
    // Nhường frame chuyển cảnh sang Trang chủ & tải dữ liệu đầu tiên trước khi bật hộp thoại quyền OS
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await PermissionService().requestAllAppPermissions();
    await PushNotificationService().requestPermissionAndSync();
  }

  Future<void> _handleBiometricLogin(
      {bool autoTrigger = false, int retryCount = 0}) async {
    if (_isLoadingNotifier.value) return;
    if (!autoTrigger) HapticFeedback.selectionClick();
    try {
      const storage = AppSecureStorage.instance;
      final prep = await Future.wait<Object?>([
        _localAuth.canCheckBiometrics,
        _localAuth.isDeviceSupported(),
        AppSecureStorage.safeReadMany(storage, const [
          AppConstants.keyPhoneNumber,
          'biometric_saved_password',
          AppConstants.keyAccessToken,
          AppConstants.keyUserId,
          AppConstants.keyWalletId,
        ]),
        _getPrefs(),
      ]);
      final canCheck = prep[0] as bool;
      final isSupported = prep[1] as bool;
      if (!canCheck && !isSupported) {
        if (!autoTrigger && mounted) {
          AppAlerts.showWarning(
            context,
            'Thiết bị chưa cài đặt hoặc không hỗ trợ sinh trắc học FaceID / TouchID.',
            title: 'Sinh trắc học',
          );
        }
        return;
      }

      final cached = prep[2] as Map<String, String?>;
      final prefs = prep[3] as SharedPreferences;
      final savedPhone = cached[AppConstants.keyPhoneNumber];
      String? savedPassword = cached['biometric_saved_password'];

      final prefPhone = prefs.getString('bio_saved_phone');
      final prefPwdEncoded = prefs.getString('bio_saved_pwd');
      if ((savedPassword == null || savedPassword.isEmpty) &&
          prefPwdEncoded != null &&
          prefPwdEncoded.isNotEmpty) {
        try {
          savedPassword = utf8.decode(base64Decode(prefPwdEncoded));
        } catch (_) {}
      }

      if ((savedPassword == null || savedPassword.isEmpty) &&
          _passwordController.text.isNotEmpty) {
        savedPassword = _passwordController.text;
      }

      final phone = (savedPhone != null && savedPhone.isNotEmpty)
          ? savedPhone
          : (prefPhone ?? _phoneController.text.trim());

      final existingToken = cached[AppConstants.keyAccessToken];
      final hasToken = existingToken != null && existingToken.isNotEmpty;

      if (!hasToken &&
          (phone.isEmpty || savedPassword == null || savedPassword.isEmpty)) {
        if (!autoTrigger && mounted) {
          AppAlerts.showInfo(
            context,
            'Vui lòng nhập Mật khẩu một lần để kích hoạt và liên kết FaceID.',
            title: 'Kích hoạt FaceID',
          );
        }
        return;
      }

      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Xác thực FaceID để mở khóa ví Sen Hồng Bank',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (authenticated) {
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        if (hasToken) {
          unawaited(RealtimeNotificationService().connect(
            walletId: cached[AppConstants.keyWalletId],
            userId: cached[AppConstants.keyUserId],
            accessToken: existingToken,
          ));
          AppSession.unlocked = true;
          context.go('/');
          return;
        }
        _phoneController.text = phone;
        _passwordController.text = savedPassword ?? '';
        await _login();
      }
    } catch (e) {
      debugPrint(
          '[LoginScreen] Lỗi FaceID (autoTrigger: $autoTrigger, retry: $retryCount): $e');
      if (autoTrigger && retryCount == 0 && mounted) {
        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted && !_isLoadingNotifier.value) {
            _handleBiometricLogin(autoTrigger: true, retryCount: 1);
          }
        });
        return;
      }
      if (!autoTrigger && mounted) {
        AppAlerts.showError(
          context,
          'Xác thực FaceID không thành công: $e',
          title: 'Xác thực sinh trắc học',
        );
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _obscurePasswordNotifier.dispose();
    _rememberMeNotifier.dispose();
    _isLoadingNotifier.dispose();
    _phoneErrorNotifier.dispose();
    _passwordErrorNotifier.dispose();
    _hasSavedBiometricNotifier.dispose();
    super.dispose();
  }

  void _switchAccount() {
    HapticFeedback.selectionClick();
    _phoneErrorNotifier.value = null;
    _passwordErrorNotifier.value = null;
    setState(() {
      _isMaskedUser = false;
      _accountName = '';
      _phoneController.clear();
      _passwordController.clear();
    });
  }

  void _openRouteOrNotify(String route, String featureTitle) {
    HapticFeedback.selectionClick();
    final pathOnly = Uri.tryParse(route)?.path ?? route;
    final isPublic = route.startsWith('/auth') ||
        pathOnly == '/notifications' ||
        route == '/support/help-center' ||
        route == '/help-center' ||
        route == '/settings/config';
    if (isPublic || AppSession.unlocked) {
      context.push(route);
      return;
    }
    AppAlerts.showInfo(
      context,
      'Vui lòng đăng nhập để mở $featureTitle.',
      title: featureTitle,
    );
  }

  void _scrollToBottomSection(double viewportHeight) {
    HapticFeedback.selectionClick();
    if (!_scrollController.hasClients) return;
    final target = math.min(
      viewportHeight * 0.88,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _showBackgroundPickerSheet() {
    HapticFeedback.selectionClick();
    final sheetTokens = SenThemeTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: sheetTokens.balanceCardColors[1],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _LoginBackgroundPickerSheet(
        imagePickerOverride: widget.imagePickerOverride,
      ),
    );
  }

  Widget _buildBackdrop() {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: ValueListenableBuilder<LoginBackgroundState>(
        valueListenable: LoginBackgroundNotifier.backgroundNotifier,
        builder: (context, bgState, _) {
          return LoginBackgroundNotifier.buildBackdrop(
            bgState.source,
            predecodedBytes: bgState.decodedBytes,
            cacheWidth: 1080,
            tokens: tokens,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final top = padding.top;
    final bottom = padding.bottom;
    final viewportHeight = MediaQuery.sizeOf(context).height;
    final headerBarEstimate = top + 172.0;
    final targetCardTop = math.max(
      headerBarEstimate + 18.0,
      viewportHeight * (_isMaskedUser ? 0.355 : 0.275),
    );
    final topGap = math.max(18.0, targetCardTop - headerBarEstimate);
    final cardMinHeight =
        _isMaskedUser ? math.max(350.0, viewportHeight * 0.425) : 0.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildBackdrop(),
        AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness: Brightness.light,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
          ),
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: GlassBackdropGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Màn hình đầu tiên (full viewport): Header + LoginCard + 3 nút đáy + mũi tên cuộn ──
                    Stack(
                      children: [
                        ConstrainedBox(
                          constraints:
                              BoxConstraints(minHeight: viewportHeight),
                          child: Column(
                            mainAxisSize: MainAxisSize.max,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Phần trên: Logo + nút chức năng + khoảng thở cho nhân vật
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  RepaintBoundary(
                                    child: _TopOverlayBar(
                                      topPadding: top,
                                      onLanguageTap: () {
                                        HapticFeedback.selectionClick();
                                        AppAlerts.showInfo(
                                          context,
                                          'Ngôn ngữ hiện tại: Tiếng Việt (VI).',
                                          title: 'Ngôn ngữ',
                                        );
                                      },
                                      onNotificationTap: () =>
                                          _openRouteOrNotify(
                                              '/notifications', 'Thông báo'),
                                      onSupportTap: () => _openRouteOrNotify(
                                          '/support/help-center', 'Hỗ trợ'),
                                    ),
                                  ),
                                  SizedBox(height: topGap),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 24),
                                    child: _buildLoginCard(cardMinHeight),
                                  ),
                                ],
                              ),
                              // Phần đáy màn hình đầu tiên: 3 lối tắt + mũi tên cuộn xuống xem thêm
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                    20, 14, 20, 12 + bottom),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    RepaintBoundary(
                                      child: _FirstFoldQuickActions(
                                        onScanQrTap: () => _openRouteOrNotify(
                                            '/scan-qr', 'Quét QR'),
                                        onDigitalOtpTap: () =>
                                            _openRouteOrNotify(
                                                '/auth/otp', 'Xác thực D-OTP'),
                                        onChangeWallpaperTap:
                                            _showBackgroundPickerSheet,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Semantics(
                                      button: true,
                                      label: 'Vuốt hoặc nhấn để xem tiện ích',
                                      child: SoftPressScale(
                                        pressedScale: 0.94,
                                        child: InkWell(
                                          onTap: () => _scrollToBottomSection(
                                              viewportHeight),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 20, vertical: 6),
                                            child: AnimatedServiceIcon(
                                              motion:
                                                  ServiceIconMotion.bounceLift,
                                              child: Icon(
                                                Icons
                                                    .keyboard_double_arrow_up_rounded,
                                                size: 26,
                                                color: _w(.88),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    // ── Phần dưới (kéo cuộn xuống mới hiện): Bento + Cài đặt + Thẻ QR ──
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: RepaintBoundary(
                        child: _BentoGrid(
                          onInstallmentTap: () =>
                              _openRouteOrNotify('/cards', 'Trả góp 0%'),
                          onShoppingTap: () => _openRouteOrNotify(
                              '/promotions', 'Mua sắm & hoàn tiền'),
                          onPromotionTap: () => _openRouteOrNotify(
                              '/promotions', 'Khuyến mại hấp dẫn'),
                          onVanSoTap: () =>
                              _openRouteOrNotify('/van-so', 'Vận số'),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _CircleBtn(
                          tooltip: 'Cài đặt',
                          size: 30,
                          color: SenThemeTokens.of(context)
                              .balanceCardColors[1]
                              .withValues(alpha: 0.72),
                          onTap: () =>
                              _openRouteOrNotify('/settings/config', 'Cài đặt'),
                          child: const Icon(
                            Icons.settings_outlined,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: _QrCard(
                        onSetupTap: () =>
                            _openRouteOrNotify('/my-qr', 'Mã QR của tôi'),
                      ),
                    ),
                    SizedBox(height: 32 + bottom),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard(double minHeight) {
    final tokens = SenThemeTokens.of(context);
    final displayName = _isMaskedUser
        ? (_accountName.isNotEmpty ? _accountName : 'Quý khách')
        : 'Quý khách\nSen Hồng';

    return RepaintBoundary(
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 22),
        padding: EdgeInsets.zero,
        settings: kGlassCardClearMaterial,
        useOwnLayer: true,
        quality: GlassQuality.premium,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(26, 22, 26, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: AnimatedServiceIcon(
                          motion: ServiceIconMotion.pulsePop,
                          entranceGleam: true,
                          entranceGleamDelayMs: 160,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1CC6A0)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.verified_user_rounded,
                              size: 19,
                              color: Color(0xFF47E5BF),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: _isMaskedUser ? 34 : 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isMaskedUser
                                      ? 'Xin chào,'
                                      : 'Chào mừng bạn,',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  displayName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 28,
                                    fontWeight: FontWeight.w700,
                                    height: 1.24,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          RepaintBoundary(
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _hasSavedBiometricNotifier,
                              builder: (context, hasSavedBiometric, _) {
                                return _CircleBtn(
                                  tooltip: hasSavedBiometric
                                      ? 'Đăng nhập bằng vân tay / FaceID'
                                      : 'Kích hoạt sinh trắc học',
                                  size: 46,
                                  color: _w(.14),
                                  onTap: _handleBiometricLogin,
                                  child: AnimatedServiceIcon(
                                    motion: ServiceIconMotion.pulsePop,
                                    ambientPulse: hasSavedBiometric,
                                    ambientPulseScale: 1.07,
                                    child: const Icon(
                                      Icons.fingerprint,
                                      size: 27,
                                      color: Colors.white,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_isMaskedUser) ...[
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 26),
                        child: ValueListenableBuilder<String?>(
                          valueListenable: _phoneErrorNotifier,
                          builder: (context, phoneError, _) {
                            return TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [
                                AutofillHints.telephoneNumber
                              ],
                              onChanged: (_) {
                                if (_phoneErrorNotifier.value != null) {
                                  _phoneErrorNotifier.value = null;
                                }
                              },
                              onSubmitted: (_) =>
                                  FocusScope.of(context).nextFocus(),
                              cursorColor: Colors.white,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 15),
                              decoration: InputDecoration(
                                isDense: true,
                                filled: false,
                                fillColor: Colors.transparent,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                hintText: 'Số điện thoại',
                                hintStyle: const TextStyle(
                                    color: Colors.white70, fontSize: 15),
                                errorText: phoneError,
                                errorStyle: const TextStyle(
                                  color: Color(0xFFFFB3C0),
                                  fontSize: 12,
                                ),
                                enabledBorder: UnderlineInputBorder(
                                  borderSide: BorderSide(color: _w(.35)),
                                ),
                                focusedBorder: const UnderlineInputBorder(
                                  borderSide: BorderSide(color: Colors.white),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 26, 0),
                        child: Row(
                          children: [
                            ValueListenableBuilder<bool>(
                              valueListenable: _rememberMeNotifier,
                              builder: (context, rememberMe, _) {
                                return Checkbox(
                                  value: rememberMe,
                                  activeColor: tokens.buttonPrimaryBg,
                                  checkColor: tokens.buttonPrimaryFg,
                                  side: BorderSide(color: _w(.65), width: 1.4),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                  onChanged: (v) =>
                                      _rememberMeNotifier.value = v ?? true,
                                );
                              },
                            ),
                            const Expanded(
                              child: Text(
                                'Ghi nhớ tài khoản',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    TextStyle(color: _kMuted, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: _isMaskedUser ? 22 : 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: ValueListenableBuilder<String?>(
                        valueListenable: _passwordErrorNotifier,
                        builder: (context, passwordError, _) {
                          return ValueListenableBuilder<bool>(
                            valueListenable: _obscurePasswordNotifier,
                            builder: (context, obscurePassword, _) {
                              return TextField(
                                controller: _passwordController,
                                obscureText: obscurePassword,
                                textInputAction: TextInputAction.done,
                                textAlignVertical: TextAlignVertical.center,
                                autofillHints: const [AutofillHints.password],
                                onChanged: (_) {
                                  if (_passwordErrorNotifier.value != null) {
                                    _passwordErrorNotifier.value = null;
                                  }
                                },
                                onSubmitted: (_) => _login(),
                                cursorColor: Colors.white,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 15),
                                decoration: InputDecoration(
                                  isDense: true,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  contentPadding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  hintText: 'Mật khẩu',
                                  hintStyle: const TextStyle(
                                      color: Color(0xFFD7CCF8), fontSize: 15),
                                  errorText: passwordError,
                                  errorStyle: const TextStyle(
                                    color: Color(0xFFFFB3C0),
                                    fontSize: 12,
                                  ),
                                  suffixIconConstraints: const BoxConstraints(
                                      minWidth: 28, minHeight: 28),
                                  suffixIcon: MorphEyeButton(
                                    isHidden: obscurePassword,
                                    color: _kMuted,
                                    size: 18,
                                    padding: EdgeInsets.zero,
                                    onTap: () => _obscurePasswordNotifier
                                        .value = !obscurePassword,
                                  ),
                                  enabledBorder: UnderlineInputBorder(
                                    borderSide: BorderSide(color: _w(.35)),
                                  ),
                                  focusedBorder: const UnderlineInputBorder(
                                    borderSide: BorderSide(color: Colors.white),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: _LinkBtn(
                                _isMaskedUser
                                    ? 'Tài khoản khác'
                                    : 'Đăng ký ngay',
                                onPressed: _isMaskedUser
                                    ? _switchAccount
                                    : () => context.push(
                                        '/auth/terms?forRegistration=true'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: _LinkBtn(
                                'Quên mật khẩu?',
                                onPressed: () =>
                                    context.push('/auth/forgot-password'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
                DecoratedBox(
                  decoration: tokens.primaryButtonDecoration(
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(22)),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(22)),
                    clipBehavior: Clip.antiAlias,
                    child: ValueListenableBuilder<bool>(
                      valueListenable: _isLoadingNotifier,
                      child: Center(
                        child: Text(
                          'Đăng nhập',
                          style: TextStyle(
                            color: tokens.primaryButtonForeground(),
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      builder: (context, isLoading, staticLabel) {
                        return InkWell(
                          onTap: isLoading
                              ? null
                              : () {
                                  HapticFeedback.mediumImpact();
                                  _login();
                                },
                          child: SizedBox(
                            height: 54,
                            width: double.infinity,
                            child: isLoading
                                ? Center(
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: tokens.primaryButtonForeground(),
                                      ),
                                    ),
                                  )
                                : staticLabel,
                          ),
                        );
                      },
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

class _TopOverlayBar extends StatelessWidget {
  const _TopOverlayBar({
    required this.topPadding,
    required this.onLanguageTap,
    required this.onNotificationTap,
    required this.onSupportTap,
  });

  final double topPadding;
  final VoidCallback onLanguageTap;
  final VoidCallback onNotificationTap;
  final VoidCallback onSupportTap;

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    final tokens = SenThemeTokens.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(18, topPadding + 14, 18, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (canPop) ...[
                GlassBackButton(
                  onTap: () => Navigator.of(context).pop(),
                  iconColor: Colors.white,
                ),
                const SizedBox(width: 6),
              ],
              AnimatedServiceIcon(
                motion: ServiceIconMotion.pulsePop,
                entranceGleam: true,
                entranceGleamDelayMs: 90,
                child: ClipOval(
                  child: Image.asset(
                    'assets/icons/senbank_logo.png',
                    width: 30,
                    height: 30,
                    fit: BoxFit.contain,
                    cacheWidth: 120,
                    cacheHeight: 120,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'SenBank',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.3,
                ),
              ),
            ],
          ),
          const Spacer(),
          Column(
            children: [
              _GlassHeaderAction(
                tooltip: 'Ngôn ngữ',
                onTap: onLanguageTap,
                child: const _VnFlagBadge(size: 22),
              ),
              const SizedBox(height: 12),
              _GlassHeaderAction(
                tooltip: 'Thông báo',
                onTap: onNotificationTap,
                child: const AnimatedServiceIcon(
                  motion: ServiceIconMotion.wiggleBell,
                  child: Icon(
                    Icons.notifications_none_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  _GlassHeaderAction(
                    tooltip: 'Hỗ trợ',
                    onTap: onSupportTap,
                    child: const Padding(
                      padding: EdgeInsets.only(bottom: 3),
                      child: AnimatedServiceIcon(
                        motion: ServiceIconMotion.bounceLift,
                        child: Icon(
                          Icons.headset_mic_outlined,
                          size: 19,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: -7,
                    child: IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.buttonPrimaryBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _w(.45),
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          'HỖ TRỢ',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: tokens.buttonPrimaryFg,
                            fontSize: 8,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.3,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FirstFoldQuickActions extends StatelessWidget {
  const _FirstFoldQuickActions({
    required this.onScanQrTap,
    required this.onDigitalOtpTap,
    required this.onChangeWallpaperTap,
  });

  final VoidCallback onScanQrTap;
  final VoidCallback onDigitalOtpTap;
  final VoidCallback onChangeWallpaperTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SoftStaggerEntrance(
            index: 0,
            slideOffset: 8.0,
            child: _QuickActionItem(
              icon: Icons.qr_code_scanner_rounded,
              label: 'Quét QR',
              motion: ServiceIconMotion.pulsePop,
              gleamDelayMs: 110,
              onTap: onScanQrTap,
            ),
          ),
        ),
        Expanded(
          child: SoftStaggerEntrance(
            index: 1,
            slideOffset: 8.0,
            child: _QuickActionItem(
              icon: Icons.lock_outline_rounded,
              label: 'Xác thực D-OTP',
              motion: ServiceIconMotion.tiltRight,
              gleamDelayMs: 180,
              onTap: onDigitalOtpTap,
            ),
          ),
        ),
        Expanded(
          child: SoftStaggerEntrance(
            index: 2,
            slideOffset: 8.0,
            child: _QuickActionItem(
              icon: Icons.add_photo_alternate_outlined,
              label: 'Thay ảnh nền',
              motion: ServiceIconMotion.bounceLift,
              gleamDelayMs: 250,
              onTap: onChangeWallpaperTap,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActionItem extends StatelessWidget {
  const _QuickActionItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.motion = ServiceIconMotion.bounceLift,
    this.gleamDelayMs = 0,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final ServiceIconMotion motion;
  final int gleamDelayMs;

  @override
  Widget build(BuildContext context) {
    return SoftPressScale(
      pressedScale: 0.95,
      spring: AppMotion.silkSpring,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedServiceIcon(
                motion: motion,
                entranceGleam: true,
                entranceGleamDelayMs: gleamDelayMs,
                child: Icon(icon, color: Colors.white, size: 28),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkBtn extends StatelessWidget {
  const _LinkBtn(this.label, {required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(0, 28),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        foregroundColor: Colors.white,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// ---------- Lưới bento 2 cột lệch nhau ----------
class _BentoGrid extends StatelessWidget {
  const _BentoGrid({
    required this.onInstallmentTap,
    required this.onShoppingTap,
    required this.onPromotionTap,
    required this.onVanSoTap,
  });

  final VoidCallback onInstallmentTap;
  final VoidCallback onShoppingTap;
  final VoidCallback onPromotionTap;
  final VoidCallback onVanSoTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FeatureCard(
                height: 145,
                title: 'Trả góp 0%',
                onTap: onInstallmentTap,
                children: [
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: Container(
                      width: 34,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3D4FD6),
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                  ),
                  const Positioned(
                    right: 8,
                    bottom: 4,
                    child: Text(
                      '0%',
                      style: TextStyle(
                        fontSize: 60,
                        height: 1,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFFF7CCF),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _FeatureCard(
                height: 134,
                title: 'Mua sắm & hoàn tiền',
                onTap: onShoppingTap,
                children: const [
                  Positioned(
                    right: 6,
                    bottom: 0,
                    child: Icon(
                      Icons.person,
                      size: 84,
                      color: Color(0xFFF3A5D6),
                    ),
                  ),
                  Positioned(left: 12, bottom: 18, child: _PercentBadge()),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _FeatureCard(
                height: 103,
                title: 'Khuyến mại\nhấp dẫn',
                onTap: onPromotionTap,
                children: const [
                  Positioned(
                    right: 8,
                    bottom: 6,
                    child: Icon(
                      Icons.shopping_bag,
                      size: 50,
                      color: Color(0xFF8C98FF),
                    ),
                  ),
                  Positioned(right: 4, bottom: 4, child: _PercentBadge()),
                ],
              ),
              const SizedBox(height: 12),
              _FeatureCard(
                height: 172,
                title: 'Vận số',
                onTap: onVanSoTap,
                children: const [
                  Positioned(
                    top: 30,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Text(
                        '9',
                        style: TextStyle(
                          fontSize: 72,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4FE3D2),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    top: 112,
                    child: Text(
                      'Thần số học',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: _Dots(),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.height,
    required this.title,
    this.children = const [],
    this.onTap,
  });

  final double height;
  final String title;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return ClipRRect(
      borderRadius: radius,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: _w(.22)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_w(.22), _w(.10)],
              ),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
                ...children,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PercentBadge extends StatelessWidget {
  const _PercentBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFF9A3C),
        borderRadius: BorderRadius.circular(5),
      ),
      child: const Text(
        '%',
        style: TextStyle(
          color: _kNavy,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots();

  @override
  Widget build(BuildContext context) {
    const count = 5;
    const active = 3;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == active ? 7 : 5,
            height: 5,
            decoration: BoxDecoration(
              color: i == active ? Colors.white : _w(.4),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

// ---------- Thẻ QR ----------
class _QrCard extends StatelessWidget {
  const _QrCard({required this.onSetupTap});

  final VoidCallback onSetupTap;

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return RepaintBoundary(
      child: GlassContainer(
        shape: const LiquidRoundedSuperellipse(borderRadius: 20),
        padding: EdgeInsets.zero,
        settings: kGlassCardClearMaterial,
        useOwnLayer: true,
        quality: GlassQuality.premium,
        child: SizedBox(
          height: 120,
          child: Stack(
            children: [
              Positioned(
                left: 28,
                top: 20,
                child: Column(
                  children: [
                    Icon(Icons.error_rounded,
                        size: 22, color: tokens.accentGlow),
                    const Icon(Icons.inventory_2_rounded,
                        size: 60, color: Colors.white70),
                  ],
                ),
              ),
              const Positioned(
                left: 124,
                top: 32,
                right: 20,
                child: Text(
                  'Chưa thiết lập mã QR',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14, height: 1.4, color: Colors.white70),
                ),
              ),
              Positioned(
                right: 14,
                bottom: 12,
                child: FilledButton(
                  onPressed: onSetupTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.buttonSecondaryBg,
                    foregroundColor: tokens.buttonSecondaryFg,
                    minimumSize: const Size(0, 32),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Cài đặt'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút tròn kính mờ đồng nhất trên Header (40dp hiển thị, 44dp vùng chạm).
class _GlassHeaderAction extends StatelessWidget {
  const _GlassHeaderAction({
    required this.child,
    required this.tooltip,
    required this.onTap,
  });

  final Widget child;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SoftPressScale(
        pressedScale: 0.94,
        spring: AppMotion.silkSpring,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _w(.38), width: 0.8),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color(0x47FFFFFF),
                        Color(0x2E0B0F5C),
                      ],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x2604093B),
                        blurRadius: 10,
                        offset: Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Center(child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Quốc kỳ Việt Nam hình tròn với ngôi sao 5 cánh sắc nét.
class _VnFlagBadge extends StatelessWidget {
  const _VnFlagBadge({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(painter: _VnFlagPainter()),
    );
  }
}

class _VnFlagPainter extends CustomPainter {
  const _VnFlagPainter();

  static final Paint _redPaint = Paint()..color = const Color(0xFFDA251D);
  static final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..color = const Color(0x73FFFFFF);
  static final Paint _starPaint = Paint()..color = const Color(0xFFFFD83B);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    canvas.drawCircle(center, radius, _redPaint);
    canvas.drawCircle(center, radius - 0.4, _rimPaint);

    final starPath = Path();
    final outerR = radius * 0.56;
    final innerR = outerR * 0.382;
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outerR : innerR;
      final angle = -math.pi / 2 + i * math.pi / 5;
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        starPath.moveTo(pt.dx, pt.dy);
      } else {
        starPath.lineTo(pt.dx, pt.dy);
      }
    }
    starPath.close();
    canvas.drawPath(starPath, _starPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Nút tròn có tooltip + hiệu ứng chạm
class _CircleBtn extends StatelessWidget {
  const _CircleBtn({
    required this.child,
    required this.tooltip,
    this.size = 36,
    this.color = const Color(0x80140A46),
    this.onTap,
  });

  final Widget child;
  final String tooltip;
  final double size;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SoftPressScale(
        pressedScale: 0.94,
        spring: AppMotion.silkSpring,
        child: Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap ?? () {},
            child: SizedBox(
              width: size,
              height: size,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet đổi nhanh hình nền trực tiếp trên màn Đăng nhập: hỗ trợ tải/chụp ảnh
/// từ thiết bị, xem/xóa ảnh tùy chỉnh đã lưu và chọn 1 trong 12 mẫu đồng bộ chủ đề.
class _LoginBackgroundPickerSheet extends StatefulWidget {
  const _LoginBackgroundPickerSheet({
    this.imagePickerOverride,
  });

  final Future<Uint8List?> Function(ImageSource source)? imagePickerOverride;

  @override
  State<_LoginBackgroundPickerSheet> createState() =>
      _LoginBackgroundPickerSheetState();
}

class _LoginBackgroundPickerSheetState
    extends State<_LoginBackgroundPickerSheet> {
  final ImagePicker _picker = ImagePicker();
  bool _isPicking = false;
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  Future<void> _pickAndApply(ImageSource source) async {
    if (_isPicking) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isPicking = true;
      _feedbackMessage = null;
    });

    try {
      final bytes = await CustomMediaImageHelper.pickImageBytes(
        source: source,
        maxWidth: 1440,
        maxHeight: 2560,
        override: widget.imagePickerOverride,
        picker: _picker,
      );
      if (!mounted || bytes == null) return;

      final validationError =
          await CustomMediaImageHelper.validateImageBytes(bytes);
      if (!mounted) return;
      if (validationError != null) {
        setState(() {
          _feedbackMessage = validationError;
          _feedbackIsError = true;
        });
        return;
      }

      await LoginBackgroundNotifier.setCustomImageBytes(bytes);
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _feedbackMessage = 'Đã cập nhật hình nền Màn Đăng nhập!';
        _feedbackIsError = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _feedbackMessage = CustomMediaImageHelper.friendlyPlatformError(e);
        _feedbackIsError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedbackMessage = 'Không thể tải ảnh lên: $e';
        _feedbackIsError = true;
      });
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = SenThemeTokens.of(context);
    return ValueListenableBuilder<LoginBackgroundState>(
      valueListenable: LoginBackgroundNotifier.backgroundNotifier,
      builder: (context, bgState, _) {
        final hasCustom = bgState.hasCustomSaved && bgState.customSource != null;
        final totalCount =
            LoginBackgroundNotifier.presets.length + (hasCustom ? 1 : 0);

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _w(.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Thay ảnh nền màn hình đăng nhập',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _buildDeviceActionBtn(
                        key: const ValueKey('login_sheet_gallery_btn'),
                        icon: CupertinoIcons.photo_on_rectangle,
                        label: 'Tải từ thư viện',
                        isPrimary: true,
                        tokens: tokens,
                        onTap: _isPicking
                            ? null
                            : () => _pickAndApply(ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _buildDeviceActionBtn(
                        key: const ValueKey('login_sheet_camera_btn'),
                        icon: CupertinoIcons.camera_fill,
                        label: 'Chụp ảnh',
                        isPrimary: false,
                        tokens: tokens,
                        onTap: _isPicking
                            ? null
                            : () => _pickAndApply(ImageSource.camera),
                      ),
                    ),
                  ],
                ),
                if (_feedbackMessage != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: _feedbackIsError
                          ? const Color(0xFF991B1B)
                          : const Color(0xFF065F46),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: _w(.22)),
                    ),
                    child: Text(
                      _feedbackMessage!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  height: 112,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: totalCount,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, index) {
                      if (hasCustom && index == 0) {
                        return _buildSavedCustomTile(bgState, tokens);
                      }
                      final presetIndex = hasCustom ? index - 1 : index;
                      final preset =
                          LoginBackgroundNotifier.presets[presetIndex];
                      final selected = bgState.source == preset.assetPath;
                      return _buildPresetTile(preset, selected, tokens);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDeviceActionBtn({
    required Key key,
    required IconData icon,
    required String label,
    required bool isPrimary,
    required SenThemeTokens tokens,
    required VoidCallback? onTap,
  }) {
    final bgColor =
        isPrimary ? tokens.buttonPrimaryBg : Colors.white.withValues(alpha: 0.14);
    final fgColor = isPrimary ? tokens.buttonPrimaryFg : Colors.white;
    return Material(
      key: key,
      color: bgColor,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isPicking && isPrimary)
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  )
                else
                  Icon(icon, size: 17, color: fgColor),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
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

  Widget _buildSavedCustomTile(
    LoginBackgroundState bgState,
    SenThemeTokens tokens,
  ) {
    final selected = bgState.isCustom;
    return GestureDetector(
      key: const ValueKey('login_sheet_saved_custom_tile'),
      onTap: () async {
        HapticFeedback.selectionClick();
        await LoginBackgroundNotifier.selectSavedCustom();
        if (!mounted) return;
        setState(() {
          _feedbackMessage = 'Đã áp dụng lại ảnh nền tùy chỉnh!';
          _feedbackIsError = false;
        });
      },
      child: Container(
        width: 96,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? tokens.accentGlow : _w(.35),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            LoginBackgroundNotifier.buildBackgroundImage(
              bgState.customSource!,
              predecodedBytes: bgState.customDecodedBytes,
              fit: BoxFit.cover,
              cacheWidth: 280,
            ),
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                key: const ValueKey('login_sheet_clear_custom_btn'),
                onTap: () async {
                  HapticFeedback.selectionClick();
                  await LoginBackgroundNotifier.clearCustomImage();
                  if (!mounted) return;
                  setState(() {
                    _feedbackMessage = 'Đã xóa ảnh tùy chỉnh.';
                    _feedbackIsError = false;
                  });
                },
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Color(0xB8000000),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    color: Colors.white,
                    size: 14,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                color: const Color(0xCC060C18),
                child: const Text(
                  'Ảnh của bạn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPresetTile(
    LoginBackgroundPreset preset,
    bool selected,
    SenThemeTokens tokens,
  ) {
    return GestureDetector(
      onTap: () async {
        HapticFeedback.selectionClick();
        await AppThemeNotifier.syncFromLoginSelection(preset);
        if (!mounted) return;
        setState(() {
          _feedbackMessage = null;
        });
      },
      child: Container(
        width: 92,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? tokens.accentGlow : _w(.22),
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (preset.assetPath == CrimsonAuraBackground.sourceKey)
              const CrimsonAuraBackground(
                animate: false,
                showOrb: true,
                orbAlignment: Alignment(0.0, -0.35),
              )
            else if (preset.assetPath ==
                LoginBackgroundNotifier.glassLotusAssetPath)
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      tokens.balanceCardColors[0],
                      tokens.balanceCardColors[1],
                    ],
                  ),
                ),
              )
            else
              Image.asset(
                preset.assetPath,
                fit: BoxFit.cover,
                cacheWidth: 320,
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                color: Color.lerp(
                  Colors.black,
                  tokens.brandPrimaryDark,
                  0.45,
                )!
                    .withValues(alpha: 0.78),
                child: Text(
                  preset.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
