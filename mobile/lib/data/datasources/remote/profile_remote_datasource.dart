import 'dart:async' show unawaited;
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/app_secure_storage.dart';
import '../../../core/utils/display_name_sanitizer.dart';
import 'api_response.dart';

class ProfileRemoteDataSource {
  final Dio _dio;
  final FlutterSecureStorage _storage;

  static const Duration _cacheTtl = Duration(seconds: 60);
  static Future<Map<String, dynamic>>? _getMeInFlight;
  static Map<String, dynamic>? _meCache;
  static DateTime? _meCacheAt;
  static String? _meCacheTokenSig;

  static Future<Map<String, dynamic>?>? _getKycStatusInFlight;
  static bool _getKycStatusInFlightIncludeChip = false;
  static Map<String, dynamic>? _kycCache;
  static DateTime? _kycCacheAt;
  static String? _kycCacheTokenSig;
  static bool _kycCacheIncludeChip = false;

  ProfileRemoteDataSource({Dio? dio, FlutterSecureStorage? storage})
      : _dio = dio ?? DioClient().dio,
        _storage = storage ?? AppSecureStorage.instance;

  static String _currentTokenSig() {
    final token = AppSecureStorage.readCached(AppConstants.keyAccessToken);
    if (token == null || token.isEmpty) return '';
    return token.length > 24 ? token.substring(token.length - 24) : token;
  }

  static bool _isCacheFresh(DateTime? cachedAt, String? cachedTokenSig) {
    if (cachedAt == null) return false;
    if (cachedTokenSig != _currentTokenSig()) return false;
    return DateTime.now().difference(cachedAt) < _cacheTtl;
  }

  /// Đọc đồng bộ hồ sơ đã cache trong RAM nếu còn hạn (0ms cho Frame 0).
  static Map<String, dynamic>? get cachedMeSync {
    final cached = _meCache;
    if (cached != null && _isCacheFresh(_meCacheAt, _meCacheTokenSig)) {
      return Map<String, dynamic>.from(cached);
    }
    return null;
  }

  /// Đọc đồng bộ trạng thái eKYC đã cache trong RAM nếu còn hạn (0ms cho Frame 0).
  static Map<String, dynamic>? get cachedKycStatusSync {
    final cached = _kycCache;
    if (cached != null && _isCacheFresh(_kycCacheAt, _kycCacheTokenSig)) {
      return Map<String, dynamic>.from(cached);
    }
    return null;
  }

  static void invalidateCache() {
    _getMeInFlight = null;
    _meCache = null;
    _meCacheAt = null;
    _meCacheTokenSig = null;
    _getKycStatusInFlight = null;
    _getKycStatusInFlightIncludeChip = false;
    _kycCache = null;
    _kycCacheAt = null;
    _kycCacheTokenSig = null;
    _kycCacheIncludeChip = false;
  }

  bool get _useSharedCache =>
      identical(_dio, DioClient.sharedDio) &&
      identical(_storage, AppSecureStorage.instance);

  Future<Map<String, dynamic>> getMe({bool forceRefresh = false}) async {
    final useSharedCache = _useSharedCache;
    if (useSharedCache && !forceRefresh) {
      final cached = cachedMeSync;
      if (cached != null) {
        return cached;
      }
      final inFlight = _getMeInFlight;
      if (inFlight != null) {
        return Map<String, dynamic>.from(await inFlight);
      }
    }

    final future = _fetchMe();
    if (!useSharedCache) {
      return await future;
    }

    _getMeInFlight = future;
    try {
      final result = await future;
      if (identical(_getMeInFlight, future)) {
        _meCache = Map<String, dynamic>.from(result);
        _meCacheAt = DateTime.now();
        _meCacheTokenSig = _currentTokenSig();
      }
      return Map<String, dynamic>.from(result);
    } finally {
      if (identical(_getMeInFlight, future)) {
        _getMeInFlight = null;
      }
    }
  }

  Future<Map<String, dynamic>> _fetchMe() async {
    final response = await _dio.get(ApiConstants.userMe);
    final map = _map(response.data);
    final isSharedStorage = identical(_storage, AppSecureStorage.instance);
    final writeBatch = <String, String>{};

    // Backend /users/me có thể không trả về phoneNumber tùy cấu hình.
    // Lấy phoneNumber từ cache/secure storage hoặc payload của JWT access token.
    if (map['phoneNumber'] == null || (map['phoneNumber'] as String).isEmpty) {
      final savedPhone = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyPhoneNumber);
      if (savedPhone != null && savedPhone.isNotEmpty) {
        map['phoneNumber'] = savedPhone;
      } else {
        final token = await AppSecureStorage.safeRead(_storage, key: AppConstants.keyAccessToken);
        if (token != null && token.isNotEmpty) {
          final phoneFromJwt = _extractPhoneFromJwt(token);
          if (phoneFromJwt != null && phoneFromJwt.isNotEmpty) {
            map['phoneNumber'] = phoneFromJwt;
            writeBatch[AppConstants.keyPhoneNumber] = phoneFromJwt;
          }
        }
      }
    } else if (isSharedStorage) {
      final serverPhone = map['phoneNumber'] as String;
      if (serverPhone != AppSecureStorage.readCached(AppConstants.keyPhoneNumber)) {
        writeBatch[AppConstants.keyPhoneNumber] = serverPhone;
      }
    }

    final rawFullName = map['fullName'] as String?;
    final fullName = DisplayNameSanitizer.clean(rawFullName);
    if (fullName.isNotEmpty) {
      map['fullName'] = fullName;
      if (!isSharedStorage ||
          fullName != AppSecureStorage.readCached(AppConstants.keyFullName)) {
        writeBatch[AppConstants.keyFullName] = fullName;
      }
    }

    final avatarUrl = map['avatarUrl'] as String?;
    if (avatarUrl != null &&
        avatarUrl.isNotEmpty &&
        (!isSharedStorage ||
            avatarUrl != AppSecureStorage.readCached(AppConstants.keyAvatarUrl))) {
      writeBatch[AppConstants.keyAvatarUrl] = avatarUrl;
    }

    if (isSharedStorage) {
      final email = (map['email'] as String?)?.trim() ?? '';
      if (email.isNotEmpty && email != AppSecureStorage.readCached('profile_email')) {
        writeBatch['profile_email'] = email;
      }
      final alias = (map['accountAlias'] as String?)?.trim() ?? '';
      if (alias.isNotEmpty && alias != AppSecureStorage.readCached('profile_alias')) {
        writeBatch['profile_alias'] = alias;
      }
      final createdAt = (map['createdAt'] ?? '').toString().trim();
      if (createdAt.isNotEmpty &&
          createdAt != AppSecureStorage.readCached('profile_created_at')) {
        writeBatch['profile_created_at'] = createdAt;
      }
    }

    if (writeBatch.isNotEmpty) {
      if (isSharedStorage) {
        unawaited(AppSecureStorage.safeWriteBatch(_storage, writeBatch));
      } else {
        await AppSecureStorage.safeWriteBatch(_storage, writeBatch);
      }
    }
    return map;
  }

  String? _extractPhoneFromJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length == 3) {
        final normalized = base64Url.normalize(parts[1]);
        final payload = utf8.decode(base64Url.decode(normalized));
        final json = jsonDecode(payload) as Map<String, dynamic>;
        return json['phone'] as String? ?? json['phoneNumber'] as String?;
      }
    } catch (_) {}
    return null;
  }

  /// Cập nhật profile: PUT /users/profile với body JSON {'fullName', 'email', 'dateOfBirth', 'address', 'gender'}
  /// - Nếu dob rỗng → không gửi field dateOfBirth (BE không chấp nhận field rỗng)
  /// - Nếu avatarUrl là URL http(s) → PUT /users/profile {'avatarUrl': url}
  /// - Nếu avatarUrl là base64 → không gọi API, trả lỗi "Backend chưa hỗ trợ upload ảnh"
  Future<Map<String, dynamic>> updateMe({
    required String fullName,
    String? email,
    required String dob,
    String? avatarUrl,
    String? address,
    String? gender,
  }) async {
    // Chỉ gửi các trường có giá trị thật — tránh vô tình ghi đè trắng dữ liệu
    // profile (email/fullName) nếu backend đổi cách xử lý chuỗi rỗng.
    final Map<String, dynamic> body = {
      if (fullName.trim().isNotEmpty) 'fullName': fullName,
      if (email != null && email.trim().isNotEmpty) 'email': email,
    };
    if (dob.isNotEmpty) {
      body['dateOfBirth'] = dob;
    }
    if (avatarUrl != null && (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://'))) {
      body['avatarUrl'] = avatarUrl;
    }
    if (address != null && address.trim().isNotEmpty) {
      body['address'] = address.trim();
    }
    if (gender != null && gender.trim().isNotEmpty) {
      body['gender'] = gender.trim();
    }

    final response = await _dio.put(ApiConstants.userProfile, data: body);
    final updated = _map(response.data);
    if (_useSharedCache) {
      _meCache = Map<String, dynamic>.from(updated);
      _meCacheAt = DateTime.now();
      _meCacheTokenSig = _currentTokenSig();
      final batch = <String, String>{};
      final cleanName = DisplayNameSanitizer.clean(updated['fullName'] as String?);
      if (cleanName.isNotEmpty) {
        batch[AppConstants.keyFullName] = cleanName;
      }
      final updatedEmail = (updated['email'] as String?)?.trim() ?? '';
      if (updatedEmail.isNotEmpty) {
        batch['profile_email'] = updatedEmail;
      }
      if (batch.isNotEmpty) {
        unawaited(AppSecureStorage.safeWriteBatch(_storage, batch));
      }
    }
    return updated;
  }

  /// Cập nhật avatar: BE không có /users/me/avatar.
  /// - Nếu avatarUrl là URL http(s) → PUT /users/profile {'avatarUrl': url}
  /// - Nếu avatarUrl là base64 (mobile đang gửi) → không gọi API, trả thông báo "Backend chưa hỗ trợ upload ảnh"
  /// - Giữ ảnh local
  Future<Map<String, dynamic>> updateAvatar(String avatarUrl) async {
    if (avatarUrl.startsWith('http://') || avatarUrl.startsWith('https://')) {
      try {
        final response = await _dio.put(
          ApiConstants.userProfile,
          data: {'avatarUrl': avatarUrl},
        );
        final map = _map(response.data);
        await AppSecureStorage.safeWrite(_storage, key: AppConstants.keyAvatarUrl, value: avatarUrl);
        if (_useSharedCache && _meCache != null) {
          _meCache = Map<String, dynamic>.from(map);
          _meCacheAt = DateTime.now();
          _meCacheTokenSig = _currentTokenSig();
        }
        return map;
      } catch (e) {
        await AppSecureStorage.safeWrite(_storage, key: AppConstants.keyAvatarUrl, value: avatarUrl);
        if (_useSharedCache && _meCache != null) {
          _meCache!['avatarUrl'] = avatarUrl;
        }
        return {};
      }
    }

    // Nếu avatarUrl là base64 → BACKEND CHƯA HỖ TRỢ UPLOAD ẢNH
    // Không gọi API, trả thông báo nghiệp vụ và lưu ảnh local
    await AppSecureStorage.safeWrite(_storage, key: AppConstants.keyAvatarUrl, value: avatarUrl);
    if (_useSharedCache && _meCache != null) {
      _meCache!['avatarUrl'] = avatarUrl;
    }
    return {'message': 'Backend chưa hỗ trợ upload ảnh'};
  }

  Future<String?> getCachedAvatar() async {
    return await AppSecureStorage.safeRead(_storage, key: AppConstants.keyAvatarUrl);
  }

  Future<Map<String, dynamic>?> getKycStatus({
    bool includeChipPhoto = false,
    bool forceRefresh = false,
  }) async {
    final useSharedCache = _useSharedCache;
    if (useSharedCache && !forceRefresh) {
      final cached = _kycCache;
      if (cached != null &&
          _isCacheFresh(_kycCacheAt, _kycCacheTokenSig) &&
          (!includeChipPhoto || _kycCacheIncludeChip)) {
        return Map<String, dynamic>.from(cached);
      }
      final inFlight = _getKycStatusInFlight;
      if (inFlight != null &&
          (!includeChipPhoto || _getKycStatusInFlightIncludeChip)) {
        final res = await inFlight;
        return res != null ? Map<String, dynamic>.from(res) : null;
      }
    }

    final future = _fetchKycStatus(includeChipPhoto: includeChipPhoto);
    if (!useSharedCache) {
      return await future;
    }

    _getKycStatusInFlight = future;
    _getKycStatusInFlightIncludeChip = includeChipPhoto;
    try {
      final result = await future;
      if (identical(_getKycStatusInFlight, future)) {
        _kycCache = result != null ? Map<String, dynamic>.from(result) : null;
        _kycCacheAt = DateTime.now();
        _kycCacheTokenSig = _currentTokenSig();
        _kycCacheIncludeChip = includeChipPhoto;
      }
      return result != null ? Map<String, dynamic>.from(result) : null;
    } finally {
      if (identical(_getKycStatusInFlight, future)) {
        _getKycStatusInFlight = null;
        _getKycStatusInFlightIncludeChip = false;
      }
    }
  }

  Future<Map<String, dynamic>?> _fetchKycStatus({
    required bool includeChipPhoto,
  }) async {
    final response = await _dio.get(
      ApiConstants.kycStatus,
      queryParameters:
          includeChipPhoto ? null : const {'includeChipPhoto': false},
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    if (json['data'] is Map) {
      return Map<String, dynamic>.from(json['data'] as Map);
    }
    return null;
  }

  Future<Map<String, dynamic>> submitKyc(Map<String, dynamic> payload) async {
    final response = await _dio.post(ApiConstants.kycSubmit, data: payload);
    final res = _map(response.data);
    if (_useSharedCache) {
      _kycCache = null;
      _kycCacheAt = null;
      _getKycStatusInFlight = null;
    }
    return res;
  }

  /// Đồng bộ dữ liệu chip CCCD (NFC/OCR + ảnh DG2/mặt trước/mặt sau nếu có)
  /// lên ekyc-service (`POST /api/v1/kyc/nfc-sync`) và sang identity-service
  /// để Portal & các thiết bị khác thấy đầy đủ thông tin giấy tờ ngay sau Bước 2.
  Future<Map<String, dynamic>?> syncNfcChip({
    String? documentNumber,
    Map<String, dynamic>? nfcData,
    String? chipPhotoBase64,
    String? frontImageBase64,
    String? backImageBase64,
  }) async {
    final body = <String, dynamic>{
      if (documentNumber != null && documentNumber.trim().isNotEmpty)
        'documentNumber': documentNumber.trim(),
      if (nfcData != null && nfcData.isNotEmpty) 'nfcData': nfcData,
      if (chipPhotoBase64 != null && chipPhotoBase64.trim().isNotEmpty)
        'chipPhotoBase64': chipPhotoBase64.trim(),
      if (frontImageBase64 != null && frontImageBase64.trim().isNotEmpty)
        'frontImageBase64': frontImageBase64.trim(),
      if (backImageBase64 != null && backImageBase64.trim().isNotEmpty)
        'backImageBase64': backImageBase64.trim(),
    };
    if (body.isEmpty) return null;

    // Body có thể kèm ảnh DG2 + mặt trước/sau CCCD (base64) → upload qua 4G/ngrok cần >15s.
    final response = await _dio.post(
      ApiConstants.kycNfcSync,
      data: body,
      options: Options(
        sendTimeout: const Duration(seconds: 60),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );
    final json = Map<String, dynamic>.from(response.data as Map);
    if (json['success'] != true) throw apiException(json);
    if (_useSharedCache) {
      invalidateCache();
    }
    if (json['data'] is Map) {
      return Map<String, dynamic>.from(json['data'] as Map);
    }
    return null;
  }

  /// Đặt biệt danh tài khoản (Alias / Shop VietQR)
  Future<Map<String, dynamic>> updateAlias(String alias) async {
    final normalized = alias.trim().toUpperCase();
    final response = await _dio.put(
      ApiConstants.userAlias,
      queryParameters: {'alias': normalized},
    );
    final res = _map(response.data);
    if (_useSharedCache) {
      if (_meCache != null) {
        _meCache!['accountAlias'] = normalized;
        _meCacheAt = DateTime.now();
      }
      unawaited(AppSecureStorage.safeWrite(
        _storage,
        key: 'profile_alias',
        value: normalized,
      ));
    }
    return res;
  }

  Map<String, dynamic> _map(dynamic raw) {
    final json = Map<String, dynamic>.from(raw as Map);
    if (json['success'] != true || json['data'] is! Map) throw apiException(json);
    return Map<String, dynamic>.from(json['data'] as Map);
  }
}