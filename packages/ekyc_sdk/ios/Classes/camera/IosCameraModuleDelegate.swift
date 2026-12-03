import Flutter
import Foundation

/// Gate 0 no-op stub for [CameraModuleDelegate].
/// AI-2 owns `ios/Classes/camera/**` and replaces this stub with AVFoundation + FlutterTexture + telemetry.
public final class IosCameraModuleDelegate: CameraModuleDelegate {
    public init() {}

    public func attach(messenger: FlutterBinaryMessenger, textureRegistry: FlutterTextureRegistry) {}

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
