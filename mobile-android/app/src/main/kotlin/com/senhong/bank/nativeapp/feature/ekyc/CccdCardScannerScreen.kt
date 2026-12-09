package com.senhong.bank.nativeapp.feature.ekyc

import android.Manifest
import android.content.pm.PackageManager
import android.util.Log
import android.util.Size
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageCapture
import androidx.camera.core.Preview
import androidx.camera.core.UseCase
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.FlashOff
import androidx.compose.material.icons.rounded.FlashOn
import androidx.compose.material.icons.rounded.FlipCameraAndroid
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathOperation
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.security.SessionKeys
import com.senhong.bank.core.security.TokenStore
import com.senhong.bank.nativeapp.feature.auth.AuthFourStepTracker
import com.senhong.ekyc_sdk.card.CardAutoScanOutcome
import com.senhong.ekyc_sdk.card.CardOcrAndMrzParser
import com.senhong.ekyc_sdk.card.CardScanMode
import com.senhong.ekyc_sdk.card.CardScanSide
import com.senhong.ekyc_sdk.card.FrontCccdResult
import com.senhong.ekyc_sdk.card.NativeCardScannerSession
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import kotlinx.coroutines.delay
import java.util.Base64
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.min
import kotlin.math.roundToInt

private const val ID1_CARD_ASPECT_RATIO = 85.6f / 53.98f
private const val MANUAL_FALLBACK_DELAY_MS = 6000L

@Composable
fun CccdCardScannerScreen(
    mode: CardScanMode = CardScanMode.FRONT_THEN_BACK,
    onCompleted: (CardAutoScanOutcome) -> Unit,
    onBack: () -> Unit,
    tokenStore: TokenStore? = null,
    initialFrontData: FrontCccdResult? = null,
    isOnboarding: Boolean = false,
    onSkipToNfc: (() -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val haptics = LocalHapticFeedback.current
    val density = LocalDensity.current

    var hasCameraPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED,
        )
    }
    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        hasCameraPermission = granted
    }

    LaunchedEffect(hasCameraPermission) {
        if (!hasCameraPermission) {
            permissionLauncher.launch(Manifest.permission.CAMERA)
        }
    }

    val scannerSession = remember(mode) {
        NativeCardScannerSession(
            mode = mode,
            initialFrontData = initialFrontData,
        )
    }
    val snapshot by scannerSession.state.collectAsStateWithLifecycle()
    val analysisExecutor = remember(mode) { SafeTaskExecutor.newDaemonSingleThreadExecutor("cccd-card-analysis") }
    val disposed = remember(mode) { AtomicBoolean(false) }
    val boundState = remember(mode) { AtomicReference<Pair<ProcessCameraProvider, Array<UseCase>>?>(null) }

    var showManualButton by rememberSaveable(mode) { mutableStateOf(false) }
    var outcomeDispatched by remember { mutableStateOf(false) }
    var focusTapOffset by remember { mutableStateOf<Offset?>(null) }
    var cameraErrorMessage by remember { mutableStateOf<String?>(null) }

    // Hiện nút chụp thủ công sau 6 giây nếu camera hoặc ánh sáng khó quét tự động (khớp Flutter)
    LaunchedEffect(snapshot.side, snapshot.isTransitioning, hasCameraPermission) {
        if (!hasCameraPermission) return@LaunchedEffect
        showManualButton = false
        delay(MANUAL_FALLBACK_DELAY_MS)
        if (snapshot.outcome == null && !snapshot.isTransitioning) {
            showManualButton = true
        }
    }

    // Tự ẩn vòng lấy nét sau 850ms
    LaunchedEffect(focusTapOffset) {
        if (focusTapOffset != null) {
            delay(850L)
            focusTapOffset = null
        }
    }

    // Rung xúc giác khi vừa chuyển từ mặt trước sang mặt sau
    LaunchedEffect(snapshot.isTransitioning) {
        if (snapshot.isTransitioning) {
            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        }
    }

    // Lưu kết quả OCR/MRZ + ảnh mặt trước/sau vào TokenStore khi hoàn tất
    LaunchedEffect(snapshot.outcome) {
        val outcome = snapshot.outcome ?: return@LaunchedEffect
        if (outcomeDispatched) return@LaunchedEffect
        outcomeDispatched = true
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        persistScannedCardOutcome(tokenStore, outcome)
        onCompleted(outcome)
    }

    DisposableEffect(scannerSession) {
        onDispose {
            disposed.set(true)
            boundState.getAndSet(null)?.let { (provider, useCases) ->
                runCatching { provider.unbind(*useCases) }
            }
            scannerSession.close()
            runCatching { analysisExecutor.shutdown() }
        }
    }

    val headerTitle = when (mode) {
        CardScanMode.FRONT_THEN_BACK -> "Quét thẻ CCCD gắn chip"
        CardScanMode.FRONT_ONLY -> "Quét mặt trước CCCD"
        CardScanMode.BACK_ONLY -> "Quét mặt sau CCCD (MRZ)"
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .then(
                if (!hasCameraPermission || cameraErrorMessage != null) {
                    Modifier.background(Color(0xFF07090D))
                } else {
                    Modifier
                },
            ),
    ) {
        if (!hasCameraPermission) {
            CardCameraPermissionView(
                isOnboarding = isOnboarding,
                onRequestPermission = { permissionLauncher.launch(Manifest.permission.CAMERA) },
                onBack = onBack,
                onSkipToNfc = onSkipToNfc,
            )
            return@Box
        }

        // CameraX Preview + ImageCapture + ImageAnalysis
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxSize()
                .pointerInput(hasCameraPermission) {
                    detectTapGestures { tapOffset ->
                        if (size.width > 0 && size.height > 0) {
                            focusTapOffset = tapOffset
                            scannerSession.setFocusPoint(
                                tapOffset.x / size.width.toFloat(),
                                tapOffset.y / size.height.toFloat(),
                            )
                        }
                    }
                },
        ) {
            AndroidView(
                modifier = Modifier.fillMaxSize(),
                factory = { ctx ->
                    val previewView = PreviewView(ctx).apply {
                        layoutParams = android.view.ViewGroup.LayoutParams(
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                        )
                        // SurfaceView (PERFORMANCE) tránh lỗi mali_winsys chroma siting đen camera trên Exynos/Mali
                        implementationMode = PreviewView.ImplementationMode.PERFORMANCE
                        scaleType = PreviewView.ScaleType.FILL_CENTER
                        setBackgroundColor(android.graphics.Color.TRANSPARENT)
                    }
                    val providerFuture = ProcessCameraProvider.getInstance(ctx)
                    providerFuture.addListener(
                        {
                            if (disposed.get()) return@addListener
                            val cameraProvider = runCatching { providerFuture.get() }.getOrNull() ?: run {
                                cameraErrorMessage = "Không thể khởi tạo CameraX trên thiết bị."
                                return@addListener
                            }
                            if (disposed.get()) return@addListener

                            val selector = if (runCatching { cameraProvider.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA) }.getOrDefault(true)) {
                                CameraSelector.DEFAULT_BACK_CAMERA
                            } else {
                                CameraSelector.DEFAULT_FRONT_CAMERA
                            }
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
                                .also {
                                    it.surfaceProvider = previewView.surfaceProvider
                                }
                            val safeExec = SafeTaskExecutor.wrap(analysisExecutor)
                            val imageAnalysis = ImageAnalysis.Builder()
                                .setResolutionSelector(resSelector)
                                .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                                .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                                .build()
                                .also { analysis ->
                                    analysis.setAnalyzer(safeExec) { imageProxy ->
                                        if (disposed.get()) {
                                            imageProxy.close()
                                        } else {
                                            scannerSession.processImageProxy(imageProxy)
                                        }
                                    }
                                }
                            val captureRes = ResolutionSelector.Builder()
                                .setResolutionStrategy(
                                    ResolutionStrategy(
                                        Size(1600, 1200),
                                        ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                                    ),
                                )
                                .build()
                            val imageCapture = ImageCapture.Builder()
                                .setResolutionSelector(captureRes)
                                .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                                .build()

                            try {
                                cameraProvider.unbindAll()
                                val (camera, boundUseCases) = try {
                                    val cam = cameraProvider.bindToLifecycle(
                                        lifecycleOwner,
                                        selector,
                                        preview,
                                        imageAnalysis,
                                        imageCapture,
                                    )
                                    cam to arrayOf<UseCase>(preview, imageAnalysis, imageCapture)
                                } catch (_: IllegalArgumentException) {
                                    // Thiết bị Camera2 LIMITED từ chối 3 stream -> fallback Preview + Analysis giống Flutter
                                    cameraProvider.unbindAll()
                                    val cam = cameraProvider.bindToLifecycle(
                                        lifecycleOwner,
                                        selector,
                                        preview,
                                        imageAnalysis,
                                    )
                                    cam to arrayOf<UseCase>(preview, imageAnalysis)
                                }
                                boundState.set(cameraProvider to boundUseCases)
                                if (disposed.get()) {
                                    boundState.getAndSet(null)?.let { (p, u) -> runCatching { p.unbind(*u) } }
                                } else {
                                    scannerSession.attachCamera(
                                        camera,
                                        if (boundUseCases.contains(imageCapture)) imageCapture else null,
                                    )
                                    cameraErrorMessage = null
                                }
                            } catch (e: Exception) {
                                Log.e("SenCccdCam", "Bind camera failed", e)
                                cameraErrorMessage = e.message ?: "Không mở được camera sau. Vui lòng thử lại."
                            }
                        },
                        ContextCompat.getMainExecutor(ctx),
                    )
                    previewView
                },
            )

            // Lớp phủ khung cắt CCCD ID-1 + 4 góc + tia laser quét
            val cornerPx = with(density) { 16.dp.toPx() }
            val bracketLenPx = with(density) { 26.dp.toPx() }
            val bracketStrokePx = with(density) { 4.dp.toPx() }
            val cardRectTopBiasPx = with(density) { 12.dp.toPx() }

            val infiniteTransition = rememberInfiniteTransition(label = "card_laser")
            val laserProgress by infiniteTransition.animateFloat(
                initialValue = 0f,
                targetValue = 1f,
                animationSpec = infiniteRepeatable(
                    animation = tween(durationMillis = 1900, easing = LinearEasing),
                    repeatMode = RepeatMode.Reverse,
                ),
                label = "laser_y",
            )

            Canvas(modifier = Modifier.fillMaxSize()) {
                val frameWidth = min(size.width * 0.88f, size.height * 0.56f * ID1_CARD_ASPECT_RATIO)
                val frameHeight = frameWidth / ID1_CARD_ASPECT_RATIO
                val left = (size.width - frameWidth) / 2f
                val top = ((size.height - frameHeight) / 2f) - cardRectTopBiasPx
                val cardRect = Rect(left, top, left + frameWidth, top + frameHeight)

                val overlayPath = Path.combine(
                    operation = PathOperation.Difference,
                    path1 = Path().apply { addRect(Rect(0f, 0f, size.width, size.height)) },
                    path2 = Path().apply {
                        addRoundRect(RoundRect(cardRect, CornerRadius(cornerPx, cornerPx)))
                    },
                )
                drawPath(overlayPath, color = Color(0xA6000000))

                // Viền mờ quanh thẻ
                drawRoundRect(
                    color = Color.White.copy(alpha = 0.28f),
                    topLeft = cardRect.topLeft,
                    size = cardRect.size,
                    cornerRadius = CornerRadius(cornerPx, cornerPx),
                    style = Stroke(width = 1.5f),
                )

                val bracketColor = when {
                    snapshot.isLocked || snapshot.isTransitioning -> Color(0xFF10B981)
                    snapshot.hasGlare -> Color(0xFFF59E0B)
                    else -> Color(0xFF38BDF8)
                }

                // 4 góc bo chữ L giống Flutter CardCutoutOverlayPainter
                val corners = listOf(
                    // Top-Left
                    Triple(
                        Offset(cardRect.left, cardRect.top + bracketLenPx),
                        Offset(cardRect.left, cardRect.top),
                        Offset(cardRect.left + bracketLenPx, cardRect.top),
                    ),
                    // Top-Right
                    Triple(
                        Offset(cardRect.right - bracketLenPx, cardRect.top),
                        Offset(cardRect.right, cardRect.top),
                        Offset(cardRect.right, cardRect.top + bracketLenPx),
                    ),
                    // Bottom-Left
                    Triple(
                        Offset(cardRect.left, cardRect.bottom - bracketLenPx),
                        Offset(cardRect.left, cardRect.bottom),
                        Offset(cardRect.left + bracketLenPx, cardRect.bottom),
                    ),
                    // Bottom-Right
                    Triple(
                        Offset(cardRect.right - bracketLenPx, cardRect.bottom),
                        Offset(cardRect.right, cardRect.bottom),
                        Offset(cardRect.right, cardRect.bottom - bracketLenPx),
                    ),
                )
                corners.forEach { (start, mid, end) ->
                    val path = Path().apply {
                        moveTo(start.x, start.y)
                        lineTo(mid.x, mid.y)
                        lineTo(end.x, end.y)
                    }
                    drawPath(
                        path = path,
                        color = bracketColor,
                        style = Stroke(width = bracketStrokePx, cap = StrokeCap.Round),
                    )
                }

                // Tia laser quét dọc thẻ
                if (!snapshot.isTransitioning && !snapshot.isCapturing) {
                    val y = cardRect.top + (cardRect.height * (0.08f + 0.84f * laserProgress))
                    drawLine(
                        color = bracketColor.copy(alpha = 0.72f),
                        start = Offset(cardRect.left + cornerPx, y),
                        end = Offset(cardRect.right - cornerPx, y),
                        strokeWidth = 2.5f,
                        cap = StrokeCap.Round,
                    )
                }
            }

            // Vòng chạm lấy nét
            focusTapOffset?.let { tap ->
                val boxPx = with(density) { 52.dp.roundToPx() }
                Box(
                    modifier = Modifier
                        .offset {
                            IntOffset(
                                x = (tap.x - boxPx / 2f).roundToInt(),
                                y = (tap.y - boxPx / 2f).roundToInt(),
                            )
                        }
                        .size(52.dp)
                        .border(1.5.dp, Color(0xFFFBBF24), CircleShape),
                )
            }

            // Banner chuyển mặt giữa khung khi xong mặt trước
            AnimatedVisibility(
                visible = snapshot.isTransitioning,
                enter = fadeIn(tween(180)),
                exit = fadeOut(tween(180)),
                modifier = Modifier.align(Alignment.Center),
            ) {
                Column(
                    modifier = Modifier
                        .padding(horizontal = 36.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(Color(0xE6059669))
                        .border(1.dp, Color.White.copy(alpha = 0.35f), RoundedCornerShape(18.dp))
                        .padding(horizontal = 20.dp, vertical = 14.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.FlipCameraAndroid,
                        contentDescription = null,
                        tint = Color.White,
                        modifier = Modifier.size(30.dp),
                    )
                    Text(
                        text = "Xong mặt trước!\nHãy lật sang mặt sau CCCD (MRZ)",
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                        textAlign = TextAlign.Center,
                        lineHeight = 20.sp,
                    )
                }
            }
        }

        // Top Bar + Step Indicator
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.TopCenter)
                .background(Color(0xB8080A0E))
                .statusBarsPadding()
                .padding(horizontal = 14.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                IconButton(
                    onClick = onBack,
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(Color.White.copy(alpha = 0.14f)),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Close,
                        contentDescription = "Đóng camera",
                        tint = Color.White,
                    )
                }

                Text(
                    text = headerTitle,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 15.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )

                IconButton(
                    onClick = { scannerSession.toggleTorch() },
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(
                            if (snapshot.isTorchOn) Color(0xFFF59E0B).copy(alpha = 0.30f)
                            else Color.White.copy(alpha = 0.14f),
                        ),
                ) {
                    Icon(
                        imageVector = if (snapshot.isTorchOn) Icons.Rounded.FlashOn else Icons.Rounded.FlashOff,
                        contentDescription = "Đèn pin",
                        tint = if (snapshot.isTorchOn) Color(0xFFFDE68A) else Color.White,
                    )
                }
            }

            if (isOnboarding) {
                LiquidGlassSurface(
                    modifier = Modifier.fillMaxWidth(),
                    shape = RoundedCornerShape(14.dp),
                ) {
                    AuthFourStepTracker(
                        currentStep = 2,
                        modifier = Modifier.padding(horizontal = 10.dp, vertical = 10.dp),
                    )
                }
            }

            if (mode == CardScanMode.FRONT_THEN_BACK) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    val frontDone = snapshot.side == CardScanSide.BACK || snapshot.isTransitioning
                    ScannerSidePill(
                        label = "1. Mặt trước",
                        active = snapshot.side == CardScanSide.FRONT && !frontDone,
                        done = frontDone,
                        modifier = Modifier.weight(1f),
                    )
                    ScannerSidePill(
                        label = "2. Mặt sau MRZ",
                        active = snapshot.side == CardScanSide.BACK,
                        done = snapshot.outcome != null,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }

        // Bottom HUD (Trạng thái quét + preview số CCCD đã bắt + nút chụp thủ công sau 6s)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .align(Alignment.BottomCenter)
                .background(Color(0xD8080A0E))
                .navigationBarsPadding()
                .padding(horizontal = 16.dp, vertical = 14.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(Color.White.copy(alpha = 0.09f))
                    .border(0.75.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(16.dp))
                    .padding(horizontal = 14.dp, vertical = 11.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    if (snapshot.isCapturing) {
                        CircularProgressIndicator(
                            modifier = Modifier.size(16.dp),
                            strokeWidth = 2.dp,
                            color = Color(0xFF38BDF8),
                        )
                    } else {
                        Icon(
                            imageVector = Icons.Rounded.CreditCard,
                            contentDescription = null,
                            tint = if (snapshot.hasGlare) Color(0xFFFBBF24) else Color(0xFF38BDF8),
                            modifier = Modifier.size(18.dp),
                        )
                    }
                    Text(
                        text = snapshot.statusMessage,
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color.White,
                        textAlign = TextAlign.Center,
                    )
                }

                if (cameraErrorMessage != null) {
                    Text(
                        text = cameraErrorMessage.orEmpty(),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFFFCA5A5),
                        textAlign = TextAlign.Center,
                    )
                } else if (snapshot.qualityHint.isNotBlank()) {
                    Text(
                        text = snapshot.qualityHint,
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                        color = Color(0xFFFCD34D),
                        textAlign = TextAlign.Center,
                    )
                }

                snapshot.frontData?.cccdNumber?.takeIf { it.isNotBlank() }?.let { cid ->
                    val namePart = snapshot.frontData?.fullName?.takeIf { it.isNotBlank() }
                        ?.let { " • $it" }
                        .orEmpty()
                    Text(
                        text = "Đã nhận diện: $cid$namePart",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFF34D399),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }

            if (showManualButton || snapshot.isCapturing) {
                Button(
                    onClick = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        scannerSession.captureManualNow()
                    },
                    enabled = !snapshot.isCapturing && !snapshot.isTransitioning,
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = Color(0xFF0EA5E9),
                        contentColor = Color.White,
                    ),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.CameraAlt,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(modifier = Modifier.size(8.dp))
                    Text(
                        text = if (snapshot.side == CardScanSide.FRONT) {
                            "Chụp mặt trước để AI đọc ngay"
                        } else {
                            "Chụp mặt sau để AI đọc ngay"
                        },
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }

            if (isOnboarding && onSkipToNfc != null) {
                TextButton(
                    onClick = onSkipToNfc,
                    modifier = Modifier.height(44.dp),
                ) {
                    Text(
                        text = "Bỏ qua quét thẻ · Tiếp tục quét NFC",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFFCBD5E1),
                    )
                }
            }
        }
    }
}

@Composable
private fun ScannerSidePill(
    label: String,
    active: Boolean,
    done: Boolean,
    modifier: Modifier = Modifier,
) {
    val bgColor = when {
        done -> Color(0xFF10B981).copy(alpha = 0.25f)
        active -> Color(0xFF38BDF8).copy(alpha = 0.22f)
        else -> Color.White.copy(alpha = 0.08f)
    }
    val borderColor = when {
        done -> Color(0xFF10B981)
        active -> Color(0xFF38BDF8)
        else -> Color.White.copy(alpha = 0.16f)
    }
    val textColor = when {
        done -> Color(0xFF6EE7B7)
        active -> Color.White
        else -> Color(0xFF94A3B8)
    }
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(999.dp))
            .background(bgColor)
            .border(1.dp, borderColor, RoundedCornerShape(999.dp))
            .padding(horizontal = 10.dp, vertical = 7.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        if (done) {
            Icon(
                imageVector = Icons.Rounded.CheckCircle,
                contentDescription = null,
                tint = Color(0xFF34D399),
                modifier = Modifier.size(14.dp),
            )
            Spacer(modifier = Modifier.size(5.dp))
        }
        Text(
            text = label,
            fontFamily = BeVietnamProFontFamily,
            fontSize = 12.sp,
            fontWeight = if (active || done) FontWeight.Bold else FontWeight.Medium,
            color = textColor,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun CardCameraPermissionView(
    isOnboarding: Boolean,
    onRequestPermission: () -> Unit,
    onBack: () -> Unit,
    onSkipToNfc: (() -> Unit)?,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFF8F9FB))
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(horizontal = 24.dp, vertical = 16.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.Start) {
            IconButton(onClick = onBack, modifier = Modifier.size(44.dp)) {
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.ArrowBack,
                    contentDescription = "Quay lại",
                    tint = tokens.textPrimary,
                )
            }
        }
        Spacer(modifier = Modifier.weight(1f))
        LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp)) {
            Column(
                modifier = Modifier.padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Icon(
                    imageVector = Icons.Rounded.CreditCard,
                    contentDescription = null,
                    tint = tokens.brandPrimary,
                    modifier = Modifier.size(52.dp),
                )
                Text(
                    text = "Cấp quyền Camera để quét CCCD",
                    style = MaterialTheme.typography.headlineSmall,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    textAlign = TextAlign.Center,
                )
                Text(
                    text = "Hệ thống tự động đọc mã QR, OCR tiếng Việt mặt trước và dải MRZ mặt sau để mở khóa chip NFC mà không cần nhập tay.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.textSecondary,
                    textAlign = TextAlign.Center,
                )
                SenActionButton(
                    text = "Cấp quyền Camera",
                    onClick = onRequestPermission,
                    modifier = Modifier.fillMaxWidth(),
                )
                if (isOnboarding && onSkipToNfc != null) {
                    TextButton(onClick = onSkipToNfc) {
                        Text(
                            text = "Bỏ qua quét thẻ · Tiếp tục NFC",
                            color = tokens.brandPrimaryText,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }
            }
        }
        Spacer(modifier = Modifier.weight(1f))
    }
}

internal suspend fun persistScannedCardOutcome(
    tokenStore: TokenStore?,
    outcome: CardAutoScanOutcome,
) {
    if (tokenStore == null) return
    val encoder = Base64.getEncoder()

    outcome.frontBytes?.takeIf { it.isNotEmpty() }?.let { bytes ->
        tokenStore.putValue("ekyc_front_image_b64", encoder.encodeToString(bytes))
    }
    outcome.backBytes?.takeIf { it.isNotEmpty() }?.let { bytes ->
        tokenStore.putValue("ekyc_back_image_b64", encoder.encodeToString(bytes))
    }

    val front = outcome.frontData
    val back = outcome.backData
    val mrz = outcome.mrzResult

    val bestFullDoc = mrz?.fullCccdNumber?.takeIf { it.length >= 9 }
        ?: front?.cccdNumber?.takeIf { it.length >= 9 }
        ?: mrz?.documentNumber?.takeIf { it.isNotBlank() }
        ?: front?.documentNumber?.takeIf { it.isNotBlank() }
    val cleanDigits = bestFullDoc?.filter { it.isDigit() }.orEmpty()
    val can6 = cleanDigits.takeIf { it.length >= 6 }?.takeLast(6)

    val dobYYMMDD = mrz?.birthDateYYMMDD?.takeIf { it.length == 6 }
        ?: front?.birthDateYYMMDD?.takeIf { it.length == 6 }
    val expYYMMDD = mrz?.expiryDateYYMMDD?.takeIf { it.length == 6 }
        ?: front?.expiryDateYYMMDD?.takeIf { it.length == 6 }
        ?: back?.expiryDate?.let { NativeNfcCandidateNormalize(it) }?.takeIf { it.length == 6 }

    val dobDDMMYYYY = CardOcrAndMrzParser.yymmddToDdMmYyyy(dobYYMMDD, isBirth = true)
    val expDDMMYYYY = back?.expiryDate?.takeIf { it.isNotBlank() }
        ?: CardOcrAndMrzParser.yymmddToDdMmYyyy(expYYMMDD, isBirth = false)

    bestFullDoc?.let { doc ->
        tokenStore.putValue("ocr_doc_number", doc)
        if (cleanDigits.length >= 9) {
            tokenStore.putValue("citizen_id", cleanDigits)
        }
    }
    can6?.let { tokenStore.putValue("ocr_can", it) }
    dobYYMMDD?.let { tokenStore.putValue("ocr_dob_yymmdd", it) }
    expYYMMDD?.let { tokenStore.putValue("ocr_expiry_yymmdd", it) }
    dobDDMMYYYY?.let {
        tokenStore.putValue("ocr_dob_ddmmyyyy", it)
        tokenStore.putValue("date_of_birth", it)
    }
    expDDMMYYYY?.let {
        tokenStore.putValue("ocr_expiry_ddmmyyyy", it)
        tokenStore.putValue("expiry_date", it)
    }

    val bestName = front?.fullName?.takeIf { it.isNotBlank() } ?: mrz?.fullName?.takeIf { it.isNotBlank() }
    bestName?.let {
        tokenStore.putValue("ocr_full_name", it)
        tokenStore.putValue(SessionKeys.FULL_NAME, it)
    }
    val bestGender = front?.gender?.takeIf { it.isNotBlank() } ?: mrz?.gender?.takeIf { it.isNotBlank() }
    bestGender?.let {
        tokenStore.putValue("ocr_gender", it)
        tokenStore.putValue("gender", it)
    }
    front?.placeOfOrigin?.takeIf { it.isNotBlank() }?.let {
        tokenStore.putValue("ocr_place_of_origin", it)
        tokenStore.putValue("place_of_origin", it)
    }
    front?.placeOfResidence?.takeIf { it.isNotBlank() }?.let {
        tokenStore.putValue("ocr_place_of_residence", it)
        tokenStore.putValue("place_of_residence", it)
    }
    val bestIssueDate = back?.issueDate?.takeIf { it.isNotBlank() } ?: mrz?.issueDate?.takeIf { it.isNotBlank() }
    bestIssueDate?.let {
        tokenStore.putValue("ocr_issue_date", it)
        tokenStore.putValue("issue_date", it)
    }
    back?.issuingAuthority?.takeIf { it.isNotBlank() }?.let {
        tokenStore.putValue("ocr_issuing_authority", it)
        tokenStore.putValue("issuing_authority", it)
    }
    back?.personalIdentification?.takeIf { it.isNotBlank() }?.let {
        tokenStore.putValue("ocr_personal_id", it)
        tokenStore.putValue("personal_identification", it)
    }
    mrz?.rawLines?.takeIf { it.isNotEmpty() }?.let { lines ->
        tokenStore.putValue("ocr_mrz_raw_lines", lines.joinToString("\n"))
        tokenStore.putValue("mrz_raw_lines", lines.joinToString("\n"))
    }
    val ocrPayloadMap = buildMap<String, Any?> {
        put("source", "OCR")
        bestFullDoc?.takeIf { it.isNotBlank() }?.let { put("documentNumber", it) }
        bestName?.let { put("fullName", it) }
        dobDDMMYYYY?.let { put("dateOfBirth", it) }
        bestGender?.let { put("gender", it) }
        expDDMMYYYY?.let { put("expiryDate", it) }
        bestIssueDate?.let { put("issueDate", it) }
        front?.placeOfOrigin?.takeIf { it.isNotBlank() }?.let { put("placeOfOrigin", it) }
        front?.placeOfResidence?.takeIf { it.isNotBlank() }?.let { put("placeOfResidence", it) }
        back?.personalIdentification?.takeIf { it.isNotBlank() }?.let { put("personalIdentification", it) }
        back?.issuingAuthority?.takeIf { it.isNotBlank() }?.let { put("issuingAuthority", it) }
        mrz?.rawLines?.takeIf { it.isNotEmpty() }?.let { put("mrzRawLines", it) }
    }
    if (ocrPayloadMap.size > 1) {
        tokenStore.putValue("ekyc_ocr_nfc_json", EkycAiRepository.mapToJsonObject(ocrPayloadMap).toString())
    }
    tokenStore.putValue("ekyc_card_scanned", "true")
}

private fun NativeNfcCandidateNormalize(raw: String): String =
    com.senhong.bank.core.ekyc.nfc.NativeNfcCccdReader.normalizeToYYMMDD(raw)
