package com.senhong.ekyc_sdk.camera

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
}
