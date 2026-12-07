class AppConstants {
  AppConstants._();

  static const String appName = 'Sen Hồng Bank';
  static const String appVersion = '1.0.0';

  // Storage keys
  static const String keyAccessToken = 'access_token';
  static const String keyRefreshToken = 'refresh_token';
  static const String keyUserId = 'user_id';
  static const String keyPhoneNumber = 'phone_number';
  static const String keyFullName = 'full_name';
  static const String keyWalletId = 'wallet_id';
  static const String keyAvatarUrl = 'avatar_url';
  static const String keyHeroBanner = 'home_hero_banner';
  static const String keyCustomHeroBanner = 'home_hero_banner_custom';
  static const String keyLoginBackground = 'login_screen_background';
  static const String keyCustomLoginBackground =
      'login_screen_background_custom';
  static const String keyAppThemePreset = 'app_theme_preset';
  static const String keyThemeButtonFinish = 'app_theme_button_finish';
  static const String keySyncHeroWithTheme = 'app_theme_sync_hero';
  static const String keyUseMeshBackground = 'app_theme_use_mesh_bg';
  static const String keyAppDarkMode = 'app_theme_dark_mode';
  static const String keyPinToken = 'pin_token';
  static const String keyBiometricEnabled = 'biometric_enabled';
  static const String keyHideBalance = 'hide_balance';
  static const String keyGlassQuality = 'glass_quality_settled';
  static const String keyCitizenId = 'citizen_id';
  static const String keyDateOfBirth = 'date_of_birth';
  static const String keyGender = 'gender';
  static const String keyExpiryDate = 'expiry_date';
  static const String keyAddress = 'address';
  static const String keyPlaceOfOrigin = 'place_of_origin';
  static const String keyPlaceOfResidence = 'place_of_residence';
  static const String keyPersonalIdentification = 'personal_identification';
  static const String keyIssuingAuthority = 'issuing_authority';
  static const String keyOldIdNumber = 'old_id_number';
  static const String keyNationality = 'nationality';
  static const String keyEthnicity = 'ethnicity';
  static const String keyReligion = 'religion';
  static const String keyFatherName = 'father_name';
  static const String keyMotherName = 'mother_name';
  static const String keySpouseName = 'spouse_name';
  static const String keyMrzRawLines = 'mrz_raw_lines';
  static const String keyChipReadAt = 'chip_read_at';
  static const String keyChipAuthMethod = 'chip_auth_method';
  static const String keyDataGroupsRead = 'data_groups_read';
  static const String keyIssueDate = 'issue_date';
  static const String keyKycVerified = 'kyc_verified';
  static const String keyChipPhotoBase64 = 'chip_photo_base64';

  // Limits
  static const int pinLength = 6;
  static const int otpLength = 6;
  static const int otpCountdownSeconds = 60;
}
