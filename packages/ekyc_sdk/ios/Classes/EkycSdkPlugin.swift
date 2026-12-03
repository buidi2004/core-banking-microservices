import Flutter
import UIKit

/// Locked MethodChannel and EventChannel identifiers for the native eKYC SDK plugin on iOS.
public enum EkycSdkChannels {
    public static let nfcMethod = "com.senhong.ekyc/nfc"
    public static let nfcProgressEvent = "com.senhong.ekyc/nfc_progress"

    public static let cameraMethod = "com.senhong.ekyc/camera"
    public static let cameraEvent = "com.senhong.ekyc/camera_events"
}

/// Delegate contract for native CoreNFC + OpenSSL reading (owned by AI-1 in `Classes/nfc/`).
public protocol NfcModuleDelegate: AnyObject {
    func attach(messenger: FlutterBinaryMessenger)
    func detach()
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult)
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError?
    func onCancel(withArguments arguments: Any?) -> FlutterError?
}

/// Delegate contract for native AVFoundation + Vision/ML Kit camera (owned by AI-2 in `Classes/camera/`).
public protocol CameraModuleDelegate: AnyObject {
    func attach(messenger: FlutterBinaryMessenger, textureRegistry: FlutterTextureRegistry)
    func detach()
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult)
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError?
    func onCancel(withArguments arguments: Any?) -> FlutterError?
}

/// Entry point for the `ekyc_sdk` Flutter plugin on iOS.
///
/// Locked at Gate 0: routes NFC and Camera channels strictly through [NfcModuleDelegate]
/// and [CameraModuleDelegate].
@objc public final class EkycSdkPlugin: NSObject, FlutterPlugin {
    private let nfcDelegate: NfcModuleDelegate
    private let cameraDelegate: CameraModuleDelegate

    private var nfcMethodChannel: FlutterMethodChannel?
    private var nfcProgressChannel: FlutterEventChannel?
    private var cameraMethodChannel: FlutterMethodChannel?
    private var cameraEventChannel: FlutterEventChannel?

    private var nfcProgressHandler: NfcProgressStreamHandler?
    private var cameraEventHandler: CameraEventsStreamHandler?

    public override convenience init() {
        self.init(
            nfcDelegate: IosNfcModuleDelegate(),
            cameraDelegate: IosCameraModuleDelegate()
        )
    }

    public init(nfcDelegate: NfcModuleDelegate, cameraDelegate: CameraModuleDelegate) {
        self.nfcDelegate = nfcDelegate
        self.cameraDelegate = cameraDelegate
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = EkycSdkPlugin()
        let messenger = registrar.messenger()
        let textures = registrar.textures()

        instance.nfcDelegate.attach(messenger: messenger)
        instance.cameraDelegate.attach(messenger: messenger, textureRegistry: textures)

        let nfcMethod = FlutterMethodChannel(
            name: EkycSdkChannels.nfcMethod,
            binaryMessenger: messenger
        )
        nfcMethod.setMethodCallHandler { [weak instance] call, result in
            instance?.nfcDelegate.handle(call, result: result)
        }
        instance.nfcMethodChannel = nfcMethod

        let nfcProgress = FlutterEventChannel(
            name: EkycSdkChannels.nfcProgressEvent,
            binaryMessenger: messenger
        )
        let nfcHandler = NfcProgressStreamHandler(delegate: instance.nfcDelegate)
        nfcProgress.setStreamHandler(nfcHandler)
        instance.nfcProgressHandler = nfcHandler
        instance.nfcProgressChannel = nfcProgress

        let cameraMethod = FlutterMethodChannel(
            name: EkycSdkChannels.cameraMethod,
            binaryMessenger: messenger
        )
        cameraMethod.setMethodCallHandler { [weak instance] call, result in
            instance?.cameraDelegate.handle(call, result: result)
        }
        instance.cameraMethodChannel = cameraMethod

        let cameraEvents = FlutterEventChannel(
            name: EkycSdkChannels.cameraEvent,
            binaryMessenger: messenger
        )
        let cameraHandler = CameraEventsStreamHandler(delegate: instance.cameraDelegate)
        cameraEvents.setStreamHandler(cameraHandler)
        instance.cameraEventHandler = cameraHandler
        instance.cameraEventChannel = cameraEvents

        registrar.publish(instance)
    }

    public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
        nfcMethodChannel?.setMethodCallHandler(nil)
        nfcProgressChannel?.setStreamHandler(nil)
        cameraMethodChannel?.setMethodCallHandler(nil)
        cameraEventChannel?.setStreamHandler(nil)

        nfcMethodChannel = nil
        nfcProgressChannel = nil
        cameraMethodChannel = nil
        cameraEventChannel = nil
        nfcProgressHandler = nil
        cameraEventHandler = nil

        nfcDelegate.detach()
        cameraDelegate.detach()
    }
}

private final class NfcProgressStreamHandler: NSObject, FlutterStreamHandler {
    private weak var delegate: NfcModuleDelegate?

    init(delegate: NfcModuleDelegate) {
        self.delegate = delegate
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        delegate?.onListen(withArguments: arguments, eventSink: events)
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        delegate?.onCancel(withArguments: arguments)
    }
}

private final class CameraEventsStreamHandler: NSObject, FlutterStreamHandler {
    private weak var delegate: CameraModuleDelegate?

    init(delegate: CameraModuleDelegate) {
        self.delegate = delegate
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        delegate?.onListen(withArguments: arguments, eventSink: events)
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        delegate?.onCancel(withArguments: arguments)
    }
}
