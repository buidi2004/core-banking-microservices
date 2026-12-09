package com.senhong.bank.nativeapp.feature.ekyc

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.util.Log
import android.view.SurfaceView
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.annotation.OptIn
import androidx.camera.core.CameraSelector
import androidx.camera.core.ExperimentalGetImage
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.Preview
import androidx.camera.core.UseCase
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import android.util.Size
import com.senhong.ekyc_sdk.internal.SafeTaskExecutor
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.compose.ui.window.DialogWindowProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.LocalLifecycleOwner
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetectorOptions
import com.senhong.bank.core.data.api.EkycAiSessionDto
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.model.AppResult
import com.senhong.ekyc_sdk.camera.LivenessUiSnapshot
import com.senhong.ekyc_sdk.camera.NativeLivenessSession
import kotlinx.coroutines.launch
import java.util.concurrent.Executors

/**
 * Màn xác thực khuôn mặt 1:1 theo QĐ 2345/QĐ-NHNN cho mọi giao dịch >= 10.000.000đ
 * hoặc tổng giao dịch ngày > 20.000.000đ:
 * 1. POST /ekyc/ai/session (purpose=TRANSACTION_QD2345)
 * 2. Chụp active liveness + IQA + CameraAttestation
 * 3. Mã hóa lai AES-256-GCM + RSA-OAEP -> POST /ekyc/ai/face-verify -> biometricProof
 * 4. Đổi biometricProof -> POST /security/biometric/verify -> trả về biometricToken
 */
@Composable
fun Qd2345FaceVerifyDialog(
    ekycAiRepository: EkycAiRepository,
    deviceId: String? = null,
    subtitle: String = "Xác thực sinh trắc học theo QĐ 2345/QĐ-NHNN",
    onVerified: (biometricToken: String) -> Unit,
    onDismiss: () -> Unit,
) {
    val context = LocalContext.current
    val tokens = SenTheme.tokens
    val scope = rememberCoroutineScope()
    val livenessSession = remember { NativeLivenessSession() }

    var hasCameraPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED,
        )
    }
    var activeSession by remember { mutableStateOf<EkycAiSessionDto?>(null) }
    var snapshot by remember { mutableStateOf(LivenessUiSnapshot()) }
    var isInitializing by remember { mutableStateOf(true) }
    var isVerifying by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var retryCounter by remember { mutableIntStateOf(0) }
    var fillLightOn by rememberSaveable { mutableStateOf(false) }

    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        hasCameraPermission = granted
        if (!granted) {
            errorMessage = "Cần cấp quyền Camera để xác thực khuôn mặt QĐ 2345/QĐ-NHNN."
            isInitializing = false
        }
    }

    LaunchedEffect(Unit) {
        if (!hasCameraPermission) {
            permissionLauncher.launch(Manifest.permission.CAMERA)
        }
    }

    LaunchedEffect(hasCameraPermission, retryCounter) {
        if (!hasCameraPermission) return@LaunchedEffect
        isInitializing = true
        isVerifying = false
        errorMessage = null
        activeSession = null
        snapshot = LivenessUiSnapshot()
        when (val res = ekycAiRepository.createSession(purpose = "TRANSACTION_QD2345")) {
            is AppResult.Success -> {
                activeSession = res.data
                livenessSession.configureSession(
                    sessionId = res.data.sessionId,
                    challenges = res.data.challenges,
                    context = context,
                )
            }
            is AppResult.Failure -> {
                errorMessage = res.error.message
            }
        }
        isInitializing = false
    }

    LaunchedEffect(snapshot.captureBundle, activeSession) {
        val bundle = snapshot.captureBundle ?: return@LaunchedEffect
        val sess = activeSession ?: return@LaunchedEffect
        if (isVerifying) return@LaunchedEffect
        isVerifying = true
        errorMessage = null
        when (
            val res = ekycAiRepository.verifyTransactionFaceAndGetToken(
                session = sess,
                selfieBytes = bundle.bestFrameJpeg,
                auxFrames = bundle.auxFramesJpeg,
                burstFrames = bundle.burstFramesJpeg,
                challengesCompleted = bundle.completedChallenges,
                cameraAttestation = bundle.cameraAttestation,
                deviceId = deviceId,
            )
        ) {
            is AppResult.Success -> {
                isVerifying = false
                onVerified(res.data)
            }
            is AppResult.Failure -> {
                isVerifying = false
                errorMessage = res.error.message
            }
        }
    }

    Dialog(
        onDismissRequest = { if (!isVerifying) onDismiss() },
        properties = DialogProperties(
            usePlatformDefaultWidth = false,
            dismissOnBackPress = !isVerifying,
            dismissOnClickOutside = false,
        ),
    ) {
        val dialogWindow = (LocalView.current.parent as? DialogWindowProvider)?.window
        DisposableEffect(dialogWindow) {
            dialogWindow?.apply {
                setBackgroundDrawable(
                    android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT),
                )
                clearFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            }
            onDispose {}
        }
        val showBlockingCard = isInitializing || isVerifying || errorMessage != null
        val isLiveCameraVisible = hasCameraPermission && activeSession != null && !snapshot.isCompleted && !showBlockingCard
        val brightnessWindow = dialogWindow ?: (context as? Activity)?.window
        FaceScanBrightnessEffect(
            isActive = isLiveCameraVisible,
            fillLightOn = fillLightOn,
            hintCode = snapshot.hintCode,
            meanBrightness = snapshot.meanBrightness,
            session = livenessSession,
            targetWindow = brightnessWindow,
        )
        Box(
            modifier = Modifier
                .fillMaxSize()
                .then(if (!isLiveCameraVisible) Modifier.background(Color.Black) else Modifier),
        ) {
            if (hasCameraPermission && activeSession != null && !snapshot.isCompleted && errorMessage == null) {
                Qd2345CameraPreview(
                    session = livenessSession,
                    isDialogOverlay = true,
                    onSnapshot = { snapshot = it },
                )
            }

            if (!showBlockingCard && !snapshot.isCompleted && activeSession != null) {
                FaceIdLivenessOverlay(
                    snapshot = snapshot,
                    fillLightOn = fillLightOn,
                    onToggleFillLight = { fillLightOn = !fillLightOn },
                    onCancel = { if (!isVerifying) onDismiss() },
                    title = "QĐ 2345/QĐ-NHNN",
                )
            } else {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .statusBarsPadding()
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    IconButton(onClick = { if (!isVerifying) onDismiss() }, enabled = !isVerifying) {
                        Icon(Icons.Rounded.Close, contentDescription = "Đóng", tint = Color.White)
                    }
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "Xác Thực Khuôn Mặt QĐ 2345",
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                            color = Color.White,
                        )
                        Text(
                            text = subtitle,
                            fontSize = 11.5.sp,
                            color = Color.White.copy(alpha = 0.78f),
                        )
                    }
                }
            }

            when {
                isInitializing || isVerifying -> {
                    Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                        Column(
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(20.dp),
                        ) {
                            FaceIdAnimatedRing(
                                diameter = 184.dp,
                                progress = if (isVerifying) 1f else 0f,
                                isCompleted = false,
                            ) {
                                CircularProgressIndicator(color = Color.White, strokeWidth = 2.6.dp)
                            }
                            Text(
                                text = if (isInitializing) {
                                    "Đang khởi động camera sinh trắc học..."
                                } else {
                                    "Đang đối soát khuôn mặt 1:1 với hồ sơ C06..."
                                },
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Medium,
                                color = Color.White.copy(alpha = 0.85f),
                                textAlign = TextAlign.Center,
                            )
                        }
                    }
                }
                errorMessage != null -> {
                    Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(22.dp)) {
                            Column(
                                modifier = Modifier.padding(22.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(12.dp),
                            ) {
                                Icon(
                                    Icons.Rounded.ErrorOutline,
                                    contentDescription = null,
                                    tint = tokens.financialDebit,
                                    modifier = Modifier.size(44.dp),
                                )
                                Text(
                                    text = "Xác thực chưa thành công",
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.textPrimary,
                                )
                                Text(
                                    text = errorMessage.orEmpty(),
                                    fontSize = 13.sp,
                                    color = tokens.textSecondary,
                                    textAlign = TextAlign.Center,
                                )
                                Spacer(modifier = Modifier.height(4.dp))
                                SenActionButton(
                                    text = "Quét lại khuôn mặt",
                                    onClick = {
                                        scope.launch {
                                            livenessSession.reset()
                                            retryCounter++
                                        }
                                    },
                                    modifier = Modifier.fillMaxWidth(),
                                )
                                SenActionButton(
                                    text = "Hủy xác thực",
                                    secondary = true,
                                    onClick = onDismiss,
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                }
                else -> Unit
            }
        }
    }
}

@Composable
internal fun FaceScanBrightnessEffect(
    isActive: Boolean,
    fillLightOn: Boolean,
    hintCode: String?,
    meanBrightness: Double?,
    session: NativeLivenessSession,
    targetWindow: Window?,
) {
    DisposableEffect(isActive, targetWindow) {
        if (isActive) {
            session.boostBrightness(targetWindow)
            if (fillLightOn) {
                session.setFillLightEnabled(targetWindow, true)
            }
        }
        onDispose {
            if (isActive) {
                session.restoreBrightness(targetWindow)
            }
        }
    }

    LaunchedEffect(isActive, fillLightOn, targetWindow) {
        if (isActive) {
            session.setFillLightEnabled(targetWindow, fillLightOn)
        }
    }

    LaunchedEffect(isActive, hintCode, meanBrightness, targetWindow) {
        if (isActive) {
            session.maybeBoostBrightnessOnFrame(targetWindow, hintCode, meanBrightness)
        }
    }
}

@OptIn(ExperimentalGetImage::class)
@Composable
internal fun Qd2345CameraPreview(
    session: NativeLivenessSession,
    isDialogOverlay: Boolean = false,
    onSnapshot: (LivenessUiSnapshot) -> Unit,
) {
    val lifecycleOwner = LocalLifecycleOwner.current
    val executor = remember { SafeTaskExecutor.newDaemonSingleThreadExecutor("qd2345-face-analysis") }
    val disposed = remember { AtomicBoolean(false) }
    val processingFrame = remember { AtomicBoolean(false) }
    val lastAnalyzedAtMs = remember { AtomicLong(0L) }
    val boundState = remember { AtomicReference<Pair<ProcessCameraProvider, Array<UseCase>>?>(null) }
    val detector = remember {
        FaceDetection.getClient(
            FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_ALL)
                .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_ALL)
                .build(),
        )
    }

    DisposableEffect(Unit) {
        onDispose {
            disposed.set(true)
            boundState.getAndSet(null)?.let { (provider, useCases) ->
                runCatching { provider.unbind(*useCases) }
            }
            val cleanupRan = runCatching {
                executor.execute {
                    runCatching { detector.close() }
                    runCatching { executor.shutdown() }
                }
            }.isSuccess
            if (!cleanupRan) {
                runCatching { detector.close() }
                runCatching { executor.shutdown() }
            }
        }
    }

    val statusTopDp = WindowInsets.statusBars.asPaddingValues().calculateTopPadding().value
    val navBottomDp = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding().value
    var previewAspect by remember { mutableFloatStateOf(0.75f) }

    BoxWithConstraints(
        modifier = Modifier
            .fillMaxSize()
            .clipToBounds(),
    ) {
        val geom = computeFaceIdLayoutGeometry(
            widthDp = maxWidth.value,
            heightDp = maxHeight.value,
            statusTopDp = statusTopDp,
            navBottomDp = navBottomDp,
            previewAspect = previewAspect,
        )

        AndroidView(
            modifier = Modifier
                .offset(x = geom.previewLeftDp.dp, y = geom.previewTopDp.dp)
                .width(geom.previewWidthDp.dp)
                .height(geom.previewHeightDp.dp),
            factory = { ctx ->
                val previewView = PreviewView(ctx).apply {
                    layoutParams = ViewGroup.LayoutParams(
                        ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.MATCH_PARENT,
                    )
                    // FIT_CENTER trong khung 3:4 giữ nguyên FOV góc rộng tự nhiên (không zoom-crop ~1.67x)
                    // đồng thời SurfaceView (PERFORMANCE) tránh đen camera trên Exynos/Mali
                    implementationMode = PreviewView.ImplementationMode.PERFORMANCE
                    scaleType = PreviewView.ScaleType.FIT_CENTER
                    setBackgroundColor(android.graphics.Color.TRANSPARENT)
                    if (isDialogOverlay) {
                        setOnHierarchyChangeListener(object : ViewGroup.OnHierarchyChangeListener {
                            override fun onChildViewAdded(parent: View?, child: View?) {
                                (child as? SurfaceView)?.setZOrderMediaOverlay(true)
                            }

                            override fun onChildViewRemoved(parent: View?, child: View?) = Unit
                        })
                        for (i in 0 until childCount) {
                            (getChildAt(i) as? SurfaceView)?.setZOrderMediaOverlay(true)
                        }
                    }
                }
                val mainExecutor = ContextCompat.getMainExecutor(ctx)
                val providerFuture = ProcessCameraProvider.getInstance(ctx)
                providerFuture.addListener(
                    {
                        if (disposed.get()) return@addListener
                        val cameraProvider = runCatching { providerFuture.get() }.getOrNull() ?: return@addListener
                        if (disposed.get()) return@addListener

                        val resSelector = ResolutionSelector.Builder()
                            .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                            .setResolutionStrategy(
                                ResolutionStrategy(
                                    Size(960, 720),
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

                        val safeExec = SafeTaskExecutor.wrap(executor) {
                            processingFrame.set(false)
                        }
                        val analysis = ImageAnalysis.Builder()
                            .setResolutionSelector(resSelector)
                            .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                            .setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_YUV_420_888)
                            .build()
                            .also { imageAnalysis ->
                                imageAnalysis.setAnalyzer(safeExec) { imageProxy ->
                                    val mediaImage = imageProxy.image
                                    val nowMs = System.currentTimeMillis()
                                    if (
                                        disposed.get() ||
                                        mediaImage == null ||
                                        nowMs - lastAnalyzedAtMs.get() < 90L ||
                                        !processingFrame.compareAndSet(false, true)
                                    ) {
                                        imageProxy.close()
                                        return@setAnalyzer
                                    }
                                    lastAnalyzedAtMs.set(nowMs)

                                    val rot = imageProxy.imageInfo.rotationDegrees
                                    val rotW = if (rot == 90 || rot == 270) imageProxy.height else imageProxy.width
                                    val rotH = if (rot == 90 || rot == 270) imageProxy.width else imageProxy.height
                                    if (rotW > 0 && rotH > 0) {
                                        val measuredAspect = (rotW.toFloat() / rotH.toFloat()).coerceIn(0.45f, 1.33f)
                                        if (kotlin.math.abs(measuredAspect - previewAspect) > 0.02f) {
                                            mainExecutor.execute {
                                                if (!disposed.get()) previewAspect = measuredAspect
                                            }
                                        }
                                    }

                                    val task = runCatching {
                                        val inputImage = InputImage.fromMediaImage(
                                            mediaImage,
                                            rot,
                                        )
                                        detector.process(inputImage)
                                    }.getOrNull()
                                    if (task == null) {
                                        processingFrame.set(false)
                                        imageProxy.close()
                                        return@setAnalyzer
                                    }

                                    val safeCallbackExec = SafeTaskExecutor.wrap(executor) {
                                        processingFrame.set(false)
                                        runCatching { imageProxy.close() }
                                    }
                                    task.addOnSuccessListener(safeCallbackExec) { faces ->
                                        if (!disposed.get()) {
                                            val next = runCatching {
                                                session.evaluateImageProxy(
                                                    imageProxy = imageProxy,
                                                    faces = faces,
                                                    context = ctx,
                                                )
                                            }.getOrNull()
                                            if (next != null) {
                                                mainExecutor.execute {
                                                    if (!disposed.get()) onSnapshot(next)
                                                }
                                            }
                                        }
                                    }.addOnCompleteListener(safeCallbackExec) {
                                        processingFrame.set(false)
                                        runCatching { imageProxy.close() }
                                    }
                                }
                            }

                        val selector = if (runCatching { cameraProvider.hasCamera(CameraSelector.DEFAULT_FRONT_CAMERA) }.getOrDefault(true)) {
                            CameraSelector.DEFAULT_FRONT_CAMERA
                        } else {
                            CameraSelector.DEFAULT_BACK_CAMERA
                        }

                        runCatching {
                            cameraProvider.unbindAll()
                            val useCases = arrayOf<UseCase>(preview, analysis)
                            val cam = cameraProvider.bindToLifecycle(
                                lifecycleOwner,
                                selector,
                                preview,
                                analysis,
                            )
                            runCatching { cam.cameraControl.setZoomRatio(1.0f) }
                            boundState.set(cameraProvider to useCases)
                            if (disposed.get()) {
                                boundState.getAndSet(null)?.let { (p, bound) ->
                                    runCatching { p.unbind(*bound) }
                                }
                            }
                        }.onFailure { err ->
                            Log.e("SenFaceCam", "Bind camera failed", err)
                        }
                    },
                    mainExecutor,
                )
                previewView
            },
        )
    }
}
