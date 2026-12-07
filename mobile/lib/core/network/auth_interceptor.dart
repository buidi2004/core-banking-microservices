import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../constants/app_constants.dart';
import '../constants/api_constants.dart';
import '../storage/app_secure_storage.dart';
import '../theme/app_colors.dart';
import '../utils/navigation_utils.dart';
import '../../presentation/routes/app_router.dart';

class AuthInterceptor extends Interceptor {
  final FlutterSecureStorage _storage;
  final String? deviceId;
  final HttpClientAdapter? clientAdapter;

  /// Completer dùng làm khóa (lock/mutex) để đồng bộ hóa việc làm mới token.
  /// Khi nhiều request nhận 401 cùng lúc, chỉ 1 request thực sự gọi BE /auth/refresh,
  /// các request khác đợi completer hoàn thành và dùng token mới để retry.
  static Completer<String?>? _refreshCompleter;
  static String? _cachedExpToken;
  static int? _cachedExpSeconds;

  AuthInterceptor({FlutterSecureStorage? storage, this.deviceId, this.clientAdapter})
      : _storage = storage ?? AppSecureStorage.instance;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    try {
      final path = options.path;
      final isSkipAuth = options.extra['skipAuth'] == true ||
          path.contains(ApiConstants.publicNotifications);
      final isAuthEndpoint = path.contains(ApiConstants.login) ||
          path.contains(ApiConstants.register) ||
          path.contains(ApiConstants.refresh);

      if (!isAuthEndpoint && !isSkipAuth) {
        final canUseL1Cache = identical(_storage, AppSecureStorage.instance) &&
            AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken);
        final token = canUseL1Cache
            ? AppSecureStorage.readCached(AppConstants.keyAccessToken)
            : await AppSecureStorage.safeRead(
                _storage,
                key: AppConstants.keyAccessToken,
              );
        if (token != null && token.isNotEmpty) {
          final requestToken = _accessTokenExpiresSoon(token)
              ? await _performTokenRefresh(options.baseUrl)
              : token;
          if (requestToken == null || requestToken.isEmpty) {
            options.extra['authRefreshFailed'] = true;
            return handler.reject(_cleanSessionExpiredException(options, null));
          }
          options.headers['Authorization'] = 'Bearer $requestToken';
        }
      }
    } catch (e) {
      debugPrint('[AuthInterceptor] Bỏ qua lỗi đọc token an toàn: $e');
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final request = err.requestOptions;
    final statusCode = err.response?.statusCode;
    final path = request.path;

    // 1. Kiểm tra xem 401 này có phải là lỗi nghiệp vụ (Business 401) hay không:
    // Ví dụ: sai mật khẩu login, sai PIN chuyển tiền, chưa tạo PIN...
    // Các lỗi này KHÔNG PHẢI là hết hạn JWT, tuyệt đối không xóa token hay thử refresh!
    final isBusinessEndpoint = path.contains(ApiConstants.login) ||
        path.contains(ApiConstants.register) ||
        path.contains('/confirm') ||
        path.contains('/pin') ||
        path.contains('/otp');

    String? errorCode;
    String? serverMessage;
    bool isEkycSessionError = false;
    if (err.response?.data is Map) {
      final map = err.response!.data as Map;
      errorCode = map['errorCode']?.toString();
      serverMessage = (map['message'] ?? map['detail'])?.toString();
      // 401 từ ekyc-ai-service (FastAPI trả về {"detail": ...}, không phải {"error": "UNAUTHORIZED"} từ Gateway)
      // là lỗi phiên eKYC/nonce chứ không phải JWT hết hạn.
      isEkycSessionError = path.contains('/ekyc/ai/') &&
          map['detail'] != null &&
          map['error'] != 'UNAUTHORIZED';
    } else if (err.response?.data is String) {
      serverMessage = err.response!.data as String;
    }

    final isSkipAuth = request.extra['skipAuth'] == true ||
        path.contains(ApiConstants.publicNotifications);
    final isBusinessAuthError = isBusinessEndpoint ||
        isEkycSessionError ||
        errorCode == 'INVALID_PIN' ||
        errorCode == 'INVALID_CREDENTIALS' ||
        errorCode == 'PIN_NOT_SET';

    // --- Xử lý 401: Chỉ refresh khi đây là lỗi JWT Access Token hết hạn ---
    if (statusCode == 401 &&
        !isSkipAuth &&
        !isBusinessAuthError &&
        path != ApiConstants.refresh &&
        request.extra['authRefreshFailed'] != true &&
        request.extra['retried'] != true) {

      try {
        final newAccessToken = await _performTokenRefresh(request.baseUrl);
        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          // Retry request ban đầu với accessToken mới
          request.headers['Authorization'] = 'Bearer $newAccessToken';
          request.extra['retried'] = true;
          final retryDio = Dio(BaseOptions(baseUrl: request.baseUrl));
          if (clientAdapter != null) retryDio.httpClientAdapter = clientAdapter!;
          final retryResponse = await retryDio.fetch(request);
          return handler.resolve(retryResponse);
        } else {
          await _clearTokensAndRedirect();
          return handler.reject(_cleanSessionExpiredException(request, err.response));
        }
      } catch (_) {
        await _clearTokensAndRedirect();
        return handler.reject(_cleanSessionExpiredException(request, err.response));
      }
    }

    // --- Xử lý 403: Forbidden từ Spring Security ---
    if (statusCode == 403 && request.extra['retried'] != true) {
      final token = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyAccessToken);
      if (token == null || token.isEmpty) {
        await _clearTokensAndRedirect();
        return handler.reject(_cleanSessionExpiredException(request, err.response));
      }
    }

    // Làm sạch message nếu có serverMessage từ BE để UI hiển thị đẹp
    if (serverMessage != null && serverMessage.isNotEmpty) {
      return handler.reject(
        DioException(
          requestOptions: request,
          response: err.response,
          type: err.type,
          error: Exception(serverMessage),
          message: serverMessage,
        ),
      );
    }

    handler.next(err);
  }

  /// Làm mới token sớm để các luồng dài như eKYC không hết hạn giữa lúc chụp mặt.
  /// Payload chỉ được đọc để ước lượng thời hạn; chữ ký vẫn do API Gateway xác minh.
  bool _accessTokenExpiresSoon(String token) {
    try {
      int? expiresAtSeconds;
      if (_cachedExpToken == token) {
        expiresAtSeconds = _cachedExpSeconds;
      } else {
        final parts = token.split('.');
        if (parts.length != 3) return false;
        final payload = jsonDecode(
          utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
        );
        if (payload is! Map || payload['exp'] is! num) return false;
        expiresAtSeconds = (payload['exp'] as num).toInt();
        _cachedExpToken = token;
        _cachedExpSeconds = expiresAtSeconds;
      }
      if (expiresAtSeconds == null) return false;
      final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return expiresAtSeconds - nowSeconds <= 120;
    } catch (_) {
      return false;
    }
  }

  /// Đồng bộ việc refresh token, tránh race condition khi nhiều request 401 cùng lúc
  Future<String?> _performTokenRefresh(String baseUrl) async {
    // Nếu đang có 1 tiến trình refresh chạy, chỉ cần đợi nó xong
    if (_refreshCompleter != null && !_refreshCompleter!.isCompleted) {
      return await _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<String?>();

    try {
      final refreshToken = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyRefreshToken);
      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter?.complete(null);
        return null;
      }

      final refreshDio = Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
      ));
      if (clientAdapter != null) refreshDio.httpClientAdapter = clientAdapter!;

      final activeDeviceId = deviceId ?? await AppSecureStorage.safeRead(_storage, key: 'device_id');

      final response = await refreshDio.post(
        ApiConstants.refresh,
        data: {
          'refreshToken': refreshToken,
          if (activeDeviceId != null && activeDeviceId.isNotEmpty) 'deviceId': activeDeviceId,
        },
        options: Options(contentType: 'application/json'),
      );

      if (response.data is! Map) {
        debugPrint('[AuthInterceptor] Refresh failed: response is not a JSON Map');
        await _clearTokensAndRedirect();
        _refreshCompleter?.complete(null);
        return null;
      }

      final envelope = Map<String, dynamic>.from(response.data as Map);
      final rawData = envelope['data'];
      final Map<String, dynamic> data = (rawData is Map)
          ? Map<String, dynamic>.from(rawData)
          : envelope;

      String? newAccessToken;
      String? newRefreshToken;

      final rawToken = data['token'];
      if (rawToken is String) {
        newAccessToken = rawToken;
      } else if (rawToken is Map) {
        newAccessToken = (rawToken['accessToken'] ?? rawToken['token']) as String?;
        newRefreshToken = rawToken['refreshToken'] as String?;
      }

      if (data['accessToken'] is String) {
        newAccessToken = data['accessToken'] as String;
      }
      if (data['refreshToken'] is String) {
        newRefreshToken = data['refreshToken'] as String;
      }

      if (newAccessToken != null && newAccessToken.isNotEmpty) {
        await AppSecureStorage.safeWrite(_storage, key: AppConstants.keyAccessToken, value: newAccessToken);
        if (newRefreshToken != null && newRefreshToken.isNotEmpty) {
          await AppSecureStorage.safeWrite(_storage, key: AppConstants.keyRefreshToken, value: newRefreshToken);
        }
        debugPrint('[AuthInterceptor] Silent refresh token succeeded');
        _refreshCompleter?.complete(newAccessToken);
        return newAccessToken;
      } else {
        debugPrint('[AuthInterceptor] Refresh failed: token missing in payload');
        // Token refresh failed ⇒ clear session và điều hướng login
        await _clearTokensAndRedirect();
        _refreshCompleter?.complete(null);
        return null;
      }
    } catch (e) {
      debugPrint('[AuthInterceptor] Silent refresh error: $e');
      await _clearTokensAndRedirect();
      _refreshCompleter?.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }

  /// Thời điểm khởi chạy ứng dụng để xác định giai đoạn khởi động êm dịu (Cold Start Grace Period)
  static final DateTime _appStartTime = DateTime.now();

  /// Biến cờ ngăn việc mở trùng lặp nhiều dialog khi nhiều API đồng thời báo hết hạn JWT
  static bool _isSessionExpiredDialogShowing = false;

  /// Xóa toàn bộ token và chỉ hiển thị hộp thoại nếu người dùng đang chủ động dùng app (không phải lúc mở/load app)
  Future<void> _clearTokensAndRedirect() async {
    final hadToken = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyAccessToken);
    await AppSecureStorage.safeDelete(_storage, key: AppConstants.keyAccessToken);
    await AppSecureStorage.safeDelete(_storage, key: AppConstants.keyRefreshToken);

    // Nếu dialog đang mở thì không mở thêm
    if (_isSessionExpiredDialogShowing) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = appRouter.routerDelegate.navigatorKey.currentContext;
      if (context == null || !context.mounted) {
        try {
          appRouter.go('/auth/login');
        } catch (e) {
          debugPrint('GoRouter redirect error: $e');
        }
        return;
      }

      final currentLoc = resolveTopRouteUri(appRouter).toString();

      // Tuyệt đối KHÔNG hiển thị popup nếu:
      // 1. Đang ở màn hình khởi động Splash (/splash)
      // 2. Đang ở các màn hình xác thực (/auth)
      if (currentLoc == '/splash' || currentLoc.startsWith('/splash') || currentLoc.startsWith('/auth')) {
        return;
      }

      // 3. Trước đó chưa từng có token (chưa đăng nhập, không làm phiền lúc load app)
      if (hadToken == null || hadToken.isEmpty) {
        try {
          appRouter.go('/auth/login');
        } catch (_) {}
        return;
      }

      // 4. Trong giai đoạn khởi động ứng dụng (Cold Start Grace Period < 10s):
      // Điều hướng êm dịu sang màn Đăng nhập mà không hiện cảnh báo làm phiền
      final isColdStart = DateTime.now().difference(_appStartTime).inSeconds < 10;
      if (isColdStart) {
        try {
          appRouter.go('/auth/login');
        } catch (_) {}
        return;
      }

      _isSessionExpiredDialogShowing = true;

      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.warningBorder),
                  ),
                  child: const Icon(
                    CupertinoIcons.lock_fill,
                    color: AppColors.warningText,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Yêu Cầu Đăng Nhập',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: AppColors.textPrimaryLight,
                    ),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Phiên làm việc bảo mật (JWT) của Quý khách đã hết hạn. Vui lòng đăng nhập lại để bảo vệ an toàn tài khoản và tiếp tục sử dụng dịch vụ.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondaryLight,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.warningBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(CupertinoIcons.exclamationmark_triangle_fill, color: AppColors.warningText, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Quý khách chỉ cần nhập lại Mật khẩu để tiếp tục sử dụng ngay.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.warningText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    _isSessionExpiredDialogShowing = false;
                    Navigator.of(dialogCtx, rootNavigator: true).pop();
                    appRouter.go('/auth/login');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Đăng nhập lại ngay',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    });
  }

  DioException _cleanSessionExpiredException(RequestOptions request, Response? response) {
    const msg = 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    return DioException(
      requestOptions: request,
      response: response,
      type: DioExceptionType.badResponse,
      error: Exception(msg),
      message: msg,
    );
  }
}
