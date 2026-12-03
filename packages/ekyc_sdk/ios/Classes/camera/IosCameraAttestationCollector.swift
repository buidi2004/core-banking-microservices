import AVFoundation
import CoreMedia
import Darwin
import Foundation
import MachO

internal struct IosFrameSensorSample {
    let timestampNs: Int64
    let exposureTimeNs: Int64?
    let iso: Int?
    let width: Int
    let height: Int
}

internal final class IosCameraAttestationCollector {
    private var cameraId: String = "unknown"
    private var lensFacing: String = "UNKNOWN"
    private var deviceType: String = "UNKNOWN"
    private var isVirtualOrExternal: Bool = false
    private var availableCameraCount: Int = 0
    private var hasExternalCamera: Bool = false
    private var recordedFrames: [IosFrameSensorSample] = []
    private let lock = NSLock()

    func resetSession() {
        lock.lock()
        recordedFrames.removeAll()
        lock.unlock()
    }

    func inspectDevice(_ device: AVCaptureDevice?, allFrontDevices: [AVCaptureDevice]) {
        lock.lock()
        defer { lock.unlock() }

        availableCameraCount = allFrontDevices.count
        if #available(iOS 17.0, *) {
            hasExternalCamera = allFrontDevices.contains {
                $0.deviceType == .external || $0.deviceType == .continuityCamera
            }
        } else {
            hasExternalCamera = false
        }

        guard let dev = device else {
            cameraId = "unknown"
            lensFacing = "UNKNOWN"
            deviceType = "UNKNOWN"
            isVirtualOrExternal = false
            return
        }

        cameraId = dev.uniqueID
        switch dev.position {
        case .front:
            lensFacing = "FRONT"
        case .back:
            lensFacing = "BACK"
        default:
            lensFacing = "UNKNOWN"
        }

        var virtualFlag = false
        if #available(iOS 17.0, *) {
            if dev.deviceType == .external || dev.deviceType == .continuityCamera {
                virtualFlag = true
            }
        }
        if dev.deviceType == .builtInTrueDepthCamera {
            deviceType = "BUILT_IN_TRUEDEPTH"
        } else if dev.deviceType == .builtInWideAngleCamera && dev.position == .front {
            deviceType = "BUILT_IN_FRONT"
        } else {
            deviceType = dev.deviceType.rawValue
        }
        isVirtualOrExternal = virtualFlag
    }

    func recordSample(sampleBuffer: CMSampleBuffer, device: AVCaptureDevice?, width: Int, height: Int) {
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let seconds = CMTimeGetSeconds(pts)
        let timestampNs: Int64
        if seconds.isFinite && seconds > 0 {
            timestampNs = Int64(seconds * 1_000_000_000.0)
        } else {
            timestampNs = Int64(DispatchTime.now().uptimeNanoseconds)
        }
        let expSeconds = device.map { CMTimeGetSeconds($0.exposureDuration) }
        let exposureNs: Int64? = (expSeconds != nil && expSeconds!.isFinite && expSeconds! > 0)
            ? Int64(expSeconds! * 1_000_000_000.0)
            : nil
        let rawIso = device.map { Int($0.iso.rounded()) }
        let isoVal: Int? = (rawIso != nil && rawIso! > 0) ? rawIso : nil

        lock.lock()
        let lastTs = recordedFrames.last?.timestampNs
        if lastTs == nil || timestampNs > lastTs! {
            recordedFrames.append(
                IosFrameSensorSample(
                    timestampNs: timestampNs,
                    exposureTimeNs: exposureNs,
                    iso: isoVal,
                    width: width,
                    height: height
                )
            )
        }
        lock.unlock()
    }

    func buildAttestationPayload(nowEpochMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) -> [String: Any] {
        lock.lock()
        let frames = recordedFrames
        let camId = cameraId
        let facing = lensFacing
        let devType = deviceType
        let virtualExt = isVirtualOrExternal
        let camCount = availableCameraCount
        let hasExt = hasExternalCamera
        lock.unlock()

        let hooks = detectHookIndicators()
        return [
            "schemaVersion": 1,
            "platform": "ios",
            "cameraId": camId,
            "lensFacing": facing,
            "deviceType": devType,
            "hardwareLevel": "AVFOUNDATION",
            "isVirtualOrExternal": virtualExt,
            "isEmulator": isSimulator(),
            "isDebuggerConnected": isDebuggerAttached(),
            "suspiciousHooksDetected": !hooks.isEmpty,
            "hookIndicators": hooks,
            "availableCameraCount": camCount,
            "hasExternalCamera": hasExt,
            "captureMode": "AVFOUNDATION_VISION",
            "capturedAtEpochMs": nowEpochMs,
            "frameCount": frames.count,
            "sensorTimestampsNs": frames.map { $0.timestampNs },
            "exposureTimesNs": frames.compactMap { $0.exposureTimeNs },
            "isoValues": frames.compactMap { $0.iso },
            "frameWidths": frames.map { $0.width },
            "frameHeights": frames.map { $0.height },
        ]
    }

    private func isSimulator() -> Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    private func isDebuggerAttached() -> Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.stride
        let sysctlResult = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        if sysctlResult != 0 { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    private func detectHookIndicators() -> [String] {
        var indicators: [String] = []
        let keywords = ["frida", "substrate", "cycript", "substitute", "ellekit"]
        let count = _dyld_image_count()
        for i in 0..<count {
            guard let cName = _dyld_get_image_name(i) else { continue }
            let name = String(cString: cName).lowercased()
            for kw in keywords where name.contains(kw) {
                let tag = "dyld:\(kw)"
                if !indicators.contains(tag) {
                    indicators.append(tag)
                }
            }
            if indicators.count >= 5 { break }
        }
        return indicators
    }
}
