import Flutter
import Foundation

/// Native iOS [NfcModuleDelegate] routing `com.senhong.ekyc/nfc` and
/// `com.senhong.ekyc/nfc_progress` to [CoreNfcPassportReader].
///
/// Requires macOS Gate (Xcode + iOS SDK + OpenSSL-Universal) for final native compilation.
public final class IosNfcModuleDelegate: NfcModuleDelegate {
    private var progressSink: FlutterEventSink?
    private let reader = CoreNfcPassportReader()

    public init() {}

    public func attach(messenger: FlutterBinaryMessenger) {}

    public func detach() {
        reader.cancel()
        progressSink = nil
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        progressSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        progressSink = nil
        return nil
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "isNfcAvailable":
            result(CoreNfcPassportReader.isNfcAvailable)

        case "cancelRead":
            reader.cancel()
            result(true)

        case "readChip":
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "READ_FAILED", message: "Thiếu tham số đọc chip NFC.", details: nil))
                return
            }
            let params = CoreNfcPassportReader.ReadParams(
                authMode: args["authMode"] as? String ?? "BAC",
                documentNumber: args["documentNumber"] as? String,
                dateOfBirth: args["dateOfBirth"] as? String,
                dateOfExpiry: args["dateOfExpiry"] as? String,
                can: args["can"] as? String,
                fallbackCan: args["fallbackCan"] as? String,
                fallbackExpiryDates: (args["fallbackExpiryDates"] as? [Any])?.compactMap { $0 as? String } ?? [],
                includeSod: args["includeSod"] as? Bool ?? true,
                timeoutMs: (args["timeoutMs"] as? NSNumber)?.intValue ?? 25_000
            )
            reader.start(
                params: params,
                onProgress: { [weak self] progress, message, stage in
                    self?.progressSink?([
                        "progress": progress,
                        "message": message,
                        "stage": stage,
                    ])
                },
                completion: { outcome in
                    switch outcome {
                    case let .success(payload):
                        result(payload)
                    case let .failure(err):
                        result(FlutterError(code: err.code, message: err.message, details: err.detail))
                    }
                }
            )

        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
