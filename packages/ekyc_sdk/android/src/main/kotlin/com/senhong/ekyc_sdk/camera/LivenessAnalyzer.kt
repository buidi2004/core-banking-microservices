package com.senhong.ekyc_sdk.camera

import android.graphics.Rect
import com.google.mlkit.vision.face.Face
import com.google.mlkit.vision.face.FaceLandmark
import kotlin.math.abs
import kotlin.math.hypot

internal enum class ChallengeType(val wireName: String, val instruction: String) {
    BLINK("blink", "Vui lòng nháy mắt tự nhiên"),
    TURN_LEFT("turn_left", "Nghiêng đầu nhẹ sang trái"),
    TURN_RIGHT("turn_right", "Nghiêng đầu nhẹ sang phải"),
    SMILE("smile", "Vui lòng mỉm cười nhẹ");

    companion object {
        fun fromWire(raw: String): ChallengeType? =
            when (raw.trim().lowercase()) {
                "blink" -> BLINK
                "turn_left", "turnleft" -> TURN_LEFT
                "turn_right", "turnright" -> TURN_RIGHT
                "smile" -> SMILE
                else -> null
            }

        fun defaultChallenges(): List<ChallengeType> = listOf(
            BLINK,
            if (Math.random() < 0.5) TURN_LEFT else TURN_RIGHT,
            SMILE,
        )
    }
}

internal data class FaceFrameMetrics(
    val left: Float,
    val top: Float,
    val right: Float,
    val bottom: Float,
    val previewWidth: Int,
    val previewHeight: Int,
    val pitch: Float,
    val roll: Float,
    val yaw: Float,
    val leftEyeOpen: Float?,
    val rightEyeOpen: Float?,
    val smiling: Float?,
    val hasRequiredLandmarks: Boolean,
    val timestampMs: Long,
) {
    val width: Float get() = (right - left).coerceAtLeast(0f)
    val centerX: Float get() = (left + right) / 2f
    val centerY: Float get() = (top + bottom) / 2f
}

internal data class FrameEvaluation(
    val faceDetected: Boolean,
    val inOval: Boolean,
    val hintCode: String,
    val hintMessage: String,
    val stepNumber: Int,
    val totalSteps: Int,
    val progress: Double,
    val currentChallenge: String?,
    val completedChallenges: List<String>,
    val pitch: Double?,
    val roll: Double?,
    val yaw: Double?,
    val stepJustPassed: Boolean,
    val shouldCaptureBestFrame: Boolean,
    val isCompleted: Boolean,
)

/**
 * Pure Kotlin state machine for Active Liveness & geometric quality checks.
 * Matches `ActiveLivenessDetector` + `EkycCameraView` thresholds so UX stays identical.
 */
internal class LivenessAnalyzer(challengesInput: List<ChallengeType>) {
    val challenges: List<ChallengeType> =
        if (challengesInput.isNotEmpty()) challengesInput else ChallengeType.defaultChallenges()

    private var currentStepIndex = 0
    private var livenessStepsDone = false
    private var finalized = false
    private var neutralWaitStartedAtMs: Long? = null

    fun reset() {
        currentStepIndex = 0
        livenessStepsDone = false
        finalized = false
        neutralWaitStartedAtMs = null
    }

    fun markCaptureCompleted() {
        finalized = true
    }

    fun revertCaptureFailure(nowMs: Long) {
        finalized = false
        livenessStepsDone = true
        neutralWaitStartedAtMs = nowMs
    }

    fun completedChallengeWireNames(): List<String> {
        val count = if (livenessStepsDone) challenges.size else currentStepIndex
        return challenges.take(count).map { it.wireName }
    }

    fun evaluate(metrics: FaceFrameMetrics?, hasCompetingFace: Boolean = false): FrameEvaluation {
        val total = challenges.size
        if (metrics == null) {
            return buildState(
                faceDetected = false,
                inOval = false,
                hintCode = "NO_FACE",
                hintMessage = "Không tìm thấy khuôn mặt, vui lòng nhìn thẳng vào camera",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = null,
            )
        }

        if (hasCompetingFace) {
            return buildState(
                faceDetected = true,
                inOval = false,
                hintCode = "MULTIPLE_FACES",
                hintMessage = "Phát hiện nhiều khuôn mặt — chỉ giữ 1 người trong khung hình",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        val inOval = isFaceInsideOval(metrics)
        if (!inOval) {
            return buildState(
                faceDetected = true,
                inOval = false,
                hintCode = "NOT_IN_OVAL",
                hintMessage = "Vui lòng đưa mặt vào giữa khung bầu dục",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        if (abs(metrics.pitch) > 16.0f) {
            val msg = if (metrics.pitch > 0f) {
                "Vui lòng hạ cằm xuống, nhìn thẳng vào camera"
            } else {
                "Vui lòng nâng cằm lên, nhìn thẳng vào camera"
            }
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = if (metrics.pitch > 0f) "PITCH_HIGH" else "PITCH_LOW",
                hintMessage = msg,
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        if (abs(metrics.roll) > 16.0f) {
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = "ROLL_TILTED",
                hintMessage = "Vui lòng giữ thẳng đầu, không nghiêng sang vai",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        if (!metrics.hasRequiredLandmarks) {
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = "OCCLUDED",
                hintMessage = "Vui lòng không đeo kính râm, tháo khẩu trang và vén tóc che mắt",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        val faceRatio = if (metrics.previewWidth > 0) metrics.width / metrics.previewWidth else 0f
        if (faceRatio < 0.30f) {
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = "TOO_FAR",
                hintMessage = "Vui lòng đưa điện thoại lại gần hơn",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }
        if (faceRatio > 0.75f) {
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = "TOO_CLOSE",
                hintMessage = "Vui lòng đưa điện thoại ra xa một chút",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        if (livenessStepsDone && !finalized) {
            val leftOpen = metrics.leftEyeOpen ?: 1.0f
            val rightOpen = metrics.rightEyeOpen ?: 1.0f
            val smile = metrics.smiling ?: 0.0f
            val isFrontalNeutral =
                abs(metrics.yaw) <= 10.0f &&
                    abs(metrics.pitch) <= 12.0f &&
                    abs(metrics.roll) <= 10.0f &&
                    leftOpen >= 0.50f &&
                    rightOpen >= 0.50f &&
                    smile <= 0.50f
            val waitStart = neutralWaitStartedAtMs ?: metrics.timestampMs.also { neutralWaitStartedAtMs = it }
            val timedOut = (metrics.timestampMs - waitStart) >= 1500L
            if (isFrontalNeutral || timedOut) {
                return buildState(
                    faceDetected = true,
                    inOval = true,
                    hintCode = "CAPTURING",
                    hintMessage = "Giữ yên khuôn mặt để chụp ảnh chân dung...",
                    stepJustPassed = false,
                    shouldCaptureBestFrame = true,
                    metrics = metrics,
                )
            }
            return buildState(
                faceDetected = true,
                inOval = true,
                hintCode = "HOLD_NEUTRAL",
                hintMessage = "Tuyệt vời! Nhìn thẳng tự nhiên để chụp ảnh...",
                stepJustPassed = false,
                shouldCaptureBestFrame = false,
                metrics = metrics,
            )
        }

        var passedStep = false
        if (!livenessStepsDone && currentStepIndex < total) {
            val current = challenges[currentStepIndex]
            val satisfied = when (current) {
                ChallengeType.BLINK -> {
                    val l = metrics.leftEyeOpen ?: 1.0f
                    val r = metrics.rightEyeOpen ?: 1.0f
                    l < 0.25f && r < 0.25f
                }
                // ML Kit on un-mirrored front camera reports +Y when user turns physically left
                // (nose moves toward image +X) and -Y when user turns physically right.
                ChallengeType.TURN_LEFT -> metrics.yaw > 18.0f
                ChallengeType.TURN_RIGHT -> metrics.yaw < -18.0f
                ChallengeType.SMILE -> (metrics.smiling ?: 0.0f) > 0.65f
            }
            if (satisfied) {
                passedStep = true
                currentStepIndex++
                if (currentStepIndex >= total) {
                    livenessStepsDone = true
                    neutralWaitStartedAtMs = metrics.timestampMs
                }
            }
        }

        val nextMessage = if (livenessStepsDone) {
            "Tuyệt vời! Nhìn thẳng tự nhiên để chụp ảnh..."
        } else {
            challenges[currentStepIndex].instruction
        }
        return buildState(
            faceDetected = true,
            inOval = true,
            hintCode = if (livenessStepsDone) "HOLD_NEUTRAL" else "CHALLENGE",
            hintMessage = nextMessage,
            stepJustPassed = passedStep,
            shouldCaptureBestFrame = false,
            metrics = metrics,
        )
    }

    private fun buildState(
        faceDetected: Boolean,
        inOval: Boolean,
        hintCode: String,
        hintMessage: String,
        stepJustPassed: Boolean,
        shouldCaptureBestFrame: Boolean,
        metrics: FaceFrameMetrics?,
    ): FrameEvaluation {
        val total = challenges.size
        val stepNumber = if (currentStepIndex >= total) total else currentStepIndex + 1
        val current = if (livenessStepsDone || currentStepIndex >= total) {
            null
        } else {
            challenges[currentStepIndex].wireName
        }
        return FrameEvaluation(
            faceDetected = faceDetected,
            inOval = inOval,
            hintCode = hintCode,
            hintMessage = hintMessage,
            stepNumber = stepNumber,
            totalSteps = total,
            progress = if (total > 0) currentStepIndex.toDouble() / total.toDouble() else 1.0,
            currentChallenge = current,
            completedChallenges = completedChallengeWireNames(),
            pitch = metrics?.pitch?.toDouble(),
            roll = metrics?.roll?.toDouble(),
            yaw = metrics?.yaw?.toDouble(),
            stepJustPassed = stepJustPassed,
            shouldCaptureBestFrame = shouldCaptureBestFrame,
            isCompleted = finalized,
        )
    }

    companion object {
        fun isFaceInsideOval(metrics: FaceFrameMetrics): Boolean {
            if (metrics.previewWidth <= 0 || metrics.previewHeight <= 0) return false
            val pw = metrics.previewWidth.toFloat()
            val ph = metrics.previewHeight.toFloat()
            val diffX = abs(metrics.centerX - pw / 2f)
            val diffY = abs(metrics.centerY - ph * 0.45f)
            val inCenter = diffX < pw * 0.22f && diffY < ph * 0.22f
            val validSize = metrics.width > pw * 0.28f && metrics.width < pw * 0.85f
            return inCenter && validSize
        }

        fun hasCompetingFace(faces: List<Face>, primary: Face?): Boolean {
            if (faces.size < 2 || primary == null) return false
            val pArea = (primary.boundingBox.width().toDouble() * primary.boundingBox.height().toDouble())
                .coerceAtLeast(1.0)
            for (face in faces) {
                if (face === primary) continue
                val area = (face.boundingBox.width().toDouble() * face.boundingBox.height().toDouble())
                    .coerceAtLeast(0.0)
                if (area >= pArea * 0.25) {
                    return true
                }
            }
            return false
        }

        fun selectPrimaryFace(faces: List<Face>, previewWidth: Int, previewHeight: Int): Face? {
            if (faces.isEmpty()) return null
            if (faces.size == 1) return faces[0]
            val targetX = previewWidth / 2.0
            val targetY = previewHeight * 0.42
            val maxDim = maxOf(previewWidth, previewHeight).coerceAtLeast(1)
            var best = faces[0]
            var bestRank = -1.0
            for (face in faces) {
                val box: Rect = face.boundingBox
                val area = (box.width().toDouble() * box.height().toDouble()).coerceAtLeast(0.0)
                val dist = hypot(box.exactCenterX() - targetX, box.exactCenterY() - targetY)
                val normDist = (dist / (maxDim / 2.0)).coerceIn(0.0, 1.0)
                val rank = area * (1.0 - 0.5 * normDist)
                if (rank > bestRank) {
                    bestRank = rank
                    best = face
                }
            }
            return best
        }

        fun toMetrics(
            face: Face,
            previewWidth: Int,
            previewHeight: Int,
            timestampMs: Long,
        ): FaceFrameMetrics {
            val leftEye = face.getLandmark(FaceLandmark.LEFT_EYE)
            val rightEye = face.getLandmark(FaceLandmark.RIGHT_EYE)
            val nose = face.getLandmark(FaceLandmark.NOSE_BASE)
            val box = face.boundingBox
            return FaceFrameMetrics(
                left = box.left.toFloat(),
                top = box.top.toFloat(),
                right = box.right.toFloat(),
                bottom = box.bottom.toFloat(),
                previewWidth = previewWidth,
                previewHeight = previewHeight,
                pitch = face.headEulerAngleX,
                roll = face.headEulerAngleZ,
                yaw = face.headEulerAngleY,
                leftEyeOpen = face.leftEyeOpenProbability,
                rightEyeOpen = face.rightEyeOpenProbability,
                smiling = face.smilingProbability,
                hasRequiredLandmarks = leftEye != null && rightEye != null && nose != null,
                timestampMs = timestampMs,
            )
        }
    }
}
