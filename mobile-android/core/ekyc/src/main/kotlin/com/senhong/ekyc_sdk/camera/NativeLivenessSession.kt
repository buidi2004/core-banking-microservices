package com.senhong.ekyc_sdk.camera

import android.app.Activity
import android.content.Context
import android.view.Window
import android.view.WindowManager
import androidx.camera.core.ImageProxy
import com.google.mlkit.vision.face.Face
import com.google.mlkit.vision.face.FaceLandmark

data class LivenessCaptureBundle(
    val bestFrameJpeg: ByteArray,
    val auxFramesJpeg: List<ByteArray> = emptyList(),
    val burstFramesJpeg: List<ByteArray> = emptyList(),
    val completedChallenges: List<String> = emptyList(),
    val cameraAttestation: Map<String, Any> = emptyMap(),
)

/**
 * Snapshot công khai cho UI Jetpack Compose hiển thị tiến độ Active Liveness & gói ảnh xác thực.
 */
data class LivenessUiSnapshot(
    val faceDetected: Boolean = false,
    val inOval: Boolean = false,
    val hintCode: String = "SEARCHING",
    val hintMessage: String = "Đưa khuôn mặt vào giữa khung bầu dục",
    val stepNumber: Int = 1,
    val totalSteps: Int = 3,
    val progress: Float = 0f,
    val currentChallenge: String? = null,
    val completedChallenges: List<String> = emptyList(),
    val stepJustPassed: Boolean = false,
    val isCompleted: Boolean = false,
    val captureBundle: LivenessCaptureBundle? = null,
    val meanBrightness: Double? = null,
)

/**
 * Facade công khai bọc LivenessAnalyzer, FaceFrameQualityAnalyzer, BurstFrameSelector,
 * CameraAttestationCollector & ScreenBrightnessSession cho Android Native Compose.
 */
class NativeLivenessSession(
    initialChallenges: List<String> = emptyList(),
) {
    private var analyzer = buildAnalyzer(initialChallenges)
    private val brightnessSession = ScreenBrightnessSession()
    private val burstSelector = BurstFrameSelector()
    private val auxFrames = mutableListOf<ByteArray>()
    private var attestationCollector: CameraAttestationCollector? = null
    private var sessionId: String? = null

    @Volatile
    private var finalizedBundle: LivenessCaptureBundle? = null

    private fun buildAnalyzer(challengeNames: List<String>): LivenessAnalyzer {
        val mapped = challengeNames.mapNotNull { ChallengeType.fromWire(it) }
        val resolved = if (mapped.isNotEmpty()) mapped else ChallengeType.defaultChallenges()
        return LivenessAnalyzer(challengesInput = resolved)
    }

    @Synchronized
    fun configureSession(
        sessionId: String?,
        challenges: List<String>,
        context: Context? = null,
    ) {
        this.sessionId = sessionId
        analyzer = buildAnalyzer(challenges)
        burstSelector.clear()
        auxFrames.clear()
        finalizedBundle = null
        if (context != null) {
            attestationCollector = CameraAttestationCollector(context.applicationContext).apply {
                resetSession()
                inspectSelectedCamera(null)
            }
        } else {
            attestationCollector?.resetSession()
        }
    }

    fun boostBrightness(activity: Activity) {
        boostBrightness(activity.window)
    }

    fun boostBrightness(window: Window?) {
        val win = window ?: return
        win.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val lp = win.attributes
        val target = synchronized(brightnessSession) {
            brightnessSession.onStreamStarted(lp.screenBrightness)
        }
        if (lp.screenBrightness != target) {
            lp.screenBrightness = target
            win.attributes = lp
        }
    }

    fun setFillLightEnabled(window: Window?, enabled: Boolean) {
        val win = window ?: return
        if (enabled) {
            win.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        val lp = win.attributes
        val target = synchronized(brightnessSession) {
            brightnessSession.onManualFillLightChanged(enabled, lp.screenBrightness)
        }
        if (target != null && lp.screenBrightness != target) {
            lp.screenBrightness = target
            win.attributes = lp
        }
    }

    fun maybeBoostBrightnessOnFrame(
        window: Window?,
        hintCode: String?,
        meanBrightness: Double?,
    ) {
        val win = window ?: return
        val target = synchronized(brightnessSession) {
            brightnessSession.onFrameHint(hintCode)
                ?: brightnessSession.onFrameBrightness(meanBrightness)
        } ?: return
        val lp = win.attributes
        if (lp.screenBrightness != target) {
            lp.screenBrightness = target
            win.attributes = lp
        }
    }

    fun restoreBrightness(activity: Activity) {
        restoreBrightness(activity.window)
    }

    fun restoreBrightness(window: Window?) {
        val restore = synchronized(brightnessSession) {
            brightnessSession.onRestoreRequested()
        }
        val win = window ?: return
        win.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (restore != null) {
            val lp = win.attributes
            if (lp.screenBrightness != restore) {
                lp.screenBrightness = restore
                win.attributes = lp
            }
        }
    }

    @Synchronized
    fun reset() {
        analyzer.reset()
        burstSelector.clear()
        auxFrames.clear()
        finalizedBundle = null
        attestationCollector?.resetSession()
    }

    /**
     * Đánh giá frame CameraX kèm IQA, thu thập auxFrames tại mỗi thử thách đạt và
     * burst frames khi giữ thẳng mặt, đóng gói LivenessCaptureBundle gửi lên eKYC AI Service.
     */
    @Synchronized
    fun evaluateImageProxy(
        imageProxy: ImageProxy,
        faces: List<Face>,
        context: Context? = null,
        timestampMs: Long = System.currentTimeMillis(),
    ): LivenessUiSnapshot {
        finalizedBundle?.let { existing ->
            return LivenessUiSnapshot(
                faceDetected = true,
                inOval = true,
                hintMessage = "Đã chụp ảnh khuôn mặt thành công",
                stepNumber = analyzer.challenges.size,
                totalSteps = analyzer.challenges.size,
                progress = 1f,
                completedChallenges = existing.completedChallenges,
                isCompleted = true,
                captureBundle = existing,
            )
        }

        if (attestationCollector == null && context != null) {
            attestationCollector = CameraAttestationCollector(context.applicationContext).apply {
                inspectSelectedCamera(null)
            }
        }

        val rotation = imageProxy.imageInfo.rotationDegrees
        val isRotated = rotation == 90 || rotation == 270
        val previewW = (if (isRotated) imageProxy.height else imageProxy.width).coerceAtLeast(1)
        val previewH = (if (isRotated) imageProxy.width else imageProxy.height).coerceAtLeast(1)

        val primary = LivenessAnalyzer.selectPrimaryFace(faces, previewW, previewH)
        val hasCompetingFace = LivenessAnalyzer.hasCompetingFace(faces, primary)
        val metrics = primary?.let { LivenessAnalyzer.toMetrics(it, previewW, previewH, timestampMs) }

        val quality = if (primary != null && metrics != null) {
            val eyeAvg = ((metrics.leftEyeOpen ?: 1.0f) + (metrics.rightEyeOpen ?: 1.0f)) / 2.0f
            FaceFrameQualityAnalyzer.analyzeImageProxy(
                image = imageProxy,
                faceBox = primary.boundingBox,
                yaw = metrics.yaw,
                pitch = metrics.pitch,
                roll = metrics.roll,
                eyeOpenAvg = eyeAvg,
            )
        } else {
            null
        }

        val eval = analyzer.evaluate(
            metrics = metrics,
            hasCompetingFace = hasCompetingFace,
            quality = quality,
        )

        if (eval.stepJustPassed && auxFrames.size < 3) {
            runCatching {
                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = 720, quality = 86)
            }.onSuccess { encoded ->
                auxFrames.add(encoded.jpegBytes)
                attestationCollector?.recordCapturedFrame(
                    width = encoded.width,
                    height = encoded.height,
                    frameSha256 = CameraAttestationCollector.sha256Hex(encoded.jpegBytes),
                )
            }
        }

        if ((eval.hintCode == "HOLD_NEUTRAL" || eval.shouldCaptureBestFrame) &&
            (quality == null || quality.passed)
        ) {
            runCatching {
                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = 1080, quality = 92)
            }.onSuccess { encoded ->
                val meta = attestationCollector?.latestSensorMetadata()
                burstSelector.add(
                    BurstCandidate(
                        jpegBytes = encoded.jpegBytes,
                        width = encoded.width,
                        height = encoded.height,
                        qualityScore = quality?.compositeScore ?: 0.85,
                        sensorTimestampNs = meta?.first,
                        exposureTimeNs = meta?.second,
                        iso = meta?.third,
                    ),
                )
            }
        }

        if (eval.shouldCaptureBestFrame) {
            if (auxFrames.isEmpty()) {
                runCatching {
                    YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = 720, quality = 86)
                }.onSuccess { encoded ->
                    auxFrames.add(encoded.jpegBytes)
                }
            }
            val burstSelection = burstSelector.selectBestAndBurst(maxBurstExtras = 2)
            val bestEncoded = burstSelection?.best?.let {
                EncodedJpegResult(it.jpegBytes, it.width, it.height)
            } ?: runCatching {
                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = 1080, quality = 92)
            }.getOrNull()

            if (bestEncoded != null) {
                attestationCollector?.recordCapturedFrame(
                    width = bestEncoded.width,
                    height = bestEncoded.height,
                    frameSha256 = CameraAttestationCollector.sha256Hex(bestEncoded.jpegBytes),
                )
                val attestation = attestationCollector?.buildAttestationPayload(
                    captureMode = "CAMERA2_CAMERAX",
                    sessionId = sessionId,
                ).orEmpty()
                val completed = analyzer.completedChallengeWireNames()
                analyzer.markCaptureCompleted()
                finalizedBundle = LivenessCaptureBundle(
                    bestFrameJpeg = bestEncoded.jpegBytes,
                    auxFramesJpeg = auxFrames.toList(),
                    burstFramesJpeg = burstSelection?.burstExtras?.map { it.jpegBytes }.orEmpty(),
                    completedChallenges = completed,
                    cameraAttestation = attestation,
                )
            }
        }

        return LivenessUiSnapshot(
            faceDetected = eval.faceDetected,
            inOval = eval.inOval,
            hintCode = eval.hintCode,
            hintMessage = eval.hintMessage,
            stepNumber = eval.stepNumber,
            totalSteps = eval.totalSteps,
            progress = eval.progress.toFloat().coerceIn(0f, 1f),
            currentChallenge = eval.currentChallenge,
            completedChallenges = eval.completedChallenges,
            stepJustPassed = eval.stepJustPassed,
            isCompleted = finalizedBundle != null || eval.isCompleted,
            captureBundle = finalizedBundle,
            meanBrightness = quality?.meanBrightness,
        )
    }

    fun evaluateFaces(
        faces: List<Face>,
        imageWidth: Int,
        imageHeight: Int,
        timestampMs: Long = System.currentTimeMillis(),
    ): LivenessUiSnapshot {
        val primary = faces.maxByOrNull { it.boundingBox.width() * it.boundingBox.height() }
        val hasCompetingFace = faces.size > 1
        val metrics = primary?.let { face ->
            val box = face.boundingBox
            val hasLandmarks = face.getLandmark(FaceLandmark.LEFT_EYE) != null &&
                face.getLandmark(FaceLandmark.RIGHT_EYE) != null &&
                face.getLandmark(FaceLandmark.NOSE_BASE) != null
            FaceFrameMetrics(
                left = box.left.toFloat(),
                top = box.top.toFloat(),
                right = box.right.toFloat(),
                bottom = box.bottom.toFloat(),
                previewWidth = imageWidth.coerceAtLeast(1),
                previewHeight = imageHeight.coerceAtLeast(1),
                pitch = face.headEulerAngleX,
                roll = face.headEulerAngleZ,
                yaw = face.headEulerAngleY,
                leftEyeOpen = face.leftEyeOpenProbability,
                rightEyeOpen = face.rightEyeOpenProbability,
                smiling = face.smilingProbability,
                hasRequiredLandmarks = hasLandmarks,
                timestampMs = timestampMs,
            )
        }

        val eval = analyzer.evaluate(
            metrics = metrics,
            hasCompetingFace = hasCompetingFace,
            quality = null,
        )
        if (eval.shouldCaptureBestFrame) {
            analyzer.markCaptureCompleted()
        }

        return LivenessUiSnapshot(
            faceDetected = eval.faceDetected,
            inOval = eval.inOval,
            hintCode = eval.hintCode,
            hintMessage = eval.hintMessage,
            stepNumber = eval.stepNumber,
            totalSteps = eval.totalSteps,
            progress = eval.progress.toFloat().coerceIn(0f, 1f),
            currentChallenge = eval.currentChallenge,
            completedChallenges = eval.completedChallenges,
            stepJustPassed = eval.stepJustPassed,
            isCompleted = eval.isCompleted || eval.shouldCaptureBestFrame,
        )
    }
}
