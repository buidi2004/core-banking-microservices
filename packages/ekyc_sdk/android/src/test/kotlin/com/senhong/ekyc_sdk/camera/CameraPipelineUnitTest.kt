package com.senhong.ekyc_sdk.camera

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class CameraPipelineUnitTest {

    @Test
    fun `LivenessAnalyzer advances through blink turn_left smile and neutral capture`() {
        val analyzer = LivenessAnalyzer(
            listOf(ChallengeType.BLINK, ChallengeType.TURN_LEFT, ChallengeType.SMILE),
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

        // Step 1: open eyes -> does not pass blink
        val ev0 = analyzer.evaluate(base)
        assertTrue(ev0.faceDetected)
        assertTrue(ev0.inOval)
        assertFalse(ev0.stepJustPassed)
        assertEquals("blink", ev0.currentChallenge)

        // Step 1: blink -> passes step 1
        val ev1 = analyzer.evaluate(base.copy(leftEyeOpen = 0.1f, rightEyeOpen = 0.12f, timestampMs = 1200L))
        assertTrue(ev1.stepJustPassed)
        assertEquals("turn_left", ev1.currentChallenge)
        assertEquals(listOf("blink"), ev1.completedChallenges)

        // Step 2: turn left -> on un-mirrored ML Kit front camera image, physical left turn yields +Y (> +18 deg)
        val ev2 = analyzer.evaluate(base.copy(yaw = 24f, timestampMs = 1500L))
        assertTrue(ev2.stepJustPassed)
        assertEquals("smile", ev2.currentChallenge)

        // Verify turn_right triggers on negative yaw (< -18 deg)
        val rightAnalyzer = LivenessAnalyzer(listOf(ChallengeType.TURN_RIGHT))
        val evRight = rightAnalyzer.evaluate(base.copy(yaw = -24f, timestampMs = 1500L))
        assertTrue(evRight.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", evRight.hintCode)

        // Step 3: smile -> completes challenges and enters neutral wait
        val ev3 = analyzer.evaluate(base.copy(smiling = 0.85f, timestampMs = 1800L))
        assertTrue(ev3.stepJustPassed)
        assertEquals("HOLD_NEUTRAL", ev3.hintCode)
        assertFalse(ev3.shouldCaptureBestFrame)

        // Neutral frontal frame -> triggers best frame capture
        val ev4 = analyzer.evaluate(base.copy(timestampMs = 2000L))
        assertTrue(ev4.shouldCaptureBestFrame)
        assertEquals("CAPTURING", ev4.hintCode)
    }

    @Test
    fun `LivenessAnalyzer enforces oval occlusion and pose thresholds`() {
        val analyzer = LivenessAnalyzer(listOf(ChallengeType.BLINK))

        assertEquals("NO_FACE", analyzer.evaluate(null).hintCode)

        val tooFar = FaceFrameMetrics(
            left = 200f,
            top = 260f,
            right = 280f,
            bottom = 360f,
            previewWidth = 480,
            previewHeight = 640,
            pitch = 0f,
            roll = 0f,
            yaw = 0f,
            leftEyeOpen = 0.9f,
            rightEyeOpen = 0.9f,
            smiling = 0.1f,
            hasRequiredLandmarks = true,
            timestampMs = 100L,
        )
        assertEquals("NOT_IN_OVAL", analyzer.evaluate(tooFar).hintCode)

        val occluded = tooFar.copy(left = 140f, right = 340f, hasRequiredLandmarks = false)
        assertEquals("OCCLUDED", analyzer.evaluate(occluded).hintCode)

        val pitched = tooFar.copy(left = 140f, right = 340f, pitch = 22f)
        assertEquals("PITCH_HIGH", analyzer.evaluate(pitched).hintCode)
    }

    @Test
    fun `CameraAttestationCollector builds complete payload and detects emulator or virtual signatures`() {
        assertTrue(
            CameraAttestationCollector.isVirtualCameraSignature(
                cameraId = "obs_virtual_0",
                lensFacing = "FRONT",
                hardwareLevel = "FULL",
            ),
        )
        assertTrue(
            CameraAttestationCollector.isEmulatorSignature(
                fingerprint = "google/sdk_gphone64_x86_64/emu64xa:14",
                model = "sdk_gphone64_x86_64",
                manufacturer = "Google",
                brand = "google",
                device = "emu64xa",
                product = "sdk_gphone64_x86_64",
                hardware = "ranchu",
            ),
        )

        val profile = CameraHardwareProfile(
            cameraId = "1",
            lensFacing = "FRONT",
            hardwareLevel = "FULL",
            deviceType = "BUILT_IN_FRONT",
            isVirtualOrExternal = false,
            availableCameraCount = 2,
            hasExternalCamera = false,
        )
        val payload = CameraAttestationCollector.buildAttestationPayloadFromInputs(
            profile = profile,
            frames = listOf(
                FrameSensorSample(1_000_000_000L, 16_000_000L, 200, 480, 640),
                FrameSensorSample(1_400_000_000L, 16_200_000L, 205, 1080, 1440),
            ),
            isEmulator = false,
            isDebuggerConnected = false,
            hookIndicators = emptyList(),
            captureMode = "CAMERA2_CAMERAX",
            capturedAtEpochMs = 1_796_299_600_000L,
        )

        assertEquals(1, payload["schemaVersion"])
        assertEquals("android", payload["platform"])
        assertEquals("FRONT", payload["lensFacing"])
        assertEquals(2, payload["frameCount"])
        assertEquals(listOf(1_000_000_000L, 1_400_000_000L), payload["sensorTimestampsNs"])
    }

    @Test
    fun `YuvToJpegConverter computes power of two inSampleSize and target dimensions`() {
        assertEquals(1, YuvToJpegConverter.computeInSampleSize(960, 1080))
        assertEquals(2, YuvToJpegConverter.computeInSampleSize(1920, 960))
        assertEquals(4, YuvToJpegConverter.computeInSampleSize(1920, 480))
        assertEquals(480 to 640, YuvToJpegConverter.computeTargetDimensions(960, 1280, 480))
    }

    @Test
    fun `LivenessAnalyzer rejects competing faces immediately with MULTIPLE_FACES`() {
        val analyzer = LivenessAnalyzer(listOf(ChallengeType.BLINK))
        val face = FaceFrameMetrics(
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
        val ev = analyzer.evaluate(face, hasCompetingFace = true)
        assertFalse(ev.inOval)
        assertEquals("MULTIPLE_FACES", ev.hintCode)
    }
}
