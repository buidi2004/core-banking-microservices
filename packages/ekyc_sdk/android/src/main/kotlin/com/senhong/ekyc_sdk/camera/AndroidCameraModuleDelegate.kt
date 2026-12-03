package com.senhong.ekyc_sdk.camera

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CaptureRequest
import android.hardware.camera2.CaptureResult
import android.hardware.camera2.TotalCaptureResult
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.view.Surface
import androidx.annotation.OptIn
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.Camera2Interop
import androidx.camera.camera2.interop.ExperimentalCamera2Interop
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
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
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

private data class VerificationBundle(
    val bestFrameJpegBytes: ByteArray,
    val bestFramePath: String,
    val auxFramesJpegBytes: List<ByteArray>,
    val completedChallenges: List<String>,
    val cameraAttestation: Map<String, Any>,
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
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var textureRegistry: TextureRegistry? = null
    private var activity: Activity? = null

    private var eventSink: EventChannel.EventSink? = null
    private var analysisExecutor: ExecutorService? = null
    private var cameraProvider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var imageAnalysis: ImageAnalysis? = null
    private var imageCapture: ImageCapture? = null
    private var previewSurfaceEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var faceDetector: FaceDetector? = null
    private var attestationCollector: CameraAttestationCollector? = null
    private var fallbackLifecycleOwner: InternalLifecycleOwner? = null

    private var livenessAnalyzer = LivenessAnalyzer(ChallengeType.defaultChallenges())
    private var targetBestMaxWidth = DEFAULT_BEST_MAX_WIDTH
    private var targetAuxMaxWidth = DEFAULT_AUX_MAX_WIDTH
    private var preferredLensDirection = CameraSelector.LENS_FACING_FRONT

    private val streamActive = AtomicBoolean(false)
    private val processingFrame = AtomicBoolean(false)
    private val capturingBest = AtomicBoolean(false)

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
    }

    override fun onDetachedFromEngine() {
        releaseCameraResources()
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
        fallbackLifecycleOwner?.markDestroyed()
        fallbackLifecycleOwner = null
        activity = null
    }

    override fun onEventsListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onEventsCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> handleInitialize(call, result)
            "startLivenessStream" -> handleStartLivenessStream(call, result)
            "stopStream" -> {
                streamActive.set(false)
                result.success(true)
            }
            "captureVerificationBundle" -> handleCaptureVerificationBundle(result)
            "setTorch" -> handleSetTorch(call, result)
            "dispose" -> {
                releaseCameraResources()
                result.success(true)
            }
            else -> result.notImplemented()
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
        val challenges = parseChallenges(call.argument<List<*>>("challenges"))
        livenessAnalyzer = LivenessAnalyzer(challenges)
        synchronized(auxFramesJpeg) { auxFramesJpeg.clear() }
        pendingBundle = null
        pendingBundleCallback = null
        capturingBest.set(false)
        processingFrame.set(false)
        streamActive.set(false)

        val collector = attestationCollector ?: CameraAttestationCollector(ctx).also { attestationCollector = it }
        collector.resetSession()

        analysisExecutor = Executors.newSingleThreadExecutor()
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
                try {
                    val provider = providerFuture.get()
                    cameraProvider = provider

                    val selector = resolveCameraSelector(provider, preferredLensDirection)
                    val textureEntry = registry.createSurfaceTexture()
                    previewSurfaceEntry = textureEntry

                    val analysisResSelector = ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(960, 720),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()

                    val previewBuilder = Preview.Builder()
                        .setResolutionSelector(analysisResSelector)

                    Camera2Interop.Extender(previewBuilder).setSessionCaptureCallback(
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
                    analysis.setAnalyzer(analysisExecutor!!) { imageProxy ->
                        handleAnalyzedFrame(imageProxy)
                    }
                    imageAnalysis = analysis

                    val captureResSelector = ResolutionSelector.Builder()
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
                    imageCapture = capture

                    provider.unbindAll()
                    val boundCamera = provider.bindToLifecycle(
                        lifecycleOwner,
                        selector,
                        preview,
                        analysis,
                        capture,
                    )
                    camera = boundCamera

                    val cameraId = runCatching { Camera2CameraInfo.from(boundCamera.cameraInfo).cameraId }.getOrNull()
                    val profile = collector.inspectSelectedCamera(cameraId)
                    val sensorRotation = boundCamera.cameraInfo.sensorRotationDegrees
                    val resolutionInfo = analysis.resolutionInfo?.resolution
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
        livenessAnalyzer = LivenessAnalyzer(challenges)
        synchronized(auxFramesJpeg) { auxFramesJpeg.clear() }
        pendingBundle = null
        capturingBest.set(false)
        processingFrame.set(false)
        attestationCollector?.resetSession()
        val camId = runCatching { camera?.let { Camera2CameraInfo.from(it.cameraInfo).cameraId } }.getOrNull()
        attestationCollector?.inspectSelectedCamera(camId)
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

    private fun handleCaptureVerificationBundle(result: MethodChannel.Result) {
        val ready = pendingBundle
        if (ready != null) {
            result.success(bundleToMap(ready))
            return
        }
        if (capturingBest.get()) {
            pendingBundleCallback = result
            return
        }
        val capture = imageCapture
        if (capture == null) {
            result.error("camera_not_initialized", "Camera chưa sẵn sàng để chụp ảnh xác thực", null)
            return
        }
        pendingBundleCallback = result
        capturingBest.set(true)
        triggerBestFrameCapture(fallbackImageProxy = null)
    }

    @OptIn(androidx.camera.core.ExperimentalGetImage::class)
    private fun handleAnalyzedFrame(imageProxy: ImageProxy) {
        if (!streamActive.get() || capturingBest.get()) {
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
        if (mediaImage == null || detector == null) {
            processingFrame.set(false)
            imageProxy.close()
            return
        }

        val rotation = imageProxy.imageInfo.rotationDegrees
        val isRotated = rotation == 90 || rotation == 270
        val previewW = if (isRotated) imageProxy.height else imageProxy.width
        val previewH = if (isRotated) imageProxy.width else imageProxy.height
        val inputImage = InputImage.fromMediaImage(mediaImage, rotation)

        detector.process(inputImage)
            .addOnSuccessListener { faces ->
                try {
                    val primary = LivenessAnalyzer.selectPrimaryFace(faces, previewW, previewH)
                    val metrics = primary?.let {
                        LivenessAnalyzer.toMetrics(it, previewW, previewH, System.currentTimeMillis())
                    }
                    val evaluation = livenessAnalyzer.evaluate(metrics)

                    if (evaluation.stepJustPassed) {
                        captureAuxFrameIfNeeded(imageProxy)
                    }

                    if (evaluation.shouldCaptureBestFrame && capturingBest.compareAndSet(false, true)) {
                        streamActive.set(false)
                        if (synchronized(auxFramesJpeg) { auxFramesJpeg.isEmpty() }) {
                            captureAuxFrameIfNeeded(imageProxy)
                        }
                        emitEvaluationEvent(evaluation)
                        val fallbackSnapshot = runCatching {
                            YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetBestMaxWidth, quality = 92)
                        }.getOrNull()
                        triggerBestFrameCapture(fallbackSnapshot)
                        return@addOnSuccessListener
                    }

                    emitEvaluationEvent(evaluation)
                } finally {
                    processingFrame.set(false)
                    imageProxy.close()
                }
            }
            .addOnFailureListener {
                processingFrame.set(false)
                imageProxy.close()
            }
    }

    private fun captureAuxFrameIfNeeded(imageProxy: ImageProxy) {
        synchronized(auxFramesJpeg) {
            if (auxFramesJpeg.size >= 3) return
        }
        val encoded = runCatching {
            YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetAuxMaxWidth, quality = 86)
        }.getOrNull() ?: return

        synchronized(auxFramesJpeg) {
            if (auxFramesJpeg.size < 3) {
                auxFramesJpeg.add(encoded.jpegBytes)
                attestationCollector?.recordCapturedFrame(encoded.width, encoded.height)
            }
        }
    }

    private fun triggerBestFrameCapture(fallbackImageProxy: EncodedJpegResult?) {
        val capture = imageCapture
        val executor = analysisExecutor
        if (capture == null || executor == null) {
            if (fallbackImageProxy != null) {
                finalizeBundle(fallbackImageProxy)
            } else {
                handleBestCaptureFailure()
            }
            return
        }

        capture.takePicture(
            executor,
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
                        finalizeBundle(encoded)
                    } else if (fallbackImageProxy != null) {
                        finalizeBundle(fallbackImageProxy)
                    } else {
                        handleBestCaptureFailure()
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    if (fallbackImageProxy != null) {
                        finalizeBundle(fallbackImageProxy)
                    } else {
                        handleBestCaptureFailure()
                    }
                }
            },
        )
    }

    private fun finalizeBundle(bestEncoded: EncodedJpegResult) {
        val ctx = appContext
        val bestFile = if (ctx != null) {
            File(ctx.cacheDir, "ekyc_best_${System.currentTimeMillis()}.jpg").apply {
                writeBytes(bestEncoded.jpegBytes)
            }
        } else {
            null
        }
        val collector = attestationCollector
        collector?.recordCapturedFrame(bestEncoded.width, bestEncoded.height)
        val attestation = collector?.buildAttestationPayload(captureMode = "CAMERA2_CAMERAX") ?: emptyMap()

        val auxCopy = synchronized(auxFramesJpeg) { auxFramesJpeg.toList() }
        val completed = livenessAnalyzer.completedChallengeWireNames()
        livenessAnalyzer.markCaptureCompleted()

        val bundle = VerificationBundle(
            bestFrameJpegBytes = bestEncoded.jpegBytes,
            bestFramePath = bestFile?.absolutePath.orEmpty(),
            auxFramesJpegBytes = auxCopy,
            completedChallenges = completed,
            cameraAttestation = attestation,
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

    private fun emitEvaluationEvent(ev: FrameEvaluation) {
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
        "completedChallenges" to bundle.completedChallenges,
        "cameraAttestation" to bundle.cameraAttestation,
    )

    private fun parseChallenges(raw: List<*>?): List<ChallengeType> {
        if (raw == null || raw.isEmpty()) return ChallengeType.defaultChallenges()
        val parsed = raw.mapNotNull { it?.toString()?.let(ChallengeType::fromWire) }
        return if (parsed.isNotEmpty()) parsed else listOf(ChallengeType.BLINK)
    }

    private fun releaseCameraResources() {
        streamActive.set(false)
        capturingBest.set(false)
        processingFrame.set(false)
        val unbindBlock = Runnable {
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
        runCatching { faceDetector?.close() }
        faceDetector = null
        runCatching { analysisExecutor?.shutdownNow() }
        analysisExecutor = null
        pendingBundle = null
        pendingBundleCallback = null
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
