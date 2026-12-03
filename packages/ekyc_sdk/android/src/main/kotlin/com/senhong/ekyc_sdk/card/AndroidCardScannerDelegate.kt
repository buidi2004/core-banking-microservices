package com.senhong.ekyc_sdk.card

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import android.util.Size
import android.view.Surface
import androidx.camera.core.Camera
import androidx.camera.core.CameraSelector
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.LifecycleRegistry
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.senhong.ekyc_sdk.CardScannerModuleDelegate
import com.senhong.ekyc_sdk.camera.EncodedJpegResult
import com.senhong.ekyc_sdk.camera.YuvToJpegConverter
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Native Android CameraX 1.6.2 + ML Kit TextRecognizer 16.0.1 + BarcodeScanner 17.3.0
 * card scanner with zero-copy [TextureRegistry.SurfaceTextureEntry].
 */
class AndroidCardScannerDelegate :
    CardScannerModuleDelegate,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        private const val REQUEST_CARD_CAMERA_PERMISSION = 9422
        private const val SCAN_INTERVAL_MS = 160L
        private const val DEFAULT_MAX_WIDTH = 1080
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var appContext: Context? = null
    private var textureRegistry: TextureRegistry? = null
    private var activity: Activity? = null

    private var eventSink: EventChannel.EventSink? = null
    private var analysisExecutor: ExecutorService = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-analysis")
    private var staticScanExecutor: ExecutorService = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-static")

    private var cameraProvider: ProcessCameraProvider? = null
    private var camera: Camera? = null
    private var imageAnalysis: ImageAnalysis? = null
    private var imageCapture: ImageCapture? = null
    private var previewSurfaceEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var fallbackLifecycleOwner: InternalLifecycleOwner? = null

    private var textRecognizer: TextRecognizer? = null
    private var barcodeScanner: BarcodeScanner? = null

    private var targetBestMaxWidth = DEFAULT_MAX_WIDTH
    private val processingFrame = AtomicBoolean(false)
    private val capturingSnapshot = AtomicBoolean(false)
    private val sessionGeneration = AtomicLong(0L)

    @Volatile
    private var currentSide: String = "front"

    @Volatile
    private var currentSessionId: String? = null

    @Volatile
    private var activeEventSessionId: String? = null

    @Volatile
    private var lastScannedAtMs = 0L

    @Volatile
    private var latestQuality = CardQualityMetrics(0.0, 0.0)

    @Volatile
    private var latestAnalysisSnapshot: EncodedJpegResult? = null

    @Volatile
    private var pendingPermissionCall: Pair<MethodCall, MethodChannel.Result>? = null

    override fun onAttachedToEngine(
        applicationContext: Context,
        binaryMessenger: BinaryMessenger,
        textureRegistry: TextureRegistry,
    ) {
        this.appContext = applicationContext
        this.textureRegistry = textureRegistry
        if (analysisExecutor.isShutdown) {
            analysisExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-analysis")
        }
        if (staticScanExecutor.isShutdown) {
            staticScanExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-static")
        }
    }

    override fun onDetachedFromEngine() {
        releaseResources()
        runCatching { analysisExecutor.shutdown() }
        runCatching { staticScanExecutor.shutdown() }
        appContext = null
        textureRegistry = null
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
        activeEventSessionId = arguments as? String
        eventSink = events
    }

    override fun onEventsCancel(arguments: Any?) {
        val cancelId = arguments as? String
        if (cancelId != null &&
            activeEventSessionId != null &&
            cancelId != activeEventSessionId
        ) {
            return
        }
        activeEventSessionId = null
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> handleInitialize(call, result)
            "setTargetSide" -> {
                val reqSession = call.argument<String>("sessionId")
                if (reqSession == null || currentSessionId == null || reqSession == currentSessionId) {
                    val nextSide = (call.argument<String>("side") ?: call.argument<String>("initialSide"))
                        ?.lowercase() ?: "front"
                    if (nextSide != currentSide) {
                        latestAnalysisSnapshot = null
                    }
                    currentSide = nextSide
                }
                result.success(true)
            }
            "captureSnapshot" -> handleCaptureSnapshot(call, result)
            "setFocusPoint" -> handleSetFocusPoint(call, result)
            "setTorch" -> handleSetTorch(call, result)
            "scanCardImageBytes" -> handleScanCardImageBytes(call, result)
            "dispose" -> {
                val reqSession = call.argument<String>("sessionId")
                if (reqSession == null || currentSessionId == null || reqSession == currentSessionId) {
                    releaseResources()
                }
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
        if (requestCode != REQUEST_CARD_CAMERA_PERMISSION) return false
        val pending = pendingPermissionCall ?: return false
        pendingPermissionCall = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pending.second.error(
                "camera_permission_denied",
                "Quyền Camera bị từ chối. Vui lòng cấp quyền để quét CCCD.",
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
            result.error("not_attached", "Card scanner plugin chưa gắn vào engine", null)
            return
        }
        val granted = ContextCompat.checkSelfPermission(ctx, Manifest.permission.CAMERA) ==
            PackageManager.PERMISSION_GRANTED
        if (!granted) {
            val act = activity
            if (act == null) {
                result.error("camera_permission_denied", "Thiếu quyền Camera", null)
                return
            }
            pendingPermissionCall = call to result
            ActivityCompat.requestPermissions(act, arrayOf(Manifest.permission.CAMERA), REQUEST_CARD_CAMERA_PERMISSION)
            return
        }
        startCameraInitialization(call, result)
    }

    private fun startCameraInitialization(call: MethodCall, result: MethodChannel.Result) {
        val ctx = appContext ?: return
        val registry = textureRegistry ?: run {
            result.error("no_texture_registry", "TextureRegistry không khả dụng", null)
            return
        }
        val lifecycleOwner: LifecycleOwner = (activity as? LifecycleOwner)
            ?: fallbackLifecycleOwner
            ?: run {
                result.error("no_lifecycle_owner", "Không tìm thấy LifecycleOwner hợp lệ", null)
                return
            }

        releaseResources()
        currentSessionId = call.argument<String>("sessionId")
        currentSide = (call.argument<String>("side") ?: call.argument<String>("initialSide"))
            ?.lowercase() ?: "front"
        targetBestMaxWidth = (call.argument<Number>("targetMaxWidth")?.toInt() ?: DEFAULT_MAX_WIDTH)
            .coerceIn(720, 1920)
        val generation = sessionGeneration.incrementAndGet()

        if (analysisExecutor.isShutdown) {
            analysisExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-analysis")
        }
        textRecognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        barcodeScanner = BarcodeScanning.getClient(
            BarcodeScannerOptions.Builder()
                .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                .build(),
        )
        capturingSnapshot.set(false)
        processingFrame.set(false)
        latestAnalysisSnapshot = null
        latestQuality = CardQualityMetrics(0.0, 0.0)

        val providerFuture = ProcessCameraProvider.getInstance(ctx)
        providerFuture.addListener(
            {
                if (generation != sessionGeneration.get()) {
                    mainHandler.post {
                        result.error("camera_disposed", "Phiên quét thẻ đã đóng trước khi hoàn tất khởi tạo", null)
                    }
                    return@addListener
                }
                try {
                    val provider = providerFuture.get()
                    if (generation != sessionGeneration.get()) {
                        result.error("camera_disposed", "Phiên quét thẻ đã đóng", null)
                        return@addListener
                    }
                    cameraProvider = provider

                    val selector = if (runCatching { provider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA) }.getOrDefault(true)) {
                        CameraSelector.DEFAULT_BACK_CAMERA
                    } else {
                        CameraSelector.DEFAULT_FRONT_CAMERA
                    }
                    val textureEntry = registry.createSurfaceTexture()
                    previewSurfaceEntry = textureEntry

                    val resSelector = ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(1280, 960),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()

                    val preview = Preview.Builder()
                        .setResolutionSelector(resSelector)
                        .build()
                    preview.setSurfaceProvider(ContextCompat.getMainExecutor(ctx)) { request ->
                        val res = request.resolution
                        val st = textureEntry.surfaceTexture()
                        st.setDefaultBufferSize(res.width, res.height)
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
                        .setResolutionSelector(resSelector)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                        .build()
                    analysis.setAnalyzer(SafeTaskExecutor.wrap(analysisExecutor)) { imageProxy ->
                        handleAnalyzedCardFrame(imageProxy, generation)
                    }
                    imageAnalysis = analysis

                    val captureRes = ResolutionSelector.Builder()
                        .setResolutionStrategy(
                            ResolutionStrategy(
                                Size(1600, 1200),
                                ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                            ),
                        )
                        .build()
                    val capture = ImageCapture.Builder()
                        .setResolutionSelector(captureRes)
                        .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                        .build()

                    provider.unbindAll()
                    val boundCamera = try {
                        imageCapture = capture
                        provider.bindToLifecycle(lifecycleOwner, selector, preview, analysis, capture)
                    } catch (_: IllegalArgumentException) {
                        imageCapture = null
                        provider.unbindAll()
                        provider.bindToLifecycle(lifecycleOwner, selector, preview, analysis)
                    }
                    camera = boundCamera

                    val sensorRotation = boundCamera.cameraInfo.sensorRotationDegrees
                    val resolutionInfo = preview.resolutionInfo?.resolution ?: analysis.resolutionInfo?.resolution
                    val rawW = resolutionInfo?.width ?: 1280
                    val rawH = resolutionInfo?.height ?: 960
                    val portrait = sensorRotation == 90 || sensorRotation == 270
                    val previewW = if (portrait) minOf(rawW, rawH) else maxOf(rawW, rawH)
                    val previewH = if (portrait) maxOf(rawW, rawH) else minOf(rawW, rawH)

                    result.success(
                        linkedMapOf<String, Any>(
                            "textureId" to textureEntry.id(),
                            "previewWidth" to previewW,
                            "previewHeight" to previewH,
                            "sensorOrientation" to sensorRotation,
                        ),
                    )
                } catch (e: Exception) {
                    releaseResources()
                    result.error("camera_init_failed", e.message ?: "Không thể khởi động Camera quét thẻ", null)
                }
            },
            ContextCompat.getMainExecutor(ctx),
        )
    }

    @androidx.annotation.OptIn(androidx.camera.core.ExperimentalGetImage::class)
    private fun handleAnalyzedCardFrame(imageProxy: ImageProxy, generation: Long) {
        if (capturingSnapshot.get() || generation != sessionGeneration.get()) {
            imageProxy.close()
            return
        }
        val nowMs = System.currentTimeMillis()
        if (nowMs - lastScannedAtMs < SCAN_INTERVAL_MS || !processingFrame.compareAndSet(false, true)) {
            imageProxy.close()
            return
        }
        lastScannedAtMs = nowMs

        val mediaImage = imageProxy.image
        val ocrClient = textRecognizer
        val qrClient = barcodeScanner
        val bgExecutor = analysisExecutor
        if (mediaImage == null || ocrClient == null || bgExecutor.isShutdown) {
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

        val quality = runCatching { CardFrameQualityAnalyzer.analyzeImageProxy(imageProxy) }
            .getOrDefault(CardQualityMetrics(0.0, 0.0))
        latestQuality = quality

        // Cache recent sharp analysis frame as fallback snapshot for LEGACY devices or when no fallback exists yet
        if ((imageCapture == null || latestAnalysisSnapshot == null) && quality.sharpnessScore >= 55.0) {
            runCatching {
                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = targetBestMaxWidth, quality = 90)
            }.getOrNull()?.let { latestAnalysisSnapshot = it }
        }

        val rotation = imageProxy.imageInfo.rotationDegrees
        val inputImage = try {
            InputImage.fromMediaImage(mediaImage, rotation)
        } catch (_: Exception) {
            releaseProxyOnce()
            return
        }

        val scanSide = currentSide
        val ocrTask = ocrClient.process(inputImage)
        val qrTask = if (scanSide == "front" && qrClient != null) {
            qrClient.process(inputImage)
        } else {
            null
        }

        val allTasks = if (qrTask != null) listOf(ocrTask, qrTask) else listOf(ocrTask)
        try {
            Tasks.whenAllComplete(allTasks)
                .addOnCompleteListener(safeBgExecutor) {
                    try {
                        if (generation != sessionGeneration.get()) return@addOnCompleteListener
                        val lines = if (ocrTask.isSuccessful) {
                            val rawTextObj = ocrTask.result
                            val candidates = rawTextObj.textBlocks.flatMap { blk ->
                                blk.lines.map { ln ->
                                    val box = ln.boundingBox
                                    OcrTextLine(
                                        text = ln.text,
                                        top = box?.top ?: 0,
                                        left = box?.left ?: 0,
                                    )
                                }
                            }
                            CardFrameQualityAnalyzer.sortOcrLines(candidates)
                        } else {
                            emptyList()
                        }

                        var qrRaw: String? = null
                        if (qrTask != null && qrTask.isSuccessful) {
                            qrRaw = qrTask.result.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue?.trim()
                        }

                        val hasText = lines.isNotEmpty() || !qrRaw.isNullOrEmpty()
                        emitCardScanEvent(
                            side = scanSide,
                            orderedLines = lines,
                            qrRawValue = qrRaw,
                            quality = quality,
                            hasTextInRoi = hasText,
                        )
                    } finally {
                        releaseProxyOnce()
                    }
                }
                .addOnCanceledListener(safeBgExecutor) {
                    releaseProxyOnce()
                }
        } catch (_: Exception) {
            releaseProxyOnce()
        }
    }

    private fun handleCaptureSnapshot(call: MethodCall, result: MethodChannel.Result) {
        val maxWidth = (call.argument<Number>("maxWidth")?.toInt() ?: targetBestMaxWidth).coerceIn(720, 1920)
        val quality = (call.argument<Number>("quality")?.toInt() ?: 90).coerceIn(75, 96)
        val capture = imageCapture
        val bgExecutor = analysisExecutor
        val fallback = latestAnalysisSnapshot
        val snapQuality = latestQuality.sharpnessScore

        if (capture == null || bgExecutor.isShutdown) {
            if (fallback != null) {
                result.success(
                    linkedMapOf<String, Any>(
                        "jpegBytes" to fallback.jpegBytes,
                        "width" to fallback.width,
                        "height" to fallback.height,
                        "sharpnessScore" to snapQuality,
                    ),
                )
            } else {
                result.error("camera_not_ready", "Chưa có khung hình CCCD để chụp", null)
            }
            return
        }

        capturingSnapshot.set(true)
        val safeCaptureExecutor = SafeTaskExecutor.wrap(bgExecutor) {
            capturingSnapshot.set(false)
            mainHandler.post {
                if (fallback != null) {
                    result.success(
                        linkedMapOf<String, Any>(
                            "jpegBytes" to fallback.jpegBytes,
                            "width" to fallback.width,
                            "height" to fallback.height,
                            "sharpnessScore" to snapQuality,
                        ),
                    )
                } else {
                    result.error("capture_cancelled", "Phiên quét thẻ đã đóng khi chụp ảnh", null)
                }
            }
        }
        capture.takePicture(
            safeCaptureExecutor,
            object : ImageCapture.OnImageCapturedCallback() {
                override fun onCaptureSuccess(image: ImageProxy) {
                    val encoded = try {
                        YuvToJpegConverter.imageProxyToJpeg(image, maxWidth = maxWidth, quality = quality)
                    } catch (_: Exception) {
                        null
                    } finally {
                        image.close()
                        capturingSnapshot.set(false)
                    }
                    val chosen = encoded ?: fallback
                    mainHandler.post {
                        if (chosen != null) {
                            result.success(
                                linkedMapOf<String, Any>(
                                    "jpegBytes" to chosen.jpegBytes,
                                    "width" to chosen.width,
                                    "height" to chosen.height,
                                    "sharpnessScore" to snapQuality,
                                ),
                            )
                        } else {
                            result.error("capture_failed", "Chụp ảnh CCCD thất bại", null)
                        }
                    }
                }

                override fun onError(exception: ImageCaptureException) {
                    capturingSnapshot.set(false)
                    mainHandler.post {
                        if (fallback != null) {
                            result.success(
                                linkedMapOf<String, Any>(
                                    "jpegBytes" to fallback.jpegBytes,
                                    "width" to fallback.width,
                                    "height" to fallback.height,
                                    "sharpnessScore" to snapQuality,
                                ),
                            )
                        } else {
                            result.error("capture_failed", exception.message ?: "Chụp ảnh CCCD thất bại", null)
                        }
                    }
                }
            },
        )
    }

    private fun handleSetFocusPoint(call: MethodCall, result: MethodChannel.Result) {
        val cam = camera
        if (cam == null) {
            result.success(false)
            return
        }
        val x = (call.argument<Number>("xNorm")?.toFloat() ?: 0.5f).coerceIn(0f, 1f)
        val y = (call.argument<Number>("yNorm")?.toFloat() ?: 0.5f).coerceIn(0f, 1f)
        val factory = SurfaceOrientedMeteringPointFactory(1.0f, 1.0f)
        val point = factory.createPoint(x, y)
        val action = FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AF or FocusMeteringAction.FLAG_AE)
            .setAutoCancelDuration(3, TimeUnit.SECONDS)
            .build()
        runCatching { cam.cameraControl.startFocusAndMetering(action) }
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

    private fun handleScanCardImageBytes(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        val side = call.argument<String>("side")?.lowercase() ?: "front"
        if (bytes == null || bytes.isEmpty()) {
            result.success(null)
            return
        }
        staticScanExecutor.execute {
            val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            if (bitmap == null) {
                mainHandler.post { result.success(null) }
                return@execute
            }
            val ocr = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            val qr = if (side == "front") {
                BarcodeScanning.getClient(
                    BarcodeScannerOptions.Builder()
                        .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                        .build(),
                )
            } else {
                null
            }
            try {
                val exifRotation = YuvToJpegConverter.readExifRotationDegrees(bytes)
                val inputImage = InputImage.fromBitmap(bitmap, exifRotation)
                val ocrRes = Tasks.await(ocr.process(inputImage), 6, TimeUnit.SECONDS)
                val candidates = ocrRes.textBlocks.flatMap { blk ->
                    blk.lines.map { ln ->
                        OcrTextLine(ln.text, ln.boundingBox?.top ?: 0, ln.boundingBox?.left ?: 0)
                    }
                }
                val sortedLines = CardFrameQualityAnalyzer.sortOcrLines(candidates)
                val qrRaw = if (qr != null) {
                    val qrRes = Tasks.await(qr.process(inputImage), 4, TimeUnit.SECONDS)
                    qrRes.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue?.trim()
                } else {
                    null
                }
                mainHandler.post {
                    result.success(
                        linkedMapOf<String, Any?>(
                            "orderedLines" to sortedLines,
                            "qrRawValue" to qrRaw,
                        ),
                    )
                }
            } catch (_: Exception) {
                mainHandler.post { result.success(null) }
            } finally {
                runCatching { ocr.close() }
                runCatching { qr?.close() }
                runCatching { bitmap.recycle() }
            }
        }
    }

    private fun emitCardScanEvent(
        side: String,
        orderedLines: List<String>,
        qrRawValue: String?,
        quality: CardQualityMetrics,
        hasTextInRoi: Boolean,
    ) {
        mainHandler.post {
            eventSink?.success(
                linkedMapOf<String, Any?>(
                    "side" to side,
                    "orderedLines" to orderedLines,
                    "fullText" to orderedLines.joinToString("\n"),
                    "qrRawValue" to qrRawValue,
                    "sharpnessScore" to quality.sharpnessScore,
                    "glareRatio" to quality.glareRatio,
                    "hasTextInRoi" to hasTextInRoi,
                ),
            )
        }
    }

    private fun releaseResources() {
        sessionGeneration.incrementAndGet()
        currentSessionId = null
        processingFrame.set(false)
        capturingSnapshot.set(false)
        latestAnalysisSnapshot = null

        val pendingPerm = pendingPermissionCall
        pendingPermissionCall = null
        if (pendingPerm != null) {
            mainHandler.post {
                runCatching {
                    pendingPerm.second.error("camera_disposed", "Camera quét thẻ đã đóng khi xin quyền", null)
                }
            }
        }

        val oldOcr = textRecognizer
        val oldQr = barcodeScanner
        textRecognizer = null
        barcodeScanner = null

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
        // Keep persistent analysisExecutor alive across sessions so in-flight Play Services
        // Task callbacks finishing after dispose never hit RejectedExecutionException on main thread.
        SafeTaskExecutor.wrap(analysisExecutor).execute {
            runCatching { oldOcr?.close() }
            runCatching { oldQr?.close() }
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
