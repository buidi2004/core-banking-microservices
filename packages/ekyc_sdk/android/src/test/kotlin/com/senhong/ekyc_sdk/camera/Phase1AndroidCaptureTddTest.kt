package com.senhong.ekyc_sdk.camera

import java.nio.ByteBuffer
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class Phase1AndroidCaptureTddTest {

    private fun solidYBuffer(width: Int, height: Int, value: Int): ByteBuffer {
        val bytes = ByteArray(width * height) { value.toByte() }
        return ByteBuffer.wrap(bytes)
    }

    private fun patternedYBuffer(
        width: Int,
        height: Int,
        leftPixel: (x: Int, y: Int) -> Int,
        rightPixel: (x: Int, y: Int) -> Int,
    ): ByteBuffer {
        val bytes = ByteArray(width * height)
        for (y in 0 until height) {
            for (x in 0 until width) {
                val v = if (x < width / 2) leftPixel(x, y) else rightPixel(x, y)
                bytes[y * width + x] = v.coerceIn(0, 255).toByte()
            }
        }
        return ByteBuffer.wrap(bytes)
    }

    @Test
    fun `FaceFrameQualityAnalyzer rejects dark, overexposed, uneven, and blurry face regions`() {
        val w = 160
        val h = 160
        val cfg = FaceQualityConfig()

        val dark = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = solidYBuffer(w, h, 15),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 0,
            faceLeft = 30f,
            faceTop = 30f,
            faceRight = 130f,
            faceBottom = 130f,
            config = cfg,
        )
        assertFalse(dark.passed)
        assertEquals("TOO_DARK", dark.hintCode)

        val overexposed = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = solidYBuffer(w, h, 252),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 0,
            faceLeft = 30f,
            faceTop = 30f,
            faceRight = 130f,
            faceBottom = 130f,
            config = cfg,
        )
        assertFalse(overexposed.passed)
        assertEquals("OVEREXPOSED", overexposed.hintCode)

        val uneven = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = patternedYBuffer(
                w,
                h,
                leftPixel = { x, y -> if ((x + y) % 2 == 0) 210 else 190 },
                rightPixel = { x, y -> if ((x + y) % 2 == 0) 55 else 45 },
            ),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 0,
            faceLeft = 30f,
            faceTop = 30f,
            faceRight = 130f,
            faceBottom = 130f,
            config = cfg,
        )
        assertFalse(uneven.passed)
        assertEquals("BACKLIGHT_UNEVEN", uneven.hintCode)

        val blurry = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = solidYBuffer(w, h, 128),
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 0,
            faceLeft = 30f,
            faceTop = 30f,
            faceRight = 130f,
            faceBottom = 130f,
            config = cfg,
        )
        assertFalse(blurry.passed)
        assertEquals("TOO_BLURRY", blurry.hintCode)
    }

    @Test
    fun `FaceFrameQualityAnalyzer accepts crisp evenly lit face and computes composite score`() {
        val w = 160
        val h = 160
        val crispBuf = patternedYBuffer(
            w,
            h,
            leftPixel = { x, y -> if ((x / 2 + y / 2) % 2 == 0) 150 else 110 },
            rightPixel = { x, y -> if ((x / 2 + y / 2) % 2 == 0) 148 else 112 },
        )
        val res = FaceFrameQualityAnalyzer.analyzeLumaRegion(
            buffer = crispBuf,
            rowStride = w,
            pixelStride = 1,
            imageWidth = w,
            imageHeight = h,
            rotationDegrees = 90,
            faceLeft = 30f,
            faceTop = 30f,
            faceRight = 130f,
            faceBottom = 130f,
            yaw = 2f,
            pitch = 1f,
            roll = 0f,
            eyeOpenAvg = 0.92f,
            config = FaceQualityConfig(),
        )
        assertTrue(res.passed)
        assertEquals("OK", res.hintCode)
        assertTrue(res.compositeScore > 0.50)
        assertTrue(res.sharpnessScore >= FaceQualityConfig().minSharpnessScore)
    }

    @Test
    fun `FaceQualityConfig parses remote config overrides safely`() {
        val cfg = FaceQualityConfig.fromMap(
            mapOf(
                "minSharpnessScore" to 22.5,
                "minBrightness" to 45.0,
                "maxBrightness" to 220.0,
                "requiredStableFrames" to 6,
            ),
        )
        assertEquals(22.5, cfg.minSharpnessScore)
        assertEquals(45.0, cfg.minBrightness)
        assertEquals(220.0, cfg.maxBrightness)
        assertEquals(6, cfg.requiredStableFrames)
    }

    @Test
    fun `LivenessAnalyzer requires N consecutive quality-passing neutral frames before capture`() {
        val analyzer = LivenessAnalyzer(
            challengesInput = listOf(ChallengeType.BLINK),
            requiredStableNeutralFrames = 4,
        )
        val base = FaceFrameMetrics(
            left = 140f,
            top = 180f,
            right = 340f,
            bottom = 420f,
            previewWidth = 480,
            previewHeight = 640,
            pitch = 0f,
            roll = 0f,
            yaw = 0f,
            leftEyeOpen = 0.9f,
            rightEyeOpen = 0.9f,
            smiling = 0.1f,
            hasRequiredLandmarks = true,
            timestampMs = 1000L,
        )
        val okQuality = FaceQualityResult(
            passed = true,
            hintCode = "OK",
            hintMessage = "OK",
            sharpnessScore = 35.0,
            meanBrightness = 130.0,
            highlightRatio = 0.01,
            shadowRatio = 0.02,
            symmetryDiff = 0.05,
            compositeScore = 0.88,
        )
        val blurryQuality = okQuality.copy(
            passed = false,
            hintCode = "TOO_BLURRY",
            hintMessage = "Ảnh hơi mờ, vui lòng giữ yên điện thoại",
            sharpnessScore = 4.0,
            compositeScore = 0.15,
        )

        // Open eyes baseline -> pass blink
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1050L), quality = okQuality).stepJustPassed)
        val blinkEv = analyzer.evaluate(
            base.copy(leftEyeOpen = 0.1f, rightEyeOpen = 0.1f, timestampMs = 1100L),
            quality = okQuality,
        )
        assertTrue(blinkEv.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", blinkEv.hintCode)

        // Neutral frames 1..2 pass, frame 3 is blurry -> resets consecutive streak
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1200L), quality = okQuality).shouldCaptureBestFrame)
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1300L), quality = okQuality).shouldCaptureBestFrame)
        val badEv = analyzer.evaluate(base.copy(timestampMs = 1400L), quality = blurryQuality)
        assertFalse(badEv.shouldCaptureBestFrame)
        assertEquals("TOO_BLURRY", badEv.hintCode)

        // Now requires 4 fresh consecutive good frames
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1500L), quality = okQuality).shouldCaptureBestFrame)
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1600L), quality = okQuality).shouldCaptureBestFrame)
        assertFalse(analyzer.evaluate(base.copy(timestampMs = 1700L), quality = okQuality).shouldCaptureBestFrame)
        val finalEv = analyzer.evaluate(base.copy(timestampMs = 1800L), quality = okQuality)
        assertTrue(finalEv.shouldCaptureBestFrame)
        assertEquals("CAPTURING", finalEv.hintCode)
    }

    @Test
    fun `BurstFrameSelector picks highest quality frame and top-K burst within byte budget`() {
        val selector = BurstFrameSelector(maxCandidates = 10, maxTotalBytes = 100)
        selector.add(BurstCandidate(ByteArray(30) { 1 }, 640, 480, 0.55, 100L, 10L, 100))
        selector.add(BurstCandidate(ByteArray(30) { 2 }, 640, 480, 0.94, 200L, 10L, 100))
        selector.add(BurstCandidate(ByteArray(30) { 3 }, 640, 480, 0.81, 300L, 10L, 100))
        selector.add(BurstCandidate(ByteArray(30) { 4 }, 640, 480, 0.72, 400L, 10L, 100))

        val selected = selector.selectBestAndBurst(maxBurstExtras = 2)
        assertNotNull(selected)
        assertEquals(0.94, selected.best.qualityScore)
        assertEquals(200L, selected.best.sensorTimestampNs)
        // Byte budget 100 allows best (30B) + 2 burst frames (30B + 30B) = 90B <= 100B
        assertEquals(2, selected.burstExtras.size)
        assertEquals(0.81, selected.burstExtras[0].qualityScore)
        assertEquals(0.72, selected.burstExtras[1].qualityScore)
        assertTrue(selected.best.frameSha256.length == 64)
    }

    @Test
    fun `YuvToJpegConverter computes face crop rect with margin clamped within image bounds`() {
        val rect = YuvToJpegConverter.computeFaceCropRect(
            imageWidth = 1000,
            imageHeight = 1000,
            faceLeft = 200f,
            faceTop = 200f,
            faceRight = 600f,
            faceBottom = 600f,
            marginRatio = 0.40f,
        )
        assertEquals(40, rect.left)
        assertEquals(40, rect.top)
        assertEquals(760, rect.right)
        assertEquals(760, rect.bottom)
    }

    @Test
    fun `CameraAttestationCollector includes session binding, frame hashes, and display flags`() {
        val profile = CameraHardwareProfile(
            cameraId = "1",
            lensFacing = "FRONT",
            hardwareLevel = "FULL",
            deviceType = "BUILT_IN_FRONT",
            isVirtualOrExternal = false,
            availableCameraCount = 2,
            hasExternalCamera = false,
        )
        val h1 = CameraAttestationCollector.sha256Hex("frame1".toByteArray())
        val h2 = CameraAttestationCollector.sha256Hex("frame2".toByteArray())
        val payload = CameraAttestationCollector.buildAttestationPayloadFromInputs(
            profile = profile,
            frames = listOf(
                FrameSensorSample(1_000_000_000L, 16_000_000L, 200, 480, 640, h1),
                FrameSensorSample(1_400_000_000L, 16_200_000L, 205, 1080, 1440, h2),
            ),
            isEmulator = false,
            isDebuggerConnected = false,
            hookIndicators = emptyList(),
            captureMode = "CAMERA2_CAMERAX",
            capturedAtEpochMs = 1_796_299_600_000L,
            sessionId = "sess-android-bind-1",
            virtualDisplayDetected = true,
            suspiciousAccessibilityServices = listOf("com.remote.control/.Service"),
            playIntegrityToken = "integrity-jwt-sample",
        )

        assertEquals("sess-android-bind-1", payload["sessionId"])
        assertEquals(listOf(h1, h2), payload["frameHashes"])
        assertEquals(true, payload["virtualDisplayDetected"])
        assertEquals(listOf("com.remote.control/.Service"), payload["suspiciousAccessibilityServices"])
        assertEquals("integrity-jwt-sample", payload["playIntegrityToken"])
        val digest = payload["frameBindingDigest"] as? String
        assertNotNull(digest)
        assertEquals(64, digest.length)
        assertNotEquals("", digest)
    }
}
