package com.senhong.bank.nativeapp

import android.content.Context
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.SenThemePresets

/**
 * Lưu trữ cấu hình giao diện, ảnh nền đăng nhập và hồ sơ nhớ tài khoản cục bộ
 * để giữ nguyên trạng thái qua mọi lần đóng/mở ứng dụng như bản Flutter.
 */
class AppPreferences(context: Context) {
    private val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    var selectedPresetId: String
        get() = prefs.getString(KEY_PRESET_ID, SenThemePresets.DEFAULT_PRESET_ID)
            ?: SenThemePresets.DEFAULT_PRESET_ID
        set(value) { prefs.edit().putString(KEY_PRESET_ID, value).apply() }

    var isDarkMode: Boolean
        get() = prefs.getBoolean(KEY_DARK_MODE, false)
        set(value) { prefs.edit().putBoolean(KEY_DARK_MODE, value).apply() }

    var buttonFinishId: String
        get() = prefs.getString(KEY_BUTTON_FINISH, AppButtonFinish.SOLID.id) ?: AppButtonFinish.SOLID.id
        set(value) { prefs.edit().putString(KEY_BUTTON_FINISH, value).apply() }

    var loginBackgroundId: String
        get() = prefs.getString(KEY_LOGIN_BG, "tropical_beach") ?: "tropical_beach"
        set(value) { prefs.edit().putString(KEY_LOGIN_BG, value).apply() }

    var customLoginBackgroundPath: String?
        get() = prefs.getString(KEY_CUSTOM_LOGIN_BG, null)?.takeIf { it.isNotBlank() }
        set(value) {
            prefs.edit().apply {
                if (value.isNullOrBlank()) remove(KEY_CUSTOM_LOGIN_BG) else putString(KEY_CUSTOM_LOGIN_BG, value)
            }.apply()
        }

    var heroBannerId: String
        get() = prefs.getString(KEY_HERO_BANNER_ID, "tropical_beach") ?: "tropical_beach"
        set(value) { prefs.edit().putString(KEY_HERO_BANNER_ID, value).apply() }

    var customHeroBannerPath: String?
        get() = prefs.getString(KEY_CUSTOM_HERO_BANNER, null)?.takeIf { it.isNotBlank() }
        set(value) {
            prefs.edit().apply {
                if (value.isNullOrBlank()) remove(KEY_CUSTOM_HERO_BANNER) else putString(KEY_CUSTOM_HERO_BANNER, value)
            }.apply()
        }

    var syncHeroWithTheme: Boolean
        get() = prefs.getBoolean(KEY_SYNC_HERO_THEME, true)
        set(value) { prefs.edit().putBoolean(KEY_SYNC_HERO_THEME, value).apply() }

    var hideBalance: Boolean
        get() = prefs.getBoolean(KEY_HIDE_BALANCE, false)
        set(value) { prefs.edit().putBoolean(KEY_HIDE_BALANCE, value).apply() }

    var lastLoginPhone: String?
        get() = prefs.getString(KEY_LAST_PHONE, null)?.takeIf { it.isNotBlank() }
        set(value) { prefs.edit().putString(KEY_LAST_PHONE, value).apply() }

    var lastLoginName: String?
        get() = prefs.getString(KEY_LAST_NAME, null)?.takeIf { it.isNotBlank() }
        set(value) { prefs.edit().putString(KEY_LAST_NAME, value).apply() }

    var vatEnabled: Boolean
        get() = prefs.getBoolean(KEY_VAT_ENABLED, false)
        set(value) { prefs.edit().putBoolean(KEY_VAT_ENABLED, value).apply() }

    var pdfPasswordEnabled: Boolean
        get() = prefs.getBoolean(KEY_PDF_PASS_ENABLED, true)
        set(value) { prefs.edit().putBoolean(KEY_PDF_PASS_ENABLED, value).apply() }

    var vatTaxCode: String
        get() = prefs.getString(KEY_VAT_TAX, "") ?: ""
        set(value) { prefs.edit().putString(KEY_VAT_TAX, value).apply() }

    var vatCompanyName: String
        get() = prefs.getString(KEY_VAT_COMPANY, "") ?: ""
        set(value) { prefs.edit().putString(KEY_VAT_COMPANY, value).apply() }

    var vatCompanyAddress: String
        get() = prefs.getString(KEY_VAT_ADDRESS, "") ?: ""
        set(value) { prefs.edit().putString(KEY_VAT_ADDRESS, value).apply() }

    var emailStatementEnabled: Boolean
        get() = prefs.getBoolean(KEY_EMAIL_STATEMENT, true)
        set(value) { prefs.edit().putBoolean(KEY_EMAIL_STATEMENT, value).apply() }

    var emailSecurityAlertEnabled: Boolean
        get() = prefs.getBoolean(KEY_EMAIL_SECURITY, true)
        set(value) { prefs.edit().putBoolean(KEY_EMAIL_SECURITY, value).apply() }

    var emailPromoEnabled: Boolean
        get() = prefs.getBoolean(KEY_EMAIL_PROMO, false)
        set(value) { prefs.edit().putBoolean(KEY_EMAIL_PROMO, value).apply() }

    var biometricLoginEnabled: Boolean
        get() = prefs.getBoolean(KEY_SEC_BIOMETRIC, true)
        set(value) { prefs.edit().putBoolean(KEY_SEC_BIOMETRIC, value).apply() }

    var faceMatchQd2345Enabled: Boolean
        get() = prefs.getBoolean(KEY_SEC_FACE_MATCH, true)
        set(value) { prefs.edit().putBoolean(KEY_SEC_FACE_MATCH, value).apply() }

    var faceMatchThresholdIndex: Int
        get() = prefs.getInt(KEY_SEC_FACE_THRESHOLD, 1)
        set(value) { prefs.edit().putInt(KEY_SEC_FACE_THRESHOLD, value).apply() }

    var twoFaEnabled: Boolean
        get() = prefs.getBoolean(KEY_SEC_2FA, true)
        set(value) { prefs.edit().putBoolean(KEY_SEC_2FA, value).apply() }

    var geoFencingEnabled: Boolean
        get() = prefs.getBoolean(KEY_SEC_GEO, false)
        set(value) { prefs.edit().putBoolean(KEY_SEC_GEO, value).apply() }

    var profileAvatarLocalDataUri: String
        get() = prefs.getString(KEY_PROFILE_AVATAR_DATA_URI, "") ?: ""
        set(value) { prefs.edit().putString(KEY_PROFILE_AVATAR_DATA_URI, value).apply() }

    var notifTransactionEnabled: Boolean
        get() = prefs.getBoolean(KEY_NOTIF_TX_ENABLED, true)
        set(value) { prefs.edit().putBoolean(KEY_NOTIF_TX_ENABLED, value).apply() }

    var notifPromoEnabled: Boolean
        get() = prefs.getBoolean(KEY_NOTIF_PROMO_ENABLED, true)
        set(value) { prefs.edit().putBoolean(KEY_NOTIF_PROMO_ENABLED, value).apply() }

    var notifTingTingSoundEnabled: Boolean
        get() = prefs.getBoolean(KEY_NOTIF_TING_TING, true)
        set(value) { prefs.edit().putBoolean(KEY_NOTIF_TING_TING, value).apply() }

    var notifSmsEnabled: Boolean
        get() = prefs.getBoolean(KEY_NOTIF_SMS_ENABLED, false)
        set(value) { prefs.edit().putBoolean(KEY_NOTIF_SMS_ENABLED, value).apply() }

    fun saveRememberedAccount(phone: String, fullName: String) {
        prefs.edit()
            .putString(KEY_LAST_PHONE, phone)
            .putString(KEY_LAST_NAME, fullName)
            .apply()
    }

    fun clearRememberedAccount() {
        prefs.edit()
            .remove(KEY_LAST_PHONE)
            .remove(KEY_LAST_NAME)
            .apply()
    }

    companion object {
        private const val PREFS_NAME = "senhong_native_ui_prefs_v1"
        private const val KEY_PRESET_ID = "preset_id"
        private const val KEY_DARK_MODE = "dark_mode"
        private const val KEY_BUTTON_FINISH = "button_finish"
        private const val KEY_LOGIN_BG = "login_bg_id"
        private const val KEY_CUSTOM_LOGIN_BG = "custom_login_bg_path"
        private const val KEY_HERO_BANNER_ID = "hero_banner_id"
        private const val KEY_CUSTOM_HERO_BANNER = "custom_hero_banner_path"
        private const val KEY_SYNC_HERO_THEME = "sync_hero_with_theme"
        private const val KEY_HIDE_BALANCE = "hide_balance"
        private const val KEY_LAST_PHONE = "last_login_phone"
        private const val KEY_LAST_NAME = "last_login_name"
        private const val KEY_VAT_ENABLED = "profile_vat_enabled"
        private const val KEY_PDF_PASS_ENABLED = "profile_pdf_pass_enabled"
        private const val KEY_VAT_TAX = "profile_vat_tax"
        private const val KEY_VAT_COMPANY = "profile_vat_company"
        private const val KEY_VAT_ADDRESS = "profile_vat_address"
        private const val KEY_EMAIL_STATEMENT = "email_statement_enabled"
        private const val KEY_EMAIL_SECURITY = "email_security_enabled"
        private const val KEY_EMAIL_PROMO = "email_promo_enabled"
        private const val KEY_SEC_BIOMETRIC = "sec_biometric_login"
        private const val KEY_SEC_FACE_MATCH = "sec_face_match_2345"
        private const val KEY_SEC_FACE_THRESHOLD = "sec_face_threshold_idx"
        private const val KEY_SEC_2FA = "sec_2fa_enabled"
        private const val KEY_SEC_GEO = "sec_geo_fencing"
        private const val KEY_PROFILE_AVATAR_DATA_URI = "profile_avatar_data_uri"
        private const val KEY_NOTIF_TX_ENABLED = "notif_tx_enabled"
        private const val KEY_NOTIF_PROMO_ENABLED = "notif_promo_enabled"
        private const val KEY_NOTIF_TING_TING = "notif_ting_ting_enabled"
        private const val KEY_NOTIF_SMS_ENABLED = "notif_sms_enabled"
    }
}
