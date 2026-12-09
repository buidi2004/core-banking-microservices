package com.senhong.bank.nativeapp.feature.ekyc

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.HourglassTop
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.senhong.bank.core.data.api.EkycAiSessionDto
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.EkycVerificationOutcome
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.security.TokenStore
import com.senhong.ekyc_sdk.camera.LivenessUiSnapshot
import com.senhong.ekyc_sdk.camera.NativeLivenessSession
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.util.Locale

@Composable
fun FaceLivenessScreen(
    onOpenNfcCccd: () -> Unit,
    onBack: () -> Unit,
    ekycAiRepository: EkycAiRepository? = null,
    tokenStore: TokenStore? = null,
    onKycApproved: (() -> Unit)? = null,
    isOnboarding: Boolean = false,
    onSkipOnboardingStep: (() -> Unit)? = null,
    continueButtonText: String = if (isOnboarding) "Tiếp Tục Thiết Lập Mã PIN 6 Số" else "Hoàn tất",
    skipOnboardingText: String = "Bỏ qua · Tạo mã PIN",
) {
    val context = LocalContext.current
    val tokens = SenTheme.tokens
    val scope = rememberCoroutineScope()
    val session = remember { NativeLivenessSession() }

    var hasCameraPermission by remember {
        mutableStateOf(
            ContextCompat.checkSelfPermission(context, Manifest.permission.CAMERA) ==
                PackageManager.PERMISSION_GRANTED,
        )
    }
    var aiSession by remember { mutableStateOf<EkycAiSessionDto?>(null) }
    var snapshot by remember { mutableStateOf(LivenessUiSnapshot()) }
    var isCreatingSession by remember { mutableStateOf(ekycAiRepository != null) }
    var isUploadingVerify by remember { mutableStateOf(false) }
    var missingChipPhoto by remember { mutableStateOf(false) }
    var verificationOutcome by remember { mutableStateOf<EkycVerificationOutcome?>(null) }
    var capturedSelfieBytes by remember { mutableStateOf<ByteArray?>(null) }
    var fillLightOn by rememberSaveable { mutableStateOf(false) }
    var cachedChipPhotoB64 by remember { mutableStateOf<String?>(null) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var retryTick by remember { mutableIntStateOf(0) }

    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestPermission(),
    ) { granted ->
        hasCameraPermission = granted
        if (!granted) {
            isCreatingSession = false
            errorMessage = "Cần cấp quyền Camera để thực hiện xác thực khuôn mặt eKYC."
        }
    }

    LaunchedEffect(Unit) {
        if (!hasCameraPermission) {
            permissionLauncher.launch(Manifest.permission.CAMERA)
        }
    }

    LaunchedEffect(hasCameraPermission, retryTick, ekycAiRepository) {
        if (!hasCameraPermission || ekycAiRepository == null) return@LaunchedEffect
        isCreatingSession = true
        isUploadingVerify = false
        missingChipPhoto = false
        verificationOutcome = null
        capturedSelfieBytes = null
        errorMessage = null
        aiSession = null
        snapshot = LivenessUiSnapshot()

        val chipB64 = ekycAiRepository.getChipPhotoBase64FromStatus()
        val frontFallbackB64 = tokenStore?.getValue("ekyc_front_image_b64")
        cachedChipPhotoB64 = chipB64?.takeIf { it.isNotBlank() } ?: frontFallbackB64?.takeIf { it.isNotBlank() }
        if (cachedChipPhotoB64.isNullOrBlank()) {
            missingChipPhoto = true
            isCreatingSession = false
            return@LaunchedEffect
        }

        when (val res = ekycAiRepository.createSession(purpose = "EKYC_ONBOARDING")) {
            is AppResult.Success -> {
                aiSession = res.data
                session.configureSession(
                    sessionId = res.data.sessionId,
                    challenges = res.data.challenges,
                    context = context,
                )
            }
            is AppResult.Failure -> {
                errorMessage = res.error.message
            }
        }
        isCreatingSession = false
    }

    LaunchedEffect(snapshot.captureBundle, aiSession) {
        val bundle = snapshot.captureBundle ?: return@LaunchedEffect
        val repo = ekycAiRepository ?: return@LaunchedEffect
        val activeSess = aiSession ?: return@LaunchedEffect
        if (isUploadingVerify || verificationOutcome != null) return@LaunchedEffect

        isUploadingVerify = true
        capturedSelfieBytes = bundle.bestFrameJpeg
        errorMessage = null
        val chipB64 = cachedChipPhotoB64?.takeIf { it.isNotBlank() }
            ?: repo.getChipPhotoBase64FromStatus()?.takeIf { it.isNotBlank() }
            ?: tokenStore?.getValue("ekyc_front_image_b64")?.takeIf { it.isNotBlank() }
        val frontB64 = tokenStore?.getValue("ekyc_front_image_b64")?.takeIf { it.isNotBlank() }
        val backB64 = tokenStore?.getValue("ekyc_back_image_b64")?.takeIf { it.isNotBlank() }
        val (chipBytes, frontBytes, backBytes) = withContext(Dispatchers.Default) {
            Triple(
                decodeBase64Flexible(chipB64),
                decodeBase64Flexible(frontB64),
                decodeBase64Flexible(backB64),
            )
        }
        if (chipBytes == null || chipBytes.isEmpty()) {
            isUploadingVerify = false
            missingChipPhoto = true
            return@LaunchedEffect
        }

        val docNumber = tokenStore?.getValue("citizen_id")
        val expiryDate = tokenStore?.getValue("expiry_date")
        when (
            val res = repo.verifyOnboarding(
                session = activeSess,
                selfieBytes = bundle.bestFrameJpeg,
                chipPhotoBytes = chipBytes,
                frontImageBytes = frontBytes,
                backImageBytes = backBytes,
                documentNumber = docNumber,
                expiryDate = expiryDate,
                auxFrames = bundle.auxFramesJpeg,
                burstFrames = bundle.burstFramesJpeg,
                challengesCompleted = bundle.completedChallenges,
                cameraAttestation = bundle.cameraAttestation,
            )
        ) {
            is AppResult.Success -> {
                val outcome = res.data
                if (outcome.isApproved) {
                    repo.refreshSessionAndSyncProfile()
                    onKycApproved?.invoke()
                    verificationOutcome = outcome
                } else if (outcome.isManualReview) {
                    verificationOutcome = outcome
                } else {
                    val simPct = (outcome.similarity * 100).toInt()
                    errorMessage = outcome.errorMessage
                        ?: "Khuôn mặt chưa khớp dữ liệu chip CCCD (Độ tương đồng: $simPct%). Vui lòng thử lại."
                }
            }
            is AppResult.Failure -> {
                errorMessage = res.error.message
            }
        }
        isUploadingVerify = false
    }

    val isCameraActive = hasCameraPermission &&
        !snapshot.isCompleted &&
        !isCreatingSession &&
        !missingChipPhoto &&
        errorMessage == null &&
        (ekycAiRepository == null || aiSession != null)

    val showOverlayTopHeader = isCreatingSession ||
        isUploadingVerify ||
        missingChipPhoto ||
        errorMessage != null ||
        verificationOutcome != null ||
        (ekycAiRepository == null && snapshot.isCompleted)

    FaceScanBrightnessEffect(
        isActive = isCameraActive && !showOverlayTopHeader,
        fillLightOn = fillLightOn,
        hintCode = snapshot.hintCode,
        meanBrightness = snapshot.meanBrightness,
        session = session,
        targetWindow = (context as? Activity)?.window,
    )

    Box(
        modifier = Modifier
            .fillMaxSize()
            .then(
                if (!isCameraActive || showOverlayTopHeader) {
                    Modifier.background(Color.Black)
                } else {
                    Modifier
                },
            ),
    ) {
        if (isCameraActive) {
            Qd2345CameraPreview(
                session = session,
                onSnapshot = {
                    snapshot = it
                    val best = it.captureBundle?.bestFrameJpeg
                    if (best != null && capturedSelfieBytes == null) {
                        capturedSelfieBytes = best
                    }
                },
            )
            if (!showOverlayTopHeader) {
                FaceIdLivenessOverlay(
                    snapshot = snapshot,
                    fillLightOn = fillLightOn,
                    onToggleFillLight = { fillLightOn = !fillLightOn },
                    onCancel = onBack,
                    title = if (isOnboarding) "Bước 3/4 · Face ID" else "QĐ 2345",
                    skipLabel = if (isOnboarding && onSkipOnboardingStep != null) skipOnboardingText else null,
                    onSkip = onSkipOnboardingStep,
                )
            }
        }

        if (showOverlayTopHeader) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .statusBarsPadding()
                    .padding(horizontal = 12.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    IconButton(onClick = onBack, enabled = !isUploadingVerify) {
                        Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Quay lại", tint = Color.White)
                    }
                    Column {
                        Text("Xác thực khuôn mặt (eKYC)", style = MaterialTheme.typography.titleLarge, color = Color.White)
                        Text(
                            text = "Active Liveness & ArcFace 512-d · QĐ 2345/QĐ-NHNN",
                            style = MaterialTheme.typography.labelSmall,
                            color = Color.White.copy(alpha = 0.80f),
                        )
                    }
                }
            }
        }

        when {
            isCreatingSession || isUploadingVerify -> {
                Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(22.dp),
                    ) {
                        FaceIdAnimatedRing(
                            diameter = 184.dp,
                            progress = if (isUploadingVerify) 1f else 0f,
                            isCompleted = false,
                        ) {
                            CircularProgressIndicator(color = Color.White, strokeWidth = 2.6.dp)
                        }
                        Text(
                            text = if (isCreatingSession) {
                                "Đang khởi động camera sinh trắc học..."
                            } else {
                                "Đang mã hóa AES-256-GCM & đối soát ảnh chip C06..."
                            },
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 15.5.sp,
                            fontWeight = FontWeight.Medium,
                            color = Color.White.copy(alpha = 0.85f),
                            textAlign = TextAlign.Center,
                        )
                    }
                }
            }

            missingChipPhoto -> {
                Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Contactless,
                                contentDescription = null,
                                tint = tokens.brandPrimary,
                                modifier = Modifier.size(54.dp),
                            )
                            Text(
                                text = "Chưa có dữ liệu ảnh chip CCCD",
                                style = MaterialTheme.typography.headlineSmall,
                                color = tokens.textPrimary,
                                textAlign = TextAlign.Center,
                            )
                            Text(
                                text = "Theo QĐ 2345/QĐ-NHNN, cần đọc chip NFC trên thẻ CCCD trước để hệ thống đối soát 1:1 với khuôn mặt của bạn.",
                                style = MaterialTheme.typography.bodyMedium,
                                color = tokens.textSecondary,
                                textAlign = TextAlign.Center,
                            )
                            SenActionButton(
                                text = "Quét chip CCCD (NFC) ngay",
                                onClick = onOpenNfcCccd,
                                modifier = Modifier.fillMaxWidth(),
                            )
                            if (isOnboarding && onSkipOnboardingStep != null) {
                                TextButton(onClick = onSkipOnboardingStep) {
                                    Text(
                                        text = skipOnboardingText,
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            }
                        }
                    }
                }
            }

            errorMessage != null -> {
                Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.ErrorOutline,
                                contentDescription = null,
                                tint = tokens.financialDebit,
                                modifier = Modifier.size(52.dp),
                            )
                            Text(
                                text = "Xác thực khuôn mặt chưa đạt",
                                style = MaterialTheme.typography.headlineSmall,
                                color = tokens.textPrimary,
                                textAlign = TextAlign.Center,
                            )
                            Text(
                                text = errorMessage.orEmpty(),
                                style = MaterialTheme.typography.bodyMedium,
                                color = tokens.textSecondary,
                                textAlign = TextAlign.Center,
                            )
                            SenActionButton(
                                text = "Quét lại khuôn mặt",
                                onClick = {
                                    scope.launch {
                                        session.reset()
                                        retryTick++
                                    }
                                },
                                modifier = Modifier.fillMaxWidth(),
                            )
                            if (isOnboarding && onSkipOnboardingStep != null) {
                                TextButton(onClick = onSkipOnboardingStep) {
                                    Text(
                                        text = skipOnboardingText,
                                        color = tokens.brandPrimaryText,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                }
                            }
                        }
                    }
                }
            }

            verificationOutcome != null || (ekycAiRepository == null && snapshot.isCompleted) -> {
                val outcome = verificationOutcome
                val isApproved = outcome?.isApproved ?: true
                val simText = outcome?.let {
                    String.format(Locale.US, "%.1f%%", (it.similarity * 100.0).coerceIn(0.0, 100.0))
                } ?: "—"
                val selfieBitmap = remember(capturedSelfieBytes) {
                    val bytes = capturedSelfieBytes
                    if (bytes != null && bytes.isNotEmpty()) {
                        runCatching { BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap() }.getOrNull()
                    } else {
                        null
                    }
                }
                val accent = if (isApproved) Color(0xFF059669) else Color(0xFFD97706)

                Box(modifier = Modifier.fillMaxSize().padding(24.dp), contentAlignment = Alignment.Center) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp)) {
                        Column(
                            modifier = Modifier.padding(24.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            if (selfieBitmap != null) {
                                Image(
                                    bitmap = selfieBitmap,
                                    contentDescription = "Ảnh chân dung eKYC",
                                    contentScale = ContentScale.Crop,
                                    modifier = Modifier
                                        .size(84.dp)
                                        .clip(CircleShape)
                                        .border(2.5.dp, accent, CircleShape),
                                )
                            } else {
                                Icon(
                                    imageVector = if (isApproved) Icons.Rounded.VerifiedUser else Icons.Rounded.HourglassTop,
                                    contentDescription = null,
                                    tint = accent,
                                    modifier = Modifier.size(56.dp),
                                )
                            }
                            Text(
                                text = if (isApproved) "Xác thực eKYC thành công!" else "Hồ sơ chờ hậu kiểm",
                                fontFamily = BeVietnamProFontFamily,
                                fontSize = 20.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.textPrimary,
                                textAlign = TextAlign.Center,
                            )
                            if (isApproved) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(accent.copy(alpha = 0.08f))
                                        .border(0.75.dp, accent.copy(alpha = 0.30f), RoundedCornerShape(14.dp))
                                        .padding(12.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                    verticalArrangement = Arrangement.spacedBy(4.dp),
                                ) {
                                    Text(
                                        text = "AI Biometrics & Anti-Spoofing",
                                        fontSize = 11.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = accent,
                                    )
                                    Text(
                                        text = "SCRFD + ArcFace (512-d) & MiniFASNetV2\nKhớp mặt: $simText | Liveness: Đạt chuẩn QĐ 2345",
                                        fontSize = 12.sp,
                                        color = tokens.textSecondary,
                                        textAlign = TextAlign.Center,
                                        lineHeight = 17.sp,
                                    )
                                }
                            } else {
                                Text(
                                    text = outcome.errorMessage ?: "Hồ sơ đã được tiếp nhận để chuyên viên xác nhận.",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = tokens.textSecondary,
                                    textAlign = TextAlign.Center,
                                )
                            }
                            Spacer(modifier = Modifier.height(4.dp))
                            SenActionButton(
                                text = if (isOnboarding) continueButtonText else "Hoàn tất",
                                onClick = {
                                    if (isOnboarding && onSkipOnboardingStep != null) {
                                        onSkipOnboardingStep()
                                    } else {
                                        onBack()
                                    }
                                },
                                modifier = Modifier.fillMaxWidth(),
                            )
                            if (!isApproved) {
                                OutlinedButton(
                                    onClick = {
                                        scope.launch {
                                            session.reset()
                                            retryTick++
                                        }
                                    },
                                    shape = RoundedCornerShape(14.dp),
                                    modifier = Modifier.fillMaxWidth().height(46.dp),
                                ) {
                                    Text("Quét lại khuôn mặt", fontWeight = FontWeight.SemiBold)
                                }
                            }
                        }
                    }
                }
            }

            else -> Unit
        }
    }
}

internal fun decodeBase64Flexible(raw: String?): ByteArray? {
    val cleaned = raw
        ?.trim()
        ?.substringAfter("base64,", raw.trim())
        ?.replace("\\s".toRegex(), "")
        ?.takeIf { it.isNotEmpty() }
        ?: return null
    return runCatching {
        java.util.Base64.getDecoder().decode(cleaned)
    }.recoverCatching {
        java.util.Base64.getUrlDecoder().decode(cleaned)
    }.getOrNull()?.takeIf { it.isNotEmpty() }
}
