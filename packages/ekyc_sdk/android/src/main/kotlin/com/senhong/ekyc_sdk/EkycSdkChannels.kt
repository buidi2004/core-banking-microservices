package com.senhong.ekyc_sdk

/**
 * Locked MethodChannel and EventChannel identifiers for the native eKYC SDK plugin.
 *
 * Locked at Gate 0 so AI-1 (NFC) and AI-2 (Camera) work independently without modifying
 * channel registration in [EkycSdkPlugin].
 */
object EkycSdkChannels {
    const val NFC_METHOD_CHANNEL = "com.senhong.ekyc/nfc"
    const val NFC_PROGRESS_EVENT_CHANNEL = "com.senhong.ekyc/nfc_progress"

    const val CAMERA_METHOD_CHANNEL = "com.senhong.ekyc/camera"
    const val CAMERA_EVENT_CHANNEL = "com.senhong.ekyc/camera_events"

    const val CARD_SCANNER_METHOD_CHANNEL = "com.senhong.ekyc/card_scanner"
    const val CARD_SCANNER_EVENT_CHANNEL = "com.senhong.ekyc/card_scanner_events"
}
