package com.senhong.bank.core.security

/**
 * Khóa lưu trữ phiên đăng nhập và định danh CCCD.
 * Đồng bộ 1-1 với AppConstants.userScopedSessionKeys và chipIdentityStorageKeys của Flutter
 * để đảm bảo không bao giờ rò rỉ dữ liệu CCCD/Chip giữa các tài khoản khi chuyển user.
 */
object SessionKeys {
    const val ACCESS_TOKEN = "access_token"
    const val REFRESH_TOKEN = "refresh_token"
    const val PIN_TOKEN = "pin_token"
    const val USER_ID = "user_id"
    const val WALLET_ID = "wallet_id"
    const val PHONE_NUMBER = "phone_number"
    const val FULL_NAME = "full_name"
    const val AVATAR_URL = "avatar_url"
    const val BIOMETRIC_ENABLED = "biometric_enabled"
    const val BIOMETRIC_SAVED_PASSWORD = "biometric_saved_password"
    const val HIDE_BALANCE = "hide_balance"
    const val KYC_VERIFIED = "kyc_verified"
    const val PUSH_TOKEN = "push_fcm_token"

    val chipIdentityKeys: Set<String> = setOf(
        "citizen_id",
        "date_of_birth",
        "gender",
        "expiry_date",
        "address",
        "place_of_origin",
        "place_of_residence",
        "personal_identification",
        "issuing_authority",
        "old_id_number",
        "nationality",
        "ethnicity",
        "religion",
        "father_name",
        "mother_name",
        "spouse_name",
        "mrz_raw_lines",
        "chip_read_at",
        "chip_auth_method",
        "data_groups_read",
        "issue_date",
        "kyc_verified",
        "chip_photo_base64",
        "chip_owner_user_id",
        "profile_kyc_status",
        "nfc_data_json",
        "nfc_pa_evidence_json",
        "ekyc_ocr_nfc_json",
        "ekyc_front_image_b64",
        "ekyc_back_image_b64",
        "ekyc_card_scanned",
        "ocr_doc_number",
        "ocr_dob_yymmdd",
        "ocr_expiry_yymmdd",
        "ocr_can",
        "ocr_dob_ddmmyyyy",
        "ocr_expiry_ddmmyyyy",
        "ocr_full_name",
        "ocr_gender",
        "ocr_place_of_origin",
        "ocr_place_of_residence",
        "ocr_issue_date",
        "ocr_issuing_authority",
        "ocr_personal_id",
        "ocr_mrz_raw_lines",
    )

    val userScopedSessionKeys: Set<String> = setOf(
        ACCESS_TOKEN,
        REFRESH_TOKEN,
        PIN_TOKEN,
        WALLET_ID,
        USER_ID,
        PHONE_NUMBER,
        FULL_NAME,
        AVATAR_URL,
        "profile_email",
        "profile_alias",
        "profile_dob",
        "profile_created_at",
    ) + chipIdentityKeys
}
