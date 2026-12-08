package com.senhong.ekyc_sdk.camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.view.Surface
import android.view.WindowManager
import androidx.annotation.OptIn
import androidx.camera.camera2.interop.Camera2CameraControl
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.Camera2Interop
import androidx.camera.camera2.interop.CaptureRequestOptions
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.senhong.ekyc_sdk.CameraModuleDelegate
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.abs

private data class VerificationBundle(
    val bestFrameJpegBytes: ByteArray,
    val bestFramePath: String,
    val auxFramesJpegBytes: List<ByteArray>,
    val burstFramesJpegBytes: List<ByteArray>,
    val completedChallenges: List<String>,
    val cameraAttestation: Map<String, Any>,
    val qualityTelemetry: Map<String, Any>,
)

/**
 * Native Android CameraX 1.6.2 + Camera2Interop + ML Kit 16.1.7 implementation of [CameraModuleDelegate].
 *
 * Eliminates Dart pixel loops, Samsung One UI NV21 SurfaceTexture black screens, and
 * `stopImageStream()` + `takePicture()` race conditions by using [TextureRegistry.SurfaceTextureEntry].
 */
class AndroidCameraModuleDelegate :
    CameraModuleDelegate,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private const val REQUEST_CAMERA_PERMISSION = 9421
        private const val ANALYSIS_INTERVAL_MS = 90L
        private const val DEFAULT_BEST_MAX_WIDTH = 1080
        private const val DEFAULT_AUX_MAX_WIDTH = 480
        internal const val MIN_WIDE_FRONT_ZOOM_RATIO = 0.65f

        /**
         * Uu tien goc rong tu nhien (minZoomRatio < 1.0f nhu 0.7x-0.85x tren camera truoc goc rong)
         * thay vi mac dinh bi crop 1.0x, nhung gioi han >= 0.65x de tranh meo mat fisheye.
         */
        internal fun resolvePreferredFrontZoomRatio(minZoomRatio: Float, lensFacing: Int): Float {
            if (lensFacing != CameraSelector.LENS_FACING_FRONT) return 1.0f
            if (!minZoomRatio.isFinite() || minZoomRatio >= 0.99f || minZoomRatio <= 0f) return 1.0f
            return minZoomRatio.coerceIn(MIN_WIDE_FRONT_ZOOM_RATIO, 1.0f)
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var textureRegistry: TextureRegistry? = null
    private var activity: Activity? = null

    private var eventSink: EventChannel.EventSink? = null
    private var analysisExecutor: ExecutorService = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-face-analysis")
    private var cameraProvider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var imageAnalysis: ImageAnalysis? = null
    private var imageCapture: ImageCapture? = null
    private var previewSurfaceEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var faceDetector: FaceDetector? = null
    private var attestationCollector: CameraAttestationCollector? = null
    private var fallbackLifecycleOwner: InternalLifecycleOwner? = null

    private var qualityConfig = FaceQualityConfig()
    private var livenessAnalyzer = LivenessAnalyzer(ChallengeType.defaultChallenges(), requiredStableNeutralFrames = 1)
    private val burstSelector = BurstFrameSelector()
    private var targetBestMaxWidth = DEFAULT_BEST_MAX_WIDTH
    private var targetAuxMaxWidth = DEFAULT_AUX_MAX_WIDTH
    private var preferredLensDirection = CameraSelector.LENS_FACING_FRONT

    @Volatile
    private var ekycSessionId: String? = null

    @Volatile
    private var playIntegrityToken: String? = null

    @Volatile
    private var lastMeteringAtMs = 0L

    @Volatile
    private var lastMeteringCenterX = -1f

    @Volatile
    private var lastMeteringCenterY = -1f

    @Volatile
    private var aeLockedForBurst = false

    @Volatile
    private var supportsAutofocus = false

    @Volatile
    private var latestQualityTelemetry: Map<String, Any> = emptyMap()

    private val streamActive = AtomicBoolean(false)
    private val processingFrame = AtomicBoolean(false)
    private val capturingBest = AtomicBoolean(false)
    private val sessionGeneration = AtomicLong(0L)
    private val brightnessSession = ScreenBrightnessSession()
    private var imageHelperExecutor: ExecutorService = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-face-helper")

    @Volatile
    private var currentSessionId: String? = null

    @Volatile
    private var activeEventStreamSessionId: String? = null

    @Volatile
    private var lastProcessedAtMs = 0L

    private val auxFramesJpeg = mutableListOf<ByteArray>()

    @Volatile
    private var pendingBundle: VerificationBundle? = null

    @Volatile
    private var pendingBundleCallback: MethodChannel.Result? = null

    @Volatile
    private var pendingPermissionCall: Pair<MethodCall, MethodChannel.Result>? = null

    override fun onAttachedToEngine(
        applicationContext: Context,
        binaryMessenger: BinaryMessenger,
        textureRegistry: TextureRegistry,
    ) {
        this.appContext = applicationContext
        this.textureRegistry = textureRegistry
        this.attestationCollector = CameraAttestationCollector(applicationContext)
        if (analysisExecutor.isShutdown) {
            analysisExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-face-analysis")
        }
        if (imageHelperExecutor.isShutdown) {
            imageHelperExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-face-helper")
        }
    }

    override fun onDetachedFromEngine() {
        releaseCameraResources()
        runCatching { analysisExecutor.shutdown() }
        runCatching { imageHelperExecutor.shutdown() }
        appContext = null
        textureRegistry = null
        attestationCollector = null
    }

    override fun onAttachedToActivity(activity: Activity) {
        this.activity = activity
        if (activity !is LifecycleOwner) {
            fallbackLifecycleOwner = InternalLifecycleOwner().apply { markResumed() }
        }
    }

    override fun onDetachedFromActivity() {
        restoreWindowBrightness()
        fallbackLifecycleOwner?.markDestroyed()
        fallbackLifecycleOwner = null
        activity = null
    }

    override fun onEventsListen(arguments: Any?, events: EventChannel.EventSink?) {
        activeEventStreamSessionId = arguments as? String
        eventSink = events
    }

    override fun onEventsCancel(arguments: Any?) {
        val cancelSessionId = arguments as? String
        if (cancelSessionId != null &&
            activeEventStreamSessionId != null &&
            cancelSessionId != activeEventStreamSessionId
        ) {
            return
        }
        activeEventStreamSessionId = null
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> handleInitialize(call, result)
            "startLivenessStream" -> handleStartLivenessStream(call, result)
            "stopStream" -> {
                streamActive.set(false)
                restoreWindowBrightness()
                result.success(true)
            }
            "captureVerificationBundle" -> handleCaptureVerificationBundle(result)
            "normalizeJpeg" -> handleNormalizeJpeg(call, result)
            "setTorch" -> handleSetTorch(call, result)
            "setScreenFillLight" -> handleSetScreenFillLight(call, result)
            "dispose" -> {
                val reqSessionId = call.argument<String>("sessionId")
                val activeId = currentSessionId
                if (reqSessionId == null || activeId == null || reqSessionId == activeId) {
                    releaseCameraResources()
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun handleNormalizeJpeg(call: MethodCall, result: MethodChannel.Result) {
        val raw = call.argument<ByteArray>("bytes")
        if (raw == null || raw.isEmpty()) {
            result.success(null)
            return
        }
        val maxWidth = (call.argument<Number>("maxWidth")?.toInt() ?: DEFAULT_BEST_MAX_WIDTH).coerceIn(240, 2160)
        val quality = (call.argument<Number>("quality")?.toInt() ?: 88).coerceIn(75, 95)
        imageHelperExecutor.execute {
            val normalized = runCatching {
                YuvToJpegConverter.normalizeJpegBytes(
                    rawJpeg = raw,
                    maxWidth = maxWidth,
                    fallbackRotation = 0,
                    quality = quality,
                ).jpegBytes
            }.getOrNull()
            mainHandler.post { result.success(normalized) }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CAMERA_PERMISSION) return false
        val pending = pendingPermissionCall ?: return false
        pendingPermissionCall = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pending.second.error(
                "camera_permission_denied",
                "Quyền truy cập Camera bị từ chối. Vui lòng cấp quyền để xác thực khuôn mặt.",
                null,
            )
            return true
        }
        startCameraInitialization(pending.first, pending.second)
        return true
    }

    private fun handleInitialize(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext
        if (ctx == null) {
            result.error("not_attached", "Camera plugin chưa được gắn vào Flutter engine", null)
            return
        }
        val permGranted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        if (!permGranted) {
            val act = activity
            if (act == null) {
                result.error("camera_permission_denied", "Thiếu quyền Camera và không có Activity để xin quyền", null)
                return
            }
            pendingPermissionCall = call to result
            ActivityCompat.requestPermissions(act, arrayOf(Manifest.permission.CAMERA), REQUEST_CAMERA_PERMISSION)
            return
        }
        startCameraInitialization(call, result)
    }

    @OptIn(ExperimentalCamera2Interop::class)
    private fun startCameraInitialization(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext ?: return
        val registry = textureRegistry ?: run {
            result.error("no_texture_registry", "TextureRegistry không khả dụng", null)
            return
        }
        val lifecycleOwner: LifecycleOwner = (activity as? LifecycleOwner)
            ?: fallbackLifecycleOwner
            ?: run {
                result.error("no_lifecycle_owner", "Không tìm thấy LifecycleOwner hợp lệ cho CameraX", null)
                return
            }

        releaseCameraResources()
        cleanupStaleTempSelfies(ctx)
        currentSessionId = call.argument<String>("sessionId")
        val generation = sessionGeneration.incrementAndGet()

        val lensArg = call.argument<String>("lensDirection")?.lowercase() ?: "front"
        preferredLensDirection = if (lensArg == "back") {
            CameraSelector.LENS_FACING_BACK
        } else {
            CameraSelector.LENS_FACING_FRONT
        }
        targetBestMaxWidth = (call.argument<Number>("targetMaxWidth")?.toInt() ?: DEFAULT_BEST_MAX_WIDTH)
            .coerceIn(480, 1920)
        targetAuxMaxWidth = (call.argument<Number>("auxMaxWidth")?.toInt() ?: DEFAULT_AUX_MAX_WIDTH)
            .coerceIn(240, 720)
        qualityConfig = FaceQualityConfig.fromMap(call.argument<Map<*, *>>("qualityConfig"))
        ekycSessionId = call.argument<String>("ekycSessionId")?.takeIf { it.isNotBlank() }
        playIntegrityToken = call.argument<String>("playIntegrityToken")?.takeIf { it.isNotBlank() }
        val challenges = parseChallenges(call.argument<List<*>>("challenges"))
        livenessAnalyzer = LivenessAnalyzer(challenges, requiredStableNeutralFrames = qualityConfig.requiredStableFrames)
        burstSelector.clear()
        latestQualityTelemetry = emptyMap()
        lastMeteringAtMs = 0L
        lastMeteringCenterX = -1f
        lastMeteringCenterY = -1f
        aeLockedForBurst = false
        synchronized(auxFramesJpeg) { auxFramesJpeg.clear() }
        pendingBundle = null
        pendingBundleCallback = null
        capturingBest.set(false)
        processingFrame.set(false)
        streamActive.set(false)

        val collector = attestationCollector ?: CameraAttestationCollector(ctx).also { attestationCollector = it }
        collector.resetSession()

        if (analysisExecutor.isShutdown) {
            analysisExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-face-analysis")
        }
        faceDetector = FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
                .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
                .build(),
        )

        val providerFuture = ProcessCameraProvider.getInstance(ctx)
        providerFuture.addListener(
            {
                if (generation != sessionGeneration.get()) {
                    mainHandler.post {
                        result.error("camera_disposed", "Phiên camera đã bị hủy trước khi hoàn tất khởi tạo", null)
                    }
                    return@addListener
                }
                try {
                    val provider = providerFuture.get()
                    if (generation != sessionGeneration.get()) {
                        result.error("camera_disposed", "Phiên camera đã bị hủy trước khi bind", null)
                        return@addListener
                    }
                    cameraProvider = provider

                    val selector = resolveCameraSelector(provider, preferredLensDirection)
                    val textureEntry = registry.createSurfaceTexture()
                    previewSurfaceEntry = textureEntry

                    val analysisResSelector = ResolutionSelector.Builder()
                        .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(960, 720),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()

                    val previewBuilder = Preview.Builder()
                        .setResolutionSelector(analysisResSelector)

                    val previewExtender = Camera2Interop.Extender(previewBuilder)
                    previewExtender.setCaptureRequestOption(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
                    previewExtender.setCaptureRequestOption(CaptureRequest.CONTROL_EFFECT_MODE, CaptureRequest.CONTROL_EFFECT_MODE_OFF)
                    previewExtender.setSessionCaptureCallback(
                        object : CameraCaptureSession.CaptureCallback() {
                            override fun onCaptureCompleted(
                                session: CameraCaptureSession,
                                request: CaptureRequest,
                                captureResult: TotalCaptureResult,
                            ) {
                                collector.onCaptureCompleted(
                                    timestampNs = captureResult.get(CaptureResult.SENSOR_TIMESTAMP),
                                    exposureTimeNs = captureResult.get(CaptureResult.SENSOR_EXPOSURE_TIME),
                                    iso = captureResult.get(CaptureResult.SENSOR_SENSITIVITY),
                                )
                            }
                        },
                    )

                    val preview = previewBuilder.build()
                    preview.setSurfaceProvider(ContextCompat.getMainExecutor(ctx)) { request ->
                        val resolution = request.resolution
                        val st = textureEntry.surfaceTexture()
                        st.setDefaultBufferSize(resolution.width, resolution.height)
                        val surface = Surface(st)
                        previewSurface?.release()
                        previewSurface = surface
                        request.provideSurface(surface, ContextCompat.getMainExecutor(ctx)) {
                            surface.release()
                            if (previewSurface === surface) {
                                previewSurface = null
                            }
                        }
                    }

                    val analysis = ImageAnalysis.Builder()
                        .setResolutionSelector(analysisResSelector)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                        .build()
                    analysis.setAnalyzer(SafeTaskExecutor.wrap(analysisExecutor)) { imageProxy ->
                        handleAnalyzedFrame(imageProxy, generation)
                    }
                    imageAnalysis = analysis

                    val captureResSelector = ResolutionSelector.Builder()
                        .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(1280, 960),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()
                    val capture = ImageCapture.Builder()
                        .setResolutionSelector(captureResSelector)
                        .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                        .build()

                    provider.unbindAll()
                    val boundCamera = try {
                        imageCapture = capture
                        provider.bindToLifecycle(
                            lifecycleOwner,
                            selector,
                            preview,
                            analysis,
                            capture,
                        )
                    } catch (_: IllegalArgumentException) {
                        // Thiết bị Camera2 LEGACY/LIMITED không hỗ trợ đồng thời Preview + Analysis + ImageCapture:
                        // Fallback sang Preview + Analysis; ảnh bestFrame lấy từ snapshot phân giải cao của ImageAnalysis.
                        imageCapture = null
                        provider.unbindAll()
                        provider.bindToLifecycle(
                            lifecycleOwner,
                            selector,
                            preview,
                            analysis,
                        )
                    }
                    camera = boundCamera

                    val cam2Info = runCatching { Camera2CameraInfo.from(boundCamera.cameraInfo) }.getOrNull()
                    val cameraId = cam2Info?.cameraId
                    val minFocusDist = runCatching {
                        cam2Info?.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_MINIMUM_FOCUS_DISTANCE)
                    }.getOrNull() ?: 0f
                    supportsAutofocus = minFocusDist > 0f

                    val minZoomFromState = boundCamera.cameraInfo.zoomState.value?.minZoomRatio
                    val minZoomFromHal = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                        runCatching {
                            cam2Info?.getCameraCharacteristic(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)?.lower
                        }.getOrNull()
                    } else {
                        null
                    }
                    val detectedMinZoom = minZoomFromState ?: minZoomFromHal ?: 1.0f
                    val appliedZoom = resolvePreferredFrontZoomRatio(detectedMinZoom, preferredLensDirection)
                    if (appliedZoom < 0.99f) {
                        runCatching { boundCamera.cameraControl.setZoomRatio(appliedZoom) }
                    }
                    // Tang do sang man hinh va giu man hinh luon sang ngay khi mo camera
                    boostWindowBrightnessForStream()

                    val profile = collector.inspectSelectedCamera(cameraId)
                    val sensorRotation = boundCamera.cameraInfo.sensorRotationDegrees
                    val resolutionInfo = preview.resolutionInfo?.resolution ?: analysis.resolutionInfo?.resolution
                    val rawW = resolutionInfo?.width ?: 960
                    val rawH = resolutionInfo?.height ?: 720
                    val portrait = sensorRotation == 90 || sensorRotation == 270
                    val previewW = if (portrait) minOf(rawW, rawH) else maxOf(rawW, rawH)
                    val previewH = if (portrait) maxOf(rawW, rawH) else minOf(rawW, rawH)

                    result.success(
                        linkedMapOf<String, Any>(
                            "textureId" to textureEntry.id(),
                            "previewWidth" to previewW,
                            "previewHeight" to previewH,
                            "sensorOrientation" to sensorRotation,
                            "cameraId" to profile.cameraId,
                            "lensFacing" to profile.lensFacing,
                            "hardwareLevel" to profile.hardwareLevel,
                            "isMirrored" to false,
                            "zoomRatio" to appliedZoom.toDouble(),
                            "minZoomRatio" to detectedMinZoom.toDouble(),
                        ),
                    )
                } catch (e: Exception) {
                    releaseCameraResources()
                    result.error("camera_init_failed", e.message ?: "Không thể khởi động CameraX", null)
                }
            },
            ContextCompat.getMainExecutor(ctx),
        )
    }

    private fun resolveCameraSelector(provider: ProcessCameraProvider, preferred: Int): CameraSelector {
        val candidate = CameraSelector.Builder().requireLensFacing(preferred).build()
        return if (runCatching { provider.hasCamera(candidate) }.getOrDefault(false)) {
            candidate
        } else {
            CameraSelector.DEFAULT_BACK_CAMERA
        }
    }

    private fun handleStartLivenessStream(call: MethodCall, result: MethodChannel.Result) {
        val argChallenges = call.argument<List<*>>("challenges")
        val challenges = if (argChallenges != null) {
            parseChallenges(argChallenges)
        } else {
            livenessAnalyzer.challenges
        }
        call.argument<Map<*, *>>("qualityConfig")?.let {
            qualityConfig = FaceQualityConfig.fromMap(it)
        }
        call.argument<String>("ekycSessionId")?.takeIf { it.isNotBlank() }?.let { ekycSessionId = it }
        call.argument<String>("playIntegrityToken")?.takeIf { it.isNotBlank() }?.let { playIntegrityToken = it }
        livenessAnalyzer = LivenessAnalyzer(
            challengesInput = challenges,
            requiredStableNeutralFrames = qualityConfig.requiredStableFrames,
            minChallengeStableFrames = qualityConfig.minChallengeStableFrames,
        )
        burstSelector.clear()
        latestQualityTelemetry = emptyMap()
        setAeLock(false)
        synchronized(auxFramesJpeg) { auxFramesJpeg.clear() }
        pendingBundle = null
        capturingBest.set(false)
        processingFrame.set(false)
        attestationCollector?.resetSession()
        val camId = runCatching { camera?.let { Camera2CameraInfo.from(it.cameraInfo).cameraId } }.getOrNull()
        attestationCollector?.inspectSelectedCamera(camId)
        boostWindowBrightnessForStream()
        streamActive.set(true)
        result.success(true)
    }

    private fun handleSetTorch(call: MethodCall, result: MethodChannel.Result) {
        val enabled = call.argument<Boolean>("enabled") ?: false
        val cam = camera
        if (cam == null) {
            result.success(false)
            return
        }
        runCatching { cam.cameraControl.enableTorch(enabled) }
        result.success(true)
    }

    private fun handleSetScreenFillLight(call: MethodCall, result: MethodChannel.Result) {
        val enabled = call.argument<Boolean>("enabled") ?: false
        val act = activity
        if (act == null) {
            result.success(false)
            return
        }
        val apply = Runnable {
            val win = act.window ?: return@Runnable
            val lp = win.attributes
            val target = synchronized(brightnessSession) {
                brightnessSession.onManualFillLightChanged(enabled, lp.screenBrightness)
            }
            if (target != null && lp.screenBrightness != target) {
                lp.screenBrightness = target
                win.attributes = lp
            }
            if (enabled) {
                win.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            apply.run()
        } else {
            mainHandler.post(apply)
        }
        result.success(true)
    }

    private fun handleCaptureVerificationBundle(result: MethodChannel.Result) {
        val ready = pendingBundle
        if (ready != null) {
            result.success(bundleToMap(ready))
            return
        }
        if (capturingBest.get()) {
            pendingBundleCallback?.error("cancelled_by_new_request", "Đã thay thế bởi yêu cầu thu ảnh mới", null)
            pendingBundleCallback = result
            return
        }
        val capture = imageCapture
        if (capture == null && camera == null) {
            result.error("camera_not_initialized", "Camera chưa sẵn sàng để chụp ảnh xác thực", null)
            return
        }
        if (capture == null) {
            result.error("capture_pending", "Vui lòng giữ yên khuôn mặt trong khung bầu dục để hoàn tất chụp ảnh", null)
            return
        }
        pendingBundleCallback?.error("cancelled_by_new_request", "Đã thay thế bởi yêu cầu thu ảnh mới", null)
        pendingBundleCallback = result
        capturingBest.set(true)
        triggerBestFrameCapture(fallbackImageProxy = null, generation = sessionGeneration.get())
    }

    @OptIn(androidx.camera.core.ExperimentalGetImage::class)
    private fun handleAnalyzedFrame(imageProxy: ImageProxy, generation: Long) {
        if (!streamActive.get() || capturingBest.get() || generation != sessionGeneration.get()) {
            imageProxy.close()
            return
        }
        val nowMs = System.currentTimeMillis()
        if (nowMs - lastProcessedAtMs < ANALYSIS_INTERVAL_MS || !processingFrame.compareAndSet(false, true)) {
            imageProxy.close()
            return
        }
        lastProcessedAtMs = nowMs

        val mediaImage = imageProxy.image
        val detector = faceDetector
        val bgExecutor = analysisExecutor
        if (mediaImage == null || detector == null || bgExecutor.isShutdown) {
            processingFrame.set(false)
            imageProxy.close()
            return
        }

        val frameClosed = AtomicBoolean(false)
        fun releaseProxyOnce() {
            if (frameClosed.compareAndSet(false, true)) {
                processingFrame.set(false)
                runCatching { imageProxy.close() }
            }
        }
        val safeBgExecutor = SafeTaskExecutor.wrap(bgExecutor) { releaseProxyOnce() }

        val rotation = imageProxy.imageInfo.rotationDegrees
        val isRotated = rotation == 90 || rotation == 270
        val previewW = if (isRotated) imageProxy.height else imageProxy.width
        val previewH = if (isRotated) imageProxy.width else imageProxy.height
        val inputImage = try {
            InputImage.fromMediaImage(mediaImage, rotation)
        } catch (_: Exception) {
            releaseProxyOnce()
            return
        }

        try {
            detector.process(inputImage)
                .addOnSuccessListener(safeBgExecutor) { faces ->
                    try {
                        if (generation != sessionGeneration.get()) return@addOnSuccessListener
                        val primary = LivenessAnalyzer.selectPrimaryFace(faces, previewW, previewH)
                        val hasCompeting = LivenessAnalyzer.hasCompetingFace(faces, primary)
                        val metrics = primary?.let {
                            LivenessAnalyzer.toMetrics(it, previewW, previewH, System.currentTimeMillis())
                        }
                        val quality = if (primary != null && metrics != null) {
                            val leftOpen = metrics.leftEyeOpen ?: 1.0f
                            val rightOpen = metrics.rightEyeOpen ?: 1.0f
                            val eyeAvg = (leftOpen + rightOpen) / 2.0f
                            val q = FaceFrameQualityAnalyzer.analyzeImageProxy(
                                image = imageProxy,
                                faceBox = primary.boundingBox,
                                yaw = metrics.yaw,
                                pitch = metrics.pitch,
                                roll = metrics.roll,
                                eyeOpenAvg = eyeAvg,
                                config = qualityConfig,
                            )
                            latestQualityTelemetry = linkedMapOf(
                                "sharpnessScore" to q.sharpnessScore,
                                "meanBrightness" to q.meanBrightness,
                                "symmetryDiff" to q.symmetryDiff,
                                "highlightRatio" to q.highlightRatio,
                                "shadowRatio" to q.shadowRatio,
                                "compositeScore" to q.compositeScore,
                                "deviceModel" to Build.MODEL.orEmpty(),
                            )
                            triggerFaceMeteringIfNeeded(metrics, previewW, previewH, nowMs)
                            q
                        } else {
                            null
                        }

                        val evaluation = livenessAnalyzer.evaluate(
                            metrics = metrics,
                            hasCompetingFace = hasCompeting,
                            quality = quality,
                        )
                        val effectiveMeanBrightness = quality?.meanBrightness
                            ?: FaceFrameQualityAnalyzer.measureCenterFrameBrightness(imageProxy)
                        maybeBoostWindowBrightness(evaluation.hintCode, effectiveMeanBrightness)

                        if (evaluation.stepJustPassed) {
                            captureAuxFrameIfNeeded(imageProxy)
                        }

                        if ((evaluation.hintCode == "HOLD_NEUTRAL" || evaluation.shouldCaptureBestFrame) &&
                            quality != null && quality.passed
                        ) {
                            setAeLock(true)
                            collectBurstCandidate(imageProxy, quality.compositeScore)
                        }

                        if (evaluation.shouldCaptureBestFrame && capturingBest.compareAndSet(false, true)) {
                            streamActive.set(false)
                            val capturedNewAux = if (synchronized(auxFramesJpeg) { auxFramesJpeg.isEmpty() }) {
                                captureAuxFrameIfNeeded(imageProxy)
                            } else {
                                false
                            }
                            emitEvaluationEvent(evaluation, effectiveMeanBrightness)
                            val burstSelected = burstSelector.selectBestAndBurst(maxBurstExtras = 2)
                            val fallbackSnapshot = burstSelected?.best?.let {
                                EncodedJpegResult(it.jpegBytes, it.width, it.height)
                            } ?: runCatching {
                                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetBestMaxWidth, quality = 93)
                            }.getOrNull()
                            releaseProxyOnce()
                            triggerBestFrameCapture(
                                fallbackImageProxy = fallbackSnapshot,
                                generation = generation,
                                fallbackReusedCurrentAuxFrame = capturedNewAux,
                            )
                            return@addOnSuccessListener
                        }

                        emitEvaluationEvent(evaluation, effectiveMeanBrightness)
                    } finally {
                        releaseProxyOnce()
                    }
                }
                .addOnFailureListener(safeBgExecutor) {
                    releaseProxyOnce()
                }
                .addOnCanceledListener(safeBgExecutor) {
                    releaseProxyOnce()
                }
        } catch (_: Exception) {
            releaseProxyOnce()
        }
    }

    private fun captureAuxFrameIfNeeded(imageProxy: ImageProxy): Boolean {
        synchronized(auxFramesJpeg) {
            if (auxFramesJpeg.size >= 3) return false
        }
        val encoded = runCatching {
            YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetAuxMaxWidth, quality = 86)
        }.getOrNull() ?: return false

        synchronized(auxFramesJpeg) {
            if (auxFramesJpeg.size < 3) {
                auxFramesJpeg.add(encoded.jpegBytes)
                attestationCollector?.recordCapturedFrame(
                    width = encoded.width,
                    height = encoded.height,
                    frameSha256 = CameraAttestationCollector.sha256Hex(encoded.jpegBytes),
                )
                return true
            }
        }
        return false
    }

    private fun collectBurstCandidate(imageProxy: ImageProxy, qualityScore: Double) {
        val encoded = runCatching {
            YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetBestMaxWidth, quality = 93)
        }.getOrNull() ?: return
        val meta = attestationCollector?.latestSensorMetadata()
        burstSelector.add(
            BurstCandidate(
                jpegBytes = encoded.jpegBytes,
                width = encoded.width,
                height = encoded.height,
                qualityScore = qualityScore,
                sensorTimestampNs = meta?.first,
                exposureTimeNs = meta?.second,
                iso = meta?.third,
            ),
        )
    }

    private fun triggerFaceMeteringIfNeeded(
        metrics: FaceFrameMetrics,
        previewW: Int,
        previewH: Int,
        nowMs: Long,
    ) {
        val cam = camera ?: return
        if (previewW <= 0 || previewH <= 0) return
        val rawNx = metrics.centerX / previewW.toFloat()
        val nx = (if (preferredLensDirection == CameraSelector.LENS_FACING_FRONT) 1.0f - rawNx else rawNx)
            .coerceIn(0.1f, 0.9f)
        val ny = (metrics.centerY / previewH.toFloat()).coerceIn(0.1f, 0.9f)
        val moved = lastMeteringCenterX < 0f ||
            abs(nx - lastMeteringCenterX) > 0.14f ||
            abs(ny - lastMeteringCenterY) > 0.14f
        if (!moved || (nowMs - lastMeteringAtMs) < 1800L) return

        lastMeteringAtMs = nowMs
        lastMeteringCenterX = nx
        lastMeteringCenterY = ny
        runCatching {
            val factory = SurfaceOrientedMeteringPointFactory(1.0f, 1.0f)
            val point = factory.createPoint(nx, ny)
            val flags = if (supportsAutofocus) {
                FocusMeteringAction.FLAG_AF or FocusMeteringAction.FLAG_AE
            } else {
                FocusMeteringAction.FLAG_AE
            }
            val action = FocusMeteringAction.Builder(point, flags)
                .setAutoCancelDuration(4, TimeUnit.SECONDS)
                .build()
            cam.cameraControl.startFocusAndMetering(action)
        }
    }

    @OptIn(ExperimentalCamera2Interop::class)
    private fun setAeLock(locked: Boolean) {
        if (aeLockedForBurst == locked) return
        val cam = camera ?: return
        aeLockedForBurst = locked
        runCatching {
            val opts = CaptureRequestOptions.Builder()
                .setCaptureRequestOption(CaptureRequest.CONTROL_AE_LOCK, locked)
                .build()
            Camera2CameraControl.from(cam.cameraControl).setCaptureRequestOptions(opts)
        }
    }

    private fun triggerBestFrameCapture(
        fallbackImageProxy: EncodedJpegResult?,
        generation: Long,
        fallbackReusedCurrentAuxFrame: Boolean = false,
    ) {
        if (generation != sessionGeneration.get()) return
        val capture = imageCapture
        val executor = analysisExecutor
        if (capture == null || executor.isShutdown) {
            if (fallbackImageProxy != null) {
                finalizeBundle(
                    bestEncoded = fallbackImageProxy,
                    generation = generation,
                    skipDuplicateTimestamp = fallbackReusedCurrentAuxFrame,
                )
            } else {
                handleBestCaptureFailure()
            }
            return
        }

        val safeCaptureExecutor = SafeTaskExecutor.wrap(executor) {
            if (fallbackImageProxy != null) {
                finalizeBundle(
                    bestEncoded = fallbackImageProxy,
                    generation = generation,
                    skipDuplicateTimestamp = fallbackReusedCurrentAuxFrame,
                )
            } else {
                handleBestCaptureFailure()
            }
        }
        capture.takePicture(
            safeCaptureExecutor,
            object : ImageCapture.OnImageCapturedCallback() {
                override fun onCaptureSuccess(image: ImageProxy) {
                    val encoded = try {
                        YuvToJpegConverter.imageProxyToJpeg(
                            image = image,
                            maxWidth = targetBestMaxWidth,
                            quality = 92,
                        )
                    } catch (_: Exception) {
                        null
                    } finally {
                        image.close()
                    }
                    if (encoded != null) {
                        val meta = attestationCollector?.latestSensorMetadata()
                        burstSelector.add(
                            BurstCandidate(
                                jpegBytes = encoded.jpegBytes,
                                width = encoded.width,
                                height = encoded.height,
                                qualityScore = 0.95,
                                sensorTimestampNs = meta?.first,
                                exposureTimeNs = meta?.second,
                                iso = meta?.third,
                            ),
                        )
                        val selected = burstSelector.selectBestAndBurst(maxBurstExtras = 2)
                        val bestToUse = selected?.best?.let {
                            EncodedJpegResult(it.jpegBytes, it.width, it.height)
                        } ?: encoded
                        finalizeBundle(bestToUse, generation = generation, skipDuplicateTimestamp = false)
                    } else if (fallbackImageProxy != null) {
                        finalizeBundle(
                            fallbackImageProxy,
                            generation = generation,
                            skipDuplicateTimestamp = fallbackReusedCurrentAuxFrame,
                        )
                    } else {
                        handleBestCaptureFailure()
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    if (fallbackImageProxy != null) {
                        finalizeBundle(
                            fallbackImageProxy,
                            generation = generation,
                            skipDuplicateTimestamp = fallbackReusedCurrentAuxFrame,
                        )
                    } else {
                        handleBestCaptureFailure()
                    }
                }
            },
        )
    }

    private fun finalizeBundle(
        bestEncoded: EncodedJpegResult,
        generation: Long,
        skipDuplicateTimestamp: Boolean,
    ) {
        if (generation != sessionGeneration.get()) return
        val ctx = appContext
        val bestFile = if (ctx != null) {
            File(ctx.cacheDir, "ekyc_best_${System.currentTimeMillis()}.jpg").apply {
                writeBytes(bestEncoded.jpegBytes)
            }
        } else {
            null
        }
        val collector = attestationCollector
        if (!skipDuplicateTimestamp) {
            collector?.recordCapturedFrame(
                width = bestEncoded.width,
                height = bestEncoded.height,
                frameSha256 = CameraAttestationCollector.sha256Hex(bestEncoded.jpegBytes),
            )
        }
        setAeLock(false)
        val attestation = collector?.buildAttestationPayload(
            captureMode = "CAMERA2_CAMERAX",
            sessionId = ekycSessionId ?: currentSessionId,
            playIntegrityToken = playIntegrityToken,
        ) ?: emptyMap()

        val auxCopy = synchronized(auxFramesJpeg) { auxFramesJpeg.toList() }
        val burstSelection = burstSelector.selectBestAndBurst(maxBurstExtras = 2)
        val burstExtras = burstSelection?.burstExtras?.map { it.jpegBytes } ?: emptyList()
        val telemetry = LinkedHashMap(latestQualityTelemetry).apply {
            put("burstCandidatesCount", burstSelection?.totalCandidatesSeen ?: 0)
            put("burstExtrasCount", burstExtras.size)
        }
        val completed = livenessAnalyzer.completedChallengeWireNames()
        livenessAnalyzer.markCaptureCompleted()

        val bundle = VerificationBundle(
            bestFrameJpegBytes = bestEncoded.jpegBytes,
            bestFramePath = bestFile?.absolutePath.orEmpty(),
            auxFramesJpegBytes = auxCopy,
            burstFramesJpegBytes = burstExtras,
            completedChallenges = completed,
            cameraAttestation = attestation,
            qualityTelemetry = telemetry,
        )
        pendingBundle = bundle
        capturingBest.set(false)

        mainHandler.post {
            val awaiting = pendingBundleCallback
            pendingBundleCallback = null
            awaiting?.success(bundleToMap(bundle))

            eventSink?.success(
                linkedMapOf<String, Any?>(
                    "faceDetected" to true,
                    "inOval" to true,
                    "hintCode" to "COMPLETED",
                    "hintMessage" to "Đã thu nhận ảnh sinh trắc học",
                    "stepNumber" to livenessAnalyzer.challenges.size,
                    "totalSteps" to livenessAnalyzer.challenges.size,
                    "progress" to 1.0,
                    "currentChallenge" to null,
                    "completedChallenges" to completed,
                    "stepJustPassed" to false,
                    "isCompleted" to true,
                ),
            )
        }
    }

    private fun handleBestCaptureFailure() {
        capturingBest.set(false)
        setAeLock(false)
        livenessAnalyzer.revertCaptureFailure(System.currentTimeMillis())
        streamActive.set(true)
        mainHandler.post {
            val awaiting = pendingBundleCallback
            pendingBundleCallback = null
            awaiting?.error("capture_failed", "Chụp ảnh chân dung chưa thành công, vui lòng thử lại", null)
            eventSink?.success(
                linkedMapOf<String, Any?>(
                    "faceDetected" to true,
                    "inOval" to true,
                    "hintCode" to "CAPTURE_FAILED",
                    "hintMessage" to "Chụp ảnh chưa thành công. Vui lòng nhìn thẳng camera và giữ máy ổn định để thử lại.",
                    "stepNumber" to livenessAnalyzer.challenges.size,
                    "totalSteps" to livenessAnalyzer.challenges.size,
                    "progress" to 1.0,
                    "currentChallenge" to null,
                    "completedChallenges" to livenessAnalyzer.completedChallengeWireNames(),
                    "stepJustPassed" to false,
                    "isCompleted" to false,
                ),
            )
        }
    }

    private fun emitEvaluationEvent(ev: FrameEvaluation, meanBrightness: Double? = null) {
        mainHandler.post {
            eventSink?.success(
                linkedMapOf<String, Any?>(
                    "faceDetected" to ev.faceDetected,
                    "inOval" to ev.inOval,
                    "hintCode" to ev.hintCode,
                    "hintMessage" to ev.hintMessage,
                    "stepNumber" to ev.stepNumber,
                    "totalSteps" to ev.totalSteps,
                    "progress" to ev.progress,
                    "currentChallenge" to ev.currentChallenge,
                    "completedChallenges" to ev.completedChallenges,
                    "pitch" to ev.pitch,
                    "roll" to ev.roll,
                    "yaw" to ev.yaw,
                    "meanBrightness" to meanBrightness,
                    "stepJustPassed" to ev.stepJustPassed,
                    "isCompleted" to ev.isCompleted,
                ),
            )
        }
    }

    private fun bundleToMap(bundle: VerificationBundle): Map<String, Any> = linkedMapOf(
        "bestFrameJpegBytes" to bundle.bestFrameJpegBytes,
        "bestFramePath" to bundle.bestFramePath,
        "auxFramesJpegBytes" to bundle.auxFramesJpegBytes,
        "burstFramesJpegBytes" to bundle.burstFramesJpegBytes,
        "completedChallenges" to bundle.completedChallenges,
        "cameraAttestation" to bundle.cameraAttestation,
        "qualityTelemetry" to bundle.qualityTelemetry,
    )

    private fun parseChallenges(raw: List<*>?): List<ChallengeType> {
        if (raw == null || raw.isEmpty()) return ChallengeType.defaultChallenges()
        val parsed = raw.mapNotNull { it?.toString()?.let(ChallengeType::fromWire) }
        return if (parsed.isNotEmpty()) parsed else listOf(ChallengeType.BLINK)
    }

    private fun boostWindowBrightnessForStream() {
        val act = activity ?: return
        val apply = Runnable {
            val win = act.window ?: return@Runnable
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
        if (Looper.myLooper() == Looper.getMainLooper()) {
            apply.run()
        } else {
            mainHandler.post(apply)
        }
    }

    private fun maybeBoostWindowBrightness(hintCode: String?, meanBrightness: Double?) {
        val target = synchronized(brightnessSession) {
            brightnessSession.onFrameHint(hintCode)
                ?: brightnessSession.onFrameBrightness(meanBrightness)
        } ?: return
        val act = activity ?: return
        mainHandler.post {
            val win = act.window ?: return@post
            val lp = win.attributes
            if (lp.screenBrightness != target) {
                lp.screenBrightness = target
                win.attributes = lp
            }
        }
    }

    private fun restoreWindowBrightness() {
        val restore = synchronized(brightnessSession) {
            brightnessSession.onRestoreRequested()
        }
        val act = activity ?: return
        val apply = Runnable {
            val win = act.window ?: return@Runnable
            win.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            if (restore != null) {
                val lp = win.attributes
                if (lp.screenBrightness != restore) {
                    lp.screenBrightness = restore
                    win.attributes = lp
                }
            }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            apply.run()
        } else {
            mainHandler.post(apply)
        }
    }

    private fun releaseCameraResources() {
        restoreWindowBrightness()
        sessionGeneration.incrementAndGet()
        currentSessionId = null
        streamActive.set(false)
        capturingBest.set(false)
        processingFrame.set(false)
        val pendingBundleCb = pendingBundleCallback
        pendingBundleCallback = null
        val pendingPermCb = pendingPermissionCall
        pendingPermissionCall = null
        mainHandler.post {
            runCatching {
                pendingBundleCb?.error("camera_disposed", "Camera đã đóng trước khi hoàn tất chụp ảnh", null)
            }
            runCatching {
                pendingPermCb?.second?.error("camera_disposed", "Camera đã đóng trong khi xin quyền", null)
            }
        }
        val oldDetector = faceDetector
        faceDetector = null

        val unbindBlock = Runnable {
            runCatching { imageAnalysis?.clearAnalyzer() }
            runCatching { cameraProvider?.unbindAll() }
            camera = null
            imageAnalysis = null
            imageCapture = null
            cameraProvider = null
            runCatching { previewSurface?.release() }
            previewSurface = null
            runCatching { previewSurfaceEntry?.release() }
            previewSurfaceEntry = null
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            unbindBlock.run()
        } else {
            mainHandler.post(unbindBlock)
        }
        SafeTaskExecutor.wrap(analysisExecutor).execute {
            runCatching { oldDetector?.close() }
        }
        pendingBundle = null
    }

    private fun cleanupStaleTempSelfies(ctx: Context) {
        runCatching {
            val cutoff = System.currentTimeMillis() - 30_000L
            ctx.cacheDir.listFiles { f ->
                f.name.startsWith("ekyc_best_") && f.name.endsWith(".jpg") && f.lastModified() < cutoff
            }?.forEach { it.delete() }
        }
    }

    private class InternalLifecycleOwner : LifecycleOwner {
        private val registry = LifecycleRegistry(this)
        override val lifecycle: Lifecycle get() = registry
        fun markResumed() {
            registry.currentState = Lifecycle.State.RESUMED
        }
        fun markDestroyed() {
            registry.currentState = Lifecycle.State.DESTROYED
        }
    }
}
