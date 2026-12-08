package com.senhong.ekyc_sdk.camera

import androidx.camera.core.CameraSelector
import java.nio.ByteBuffer
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ActiveLivenessAndBrightnessTddTest {

    private fun neutralFrame(timestampMs: Long = 1000L): FaceFrameMetrics = FaceFrameMetrics(
        left = 140f,
        top = 180f,
        right = 340f,
        bottom = 420f,
        previewWidth = 480,
        previewHeight = 640,
        pitch = 0f,
        roll = 0f,
        yaw = 0f,
        leftEyeOpen = 0.92f,
        rightEyeOpen = 0.92f,
        smiling = 0.08f,
        hasRequiredLandmarks = true,
        timestampMs = timestampMs,
    )

    @Test
    fun `BLINK rejects already closed eyes without prior open eye baseline`() {
        val analyzer = LivenessAnalyzer(listOf(ChallengeType.BLINK))

        val alreadyClosed = neutralFrame(1000L).copy(leftEyeOpen = 0.08f, rightEyeOpen = 0.09f)
        val firstClosed = analyzer.evaluate(alreadyClosed)
        assertFalse(firstClosed.stepJustPassed)
        assertEquals("BLINK_OPEN_EYES_FIRST", firstClosed.hintCode)

        // Sau khi mo mat nhin thang, nhay mat moi hop le
        val openEyes = analyzer.evaluate(neutralFrame(1200L))
        assertFalse(openEyes.stepJustPassed)

        val blinked = analyzer.evaluate(neutralFrame(1400L).copy(leftEyeOpen = 0.10f, rightEyeOpen = 0.12f))
        assertTrue(blinked.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", blinked.hintCode)
    }

    @Test
    fun `TURN_LEFT and TURN_RIGHT emit WRONG_TURN_DIRECTION on opposite turn`() {
        val leftAnalyzer = LivenessAnalyzer(listOf(ChallengeType.TURN_LEFT), minChallengeStableFrames = 2)
        val wrongRightTurn = leftAnalyzer.evaluate(neutralFrame(1000L).copy(yaw = -20f))
        assertFalse(wrongRightTurn.stepJustPassed)
        assertEquals("WRONG_TURN_DIRECTION", wrongRightTurn.hintCode)

        val rightAnalyzer = LivenessAnalyzer(listOf(ChallengeType.TURN_RIGHT), minChallengeStableFrames = 2)
        val wrongLeftTurn = rightAnalyzer.evaluate(neutralFrame(1000L).copy(yaw = 20f))
        assertFalse(wrongLeftTurn.stepJustPassed)
        assertEquals("WRONG_TURN_DIRECTION", wrongLeftTurn.hintCode)
    }

    @Test
    fun `minChallengeStableFrames requires consecutive frames for TURN and SMILE`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.TURN_LEFT, ChallengeType.SMILE),
            requiredStableNeutralFrames = 1,
            minChallengeStableFrames = 2,
        )

        // 1 frame quay trai nhieu chua du pass
        val turn1 = analyzer.evaluate(neutralFrame(1000L).copy(yaw = 22f))
        assertFalse(turn1.stepJustPassed)
        assertEquals("turn_left", turn1.currentChallenge)

        // Bi dut quang ve giua se reset streak
        val backCenter = analyzer.evaluate(neutralFrame(1100L).copy(yaw = 2f))
        assertFalse(backCenter.stepJustPassed)

        val turnAgain1 = analyzer.evaluate(neutralFrame(1200L).copy(yaw = 22f))
        assertFalse(turnAgain1.stepJustPassed)
        val turnAgain2 = analyzer.evaluate(neutralFrame(1300L).copy(yaw = 24f))
        assertTrue(turnAgain2.stepJustPassed)
        assertEquals("smile", turnAgain2.currentChallenge)

        // SMILE cung can 2 frame lien tiep
        val smile1 = analyzer.evaluate(neutralFrame(1400L).copy(smiling = 0.85f))
        assertFalse(smile1.stepJustPassed)
        val smile2 = analyzer.evaluate(neutralFrame(1500L).copy(smiling = 0.88f))
        assertTrue(smile2.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", smile2.hintCode)
    }

    @Test
    fun `TURN challenge tolerates mild cheek shading during head rotation while neutral stays strict`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.TURN_LEFT),
            requiredStableNeutralFrames = 1,
            minChallengeStableFrames = 1,
        )
        val mildShadedTurnQuality = FaceQualityResult(
            passed = false,
            hintCode = "BACKLIGHT_UNEVEN",
            hintMessage = "Ánh sáng không đều",
            sharpnessScore = 30.0,
            meanBrightness = 110.0,
            highlightRatio = 0.05,
            shadowRatio = 0.05,
            symmetryDiff = 0.56,
            compositeScore = 0.72,
        )

        val ev = analyzer.evaluate(
            metrics = neutralFrame(1000L).copy(yaw = 23f),
            quality = mildShadedTurnQuality,
        )
        assertTrue(ev.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", ev.hintCode)
    }

    @Test
    fun `ScreenBrightnessSession boosts on stream start and TOO_DARK then restores exact prior value`() {
        val session = ScreenBrightnessSession()

        // Truoc khi bat stream, may dang de auto (-1f)
        val boostStart = session.onStreamStarted(currentWindowBrightness = -1.0f)
        assertEquals(0.85f, boostStart)

        // Neu man hinh da sang san (0.95f) thi khong lam toi di
        val alreadyBrightSession = ScreenBrightnessSession()
        assertEquals(0.95f, alreadyBrightSession.onStreamStarted(currentWindowBrightness = 0.95f))

        // Khi gap TOO_DARK -> day len 1.0f
        assertEquals(1.0f, session.onFrameHint("TOO_DARK"))
        // Cac frame sau khong nhay qua lai
        assertNull(session.onFrameHint("CHALLENGE"))

        // Khi stop/dispose -> tra ve dung -1.0f ban dau, goi lan 2 khong lap lai
        assertEquals(-1.0f, session.onRestoreRequested())
        assertNull(session.onRestoreRequested())
    }

    @Test
    fun `BLINK rejects one-eye wink null eyes and out-of-oval closed-eye spoof swap`() {
        val analyzer = LivenessAnalyzer(listOf(ChallengeType.BLINK))

        // Mo mat hop le trong oval
        assertFalse(analyzer.evaluate(neutralFrame(1000L)).stepJustPassed)

        // Nhay 1 mat (wink) hay gia tri null khong duoc tinh la nhay ca 2 mat
        assertFalse(analyzer.evaluate(neutralFrame(1100L).copy(leftEyeOpen = 0.05f, rightEyeOpen = 0.90f)).stepJustPassed)
        assertFalse(analyzer.evaluate(neutralFrame(1200L).copy(leftEyeOpen = null, rightEyeOpen = 0.05f)).stepJustPassed)

        // Ra khoi oval de danh trao anh nham mat -> baseline bi xoa, vao lai voi mat nham phai bi tu choi
        val outOval = analyzer.evaluate(neutralFrame(1300L).copy(left = 10f, right = 210f))
        assertEquals("NOT_IN_OVAL", outOval.hintCode)
        val spoofSwap = analyzer.evaluate(neutralFrame(1400L).copy(leftEyeOpen = 0.05f, rightEyeOpen = 0.05f))
        assertFalse(spoofSwap.stepJustPassed)
        assertEquals("BLINK_OPEN_EYES_FIRST", spoofSwap.hintCode)
    }

    @Test
    fun `HOLD_NEUTRAL never captures with closed eyes even after timeout and enforces strict symmetry`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.BLINK),
            requiredStableNeutralFrames = 1,
            minChallengeStableFrames = 1,
        )
        assertFalse(analyzer.evaluate(neutralFrame(1000L)).stepJustPassed)
        assertTrue(analyzer.evaluate(neutralFrame(1100L).copy(leftEyeOpen = 0.1f, rightEyeOpen = 0.1f)).stepJustPassed)

        // Van nham mat sau timeout 3000ms -> KHONG duoc phep chup
        val stillShutTimeout = analyzer.evaluate(
            neutralFrame(4200L).copy(leftEyeOpen = 0.12f, rightEyeOpen = 0.12f),
        )
        assertFalse(stillShutTimeout.shouldCaptureBestFrame)
        assertEquals("HOLD_NEUTRAL", stillShutTimeout.hintCode)

        // Trong neutral, lech sang 0.56 phai bi chan
        val shadedNeutral = FaceQualityResult(
            passed = false,
            hintCode = "BACKLIGHT_UNEVEN",
            hintMessage = "Ánh sáng không đều",
            sharpnessScore = 30.0,
            meanBrightness = 110.0,
            highlightRatio = 0.05,
            shadowRatio = 0.05,
            symmetryDiff = 0.56,
            compositeScore = 0.72,
        )
        val blocked = analyzer.evaluate(neutralFrame(4300L), quality = shadedNeutral)
        assertFalse(blocked.shouldCaptureBestFrame)
        assertEquals("BACKLIGHT_UNEVEN", blocked.hintCode)

        // Mat mo lai + chat luong dat -> chup ngay
        val capture = analyzer.evaluate(neutralFrame(4400L))
        assertTrue(capture.shouldCaptureBestFrame)
        assertEquals("CAPTURING", capture.hintCode)
    }

    @Test
    fun `full 3-step liveness recovers cleanly across interruptions and restores custom brightness`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.BLINK, ChallengeType.TURN_RIGHT, ChallengeType.SMILE),
            requiredStableNeutralFrames = 2,
            minChallengeStableFrames = 2,
        )

        // Step 1: BLINK
        assertFalse(analyzer.evaluate(neutralFrame(1000L)).stepJustPassed)
        assertTrue(analyzer.evaluate(neutralFrame(1100L).copy(leftEyeOpen = 0.1f, rightEyeOpen = 0.1f)).stepJustPassed)

        // Step 2: TURN_RIGHT voi 1 lan roll bi chan giua chung, van phai giu streak 2 lan sau do moi pass
        assertFalse(analyzer.evaluate(neutralFrame(1200L).copy(yaw = -21f)).stepJustPassed)
        assertEquals("ROLL_TILTED", analyzer.evaluate(neutralFrame(1300L).copy(yaw = -21f, roll = 20f)).hintCode)
        assertFalse(analyzer.evaluate(neutralFrame(1400L).copy(yaw = -22f)).stepJustPassed)
        assertTrue(analyzer.evaluate(neutralFrame(1500L).copy(yaw = -24f)).stepJustPassed)
        assertEquals("smile", analyzer.evaluate(neutralFrame(1600L).copy(smiling = 0.85f)).currentChallenge)
        assertTrue(analyzer.evaluate(neutralFrame(1700L).copy(smiling = 0.88f)).stepJustPassed)

        // 2 neutral frames
        assertFalse(analyzer.evaluate(neutralFrame(1800L)).shouldCaptureBestFrame)
        assertTrue(analyzer.evaluate(neutralFrame(1900L)).shouldCaptureBestFrame)

        // Multi-session ScreenBrightnessSession voi do sang thu cong 0.40f
        val brightness = ScreenBrightnessSession()
        assertEquals(0.85f, brightness.onStreamStarted(0.40f))
        // Start lap lai khi dang boost khong duoc ghi de previousBrightness = 0.85f
        assertEquals(0.85f, brightness.onStreamStarted(0.85f))
        assertEquals(1.0f, brightness.onFrameHint("TOO_DARK"))
        assertEquals(0.40f, brightness.onRestoreRequested())
    }

    @Test
    fun `FaceFrameQualityAnalyzer accepts realistic smooth-skin portrait face without false TOO_BLURRY`() {
        // Mo phong anh camera truoc 480x640 (face 260x320): 80% la da mat min, chi mat/may/moi co canh net
        val w = 480
        val h = 640
        val bytes = ByteArray(w * h)
        for (y in 0 until h) {
            for (x in 0 until w) {
                var luma = 142 + ((x - 240) / 30) - ((y - 300) / 40)
                // 2 mat + long may + moi (tuong phan tu nhien 35-45 luma)
                val inLeftEye = x in 175..215 && y in 245..262
                val inRightEye = x in 265..305 && y in 245..262
                val inLips = x in 205..275 && y in 360..378
                if (inLeftEye || inRightEye) {
                    luma = if (y % 4 < 2) 85 else 132
                } else if (inLips) {
                    luma = if (y % 4 < 2) 102 else 138
                }
                bytes[y * w + x] = luma.coerceIn(0, 255).toByte()
            }
        }
        val res = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = ByteBuffer.wrap(bytes),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 0,
            faceLeft = 110f,
            faceTop = 140f,
            faceRight = 370f,
            faceBottom = 460f,
            config = FaceQualityConfig(),
        )
        assertTrue(res.passed, "Realistic face must pass IQA, got ${res.hintCode} (sharpness=${res.sharpnessScore})")
        assertEquals("OK", res.hintCode)
        assertTrue(res.sharpnessScore >= 14.0)
    }

    @Test
    fun `LivenessAnalyzer tolerates mild motion blur during TURN challenge but stays strict in HOLD_NEUTRAL`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.TURN_LEFT),
            requiredStableNeutralFrames = 1,
            minChallengeStableFrames = 1,
        )
        val mildMotionBlur = FaceQualityResult(
            passed = false,
            hintCode = "TOO_BLURRY",
            hintMessage = "Ảnh hơi mờ, vui lòng giữ yên điện thoại",
            sharpnessScore = 8.5,
            meanBrightness = 120.0,
            highlightRatio = 0.01,
            shadowRatio = 0.01,
            symmetryDiff = 0.10,
            compositeScore = 0.45,
        )

        // Khi dang quay dau lam thu thach -> khong bi chan boi mo chuyen dong nhe
        val turnEv = analyzer.evaluate(neutralFrame(1000L).copy(yaw = 22f), quality = mildMotionBlur)
        assertTrue(turnEv.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", turnEv.hintCode)

        // Khi da vao HOLD_NEUTRAL de chup anh chan dung -> van chan TOO_BLURRY nghiem ngat
        val neutralBlocked = analyzer.evaluate(neutralFrame(1200L), quality = mildMotionBlur)
        assertFalse(neutralBlocked.shouldCaptureBestFrame)
        assertEquals("TOO_BLURRY", neutralBlocked.hintCode)
    }

    @Test
    fun `ScreenBrightnessSession boosts on low frame luma and manual fill-light then restores prior value`() {
        val session = ScreenBrightnessSession()
        assertEquals(0.85f, session.onStreamStarted(0.35f))
        // Phong toi (meanBrightness = 48 < 72) ngay ca khi chua thay mat -> tang len 1.0f
        assertEquals(1.0f, session.onFrameBrightness(48.0))
        // Tat fill-light thu cong -> giu muc san 0.85f
        assertEquals(0.85f, session.onManualFillLightChanged(enabled = false, currentWindowBrightness = 1.0f))
        // Bat fill-light thu cong -> day len 1.0f
        assertEquals(1.0f, session.onManualFillLightChanged(enabled = true, currentWindowBrightness = 0.85f))
        // Thoat man -> khoi phuc dung 0.35f
        assertEquals(0.35f, session.onRestoreRequested())
    }

    @Test
    fun `resolvePreferredFrontZoomRatio selects wide front FOV instead of default 1x while clamping fisheye`() {
        assertEquals(0.7f, AndroidCameraModuleDelegate.resolvePreferredFrontZoomRatio(0.7f, CameraSelector.LENS_FACING_FRONT))
        assertEquals(0.8f, AndroidCameraModuleDelegate.resolvePreferredFrontZoomRatio(0.8f, CameraSelector.LENS_FACING_FRONT))
        assertEquals(0.65f, AndroidCameraModuleDelegate.resolvePreferredFrontZoomRatio(0.5f, CameraSelector.LENS_FACING_FRONT))
        assertEquals(1.0f, AndroidCameraModuleDelegate.resolvePreferredFrontZoomRatio(1.0f, CameraSelector.LENS_FACING_FRONT))
        assertEquals(1.0f, AndroidCameraModuleDelegate.resolvePreferredFrontZoomRatio(0.6f, CameraSelector.LENS_FACING_BACK))
    }

    @Test
    fun `measureCenterLumaBrightness accurately detects dark scene before face detection`() {
        val w = 120
        val h = 160
        val darkBytes = ByteArray(w * h) { 24.toByte() }
        val luma = FaceFrameQualityAnalyzer.measureCenterLumaBrightness(
            buffer = ByteBuffer.wrap(darkBytes),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
        )
        assertEquals(24.0, luma)
    }
}
