import AVFoundation
import CoreImage
import CoreMedia
import CoreVideo
import Flutter
import Foundation
import ImageIO
import Vision

/// Native iOS AVFoundation + FlutterTexture + Vision OCR/QR implementation of [CardScannerModuleDelegate].
public final class IosCardScannerDelegate: NSObject, CardScannerModuleDelegate, FlutterTexture, AVCaptureVideoDataOutputSampleBufferDelegate {
    private static let scanIntervalMs: Int64 = 160
    private static let defaultMaxWidth: Int = 1080

    private var textureRegistry: FlutterTextureRegistry?
    private var textureId: Int64 = -1
    private var eventSink: FlutterEventSink?

    private let sessionQueue = DispatchQueue(label: "com.senhong.ekyc.cardscanner.session", qos: .userInitiated)
    private let analysisQueue = DispatchQueue(label: "com.senhong.ekyc.cardscanner.analysis", qos: .userInitiated)
    private let pixelBufferLock = NSLock()
    private var latestPixelBuffer: CVPixelBuffer?

    private var captureSession: AVCaptureSession?
    private var activeDevice: AVCaptureDevice?
    private var videoOutput: AVCaptureVideoDataOutput?
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private var currentSessionId: String?
    private var activeEventSessionId: String?
    private var currentSide: String = "front"
    private var targetBestMaxWidth: Int = defaultMaxWidth
    private var lastScannedAtMs: Int64 = 0
    private var isProcessingFrame: Bool = false
    private var latestQuality = IosCardQualityMetrics(sharpnessScore: 0.0, glareRatio: 0.0)
    private var sessionGeneration: UInt64 = 0

    public override init() {
        super.init()
    }

    public func attach(messenger: FlutterBinaryMessenger, textureRegistry: FlutterTextureRegistry) {
        self.textureRegistry = textureRegistry
    }

    public func detach() {
        releaseCameraResources()
        textureRegistry = nil
    }

    public func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        activeEventSessionId = arguments as? String
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
        let cancelId = arguments as? String
        if cancelId != nil && activeEventSessionId != nil && cancelId != activeEventSessionId {
            return nil
        }
        activeEventSessionId = nil
        eventSink = nil
        return nil
    }

    public func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        pixelBufferLock.lock()
        defer { pixelBufferLock.unlock() }
        guard let buffer = latestPixelBuffer else { return nil }
        return Unmanaged.passRetained(buffer)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "initialize":
            handleInitialize(call, result: result)
        case "setTargetSide":
            let args = call.arguments as? [String: Any] ?? [:]
            let reqId = args["sessionId"] as? String
            if reqId == nil || currentSessionId == nil || reqId == currentSessionId {
                let side = (args["side"] as? String)?.lowercased() ?? "front"
                currentSide = (side == "back") ? "back" : "front"
            }
            result(true)
        case "captureSnapshot":
            handleCaptureSnapshot(call, result: result)
        case "setFocusPoint":
            handleSetFocusPoint(call, result: result)
        case "setTorch":
            handleSetTorch(call, result: result)
        case "scanCardImageBytes":
            handleScanCardImageBytes(call, result: result)
        case "dispose":
            let args = call.arguments as? [String: Any]
            let reqId = args?["sessionId"] as? String
            if reqId == nil || currentSessionId == nil || reqId == currentSessionId {
                releaseCameraResources()
            }
            result(true)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleInitialize(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let authStatus = AVCaptureDevice.authorizationStatus(for: .video)
        if authStatus == .denied || authStatus == .restricted {
            result(FlutterError(code: "camera_permission_denied", message: "Quyền truy cập Camera bị từ chối", details: nil))
            return
        }
        if authStatus == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if !granted {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "camera_permission_denied", message: "Quyền truy cập Camera bị từ chối", details: nil))
                    }
                    return
                }
                self?.configureSession(call, result: result)
            }
            return
        }
        configureSession(call, result: result)
    }

    private func configureSession(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let registry = textureRegistry else {
            DispatchQueue.main.async {
                result(FlutterError(code: "no_texture_registry", message: "TextureRegistry không khả dụng", details: nil))
            }
            return
        }

        let args = call.arguments as? [String: Any] ?? [:]
        let initialSide = ((args["side"] as? String) ?? (args["initialSide"] as? String))?.lowercased() ?? "front"
        let reqSessionId = args["sessionId"] as? String
        let maxWidthArg = (args["targetMaxWidth"] as? Int) ?? Self.defaultMaxWidth

        releaseCameraResources()

        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.sessionGeneration &+= 1
            self.currentSessionId = reqSessionId
            self.currentSide = (initialSide == "back") ? "back" : "front"
            self.targetBestMaxWidth = min(max(maxWidthArg, 720), 1920)
            self.isProcessingFrame = false
            self.lastScannedAtMs = 0

            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: [.builtInWideAngleCamera, .builtInDualCamera, .builtInDualWideCamera, .builtInTripleCamera],
                mediaType: .video,
                position: .back
            )
            guard let selectedDevice = discovery.devices.first else {
                DispatchQueue.main.async {
                    result(FlutterError(code: "no_camera", message: "Không tìm thấy camera sau phù hợp", details: nil))
                }
                return
            }

            let session = AVCaptureSession()
            session.beginConfiguration()
            if session.canSetSessionPreset(.hd1920x1080) {
                session.sessionPreset = .hd1920x1080
            } else if session.canSetSessionPreset(.hd1280x720) {
                session.sessionPreset = .hd1280x720
            }

            do {
                let input = try AVCaptureDeviceInput(device: selectedDevice)
                if session.canAddInput(input) {
                    session.addInput(input)
                }
            } catch {
                session.commitConfiguration()
                DispatchQueue.main.async {
                    result(FlutterError(code: "camera_init_failed", message: error.localizedDescription, details: nil))
                }
                return
            }

            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            ]
            output.setSampleBufferDelegate(self, queue: self.sessionQueue)
            if session.canAddOutput(output) {
                session.addOutput(output)
            }
            if let connection = output.connection(with: .video), connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
            session.commitConfiguration()

            do {
                try selectedDevice.lockForConfiguration()
                if selectedDevice.isFocusModeSupported(.continuousAutoFocus) {
                    selectedDevice.focusMode = .continuousAutoFocus
                }
                if selectedDevice.isAutoFocusRangeRestrictionSupported {
                    selectedDevice.autoFocusRangeRestriction = .near
                }
                if selectedDevice.isExposureModeSupported(.continuousAutoExposure) {
                    selectedDevice.exposureMode = .continuousAutoExposure
                }
                selectedDevice.unlockForConfiguration()
            } catch {
                // Non-fatal: continue with default focus/exposure settings
            }

            self.videoOutput = output
            self.captureSession = session
            self.activeDevice = selectedDevice

            let registeredId = registry.register(self)
            self.textureId = registeredId
            session.startRunning()

            let dims = CMVideoFormatDescriptionGetDimensions(selectedDevice.activeFormat.formatDescription)
            let previewW = min(Int(dims.width), Int(dims.height))
            let previewH = max(Int(dims.width), Int(dims.height))

            DispatchQueue.main.async {
                result([
                    "textureId": registeredId,
                    "previewWidth": previewW > 0 ? previewW : 720,
                    "previewHeight": previewH > 0 ? previewH : 1280,
                    "sensorOrientation": 0,
                ])
            }
        }
    }

    public func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        pixelBufferLock.lock()
        latestPixelBuffer = pixelBuffer
        pixelBufferLock.unlock()

        if textureId >= 0 {
            textureRegistry?.textureFrameAvailable(textureId)
        }

        let nowMs = currentEpochMs()
        if nowMs - lastScannedAtMs < Self.scanIntervalMs || isProcessingFrame {
            return
        }
        isProcessingFrame = true
        lastScannedAtMs = nowMs

        let scanSide = currentSide
        let generation = sessionGeneration
        analysisQueue.async { [weak self] in
            guard let self = self else { return }
            defer {
                self.sessionQueue.async {
                    self.isProcessingFrame = false
                }
            }

            guard generation == self.sessionGeneration else { return }

            let quality = IosCardQualityAnalyzer.analyzePixelBuffer(pixelBuffer)
            self.latestQuality = quality

            let (lines, qrRaw) = self.performVisionCardScan(
                handler: VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:]),
                side: scanSide
            )

            guard generation == self.sessionGeneration else { return }
            let hasText = !lines.isEmpty || (qrRaw != nil && !qrRaw!.isEmpty)
            self.emitCardScanEvent(
                side: scanSide,
                orderedLines: lines,
                qrRawValue: qrRaw,
                quality: quality,
                hasTextInRoi: hasText
            )
        }
    }

    private func handleCaptureSnapshot(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let maxWidth = min(max((args["maxWidth"] as? Int) ?? targetBestMaxWidth, 720), 1920)
        let qualityVal = CGFloat(min(max((args["quality"] as? Int) ?? 90, 75), 96)) / 100.0

        analysisQueue.async { [weak self] in
            guard let self = self else { return }
            self.pixelBufferLock.lock()
            let buffer = self.latestPixelBuffer
            self.pixelBufferLock.unlock()

            guard let pixelBuffer = buffer,
                  let encoded = self.encodeJpeg(from: pixelBuffer, maxWidth: maxWidth, quality: qualityVal) else {
                DispatchQueue.main.async {
                    result(FlutterError(code: "camera_not_ready", message: "Chưa có khung hình CCCD để chụp", details: nil))
                }
                return
            }

            let sharpness = self.latestQuality.sharpnessScore
            DispatchQueue.main.async {
                result([
                    "jpegBytes": FlutterStandardTypedData(bytes: encoded.data),
                    "width": encoded.width,
                    "height": encoded.height,
                    "sharpnessScore": sharpness,
                ])
            }
        }
    }

    private func handleSetFocusPoint(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let xNorm = min(max((args["xNorm"] as? Double) ?? 0.5, 0.0), 1.0)
        let yNorm = min(max((args["yNorm"] as? Double) ?? 0.5, 0.0), 1.0)

        sessionQueue.async { [weak self] in
            guard let device = self?.activeDevice else {
                DispatchQueue.main.async { result(false) }
                return
            }
            // Portrait back camera mapping: device X tracks portrait Y, device Y tracks inverted portrait X.
            let focusPoint = CGPoint(x: yNorm, y: 1.0 - xNorm)
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = focusPoint
                    if device.isFocusModeSupported(.autoFocus) {
                        device.focusMode = .autoFocus
                    } else if device.isFocusModeSupported(.continuousAutoFocus) {
                        device.focusMode = .continuousAutoFocus
                    }
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = focusPoint
                    if device.isExposureModeSupported(.continuousAutoExposure) {
                        device.exposureMode = .continuousAutoExposure
                    }
                }
                device.unlockForConfiguration()
                DispatchQueue.main.async { result(true) }
            } catch {
                DispatchQueue.main.async { result(false) }
            }
        }
    }

    private func handleSetTorch(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let enabled = (args["enabled"] as? Bool) ?? false

        sessionQueue.async { [weak self] in
            guard let device = self?.activeDevice, device.hasTorch else {
                DispatchQueue.main.async { result(false) }
                return
            }
            do {
                try device.lockForConfiguration()
                device.torchMode = enabled ? .on : .off
                device.unlockForConfiguration()
                DispatchQueue.main.async { result(true) }
            } catch {
                DispatchQueue.main.async { result(false) }
            }
        }
    }

    private func handleScanCardImageBytes(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        guard let typed = args["bytes"] as? FlutterStandardTypedData, !typed.data.isEmpty else {
            result(nil)
            return
        }
        let side = (args["side"] as? String)?.lowercased() ?? "front"

        analysisQueue.async { [weak self] in
            guard let self = self,
                  let ciImage = CIImage(data: typed.data, options: [.applyOrientationProperty: true]) else {
                DispatchQueue.main.async { result(nil) }
                return
            }

            let handler = VNImageRequestHandler(ciImage: ciImage, orientation: .up, options: [:])
            let (lines, qrRaw) = self.performVisionCardScan(handler: handler, side: side)
            DispatchQueue.main.async {
                result([
                    "orderedLines": lines,
                    "qrRawValue": qrRaw as Any,
                ])
            }
        }
    }

    private func performVisionCardScan(
        handler: VNImageRequestHandler,
        side: String
    ) -> (orderedLines: [String], qrRawValue: String?) {
        var ocrCandidates: [IosOcrTextLine] = []
        var detectedQr: String?

        autoreleasepool {
            let textRequest = VNRecognizeTextRequest()
            textRequest.recognitionLevel = .accurate
            textRequest.usesLanguageCorrection = (side == "front")
            textRequest.recognitionLanguages = ["vi-VN", "en-US"]
            textRequest.minimumTextHeight = 0.015

            var requests: [VNRequest] = [textRequest]
            var qrRequest: VNDetectBarcodesRequest?
            if side == "front" {
                let barcode = VNDetectBarcodesRequest()
                barcode.symbologies = [.qr]
                qrRequest = barcode
                requests.append(barcode)
            }

            try? handler.perform(requests)

            if let observations = textRequest.results {
                ocrCandidates = observations.compactMap { obs in
                    guard let topCandidate = obs.topCandidates(1).first else { return nil }
                    let box = obs.boundingBox
                    return IosOcrTextLine(
                        text: topCandidate.string,
                        top: 1.0 - (box.origin.y + box.size.height),
                        left: box.origin.x
                    )
                }
            }

            if let qrObservations = qrRequest?.results {
                detectedQr = qrObservations
                    .compactMap { $0.payloadStringValue?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty }
            }
        }

        let sorted = IosCardQualityAnalyzer.sortOcrLines(ocrCandidates)
        return (sorted, detectedQr)
    }

    private func encodeJpeg(from pixelBuffer: CVPixelBuffer, maxWidth: Int, quality: CGFloat) -> (data: Data, width: Int, height: Int)? {
        let baseImage = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = baseImage.extent
        let srcW = Int(extent.width)
        let srcH = Int(extent.height)
        guard srcW > 0, srcH > 0 else { return nil }

        let targetImage: CIImage
        let outW: Int
        let outH: Int
        if maxWidth > 0 && srcW > maxWidth {
            let scale = CGFloat(maxWidth) / CGFloat(srcW)
            targetImage = baseImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            outW = maxWidth
            outH = max(1, Int((CGFloat(srcH) * scale).rounded()))
        } else {
            targetImage = baseImage
            outW = srcW
            outH = srcH
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let jpegData = ciContext.jpegRepresentation(
            of: targetImage,
            colorSpace: colorSpace,
            options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: quality]
        ) else {
            return nil
        }
        return (jpegData, outW, outH)
    }

    private func emitCardScanEvent(
        side: String,
        orderedLines: [String],
        qrRawValue: String?,
        quality: IosCardQualityMetrics,
        hasTextInRoi: Bool
    ) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let sink = self.eventSink else { return }
            sink([
                "side": side,
                "orderedLines": orderedLines,
                "fullText": orderedLines.joined(separator: "\n"),
                "qrRawValue": qrRawValue as Any,
                "sharpnessScore": quality.sharpnessScore,
                "glareRatio": quality.glareRatio,
                "hasTextInRoi": hasTextInRoi,
            ])
        }
    }

    private func currentEpochMs() -> Int64 {
        Int64(Date().timeIntervalSince1970 * 1000.0)
    }

    private func releaseCameraResources() {
        let oldTextureId = textureId
        textureId = -1
        if oldTextureId >= 0 {
            DispatchQueue.main.async { [weak self] in
                self?.textureRegistry?.unregisterTexture(oldTextureId)
            }
        }
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.sessionGeneration &+= 1
            self.currentSessionId = nil
            self.isProcessingFrame = false
            self.captureSession?.stopRunning()
            if let session = self.captureSession, let output = self.videoOutput {
                session.beginConfiguration()
                session.removeOutput(output)
                session.commitConfiguration()
            }
            self.videoOutput?.setSampleBufferDelegate(nil, queue: nil)
            self.videoOutput = nil
            self.captureSession = nil
            self.activeDevice = nil
            self.pixelBufferLock.lock()
            self.latestPixelBuffer = nil
            self.pixelBufferLock.unlock()
        }
    }
}
