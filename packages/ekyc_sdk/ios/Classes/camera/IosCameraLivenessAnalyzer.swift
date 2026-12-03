import Foundation
import Vision

internal enum IosChallengeType: String {
    case blink = "blink"
    case turnLeft = "turn_left"
    case turnRight = "turn_right"
    case smile = "smile"

    var instruction: String {
        switch self {
        case .blink: return "Vui lòng nháy mắt tự nhiên"
        case .turnLeft: return "Nghiêng đầu nhẹ sang trái"
        case .turnRight: return "Nghiêng đầu nhẹ sang phải"
        case .smile: return "Vui lòng mỉm cười nhẹ"
        }
    }

    static func defaultList() -> [IosChallengeType] {
        let turn: IosChallengeType = Bool.random() ? .turnLeft : .turnRight
        return [.blink, turn, .smile]
    }
}

internal struct IosFrameEvaluation {
    let faceDetected: Bool
    let inOval: Bool
    let hintCode: String
    let hintMessage: String
    let stepNumber: Int
    let totalSteps: Int
    let progress: Double
    let currentChallenge: String?
    let completedChallenges: [String]
    let pitch: Double?
    let roll: Double?
    let yaw: Double?
    let stepJustPassed: Bool
    let shouldCaptureBestFrame: Bool
    let isCompleted: Bool
}

internal final class IosCameraLivenessAnalyzer {
    private(set) var challenges: [IosChallengeType]
    private var currentStepIndex = 0
    private var livenessStepsDone = false
    private var finalized = false
    private var neutralWaitStartedAtMs: Int64?

    init(challenges: [IosChallengeType]) {
        self.challenges = challenges.isEmpty ? IosChallengeType.defaultList() : challenges
    }

    func reset(challenges: [IosChallengeType]? = nil) {
        if let newChallenges = challenges, !newChallenges.isEmpty {
            self.challenges = newChallenges
        }
        currentStepIndex = 0
        livenessStepsDone = false
        finalized = false
        neutralWaitStartedAtMs = nil
    }

    func markCaptureCompleted() {
        finalized = true
    }

    func revertCaptureFailure(nowMs: Int64) {
        finalized = false
        livenessStepsDone = true
        neutralWaitStartedAtMs = nowMs
    }

    func completedWireNames() -> [String] {
        let count = livenessStepsDone ? challenges.count : currentStepIndex
        return challenges.prefix(count).map { $0.rawValue }
    }

    func evaluate(observations: [VNFaceObservation], previewWidth: Int, previewHeight: Int, nowMs: Int64) -> IosFrameEvaluation {
        guard let face = selectPrimaryFace(observations) else {
            return makeState(
                faceDetected: false,
                inOval: false,
                hintCode: "NO_FACE",
                hintMessage: "Không tìm thấy khuôn mặt, vui lòng nhìn thẳng vào camera",
                pitch: nil,
                roll: nil,
                yaw: nil,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        let imgSize = CGSize(width: max(1, previewWidth), height: max(1, previewHeight))
        if hasCompetingFace(observations, primary: face) {
            return makeState(
                faceDetected: true,
                inOval: false,
                hintCode: "MULTIPLE_FACES",
                hintMessage: "Phát hiện nhiều khuôn mặt — chỉ giữ 1 người trong khung hình",
                pitch: nil,
                roll: nil,
                yaw: nil,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        // Vision boundingBox is normalized [0,1] in bottom-left coordinates.
        let box = face.boundingBox
        let faceWidthRatio = Double(box.width)
        let centerX = Double(box.midX)
        let centerY = 1.0 - Double(box.midY)
        let inOval = abs(centerX - 0.5) < 0.22 && abs(centerY - 0.45) < 0.22 && faceWidthRatio > 0.28 && faceWidthRatio < 0.85

        let radToDeg = 180.0 / Double.pi
        let pitchDeg = (face.pitch?.doubleValue ?? 0.0) * radToDeg
        let yawDeg = (face.yaw?.doubleValue ?? 0.0) * radToDeg
        let rollDeg = (face.roll?.doubleValue ?? 0.0) * radToDeg

        if !inOval {
            return makeState(
                faceDetected: true,
                inOval: false,
                hintCode: "NOT_IN_OVAL",
                hintMessage: "Vui lòng đưa mặt vào giữa khung bầu dục",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        if abs(pitchDeg) > 16.0 {
            let msg = pitchDeg > 0 ? "Vui lòng hạ cằm xuống, nhìn thẳng vào camera" : "Vui lòng nâng cằm lên, nhìn thẳng vào camera"
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: pitchDeg > 0 ? "PITCH_HIGH" : "PITCH_LOW",
                hintMessage: msg,
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        if abs(rollDeg) > 16.0 {
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: "ROLL_TILTED",
                hintMessage: "Vui lòng giữ thẳng đầu, không nghiêng sang vai",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        let landmarks = face.landmarks
        let hasRequiredLandmarks = landmarks?.leftEye != nil && landmarks?.rightEye != nil && landmarks?.nose != nil
        if !hasRequiredLandmarks {
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: "OCCLUDED",
                hintMessage: "Vui lòng không đeo kính râm, tháo khẩu trang và vén tóc che mắt",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        if faceWidthRatio < 0.30 {
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: "TOO_FAR",
                hintMessage: "Vui lòng đưa điện thoại lại gần hơn",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }
        if faceWidthRatio > 0.75 {
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: "TOO_CLOSE",
                hintMessage: "Vui lòng đưa điện thoại ra xa một chút",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        let eyeAspectRatio = averageEyeAspectRatio(landmarks, imageSize: imgSize)
        let smileWidthRatio = mouthSmileWidthRatio(landmarks, imageSize: imgSize)
        let noseOffsetRatio = geometricNoseOffsetRatio(landmarks, imageSize: imgSize)

        if livenessStepsDone && !finalized {
            let eyesOpen = eyeAspectRatio >= 0.16
            let notSmilingWide = smileWidthRatio <= 0.68
            let isFrontalNeutral = abs(yawDeg) <= 10.0 && abs(pitchDeg) <= 12.0 && abs(rollDeg) <= 10.0 && eyesOpen && notSmilingWide
            let waitStart = neutralWaitStartedAtMs ?? nowMs
            neutralWaitStartedAtMs = waitStart
            let timedOut = (nowMs - waitStart) >= 1500
            if isFrontalNeutral || timedOut {
                return makeState(
                    faceDetected: true,
                    inOval: true,
                    hintCode: "CAPTURING",
                    hintMessage: "Giữ yên khuôn mặt để chụp ảnh chân dung...",
                    pitch: pitchDeg,
                    roll: rollDeg,
                    yaw: yawDeg,
                    stepJustPassed: false,
                    shouldCaptureBestFrame: true
                )
            }
            return makeState(
                faceDetected: true,
                inOval: true,
                hintCode: "HOLD_NEUTRAL",
                hintMessage: "Tuyệt vời! Nhìn thẳng tự nhiên để chụp ảnh...",
                pitch: pitchDeg,
                roll: rollDeg,
                yaw: yawDeg,
                stepJustPassed: false,
                shouldCaptureBestFrame: false
            )
        }

        var stepPassed = false
        if !livenessStepsDone && currentStepIndex < challenges.count {
            let current = challenges[currentStepIndex]
            let satisfied: Bool
            switch current {
            case .blink:
                satisfied = eyeAspectRatio > 0.0 && eyeAspectRatio < 0.14
            case .turnLeft:
                // Trên frame chưa mirror, quay đầu sang trái người dùng khiến mũi dịch sang phải (+X) của ảnh.
                let yawMagnitudeOk = abs(yawDeg) > 18.0
                satisfied = (yawMagnitudeOk && (noseOffsetRatio.map { $0 > 0.06 } ?? (yawDeg > 18.0)))
                    || ((noseOffsetRatio ?? 0.0) > 0.14)
            case .turnRight:
                let yawMagnitudeOk = abs(yawDeg) > 18.0
                satisfied = (yawMagnitudeOk && (noseOffsetRatio.map { $0 < -0.06 } ?? (yawDeg < -18.0)))
                    || ((noseOffsetRatio ?? 0.0) < -0.14)
            case .smile:
                satisfied = smileWidthRatio >= 0.54
            }
            if satisfied {
                stepPassed = true
                currentStepIndex += 1
                if currentStepIndex >= challenges.count {
                    livenessStepsDone = true
                    neutralWaitStartedAtMs = nowMs
                }
            }
        }

        let nextMessage = livenessStepsDone ? "Tuyệt vời! Nhìn thẳng tự nhiên để chụp ảnh..." : challenges[currentStepIndex].instruction
        return makeState(
            faceDetected: true,
            inOval: true,
            hintCode: livenessStepsDone ? "HOLD_NEUTRAL" : "CHALLENGE",
            hintMessage: nextMessage,
            pitch: pitchDeg,
            roll: rollDeg,
            yaw: yawDeg,
            stepJustPassed: stepPassed,
            shouldCaptureBestFrame: false
        )
    }

    private func makeState(
        faceDetected: Bool,
        inOval: Bool,
        hintCode: String,
        hintMessage: String,
        pitch: Double?,
        roll: Double?,
        yaw: Double?,
        stepJustPassed: Bool,
        shouldCaptureBestFrame: Bool
    ) -> IosFrameEvaluation {
        let total = challenges.count
        let stepNum = currentStepIndex >= total ? total : currentStepIndex + 1
        let current = (livenessStepsDone || currentStepIndex >= total) ? nil : challenges[currentStepIndex].rawValue
        return IosFrameEvaluation(
            faceDetected: faceDetected,
            inOval: inOval,
            hintCode: hintCode,
            hintMessage: hintMessage,
            stepNumber: stepNum,
            totalSteps: total,
            progress: total > 0 ? Double(currentStepIndex) / Double(total) : 1.0,
            currentChallenge: current,
            completedChallenges: completedWireNames(),
            pitch: pitch,
            roll: roll,
            yaw: yaw,
            stepJustPassed: stepJustPassed,
            shouldCaptureBestFrame: shouldCaptureBestFrame,
            isCompleted: finalized
        )
    }

    private func selectPrimaryFace(_ observations: [VNFaceObservation]) -> VNFaceObservation? {
        guard !observations.isEmpty else { return nil }
        if observations.count == 1 { return observations[0] }
        return observations.max { a, b in
            rankScore(a) < rankScore(b)
        }
    }

    private func rankScore(_ obs: VNFaceObservation) -> Double {
        let box = obs.boundingBox
        let area = Double(box.width * box.height)
        let dx = Double(box.midX) - 0.5
        let dy = (1.0 - Double(box.midY)) - 0.42
        let dist = min(1.0, hypot(dx, dy) / 0.5)
        return area * (1.0 - 0.5 * dist)
    }

    private func averageEyeAspectRatio(_ landmarks: VNFaceLandmarks2D?, imageSize: CGSize) -> Double {
        let left = eyeOpeningRatio(landmarks?.leftEye, imageSize: imageSize)
        let right = eyeOpeningRatio(landmarks?.rightEye, imageSize: imageSize)
        if let l = left, let r = right { return (l + r) / 2.0 }
        return left ?? right ?? 0.25
    }

    private func eyeOpeningRatio(_ region: VNFaceLandmarkRegion2D?, imageSize: CGSize) -> Double? {
        guard let region = region else { return nil }
        let pts = region.pointsInImage(imageSize: imageSize)
        guard pts.count >= 4 else { return nil }
        let xs = pts.map { Double($0.x) }
        let ys = pts.map { Double($0.y) }
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else {
            return nil
        }
        let width = max(maxX - minX, 1e-4)
        return (maxY - minY) / width
    }

    private func mouthSmileWidthRatio(_ landmarks: VNFaceLandmarks2D?, imageSize: CGSize) -> Double {
        guard let outer = landmarks?.outerLips,
              let leftEye = landmarks?.leftEye,
              let rightEye = landmarks?.rightEye else { return 0.45 }
        let lipPts = outer.pointsInImage(imageSize: imageSize)
        let lPts = leftEye.pointsInImage(imageSize: imageSize)
        let rPts = rightEye.pointsInImage(imageSize: imageSize)
        guard !lipPts.isEmpty, !lPts.isEmpty, !rPts.isEmpty,
              let minLipX = lipPts.map({ Double($0.x) }).min(),
              let maxLipX = lipPts.map({ Double($0.x) }).max() else {
            return 0.45
        }
        let lx = lPts.map { Double($0.x) }.reduce(0, +) / Double(lPts.count)
        let ly = lPts.map { Double($0.y) }.reduce(0, +) / Double(lPts.count)
        let rx = rPts.map { Double($0.x) }.reduce(0, +) / Double(rPts.count)
        let ry = rPts.map { Double($0.y) }.reduce(0, +) / Double(rPts.count)
        let interOcular = max(hypot(rx - lx, ry - ly), 1.0)
        return (maxLipX - minLipX) / interOcular
    }

    private func geometricNoseOffsetRatio(_ landmarks: VNFaceLandmarks2D?, imageSize: CGSize) -> Double? {
        guard let leftEye = landmarks?.leftEye,
              let rightEye = landmarks?.rightEye,
              let nose = landmarks?.nose else { return nil }
        let lPts = leftEye.pointsInImage(imageSize: imageSize)
        let rPts = rightEye.pointsInImage(imageSize: imageSize)
        let nPts = nose.pointsInImage(imageSize: imageSize)
        guard !lPts.isEmpty, !rPts.isEmpty, !nPts.isEmpty else { return nil }
        let lx = lPts.map { Double($0.x) }.reduce(0, +) / Double(lPts.count)
        let rx = rPts.map { Double($0.x) }.reduce(0, +) / Double(rPts.count)
        let interOcular = max(abs(rx - lx), 1.0)
        let eyeMidX = (lx + rx) / 2.0
        let noseMidX = nPts.map { Double($0.x) }.reduce(0, +) / Double(nPts.count)
        return (noseMidX - eyeMidX) / interOcular
    }

    private func hasCompetingFace(_ observations: [VNFaceObservation], primary: VNFaceObservation) -> Bool {
        guard observations.count >= 2 else { return false }
        let pArea = max(Double(primary.boundingBox.width * primary.boundingBox.height), 1e-6)
        return observations.contains { obs in
            guard obs !== primary else { return false }
            let area = Double(obs.boundingBox.width * obs.boundingBox.height)
            return area >= pArea * 0.25
        }
    }
}
