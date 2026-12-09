package com.senhong.ekyc_sdk.card

import android.graphics.BitmapFactory
import androidx.annotation.OptIn
import androidx.camera.core.Camera
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.FocusMeteringAction
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.SurfaceOrientedMeteringPointFactory
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.barcode.BarcodeScanner
import com.google.mlkit.vision.barcode.BarcodeScannerOptions
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.senhong.ekyc_sdk.camera.EncodedJpegResult
import com.senhong.ekyc_sdk.camera.YuvToJpegConverter
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max

enum class CardScanSide {
    FRONT,
    BACK,
}

enum class CardScanMode {
    FRONT_THEN_BACK,
    FRONT_ONLY,
    BACK_ONLY,
}

class CardAutoScanOutcome(
    val frontBytes: ByteArray? = null,
    val frontData: FrontCccdResult? = null,
    val backBytes: ByteArray? = null,
    val backData: BackCccdResult? = null,
    val mrzResult: MrzResult? = null,
)

data class CardScanUiSnapshot(
    val side: CardScanSide = CardScanSide.FRONT,
    val isLocked: Boolean = false,
    val hasGlare: Boolean = false,
    val isTransitioning: Boolean = false,
    val isCapturing: Boolean = false,
    val isTorchOn: Boolean = false,
    val statusMessage: String = "Đặt mặt trước CCCD vào khung — tự đọc QR & OCR tiếng Việt",
    val qualityHint: String = "",
    val frontStableFrames: Int = 0,
    val frontRequiredFrames: Int = 3,
    val backStableFrames: Int = 0,
    val frontData: FrontCccdResult? = null,
    val backData: BackCccdResult? = null,
    val outcome: CardAutoScanOutcome? = null,
)

/**
 * Native CameraX + ML Kit TextRecognizer + BarcodeScanner auto-scan session for Vietnamese CCCD.
 * Matches Flutter `AndroidCardScannerDelegate` + `EkycCardAutoScannerView` state machine 1-1.
 */
class NativeCardScannerSession(
    val mode: CardScanMode = CardScanMode.FRONT_THEN_BACK,
    private val initialFrontData: FrontCccdResult? = null,
    private val frontHint: String = "Đặt mặt trước CCCD vào khung — tự đọc QR & OCR tiếng Việt",
    private val backHint: String = "Lật mặt sau CCCD vào khung — tự đọc dải mã MRZ",
) {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val analysisExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-analysis")
    private val captureExecutor = SafeTaskExecutor.newDaemonSingleThreadExecutor("ekyc-card-capture")

    private val textRecognizer: TextRecognizer =
        TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
    private val barcodeScanner: BarcodeScanner = BarcodeScanning.getClient(
        BarcodeScannerOptions.Builder()
            .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
            .build(),
    )

    private val initialSide = if (mode == CardScanMode.BACK_ONLY) CardScanSide.BACK else CardScanSide.FRONT
    private val _state = MutableStateFlow(
        CardScanUiSnapshot(
            side = initialSide,
            statusMessage = if (initialSide == CardScanSide.FRONT) frontHint else backHint,
            frontData = initialFrontData,
        ),
    )
    val state: StateFlow<CardScanUiSnapshot> = _state.asStateFlow()

    @Volatile
    private var attachedCamera: Camera? = null

    @Volatile
    private var attachedImageCapture: ImageCapture? = null

    @Volatile
    private var latestAnalysisSnapshot: EncodedJpegResult? = null

    @Volatile
    private var lastScannedAtMs: Long = 0L

    private val processingFrame = AtomicBoolean(false)
    private val capturingSnapshot = AtomicBoolean(false)
    private val disposed = AtomicBoolean(false)

    private var currentSide: CardScanSide = initialSide
    private var bestFrontQr: CardQrResult? = null
    private var bestFrontOcr: FrontCccdResult? = null
    private var frontStableCount = 0
    private var backStableCount = 0
    private var backEventsSeen = 0
    private var isTransitioningSide = false
    private var capturedFrontBytes: ByteArray? = null
    private var capturedFrontData: FrontCccdResult? = initialFrontData

    fun attachCamera(camera: Camera, imageCapture: ImageCapture?) {
        attachedCamera = camera
        attachedImageCapture = imageCapture
    }

    fun toggleTorch(): Boolean {
        val cam = attachedCamera ?: return false
        val next = !_state.value.isTorchOn
        val ok = runCatching {
            cam.cameraControl.enableTorch(next)
            true
        }.getOrDefault(false)
        if (ok) {
            _state.value = _state.value.copy(isTorchOn = next)
        }
        return ok
    }

    fun setFocusPoint(xNorm: Float, yNorm: Float) {
        val cam = attachedCamera ?: return
        val factory = SurfaceOrientedMeteringPointFactory(1.0f, 1.0f)
        val point = factory.createPoint(xNorm.coerceIn(0f, 1f), yNorm.coerceIn(0f, 1f))
        val action = FocusMeteringAction.Builder(point, FocusMeteringAction.FLAG_AF or FocusMeteringAction.FLAG_AE)
            .setAutoCancelDuration(3, TimeUnit.SECONDS)
            .build()
        runCatching { cam.cameraControl.startFocusAndMetering(action) }
    }

    @OptIn(ExperimentalGetImage::class)
    fun processImageProxy(imageProxy: ImageProxy) {
        if (disposed.get() || capturingSnapshot.get() || isTransitioningSide || _state.value.outcome != null) {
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
        if (mediaImage == null || analysisExecutor.isShutdown) {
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

        val quality = runCatching { CardFrameQualityAnalyzer.analyzeImageProxy(imageProxy) }
            .getOrDefault(CardQualityMetrics(0.0, 0.0))

        if (quality.sharpnessScore >= 55.0) {
            runCatching {
                YuvToJpegConverter.imageProxyToJpeg(imageProxy, maxWidth = TARGET_MAX_WIDTH, quality = 90)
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
        val safeExecutor = SafeTaskExecutor.wrap(analysisExecutor) { releaseProxyOnce() }
        val ocrTask = textRecognizer.process(inputImage)
        val qrTask = if (scanSide == CardScanSide.FRONT) barcodeScanner.process(inputImage) else null
        val allTasks = if (qrTask != null) listOf(ocrTask, qrTask) else listOf(ocrTask)

        try {
            Tasks.whenAllComplete(allTasks)
                .addOnCompleteListener(safeExecutor) {
                    try {
                        if (disposed.get() || scanSide != currentSide || capturingSnapshot.get() || isTransitioningSide) {
                            return@addOnCompleteListener
                        }
                        val orderedLines = if (ocrTask.isSuccessful) {
                            val candidates = ocrTask.result.textBlocks.flatMap { blk ->
                                blk.lines.map { ln ->
                                    val box = ln.boundingBox
                                    OcrTextLine(ln.text, box?.top ?: 0, box?.left ?: 0)
                                }
                            }
                            CardFrameQualityAnalyzer.sortOcrLines(candidates)
                        } else {
                            emptyList()
                        }
                        val qrRaw = if (qrTask != null && qrTask.isSuccessful) {
                            qrTask.result.firstOrNull { !it.rawValue.isNullOrBlank() }?.rawValue?.trim()
                        } else {
                            null
                        }
                        handleEvaluatedFrame(scanSide, orderedLines, qrRaw, quality)
                    } finally {
                        releaseProxyOnce()
                    }
                }
                .addOnCanceledListener(safeExecutor) {
                    releaseProxyOnce()
                }
        } catch (_: Exception) {
            releaseProxyOnce()
        }
    }

    @Synchronized
    private fun handleEvaluatedFrame(
        scanSide: CardScanSide,
        orderedLines: List<String>,
        qrRaw: String?,
        quality: CardQualityMetrics,
    ) {
        if (disposed.get() || scanSide != currentSide || capturingSnapshot.get() || isTransitioningSide || _state.value.outcome != null) {
            return
        }
        val hasExcessiveGlare = quality.glareRatio >= 0.28
        val isSharpEnough = quality.sharpnessScore >= 32.0
        val hasTextInRoi = orderedLines.isNotEmpty() || !qrRaw.isNullOrEmpty()

        if (hasExcessiveGlare) {
            resetCurrentStability()
            _state.value = _state.value.copy(
                isLocked = false,
                hasGlare = true,
                qualityHint = "Ánh sáng hơi chói — nghiêng nhẹ thẻ",
            )
            return
        }

        val hasValidQr = scanSide == CardScanSide.FRONT &&
            !qrRaw.isNullOrBlank() &&
            CardOcrAndMrzParser.parseFrontQrCode(qrRaw) != null

        val frontRef = capturedFrontData ?: initialFrontData
        val hasValidBackMrz = scanSide == CardScanSide.BACK &&
            orderedLines.isNotEmpty() &&
            CardOcrAndMrzParser.parseBackTextLines(
                rawLines = orderedLines,
                frontData = frontRef,
                knownCccd12 = frontRef?.cccdNumber,
            ).mrzResult?.isValidChecksum == true

        if (hasTextInRoi && !isSharpEnough && !hasValidQr && !hasValidBackMrz) {
            resetCurrentStability()
            _state.value = _state.value.copy(
                isLocked = false,
                hasGlare = false,
                qualityHint = "Giữ chắc tay để camera tự lấy nét rõ chữ",
            )
            return
        }

        if (scanSide == CardScanSide.FRONT) {
            processFrontEvent(orderedLines, qrRaw, isSharpEnough, hasTextInRoi)
        } else {
            processBackEvent(orderedLines, quality, isSharpEnough, hasTextInRoi)
        }
    }

    private fun resetCurrentStability() {
        if (currentSide == CardScanSide.FRONT) frontStableCount = 0 else backStableCount = 0
    }

    private fun processFrontEvent(
        orderedLines: List<String>,
        qrRaw: String?,
        isSharpEnough: Boolean,
        hasTextInRoi: Boolean,
    ) {
        if (!qrRaw.isNullOrBlank()) {
            CardOcrAndMrzParser.parseFrontQrCode(qrRaw)?.let { bestFrontQr = it }
        }
        var latestOcr: FrontCccdResult? = null
        if (orderedLines.isNotEmpty()) {
            latestOcr = CardOcrAndMrzParser.parseFrontText(orderedLines.joinToString("\n"), orderedLines)
            if (shouldReplaceFrontOcr(bestFrontOcr, latestOcr)) {
                bestFrontOcr = latestOcr
            }
        }
        val merged = CardOcrAndMrzParser.mergeFrontQrAndOcr(
            qr = bestFrontQr,
            ocr = bestFrontOcr ?: latestOcr,
        )
        val hasMinimumIdentity = merged.cccdNumber?.length == 12 &&
            (merged.birthDateYYMMDD != null || merged.fullName != null)
        val hasQr = bestFrontQr != null
        val requiredFrames = if (hasQr) 2 else 3

        if (hasMinimumIdentity && (isSharpEnough || hasQr)) {
            frontStableCount++
            _state.value = _state.value.copy(
                isLocked = true,
                hasGlare = false,
                qualityHint = "",
                frontStableFrames = frontStableCount,
                frontRequiredFrames = requiredFrames,
                frontData = merged,
                statusMessage = "Đã nhận diện CCCD ${merged.cccdNumber} — giữ yên ${max(0, requiredFrames - frontStableCount)}...",
            )
            if (frontStableCount >= requiredFrames) {
                captureFrontAndAdvance(merged)
            }
        } else {
            frontStableCount = 0
            _state.value = _state.value.copy(
                isLocked = false,
                hasGlare = false,
                qualityHint = "",
                frontStableFrames = 0,
                frontRequiredFrames = requiredFrames,
                statusMessage = if (hasTextInRoi) {
                    "Đưa mặt trước CCCD lại gần hơn chút để rõ 12 số"
                } else {
                    frontHint
                },
            )
        }
    }

    private fun processBackEvent(
        orderedLines: List<String>,
        quality: CardQualityMetrics,
        isSharpEnough: Boolean,
        hasTextInRoi: Boolean,
    ) {
        backEventsSeen++
        if (orderedLines.isEmpty()) {
            backStableCount = 0
            _state.value = _state.value.copy(
                isLocked = false,
                hasGlare = false,
                qualityHint = "",
                backStableFrames = 0,
                statusMessage = backHint,
            )
            return
        }

        val frontRef = capturedFrontData ?: initialFrontData
        val parsedBack = CardOcrAndMrzParser.parseBackTextLines(
            rawLines = orderedLines,
            frontData = frontRef,
            knownCccd12 = frontRef?.cccdNumber,
        )
        val mrz = parsedBack.mrzResult
        val strictReady = mrz != null && mrz.isValidChecksum &&
            (isSharpEnough || quality.sharpnessScore >= 18.0)
        val relaxedReady = backEventsSeen >= 8 &&
            mrz != null &&
            isSharpEnough &&
            (parsedBack.canNumber != null || parsedBack.issueDate != null || frontRef?.cccdNumber != null)

        if (strictReady || relaxedReady) {
            backStableCount++
            _state.value = _state.value.copy(
                isLocked = true,
                hasGlare = false,
                qualityHint = "",
                backStableFrames = backStableCount,
                backData = parsedBack,
                statusMessage = "Đã khóa mã MRZ mặt sau — giữ yên...",
            )
            if (backStableCount >= 2) {
                captureBackAndComplete(parsedBack)
            }
        } else {
            backStableCount = 0
            _state.value = _state.value.copy(
                isLocked = false,
                hasGlare = false,
                qualityHint = "",
                backStableFrames = 0,
                statusMessage = if (hasTextInRoi) "Đặt mặt sau rõ 3 dòng MRZ ở nửa dưới thẻ" else backHint,
            )
        }
    }

    fun captureManualNow() {
        if (disposed.get() || capturingSnapshot.get() || isTransitioningSide || _state.value.outcome != null) return
        if (currentSide == CardScanSide.FRONT) {
            val existing = CardOcrAndMrzParser.mergeFrontQrAndOcr(bestFrontQr, bestFrontOcr)
            captureFrontAndAdvance(existing, manual = true)
        } else {
            val frontRef = capturedFrontData ?: initialFrontData
            val fallbackBack = _state.value.backData ?: BackCccdResult()
            captureBackAndComplete(fallbackBack, manual = true, frontRefOverride = frontRef)
        }
    }

    private fun captureFrontAndAdvance(detectedFront: FrontCccdResult, manual: Boolean = false) {
        if (!capturingSnapshot.compareAndSet(false, true)) return
        _state.value = _state.value.copy(
            isCapturing = true,
            statusMessage = "Đang khóa nét & trích xuất dữ liệu...",
        )

        captureCurrentFrameJpeg { encoded ->
            if (disposed.get()) {
                capturingSnapshot.set(false)
                return@captureCurrentFrameJpeg
            }
            if (encoded == null) {
                frontStableCount = 0
                capturingSnapshot.set(false)
                _state.value = _state.value.copy(
                    isCapturing = false,
                    isLocked = false,
                    statusMessage = "Chưa chụp được ảnh mặt trước, vui lòng giữ yên thẻ để thử lại",
                )
                return@captureCurrentFrameJpeg
            }

            var resolvedFront = detectedFront
            if (manual || !resolvedFront.hasBacKeys || resolvedFront.placeOfOrigin == null || resolvedFront.fullName == null) {
                val refined = scanJpegBytesSync(encoded.jpegBytes, CardScanSide.FRONT)
                if (refined != null) {
                    val qr = refined.second?.let(CardOcrAndMrzParser::parseFrontQrCode) ?: bestFrontQr
                    val ocr = if (refined.first.isNotEmpty()) {
                        CardOcrAndMrzParser.parseFrontText(refined.first.joinToString("\n"), refined.first)
                    } else {
                        bestFrontOcr
                    }
                    resolvedFront = CardOcrAndMrzParser.mergeFrontQrAndOcr(qr = qr, ocr = ocr)
                }
            }

            capturedFrontBytes = encoded.jpegBytes
            capturedFrontData = resolvedFront

            if (mode == CardScanMode.FRONT_ONLY) {
                capturingSnapshot.set(false)
                _state.value = _state.value.copy(
                    isCapturing = false,
                    frontData = resolvedFront,
                    outcome = CardAutoScanOutcome(
                        frontBytes = encoded.jpegBytes,
                        frontData = resolvedFront,
                    ),
                )
                return@captureCurrentFrameJpeg
            }

            isTransitioningSide = true
            backEventsSeen = 0
            backStableCount = 0
            currentSide = CardScanSide.BACK
            capturingSnapshot.set(false)
            _state.value = _state.value.copy(
                side = CardScanSide.BACK,
                isCapturing = false,
                isTransitioning = true,
                isLocked = false,
                qualityHint = "",
                frontData = resolvedFront,
                statusMessage = "Xong mặt trước! Hãy lật sang mặt sau CCCD (MRZ)",
            )

            scope.launch {
                delay(TRANSITION_PAUSE_MS)
                if (!disposed.get()) {
                    isTransitioningSide = false
                    _state.value = _state.value.copy(
                        isTransitioning = false,
                        statusMessage = backHint,
                    )
                }
            }
        }
    }

    private fun captureBackAndComplete(
        detectedBack: BackCccdResult,
        manual: Boolean = false,
        frontRefOverride: FrontCccdResult? = null,
    ) {
        if (!capturingSnapshot.compareAndSet(false, true)) return
        _state.value = _state.value.copy(
            isCapturing = true,
            statusMessage = "Đang khóa nét & trích xuất dữ liệu...",
        )

        val frontRef = frontRefOverride ?: capturedFrontData ?: initialFrontData
        captureCurrentFrameJpeg { encoded ->
            if (disposed.get()) {
                capturingSnapshot.set(false)
                return@captureCurrentFrameJpeg
            }
            if (encoded == null) {
                backStableCount = 0
                capturingSnapshot.set(false)
                _state.value = _state.value.copy(
                    isCapturing = false,
                    isLocked = false,
                    statusMessage = "Chưa chụp được ảnh mặt sau, vui lòng thử lại",
                )
                return@captureCurrentFrameJpeg
            }

            var resolvedBack = detectedBack
            if (manual || resolvedBack.mrzResult?.isValidChecksum != true) {
                val refined = scanJpegBytesSync(encoded.jpegBytes, CardScanSide.BACK)
                if (refined != null && refined.first.isNotEmpty()) {
                    val parsedRefined = CardOcrAndMrzParser.parseBackTextLines(
                        rawLines = refined.first,
                        frontData = frontRef,
                        knownCccd12 = frontRef?.cccdNumber,
                    )
                    if (parsedRefined.mrzResult != null || manual) {
                        resolvedBack = parsedRefined
                    }
                }
            }

            val finalMrz = resolvedBack.mrzResult
            capturingSnapshot.set(false)
            _state.value = _state.value.copy(
                isCapturing = false,
                frontData = frontRef,
                backData = resolvedBack,
                outcome = CardAutoScanOutcome(
                    frontBytes = capturedFrontBytes,
                    frontData = frontRef,
                    backBytes = encoded.jpegBytes,
                    backData = resolvedBack,
                    mrzResult = finalMrz,
                ),
            )
        }
    }

    private fun captureCurrentFrameJpeg(onResult: (EncodedJpegResult?) -> Unit) {
        val capture = attachedImageCapture
        val fallback = latestAnalysisSnapshot
        if (capture == null || captureExecutor.isShutdown) {
            onResult(fallback)
            return
        }
        val safeCaptureExec = SafeTaskExecutor.wrap(captureExecutor) { onResult(fallback) }
        try {
            capture.takePicture(
                safeCaptureExec,
                object : ImageCapture.OnImageCapturedCallback() {
                    override fun onCaptureSuccess(image: ImageProxy) {
                        val encoded = try {
                            YuvToJpegConverter.imageProxyToJpeg(image, maxWidth = TARGET_MAX_WIDTH, quality = 90)
                        } catch (_: Exception) {
                            null
                        } finally {
                            image.close()
                        }
                        onResult(encoded ?: fallback)
                    }

                    override fun onError(exception: ImageCaptureException) {
                        onResult(fallback)
                    }
                },
            )
        } catch (_: Exception) {
            onResult(fallback)
        }
    }

    private fun scanJpegBytesSync(jpegBytes: ByteArray, side: CardScanSide): Pair<List<String>, String?>? {
        val bmp = BitmapFactory.decodeByteArray(jpegBytes, 0, jpegBytes.size) ?: return null
        return try {
            val img = InputImage.fromBitmap(bmp, 0)
            val ocrRes = runCatching { Tasks.await(textRecognizer.process(img), 4, TimeUnit.SECONDS) }.getOrNull()
            val lines = if (ocrRes != null) {
                val cands = ocrRes.textBlocks.flatMap { blk ->
                    blk.lines.map { ln ->
                        val b = ln.boundingBox
                        OcrTextLine(ln.text, b?.top ?: 0, b?.left ?: 0)
                    }
                }
                CardFrameQualityAnalyzer.sortOcrLines(cands)
            } else {
                emptyList()
            }
            val qrRaw = if (side == CardScanSide.FRONT) {
                runCatching { Tasks.await(barcodeScanner.process(img), 4, TimeUnit.SECONDS) }
                    .getOrNull()
                    ?.firstOrNull { !it.rawValue.isNullOrBlank() }
                    ?.rawValue
                    ?.trim()
            } else {
                null
            }
            lines to qrRaw
        } finally {
            bmp.recycle()
        }
    }

    private fun shouldReplaceFrontOcr(existing: FrontCccdResult?, candidate: FrontCccdResult): Boolean {
        if (existing == null) return candidate.cccdNumber != null || candidate.fullName != null
        fun score(r: FrontCccdResult): Int {
            var s = 0
            if (r.cccdNumber != null) s += 4
            if (r.birthDateYYMMDD != null) s += 2
            if (r.expiryDateYYMMDD != null) s += 2
            if (r.fullName != null) s += 2
            if (r.placeOfOrigin != null) s += 1
            if (r.placeOfResidence != null) s += 1
            return s
        }
        return score(candidate) >= score(existing)
    }

    fun close() {
        if (!disposed.compareAndSet(false, true)) return
        latestAnalysisSnapshot = null
        attachedCamera = null
        attachedImageCapture = null
        val closedOnAnalysis = runCatching {
            analysisExecutor.execute {
                runCatching { textRecognizer.close() }
                runCatching { barcodeScanner.close() }
                runCatching { analysisExecutor.shutdown() }
            }
        }.isSuccess
        if (!closedOnAnalysis) {
            runCatching { textRecognizer.close() }
            runCatching { barcodeScanner.close() }
            runCatching { analysisExecutor.shutdown() }
        }
        runCatching { captureExecutor.shutdown() }
        scope.cancel()
    }

    companion object {
        private const val SCAN_INTERVAL_MS = 160L
        private const val TARGET_MAX_WIDTH = 1080
        private const val TRANSITION_PAUSE_MS = 1400L
    }
}
