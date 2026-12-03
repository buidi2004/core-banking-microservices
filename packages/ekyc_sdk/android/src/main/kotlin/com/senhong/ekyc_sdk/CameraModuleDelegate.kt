package com.senhong.ekyc_sdk

import android.app.Activity
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry

/**
 * Delegate contract for native Android CameraX + ML Kit + Camera2 attestation (owned by AI-2 in package `camera`).
 */
interface CameraModuleDelegate {
    fun onAttachedToEngine(
        applicationContext: Context,
        binaryMessenger: BinaryMessenger,
        textureRegistry: TextureRegistry,
    ) {}

    fun onDetachedFromEngine() {}

    fun onAttachedToActivity(activity: Activity) {}

    fun onDetachedFromActivity() {}

    fun onMethodCall(call: MethodCall, result: MethodChannel.Result)

    fun onEventsListen(arguments: Any?, events: EventChannel.EventSink?) {}

    fun onEventsCancel(arguments: Any?) {}
}
