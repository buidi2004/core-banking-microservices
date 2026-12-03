package com.senhong.ekyc_sdk

import android.app.Activity
import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Delegate contract for native Android NFC + JMRTD reading (owned by AI-1 in package `nfc`).
 */
interface NfcModuleDelegate {
    fun onAttachedToEngine(applicationContext: Context, binaryMessenger: BinaryMessenger) {}

    fun onDetachedFromEngine() {}

    fun onAttachedToActivity(activity: Activity) {}

    fun onDetachedFromActivity() {}

    fun onMethodCall(call: MethodCall, result: MethodChannel.Result)

    fun onProgressListen(arguments: Any?, events: EventChannel.EventSink?) {}

    fun onProgressCancel(arguments: Any?) {}
}
