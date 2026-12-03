package com.senhong.ekyc_sdk.camera

import com.senhong.ekyc_sdk.CameraModuleDelegate
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Gate 0 no-op stub for [CameraModuleDelegate].
 * AI-2 owns `com.senhong.ekyc_sdk.camera` and replaces this stub with CameraX + ML Kit + Camera2 telemetry.
 */
class AndroidCameraModuleDelegate : CameraModuleDelegate {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        result.notImplemented()
    }
}
