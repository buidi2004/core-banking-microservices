import Flutter
import Foundation

/// Gate 0 no-op stub for [NfcModuleDelegate].
/// AI-1 owns `ios/Classes/nfc/**` and replaces this stub with CoreNFC + OpenSSL logic.
public final class IosNfcModuleDelegate: NfcModuleDelegate {
    public init() {}

    public func attach(messenger: FlutterBinaryMessenger) {}

    public func detach() {}

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        result(FlutterMethodNotImplemented)
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        nil
    }
}
