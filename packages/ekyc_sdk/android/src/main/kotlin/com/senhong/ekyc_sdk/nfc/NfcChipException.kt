package com.senhong.ekyc_sdk.nfc

/**
 * Typed NFC / ICAO 9303 exception mapped to Dart [ChipReadErrorCode] wire codes.
 */
class NfcChipException(
    val errorCode: String,
    override val message: String,
    val detail: String? = null,
    cause: Throwable? = null,
) : Exception(message, cause) {
    companion object {
        const val CODE_NFC_UNAVAILABLE = "NFC_UNAVAILABLE"
        const val CODE_NOT_ISODEP = "NOT_ISODEP"
        const val CODE_AUTH_FAILED_BAC = "AUTH_FAILED_BAC"
        const val CODE_AUTH_FAILED_CAN = "AUTH_FAILED_CAN"
        const val CODE_PACE_REQUIRED = "PACE_REQUIRED"
        const val CODE_INTEGRITY_FAILURE = "INTEGRITY_FAILURE"
        const val CODE_UNSUPPORTED_CARD = "UNSUPPORTED_CARD"
        const val CODE_CANCELLED = "CANCELLED"
        const val CODE_TIMEOUT = "TIMEOUT"
        const val CODE_TAG_LOST = "TAG_LOST"
        const val CODE_READ_FAILED = "READ_FAILED"
    }
}
