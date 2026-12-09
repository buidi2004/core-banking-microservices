package com.senhong.ekyc_sdk.camera

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Debug
import android.view.Display
import android.view.accessibility.AccessibilityManager
import java.io.File
import java.security.MessageDigest
import java.util.concurrent.CopyOnWriteArrayList

internal data class FrameSensorSample(
    val timestampNs: Long?,
    val exposureTimeNs: Long?,
    val iso: Int?,
    val width: Int,
    val height: Int,
    val frameSha256: String? = null,
)

internal data class CameraHardwareProfile(
    val cameraId: String,
    val lensFacing: String,
    val hardwareLevel: String,
    val deviceType: String,
    val isVirtualOrExternal: Boolean,
    val availableCameraCount: Int,
    val hasExternalCamera: Boolean,
)

/**
 * Collects authentic Android Camera2 hardware characteristics, per-frame HAL sensor
 * timestamps/exposure/ISO, and runtime anti-injection integrity signals.
 */
internal class CameraAttestationCollector(private val context: Context? = null) {

    @Volatile
    private var latestSensorTimestampNs: Long? = null

    @Volatile
    private var latestExposureTimeNs: Long? = null

    @Volatile
    private var latestIso: Int? = null

    @Volatile
    private var hardwareProfile: CameraHardwareProfile = CameraHardwareProfile(
        cameraId = "unknown",
        lensFacing = "UNKNOWN",
        hardwareLevel = "UNKNOWN",
        deviceType = "UNKNOWN",
        isVirtualOrExternal = false,
        availableCameraCount = 0,
        hasExternalCamera = false,
    )

    private val recordedFrames = CopyOnWriteArrayList<FrameSensorSample>()

    fun resetSession() {
        latestSensorTimestampNs = null
        latestExposureTimeNs = null
        latestIso = null
        recordedFrames.clear()
    }

    fun inspectSelectedCamera(cameraId: String?): CameraHardwareProfile {
        val ctx = context ?: return hardwareProfile
        val manager = runCatching {
            ctx.getSystemService(Context.CAMERA_SERVICE) as? CameraManager
        }.getOrNull() ?: return hardwareProfile

        val cameraIds = runCatching { manager.cameraIdList }.getOrNull() ?: emptyArray()
        var anyExternal = false
        for (id in cameraIds) {
            val chars = runCatching { manager.getCameraCharacteristics(id) }.getOrNull() ?: continue
            val facing = chars.get(CameraCharacteristics.LENS_FACING)
            val hwLevel = chars.get(CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL)
            if (facing == CameraCharacteristics.LENS_FACING_EXTERNAL ||
                hwLevel == CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_EXTERNAL
            ) {
                anyExternal = true
            }
        }

        val resolvedId = cameraId ?: cameraIds.firstOrNull { id ->
            val chars = runCatching { manager.getCameraCharacteristics(id) }.getOrNull()
            chars?.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_FRONT
        } ?: cameraIds.firstOrNull() ?: "unknown"

        val selectedChars = runCatching { manager.getCameraCharacteristics(resolvedId) }.getOrNull()
        val facingInt = selectedChars?.get(CameraCharacteristics.LENS_FACING)
        val hwInt = selectedChars?.get(CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL)

        val facingStr = mapLensFacing(facingInt)
        val hwStr = mapHardwareLevel(hwInt)
        val isVirtualOrExternal = isVirtualCameraSignature(
            cameraId = resolvedId,
            lensFacing = facingStr,
            hardwareLevel = hwStr,
        )

        val profile = CameraHardwareProfile(
            cameraId = resolvedId,
            lensFacing = facingStr,
            hardwareLevel = hwStr,
            deviceType = if (facingStr == "FRONT" && !isVirtualOrExternal) "BUILT_IN_FRONT" else "${facingStr}_CAMERA",
            isVirtualOrExternal = isVirtualOrExternal,
            availableCameraCount = cameraIds.size,
            hasExternalCamera = anyExternal,
        )
        hardwareProfile = profile
        return profile
    }

    fun onCaptureCompleted(timestampNs: Long?, exposureTimeNs: Long?, iso: Int?) {
        if (timestampNs != null && timestampNs > 0L) {
            latestSensorTimestampNs = timestampNs
        }
        if (exposureTimeNs != null && exposureTimeNs > 0L) {
            latestExposureTimeNs = exposureTimeNs
        }
        if (iso != null && iso > 0) {
            latestIso = iso
        }
    }

    fun latestSensorMetadata(): Triple<Long?, Long?, Int?> =
        Triple(latestSensorTimestampNs, latestExposureTimeNs, latestIso)

    fun recordCapturedFrame(
        width: Int,
        height: Int,
        fallbackClockNs: Long = System.nanoTime(),
        frameSha256: String? = null,
    ): FrameSensorSample {
        val ts = latestSensorTimestampNs ?: fallbackClockNs
        val lastTs = recordedFrames.lastOrNull()?.timestampNs
        // Avoid pushing duplicate identical timestamps when fallback uses the same sensor frame.
        val resolvedTs = if (lastTs != null && ts <= lastTs && latestSensorTimestampNs == null) {
            maxOf(fallbackClockNs, lastTs + 1_000_000L)
        } else {
            ts
        }
        val sample = FrameSensorSample(
            timestampNs = resolvedTs,
            exposureTimeNs = latestExposureTimeNs,
            iso = latestIso,
            width = width,
            height = height,
            frameSha256 = frameSha256,
        )
        if (lastTs == null || resolvedTs > lastTs) {
            recordedFrames.add(sample)
        }
        return sample
    }

    fun buildAttestationPayload(
        captureMode: String = "CAMERA2_CAMERAX",
        nowEpochMs: Long = System.currentTimeMillis(),
        sessionId: String? = null,
        playIntegrityToken: String? = null,
    ): Map<String, Any> {
        val hookIndicators = detectHookIndicators()
        val frames = recordedFrames.toList()
        return buildAttestationPayloadFromInputs(
            profile = hardwareProfile,
            frames = frames,
            isEmulator = isRunningOnEmulator(),
            isDebuggerConnected = isDebuggerAttached(),
            hookIndicators = hookIndicators,
            captureMode = captureMode,
            capturedAtEpochMs = nowEpochMs,
            sessionId = sessionId,
            virtualDisplayDetected = detectVirtualDisplay(),
            suspiciousAccessibilityServices = detectSuspiciousAccessibilityServices(),
            playIntegrityToken = playIntegrityToken,
        )
    }

    private fun detectVirtualDisplay(): Boolean {
        val ctx = context ?: return false
        return runCatching {
            val dm = ctx.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager ?: return false
            dm.displays.any { d ->
                d.displayId != Display.DEFAULT_DISPLAY &&
                    ((d.flags and Display.FLAG_PRESENTATION) != 0 ||
                        d.name.lowercase().let { n ->
                            n.contains("virtual") || n.contains("scrcpy") || n.contains("projection") || n.contains("mirror")
                        })
            }
        }.getOrDefault(false)
    }

    private fun detectSuspiciousAccessibilityServices(): List<String> {
        val ctx = context ?: return emptyList()
        return runCatching {
            val am = ctx.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager ?: return emptyList()
            val enabled = am.getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            enabled.mapNotNull { info ->
                val id = info.id ?: return@mapNotNull null
                val lower = id.lowercase()
                val isTrustedSystem = lower.startsWith("com.google.android.marvin.talkback") ||
                    lower.startsWith("com.android.talkback") ||
                    lower.startsWith("com.samsung.android.accessibility")
                if (isTrustedSystem) null else id
            }.take(5)
        }.getOrDefault(emptyList())
    }

    private fun isDebuggerAttached(): Boolean =
        runCatching { Debug.isDebuggerConnected() || Debug.waitingForDebugger() }.getOrDefault(false)

    private fun detectHookIndicators(): List<String> {
        val found = mutableListOf<String>()
        runCatching {
            val maps = File("/proc/self/maps")
            if (maps.canRead()) {
                maps.useLines { lines ->
                    val keywords = listOf(
                        "frida",
                        "xposed",
                        "lsposed",
                        "substrate",
                        "magisk",
                        "zygisk",
                        "riru",
                        "libvcam",
                        "/vcam",
                        "vcam.",
                        "virtualcam",
                        "v4l2loopback",
                        "obs-virtual",
                    )
                    for (line in lines) {
                        val lower = line.lowercase()
                        for (kw in keywords) {
                            if (lower.contains(kw) && !found.contains("proc_map:$kw")) {
                                found.add("proc_map:$kw")
                            }
                        }
                        if (found.size >= 5) break
                    }
                }
            }
        }
        return found
    }

    companion object {
        fun mapLensFacing(facing: Int?): String = when (facing) {
            CameraCharacteristics.LENS_FACING_FRONT -> "FRONT"
            CameraCharacteristics.LENS_FACING_BACK -> "BACK"
            CameraCharacteristics.LENS_FACING_EXTERNAL -> "EXTERNAL"
            else -> "UNKNOWN"
        }

        fun mapHardwareLevel(level: Int?): String = when (level) {
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_3 -> "LEVEL_3"
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_FULL -> "FULL"
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_LIMITED -> "LIMITED"
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_LEGACY -> "LEGACY"
            CameraCharacteristics.INFO_SUPPORTED_HARDWARE_LEVEL_EXTERNAL -> "EXTERNAL"
            else -> "UNKNOWN"
        }

        fun isVirtualCameraSignature(
            cameraId: String,
            lensFacing: String,
            hardwareLevel: String,
        ): Boolean {
            if (lensFacing.equals("EXTERNAL", ignoreCase = true) ||
                hardwareLevel.equals("EXTERNAL", ignoreCase = true)
            ) {
                return true
            }
            val lowerId = cameraId.lowercase()
            return lowerId.contains("virtual") ||
                lowerId.contains("vcam") ||
                lowerId.contains("obs") ||
                lowerId.contains("droidcam") ||
                lowerId.contains("iriun")
        }

        fun isRunningOnEmulator(): Boolean = isEmulatorSignature(
            fingerprint = Build.FINGERPRINT,
            model = Build.MODEL,
            manufacturer = Build.MANUFACTURER,
            brand = Build.BRAND,
            device = Build.DEVICE,
            product = Build.PRODUCT,
            hardware = Build.HARDWARE,
        )

        internal fun isEmulatorSignature(
            fingerprint: String?,
            model: String?,
            manufacturer: String?,
            brand: String?,
            device: String?,
            product: String?,
            hardware: String?,
        ): Boolean {
            val fp = fingerprint.orEmpty().lowercase()
            val mdl = model.orEmpty().lowercase()
            val mfg = manufacturer.orEmpty().lowercase()
            val brd = brand.orEmpty().lowercase()
            val dev = device.orEmpty().lowercase()
            val prd = product.orEmpty().lowercase()
            val hw = hardware.orEmpty().lowercase()

            return fp.startsWith("generic") ||
                fp.startsWith("unknown") ||
                fp.contains("vbox") ||
                fp.contains("test-keys") && (hw.contains("goldfish") || hw.contains("ranchu")) ||
                mdl.contains("google_sdk") ||
                mdl.contains("emulator") ||
                mdl.contains("android sdk built for") ||
                mfg.contains("genymotion") ||
                (brd.startsWith("generic") && dev.startsWith("generic")) ||
                prd.contains("sdk_gphone") ||
                prd.contains("emulator") ||
                prd.contains("simulator") ||
                hw.contains("goldfish") ||
                hw.contains("ranchu")
        }

        fun sha256Hex(bytes: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            return digest.joinToString("") { "%02x".format(it) }
        }

        fun computeFrameBindingDigest(
            sessionId: String?,
            timestampsNs: List<Long>,
            frameHashes: List<String>,
        ): String {
            val canonical = buildString {
                append(sessionId.orEmpty())
                append('|')
                append(timestampsNs.joinToString(","))
                append('|')
                append(frameHashes.joinToString(","))
            }
            return sha256Hex(canonical.toByteArray(Charsets.UTF_8))
        }

        internal fun buildAttestationPayloadFromInputs(
            profile: CameraHardwareProfile,
            frames: List<FrameSensorSample>,
            isEmulator: Boolean,
            isDebuggerConnected: Boolean,
            hookIndicators: List<String>,
            captureMode: String,
            capturedAtEpochMs: Long,
            sessionId: String? = null,
            virtualDisplayDetected: Boolean = false,
            suspiciousAccessibilityServices: List<String> = emptyList(),
            playIntegrityToken: String? = null,
        ): Map<String, Any> {
            val timestamps = frames.mapNotNull { it.timestampNs }
            val exposures = frames.mapNotNull { it.exposureTimeNs }
            val isos = frames.mapNotNull { it.iso }
            val widths = frames.map { it.width }
            val heights = frames.map { it.height }
            val frameHashes = frames.mapNotNull { it.frameSha256 }

            val out = linkedMapOf<String, Any>(
                "schemaVersion" to 1,
                "platform" to "android",
                "cameraId" to profile.cameraId,
                "lensFacing" to profile.lensFacing,
                "deviceType" to profile.deviceType,
                "hardwareLevel" to profile.hardwareLevel,
                "isVirtualOrExternal" to profile.isVirtualOrExternal,
                "isEmulator" to isEmulator,
                "isDebuggerConnected" to isDebuggerConnected,
                "suspiciousHooksDetected" to hookIndicators.isNotEmpty(),
                "hookIndicators" to hookIndicators,
                "virtualDisplayDetected" to virtualDisplayDetected,
                "suspiciousAccessibilityServices" to suspiciousAccessibilityServices,
                "availableCameraCount" to profile.availableCameraCount,
                "hasExternalCamera" to profile.hasExternalCamera,
                "captureMode" to captureMode,
                "capturedAtEpochMs" to capturedAtEpochMs,
                "frameCount" to frames.size,
                "sensorTimestampsNs" to timestamps,
                "exposureTimesNs" to exposures,
                "isoValues" to isos,
                "frameWidths" to widths,
                "frameHeights" to heights,
            )
            if (!sessionId.isNullOrBlank()) {
                out["sessionId"] = sessionId
            }
            if (frameHashes.isNotEmpty()) {
                out["frameHashes"] = frameHashes
                out["frameBindingDigest"] = computeFrameBindingDigest(sessionId, timestamps, frameHashes)
            }
            if (!playIntegrityToken.isNullOrBlank()) {
                out["playIntegrityToken"] = playIntegrityToken
            }
            return out
        }
    }
}
