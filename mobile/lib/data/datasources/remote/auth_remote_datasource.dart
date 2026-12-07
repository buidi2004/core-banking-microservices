import 'dart:async' show unawaited;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/push_notification_service.dart';
import '../../../core/network/realtime_notification_service.dart';
import '../../../core/storage/app_secure_storage.dart';
import '../auth_local_datasource.dart';
import 'api_response.dart';
import 'profile_remote_datasource.dart';

class AuthRemoteDataSource {
  final Dio _dio;
  final AuthLocalDataSource? _local;

  AuthRemoteDataSource({Dio? dio, AuthLocalDataSource? local})
      : _dio = dio ?? DioClient().dio,
        _local = local;

  Future<void> login({required String phoneNumber, required String password, required String deviceId}) async {
    final response = await _dio.post(ApiConstants.login, data: {
      'phoneNumber': phoneNumber,
      'password': password,
      'deviceId': deviceId,
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    final data = json['data'] as Map<String, dynamic>?;
    if (json['success'] != true || data == null) throw apiException(json);
    final String? accessToken = data['accessToken'] as String? ?? data['token'] as String?;
    final String? refreshToken = data['refreshToken'] as String?;
    if (accessToken == null || refreshToken == null) throw apiException(json);

    // Lưu song song tokens, định danh và fullName (AuthResponse đã trả fullName sẵn).
    // Không chặn login để gọi tuần tự /users/me & /wallets/me vì HomeScreen sẽ tải song song ngay sau khi điều hướng.
    final fullName = data['fullName'] as String?;
    final local = _local;
    ProfileRemoteDataSource.invalidateCache();
    if (local != null) {
      await Future.wait([
        local.saveTokens(accessToken: accessToken, refreshToken: refreshToken),
        local.saveIdentity(
          userId: data['userId'] as String,
          phoneNumber: data['phoneNumber'] as String? ?? phoneNumber,
        ),
        if (fullName != null && fullName.isNotEmpty) local.saveFullName(fullName),
      ]);
    }
  }

  Future<void> register({
    required String phoneNumber,
    required String fullName,
    required String password,
    required String deviceId,
    String? email,
  }) async {
    final response = await _dio.post(ApiConstants.register, data: {
      'phoneNumber': phoneNumber,
      'fullName': fullName,
      'password': password,
      'deviceId': deviceId,
      if (email != null && email.isNotEmpty) 'email': email,
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);

    final data = json['data'] as Map<String, dynamic>?;
    ProfileRemoteDataSource.invalidateCache();
    if (data != null) {
      final accessToken = (data['accessToken'] ?? data['token']) as String?;
      final refreshToken = data['refreshToken'] as String?;
      if (accessToken != null && refreshToken != null) {
        await _local?.saveTokens(accessToken: accessToken, refreshToken: refreshToken);
      }
      final userId = data['userId'] as String?;
      if (userId != null) {
        await _local?.saveIdentity(userId: userId, phoneNumber: phoneNumber);
      }
      if (fullName.isNotEmpty) {
        await _local?.saveFullName(fullName);
      }

      // Pre-fetch walletId sau khi đăng ký
      try {
        if (accessToken != null) {
          final walletRes = await _dio.get(
            ApiConstants.walletMe,
            options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
          );
          final walletJson = Map<String, dynamic>.from(walletRes.data as Map);
          final walletData = walletJson['data'] as Map<String, dynamic>?;
          final walletId = walletData?['id'] as String?;
          if (walletId != null && walletId.isNotEmpty) {
            await _local?.saveWalletId(walletId);
          }
        }
      } catch (_) {}
    } else {
      await _local?.saveFullName(fullName);
    }
  }

  Future<void> refreshToken() async {
    final currentRefresh = await _local?.getRefreshToken();
    if (currentRefresh == null || currentRefresh.isEmpty) {
      throw Exception('No refresh token available');
    }
    final response = await _dio.post(
      ApiConstants.refresh,
      data: {'refreshToken': currentRefresh},
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    final data = json['data'] as Map<String, dynamic>?;
    if (json['success'] != true || data == null) throw apiException(json);
    final String? accessToken = data['accessToken'] as String? ?? data['token'] as String?;
    final String? refreshToken = data['refreshToken'] as String?;
    if (accessToken == null) throw apiException(json);
    await _local?.saveTokens(
      accessToken: accessToken,
      refreshToken: refreshToken ?? currentRefresh,
    );
  }

  static const List<String> _sessionCacheKeys = [
    AppConstants.keyAccessToken,
    AppConstants.keyRefreshToken,
    AppConstants.keyPinToken,
    AppConstants.keyWalletId,
  ];

  /// Đăng xuất UI tức thì (0ms): cắt WebSocket, xóa RAM token & cache ngay lập tức,
  /// đẩy toàn bộ thao tác KeyStore/Preferences/FCM/API chạy nền để nút Thoát phản hồi ngay.
  static void triggerInstantUiLogout({String? deviceId}) {
    final token = AppSecureStorage.readCached(AppConstants.keyAccessToken);
    try {
      RealtimeNotificationService().disconnect();
    } catch (_) {}
    AppSecureStorage.evictCachedKeys(_sessionCacheKeys);
    ProfileRemoteDataSource.invalidateCache();

    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final local = AuthLocalDataSourceImpl(prefs: prefs);
        await AuthRemoteDataSource(local: local).logoutImmediate(
          deviceId: deviceId,
          preReadToken: token,
        );
      } catch (e) {
        debugPrint('[AuthRemoteDataSource] Background logout cleanup error: $e');
      }
    }());
  }

  /// Đăng xuất tức thì ở UI: xóa session/token cục bộ & ngắt WebSocket ngay,
  /// đẩy việc hủy FCM + blacklist JWT lên server chạy nền (timeout 3s) để
  /// bấm nút Thoát/Đăng xuất không bao giờ bị khựng chờ mạng.
  Future<void> logoutImmediate({
    String? deviceId,
    String? preReadToken,
  }) async {
    String? token = preReadToken ??
        AppSecureStorage.readCached(AppConstants.keyAccessToken);
    if ((token == null || token.isEmpty) &&
        !AppSecureStorage.isKeyKnown(AppConstants.keyAccessToken)) {
      try {
        token = await _local?.getAccessToken();
      } catch (_) {}
    }

    try {
      RealtimeNotificationService().disconnect();
    } catch (_) {}

    AppSecureStorage.evictCachedKeys(_sessionCacheKeys);
    ProfileRemoteDataSource.invalidateCache();
    await _local?.clearTokens();
    unawaited(_remoteLogoutCleanup(token, deviceId: deviceId));
  }

  Future<void> _remoteLogoutCleanup(String? token, {String? deviceId}) async {
    try {
      await PushNotificationService()
          .unregisterDeviceFromBackend()
          .timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('[AuthRemoteDataSource] Unregister FCM error: $e');
    }
    if (token == null || token.isEmpty) return;
    try {
      await _dio.post(
        ApiConstants.logout,
        queryParameters: {
          if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
        },
        options: Options(
          headers: {'Authorization': 'Bearer $token'},
          sendTimeout: const Duration(seconds: 3),
          receiveTimeout: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      debugPrint('[AuthRemoteDataSource] Logout network/backend error: $e');
    }
  }

  Future<void> logout({String? deviceId}) async {
    try {
      // 1. Unregister FCM token với backend TRƯỚC khi token bị blacklist
      try {
        await PushNotificationService().unregisterDeviceFromBackend();
      } catch (e) {
        debugPrint('[AuthRemoteDataSource] Unregister FCM error: $e');
      }

      // 2. Gọi API logout backend để blacklist access token trong Redis
      final token = await _local?.getAccessToken();
      if (token != null && token.isNotEmpty) {
        await _dio.post(
          ApiConstants.logout,
          queryParameters: {
            if (deviceId != null && deviceId.isNotEmpty) 'deviceId': deviceId,
          },
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      }
    } catch (e) {
      debugPrint('[AuthRemoteDataSource] Logout network/backend error: $e');
    } finally {
      // 3. Luôn luôn xóa token và thông tin cục bộ
      await _local?.clearTokens();
      ProfileRemoteDataSource.invalidateCache();
    }
  }

  Future<void> sendOtp(String phoneNumber, {String? purpose, String? email}) async {
    final response = await _dio.post(ApiConstants.otpSend, data: {
      'phoneNumber': phoneNumber,
      if (purpose != null) 'purpose': purpose,
      if (email != null && email.isNotEmpty) 'email': email,
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  /// Yêu cầu gửi mã OTP tới Gmail chính chủ (định danh qua X-User-Id do Gateway inject).
  /// Trả về thông tin đã che mờ (maskedEmail) để UI hiển thị cho người dùng.
  Future<Map<String, dynamic>> requestChangePasswordOtp() async {
    final response = await _dio.post(ApiConstants.changePasswordOtp);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map? ?? {});
  }

  /// Yêu cầu gửi mã OTP tới Gmail chính chủ (định danh qua X-User-Id do Gateway inject)
  /// để đổi hoặc cấp lại mã PIN giao dịch.
  Future<Map<String, dynamic>> requestChangePinOtp() async {
    final response = await _dio.post(ApiConstants.changePinOtp);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map? ?? {});
  }

  /// Yêu cầu gửi mã OTP tới Gmail chính chủ (định danh qua X-User-Id do Gateway inject)
  /// để xác thực ký hợp đồng vay vốn tín dụng (purpose=LOAN_APPLY).
  Future<Map<String, dynamic>> requestLoanOtp() async {
    final response = await _dio.post(ApiConstants.loanOtp);
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map? ?? {});
  }

  /// Xác thực mã OTP ký hợp đồng vay vốn, nhận mã otpToken JWT.
  Future<String> verifyLoanOtp(String code) async {
    final response = await _dio.post(ApiConstants.loanOtpVerify, data: {
      'code': code.trim(),
      'purpose': 'LOAN_APPLY',
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    final data = json['data'];
    if (data is Map) {
      return (data['otpToken'] ?? '').toString();
    }
    return '';
  }

  /// Đổi mật khẩu đăng nhập: yêu cầu OTP (otpToken) đã xác thực qua Gmail.
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    String otp = '',
  }) async {
    final response = await _dio.post(
      ApiConstants.changePassword,
      data: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
        'otp': otp,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  Future<bool> verifyOtp({required String phoneNumber, required String otp, String? purpose}) async {
    final data = await verifyOtpFull(phoneNumber: phoneNumber, otp: otp, purpose: purpose);
    return data['verified'] == true || data.isNotEmpty;
  }

  Future<Map<String, dynamic>> verifyOtpFull({
    required String phoneNumber,
    required String otp,
    String? purpose,
  }) async {
    final response = await _dio.post(ApiConstants.otpVerify, data: {
      'phoneNumber': phoneNumber,
      'code': otp,
      if (purpose != null) 'purpose': purpose,
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map? ?? {});
  }

  Future<void> forgotPassword(String phoneNumber) async {
    final response = await _dio.post(ApiConstants.forgotPassword, data: {'phoneNumber': phoneNumber});
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  Future<void> resetPassword({required String phoneNumber, required String otp, required String newPassword}) async {
    final response = await _dio.post(ApiConstants.resetPassword, data: {
      'phoneNumber': phoneNumber,
      'otpToken': otp,
      'newPassword': newPassword,
    });
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  Future<void> setPin(String pin) async {
    final response = await _dio.post(ApiConstants.setPin, data: {'pin': pin});
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
  }

  /// Khóa khẩn cấp tài khoản khi phát hiện gian lận (Kill-Switch)
  Future<void> emergencyLock({String? reason}) async {
    final response = await _dio.post(
      ApiConstants.emergencyLock,
      data: {
        if (reason != null && reason.isNotEmpty) 'reason': reason,
      },
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    await _local?.clearTokens();
  }
}