package com.senhong.ekyc_sdk.nfc

import com.senhong.ekyc_sdk.NfcModuleDelegate
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Gate 0 no-op stub for [NfcModuleDelegate].
 * AI-1 owns `com.senhong.ekyc_sdk.nfc` and replaces this stub with native NfcAdapter + JMRTD logic.
 */
class AndroidNfcModuleDelegate : NfcModuleDelegate {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        result.notImplemented()
    }
}
