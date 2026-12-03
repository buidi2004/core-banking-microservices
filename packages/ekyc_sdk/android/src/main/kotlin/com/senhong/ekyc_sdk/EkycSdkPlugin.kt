package com.senhong.ekyc_sdk

import androidx.annotation.VisibleForTesting
import com.senhong.ekyc_sdk.camera.AndroidCameraModuleDelegate
import com.senhong.ekyc_sdk.card.AndroidCardScannerDelegate
import com.senhong.ekyc_sdk.nfc.AndroidNfcModuleDelegate
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry

/**
 * Entry point for the `ekyc_sdk` Flutter plugin on Android.
 *
 * Locked at Gate 0: routes NFC and Camera MethodChannel/EventChannel calls exclusively to
 * [NfcModuleDelegate] and [CameraModuleDelegate].
 */
class EkycSdkPlugin @VisibleForTesting internal constructor(
    private val nfcDelegate: NfcModuleDelegate,
    private val cameraDelegate: CameraModuleDelegate,
    private val cardScannerDelegate: CardScannerModuleDelegate = AndroidCardScannerDelegate(),
) : FlutterPlugin, ActivityAware {

    constructor() : this(
        nfcDelegate = AndroidNfcModuleDelegate(),
        cameraDelegate = AndroidCameraModuleDelegate(),
        cardScannerDelegate = AndroidCardScannerDelegate(),
    )

    private var nfcMethodChannel: MethodChannel? = null
    private var nfcProgressChannel: EventChannel? = null
    private var cameraMethodChannel: MethodChannel? = null
    private var cameraEventChannel: EventChannel? = null
    private var cardScannerMethodChannel: MethodChannel? = null
    private var cardScannerEventChannel: EventChannel? = null
    private var activityBinding: ActivityPluginBinding? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val messenger = binding.binaryMessenger
        val context = binding.applicationContext

        nfcDelegate.onAttachedToEngine(context, messenger)
        cameraDelegate.onAttachedToEngine(context, messenger, binding.textureRegistry)
        cardScannerDelegate.onAttachedToEngine(context, messenger, binding.textureRegistry)

        nfcMethodChannel = MethodChannel(messenger, EkycSdkChannels.NFC_METHOD_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                nfcDelegate.onMethodCall(call, result)
            }
        }
        nfcProgressChannel = EventChannel(messenger, EkycSdkChannels.NFC_PROGRESS_EVENT_CHANNEL).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    nfcDelegate.onProgressListen(arguments, events)
                }

                override fun onCancel(arguments: Any?) {
                    nfcDelegate.onProgressCancel(arguments)
                }
            })
        }

        cameraMethodChannel = MethodChannel(messenger, EkycSdkChannels.CAMERA_METHOD_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                cameraDelegate.onMethodCall(call, result)
            }
        }
        cameraEventChannel = EventChannel(messenger, EkycSdkChannels.CAMERA_EVENT_CHANNEL).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    cameraDelegate.onEventsListen(arguments, events)
                }

                override fun onCancel(arguments: Any?) {
                    cameraDelegate.onEventsCancel(arguments)
                }
            })
        }

        cardScannerMethodChannel = MethodChannel(messenger, EkycSdkChannels.CARD_SCANNER_METHOD_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                cardScannerDelegate.onMethodCall(call, result)
            }
        }
        cardScannerEventChannel = EventChannel(messenger, EkycSdkChannels.CARD_SCANNER_EVENT_CHANNEL).apply {
            setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    cardScannerDelegate.onEventsListen(arguments, events)
                }

                override fun onCancel(arguments: Any?) {
                    cardScannerDelegate.onEventsCancel(arguments)
                }
            })
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        nfcMethodChannel?.setMethodCallHandler(null)
        nfcProgressChannel?.setStreamHandler(null)
        cameraMethodChannel?.setMethodCallHandler(null)
        cameraEventChannel?.setStreamHandler(null)
        cardScannerMethodChannel?.setMethodCallHandler(null)
        cardScannerEventChannel?.setStreamHandler(null)

        nfcMethodChannel = null
        nfcProgressChannel = null
        cameraMethodChannel = null
        cameraEventChannel = null
        cardScannerMethodChannel = null
        cardScannerEventChannel = null

        nfcDelegate.onDetachedFromEngine()
        cameraDelegate.onDetachedFromEngine()
        cardScannerDelegate.onDetachedFromEngine()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        attachActivityBinding(binding)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        attachActivityBinding(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachActivityBinding()
    }

    override fun onDetachedFromActivity() {
        detachActivityBinding()
    }

    private fun attachActivityBinding(binding: ActivityPluginBinding) {
        detachActivityBinding()
        activityBinding = binding

        if (nfcDelegate is PluginRegistry.RequestPermissionsResultListener) {
            binding.addRequestPermissionsResultListener(nfcDelegate)
        }
        if (nfcDelegate is PluginRegistry.NewIntentListener) {
            binding.addOnNewIntentListener(nfcDelegate)
        }
        if (cameraDelegate is PluginRegistry.RequestPermissionsResultListener) {
            binding.addRequestPermissionsResultListener(cameraDelegate)
        }
        if (cardScannerDelegate is PluginRegistry.RequestPermissionsResultListener) {
            binding.addRequestPermissionsResultListener(cardScannerDelegate)
        }

        nfcDelegate.onAttachedToActivity(binding.activity)
        cameraDelegate.onAttachedToActivity(binding.activity)
        cardScannerDelegate.onAttachedToActivity(binding.activity)
    }

    private fun detachActivityBinding() {
        val current = activityBinding ?: return
        if (nfcDelegate is PluginRegistry.RequestPermissionsResultListener) {
            current.removeRequestPermissionsResultListener(nfcDelegate)
        }
        if (nfcDelegate is PluginRegistry.NewIntentListener) {
            current.removeOnNewIntentListener(nfcDelegate)
        }
        if (cameraDelegate is PluginRegistry.RequestPermissionsResultListener) {
            current.removeRequestPermissionsResultListener(cameraDelegate)
        }
        if (cardScannerDelegate is PluginRegistry.RequestPermissionsResultListener) {
            current.removeRequestPermissionsResultListener(cardScannerDelegate)
        }
        activityBinding = null

        nfcDelegate.onDetachedFromActivity()
        cameraDelegate.onDetachedFromActivity()
        cardScannerDelegate.onDetachedFromActivity()
    }
}
