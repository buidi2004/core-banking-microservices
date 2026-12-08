import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/constants/app_constants.dart';
import '../../core/storage/app_secure_storage.dart';

abstract class AuthLocalDataSource {
  Future<void> saveTokens({required String accessToken, required String refreshToken});
  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();
  Future<void> clearTokens();
  Future<void> saveIdentity({required String userId, required String phoneNumber});
  Future<void> saveFullName(String fullName);
  Future<String?> getFullName();
  Future<void> saveWalletId(String walletId);
  Future<String?> getWalletId();
  Future<void> setHideBalance(bool hide);
  Future<bool> getHideBalance();
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final FlutterSecureStorage _secureStorage;
  final SharedPreferences _prefs;

  AuthLocalDataSourceImpl({
    FlutterSecureStorage? secureStorage,
    required SharedPreferences prefs,
  })  : _secureStorage = secureStorage ?? AppSecureStorage.instance,
        _prefs = prefs;

  @override
  Future<void> saveTokens({required String accessToken, required String refreshToken}) async {
    await AppSecureStorage.safeWriteBatch(_secureStorage, {
      AppConstants.keyAccessToken: accessToken,
      AppConstants.keyRefreshToken: refreshToken,
    });
  }

  @override
  Future<String?> getAccessToken() async {
    return await AppSecureStorage.safeRead(_secureStorage, key: AppConstants.keyAccessToken);
  }

  @override
  Future<String?> getRefreshToken() async {
    return await AppSecureStorage.safeRead(_secureStorage, key: AppConstants.keyRefreshToken);
  }


  @override
  Future<void> clearTokens() async {
    await AppSecureStorage.safeDeleteMany(
      _secureStorage,
      AppConstants.userScopedSessionKeys,
    );
  }

  @override
  Future<void> saveIdentity({required String userId, required String phoneNumber}) async {
    final prevOwner = await AppSecureStorage.safeRead(
      _secureStorage,
      key: AppConstants.keyChipOwnerUserId,
    );
    final prevUserId = await AppSecureStorage.safeRead(
      _secureStorage,
      key: AppConstants.keyUserId,
    );
    final effectivePrev = (prevOwner != null && prevOwner.isNotEmpty)
        ? prevOwner
        : prevUserId;
    if (effectivePrev != null &&
        effectivePrev.isNotEmpty &&
        effectivePrev != userId) {
      await AppSecureStorage.safeDeleteMany(
        _secureStorage,
        AppConstants.chipIdentityStorageKeys,
      );
    }
    await AppSecureStorage.safeWriteBatch(_secureStorage, {
      AppConstants.keyUserId: userId,
      AppConstants.keyPhoneNumber: phoneNumber,
    });
  }

  @override
  Future<void> saveFullName(String fullName) async {
    await AppSecureStorage.safeWrite(_secureStorage, key: AppConstants.keyFullName, value: fullName);
  }

  @override
  Future<String?> getFullName() async {
    return await AppSecureStorage.safeRead(_secureStorage, key: AppConstants.keyFullName);
  }

  @override
  Future<void> saveWalletId(String walletId) async {
    await AppSecureStorage.safeWrite(_secureStorage, key: AppConstants.keyWalletId, value: walletId);
  }

  @override
  Future<String?> getWalletId() async {
    return await AppSecureStorage.safeRead(_secureStorage, key: AppConstants.keyWalletId);
  }

  @override
  Future<void> setHideBalance(bool hide) async {
    await _prefs.setBool(AppConstants.keyHideBalance, hide);
  }

  @override
  Future<bool> getHideBalance() async {
    return _prefs.getBool(AppConstants.keyHideBalance) ?? false;
  }
}
