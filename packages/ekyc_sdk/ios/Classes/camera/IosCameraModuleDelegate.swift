import AVFoundation
import CoreImage
import CoreMedia
import CoreVideo
import Flutter
import Foundation
import ImageIO
import UIKit
import Vision

/// Native iOS AVFoundation + FlutterTexture + Vision + telemetry implementation of [CameraModuleDelegate].
public final class IosCameraModuleDelegate: NSObject, CameraModuleDelegate, FlutterTexture, AVCaptureVideoDataOutputSampleBufferDelegate {
    private var textureRegistry: FlutterTextureRegistry?
    private var textureId: Int64 = -1
    private var eventSink: FlutterEventSink?

    private let sessionQueue = DispatchQueue(label: "com.senhong.ekyc.camera.session", qos: .userInitiated)
    private let pixelBufferLock = NSLock()
    private var latestPixelBuffer: CVPixelBuffer?

    private var captureSession: AVCaptureSession?
    private var activeDevice: AVCaptureDevice?
    private let videoOutput = AVCaptureVideoDataOutput()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private var livenessAnalyzer = IosCameraLivenessAnalyzer(challenges: IosChallengeType.defaultList())
    private let attestationCollector = IosCameraAttestationCollector()

    private var targetBestMaxWidth: Int = 1080
    private var targetAuxMaxWidth: Int = 480
    private var streamActive: Bool = false
    private var capturingBest: Bool = false
    private var lastProcessedMs: Int64 = 0

    private var auxFramesJpeg: [Data] = []
    private var pendingBundle: [String: Any]?
    private var pendingCaptureResult: FlutterResult?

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
        eventSink = events
        return nil
    }

    public func onCancel(withArguments arguments: Any?) -> FlutterError? {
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
        case "startLivenessStream":
            handleStartLivenessStream(call, result: result)
        case "stopStream":
            sessionQueue.async { [weak self] in
                self?.streamActive = false
            }
            result(true)
        case "captureVerificationBundle":
            handleCaptureVerificationBundle(result: result)
        case "setTorch":
            handleSetTorch(call, result: result)
        case "dispose":
            releaseCameraResources()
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
        let lensDirection = (args["lensDirection"] as? String)?.lowercased() ?? "front"
        let position: AVCaptureDevice.Position = (lensDirection == "back") ? .back : .front
        targetBestMaxWidth = min(max((args["targetMaxWidth"] as? Int) ?? 1080, 480), 1920)
        targetAuxMaxWidth = min(max((args["auxMaxWidth"] as? Int) ?? 480, 240), 720)
        let challenges = parseChallenges(args["challenges"] as? [Any])

        releaseCameraResources()

        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: [.builtInTrueDepthCamera, .builtInWideAngleCamera],
                mediaType: .video,
                position: position
            )
            let devices = discovery.devices
            guard let selectedDevice = devices.first else {
                DispatchQueue.main.async {
                    result(FlutterError(code: "no_camera", message: "Không tìm thấy camera tích hợp phù hợp", details: nil))
                }
                return
            }

            let session = AVCaptureSession()
            session.beginConfiguration()
            if session.canSetSessionPreset(.hd1280x720) {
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

            self.videoOutput.alwaysDiscardsLateVideoFrames = true
            self.videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            ]
            self.videoOutput.setSampleBufferDelegate(self, queue: self.sessionQueue)
            if session.canAddOutput(self.videoOutput) {
                session.addOutput(self.videoOutput)
            }
            if let connection = self.videoOutput.connection(with: .video), connection.isVideoOrientationSupported {
                connection.videoOrientation = .portrait
            }
            session.commitConfiguration()

            self.captureSession = session
            self.activeDevice = selectedDevice
            self.livenessAnalyzer = IosCameraLivenessAnalyzer(challenges: challenges)
            self.attestationCollector.resetSession()
            self.attestationCollector.inspectDevice(selectedDevice, allFrontDevices: devices)
            self.auxFramesJpeg.removeAll()
            self.pendingBundle = nil
            self.capturingBest = false
            self.streamActive = false

            let registeredId = registry.register(self)
            self.textureId = registeredId
            session.startRunning()

            let dims = CMVideoFormatDescriptionGetDimensions(selectedDevice.activeFormat.formatDescription)
            let previewW = min(Int(dims.width), Int(dims.height))
            let previewH = max(Int(dims.width), Int(dims.height))
            let lensStr = (selectedDevice.position == .front) ? "FRONT" : "BACK"

            DispatchQueue.main.async {
                result([
                    "textureId": registeredId,
                    "previewWidth": previewW > 0 ? previewW : 720,
                    "previewHeight": previewH > 0 ? previewH : 1280,
                    "sensorOrientation": 0,
                    "cameraId": selectedDevice.uniqueID,
                    "lensFacing": lensStr,
                    "hardwareLevel": "AVFOUNDATION",
                ])
            }
        }
    }

    private func handleStartLivenessStream(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any] ?? [:]
        let challenges = (args["challenges"] as? [Any]).map(parseChallenges)
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            self.livenessAnalyzer.reset(challenges: challenges)
            self.auxFramesJpeg.removeAll()
            self.pendingBundle = nil
            self.capturingBest = false
            self.attestationCollector.resetSession()
            self.streamActive = true
            DispatchQueue.main.async {
                result(true)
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

    private func handleCaptureVerificationBundle(result: @escaping FlutterResult) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if let ready = self.pendingBundle {
                DispatchQueue.main.async { result(ready) }
                return
            }
            self.pendingCaptureResult = result
            self.capturingBest = true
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
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.textureId >= 0 else { return }
                self.textureRegistry?.textureFrameAvailable(self.textureId)
            }
        }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)

        if capturingBest && pendingBundle == nil {
            if let bestJpeg = encodeJpeg(from: pixelBuffer, maxWidth: targetBestMaxWidth, quality: 0.92) {
                attestationCollector.recordSample(sampleBuffer: sampleBuffer, device: activeDevice, width: bestJpeg.width, height: bestJpeg.height)
                finalizeBundle(bestJpeg: bestJpeg.data)
            } else {
                capturingBest = false
                livenessAnalyzer.revertCaptureFailure(nowMs: currentEpochMs())
                streamActive = true
            }
            return
        }

        guard streamActive, !capturingBest else { return }
        let nowMs = currentEpochMs()
        if nowMs - lastProcessedMs < 90 { return }
        lastProcessedMs = nowMs

        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return
        }

        let observations = request.results ?? []
        let evaluation = livenessAnalyzer.evaluate(
            observations: observations,
            previewWidth: width,
            previewHeight: height,
            nowMs: nowMs
        )

        if evaluation.stepJustPassed && auxFramesJpeg.count < 3 {
            if let aux = encodeJpeg(from: pixelBuffer, maxWidth: targetAuxMaxWidth, quality: 0.86) {
                auxFramesJpeg.append(aux.data)
                attestationCollector.recordSample(sampleBuffer: sampleBuffer, device: activeDevice, width: aux.width, height: aux.height)
            }
        }

        if evaluation.shouldCaptureBestFrame {
            streamActive = false
            capturingBest = true
            if auxFramesJpeg.isEmpty, let aux = encodeJpeg(from: pixelBuffer, maxWidth: targetAuxMaxWidth, quality: 0.86) {
                auxFramesJpeg.append(aux.data)
                attestationCollector.recordSample(sampleBuffer: sampleBuffer, device: activeDevice, width: aux.width, height: aux.height)
            }
            emitEvaluationEvent(evaluation)
            if let bestJpeg = encodeJpeg(from: pixelBuffer, maxWidth: targetBestMaxWidth, quality: 0.92) {
                attestationCollector.recordSample(sampleBuffer: sampleBuffer, device: activeDevice, width: bestJpeg.width, height: bestJpeg.height)
                finalizeBundle(bestJpeg: bestJpeg.data)
            } else {
                capturingBest = false
                livenessAnalyzer.revertCaptureFailure(nowMs: nowMs)
                streamActive = true
            }
            return
        }

        emitEvaluationEvent(evaluation)
    }

    private func finalizeBundle(bestJpeg: Data) {
        let bestPath = FileManager.default.temporaryDirectory
            .appendingPathComponent("ekyc_best_\(currentEpochMs()).jpg")
        try? bestJpeg.write(to: bestPath)

        livenessAnalyzer.markCaptureCompleted()
        let completed = livenessAnalyzer.completedWireNames()
        let attestation = attestationCollector.buildAttestationPayload(nowEpochMs: currentEpochMs())
        let auxTyped = auxFramesJpeg.map { FlutterStandardTypedData(bytes: $0) }

        let bundle: [String: Any] = [
            "bestFrameJpegBytes": FlutterStandardTypedData(bytes: bestJpeg),
            "bestFramePath": bestPath.path,
            "auxFramesJpegBytes": auxTyped,
            "completedChallenges": completed,
            "cameraAttestation": attestation,
        ]
        pendingBundle = bundle
        capturingBest = false

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if let callback = self.pendingCaptureResult {
                self.pendingCaptureResult = nil
                callback(bundle)
            }
            self.eventSink?([
                "faceDetected": true,
                "inOval": true,
                "hintCode": "COMPLETED",
                "hintMessage": "Đã thu nhận ảnh sinh trắc học",
                "stepNumber": self.livenessAnalyzer.challenges.count,
                "totalSteps": self.livenessAnalyzer.challenges.count,
                "progress": 1.0,
                "currentChallenge": NSNull(),
                "completedChallenges": completed,
                "stepJustPassed": false,
                "isCompleted": true,
            ])
        }
    }

    private func emitEvaluationEvent(_ ev: IosFrameEvaluation) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?([
                "faceDetected": ev.faceDetected,
                "inOval": ev.inOval,
                "hintCode": ev.hintCode,
                "hintMessage": ev.hintMessage,
                "stepNumber": ev.stepNumber,
                "totalSteps": ev.totalSteps,
                "progress": ev.progress,
                "currentChallenge": ev.currentChallenge ?? NSNull(),
                "completedChallenges": ev.completedChallenges,
                "pitch": ev.pitch ?? NSNull(),
                "roll": ev.roll ?? NSNull(),
                "yaw": ev.yaw ?? NSNull(),
                "stepJustPassed": ev.stepJustPassed,
                "isCompleted": ev.isCompleted,
            ])
        }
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

    private func parseChallenges(_ raw: [Any]?) -> [IosChallengeType] {
        guard let raw = raw, !raw.isEmpty else { return IosChallengeType.defaultList() }
        let parsed = raw.compactMap { IosChallengeType(rawValue: String(describing: $0).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) }
        return parsed.isEmpty ? [.blink] : parsed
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
            self.streamActive = false
            self.capturingBest = false
            self.captureSession?.stopRunning()
            self.captureSession = nil
            self.activeDevice = nil
            self.pendingBundle = nil
            self.pendingCaptureResult = nil
            self.pixelBufferLock.lock()
            self.latestPixelBuffer = nil
            self.pixelBufferLock.unlock()
        }
    }
}
