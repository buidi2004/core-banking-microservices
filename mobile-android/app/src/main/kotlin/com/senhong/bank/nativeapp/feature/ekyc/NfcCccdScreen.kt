package com.senhong.bank.nativeapp.feature.ekyc

import android.app.Activity
import android.content.Intent
import android.graphics.BitmapFactory
import android.nfc.NfcAdapter
import android.provider.Settings
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.DocumentScanner
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.LockOpen
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.ekyc.nfc.CccdChipResult
import com.senhong.bank.core.ekyc.nfc.NativeNfcCccdReader
import com.senhong.bank.core.ekyc.nfc.NfcCccdState
import com.senhong.ekyc_sdk.card.BackCccdResult
import com.senhong.ekyc_sdk.card.CardOcrAndMrzParser
import com.senhong.ekyc_sdk.card.CardScanMode
import com.senhong.ekyc_sdk.card.FrontCccdResult
import com.senhong.ekyc_sdk.card.MrzResult
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.security.SessionKeys
import com.senhong.bank.core.security.TokenStore
import com.senhong.bank.nativeapp.feature.auth.AuthFourStepTracker
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

private val APPLE_BLUE = Color(0xFF007AFF)
private val EMERALD_GREEN = Color(0xFF059669)
private val EMERALD_BADGE_BG = Color(0xFFD1FAE5)
private val EMERALD_BADGE_TEXT = Color(0xFF047857)
private val PLACEMENT_GUIDES = listOf(
    DevicePlacementGuide(
        tabLabel = "Samsung / Android",
        summary = "Samsung / Android: Áp thẻ vào GIỮA LƯNG MÁY",
        zoneTag = "VÙNG GIỮA LƯNG MÁY",
        steps = listOf(
            "Tháo ốp lưng dày hoặc ốp kim loại / có gắn nam châm.",
            "Đặt phần chip đồng trên CCCD áp sát vùng giữa mặt lưng (dưới cụm camera).",
            "Giữ yên vị trí 2–4 giây khi điện thoại rung cho đến khi đọc xong.",
        ),
    ),
    DevicePlacementGuide(
        tabLabel = "iPhone",
        summary = "iPhone: Chạm mép trên thẻ CCCD vào ĐỈNH MÁY",
        zoneTag = "ĐỈNH MÁY (CẠNH CAMERA)",
        steps = listOf(
            "Đặt nửa trên của thẻ CCCD chạm sát vào mép đỉnh trên cùng mặt lưng iPhone.",
            "Không trượt thẻ khi thanh tiến độ đã chạy sang giai đoạn Mở khóa.",
            "Giữ nguyên cho đến khi vòng tròn CoreNFC báo 100%.",
        ),
    ),
    DevicePlacementGuide(
        tabLabel = "Xiaomi / OPPO",
        summary = "Xiaomi / OPPO: Đặt thẻ ngay DƯỚI CỤM CAMERA",
        zoneTag = "NGAY DƯỚI CỤM CAMERA",
        steps = listOf(
            "Bật NFC trong Bảng điều khiển nhanh và tháo ví kẹp thẻ sau lưng.",
            "Áp chip đồng CCCD ngay phía dưới cụm camera sau ở nửa trên thân máy.",
            "Nếu mất tín hiệu giữa chừng, nhấc thẻ ra 1 giây rồi áp lại nhẹ nhàng.",
        ),
    ),
)

private data class DevicePlacementGuide(
    val tabLabel: String,
    val summary: String,
    val zoneTag: String,
    val steps: List<String>,
)

@Composable
fun NfcCccdScreen(
    onBack: () -> Unit,
    repository: ProfileSupportRepository? = null,
    tokenStore: TokenStore? = null,
    isOnboarding: Boolean = false,
    onContinueOnboarding: (() -> Unit)? = null,
    onChipPhotoRead: ((String) -> Unit)? = null,
    continueOnboardingLabel: String = "Tiếp tục: Quét khuôn mặt (Bước 3)",
    skipOnboardingLabel: String = "Bỏ qua NFC, tiếp tục Quét khuôn mặt (Bước 3)",
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val activity = context as? Activity
    val focusManager = LocalFocusManager.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val scrollState = rememberScrollState()
    val placementRequester = remember { BringIntoViewRequester() }

    val reader = remember { NativeNfcCccdReader() }
    val state by reader.state.collectAsStateWithLifecycle()

    var selectedGuideTab by rememberSaveable { mutableIntStateOf(0) }
    var canInput by rememberSaveable { mutableStateOf("") }
    var bacDocNumber by rememberSaveable { mutableStateOf("") }
    var bacBirthDate by rememberSaveable { mutableStateOf("") }
    var bacExpiryDate by rememberSaveable { mutableStateOf("") }
    var syncedCitizenId by rememberSaveable { mutableStateOf<String?>(null) }
    var nfcSyncStatus by rememberSaveable { mutableStateOf<String?>(null) }

    var hasAutoCredentials by rememberSaveable { mutableStateOf(false) }
    var didAutoStart by rememberSaveable { mutableStateOf(false) }
    var activeQuickScanMode by remember { mutableStateOf<CardScanMode?>(null) }
    var cachedFrontOcr by remember { mutableStateOf<FrontCccdResult?>(null) }
    var cachedBackOcr by remember { mutableStateOf<BackCccdResult?>(null) }
    var cachedMrzOcr by remember { mutableStateOf<MrzResult?>(null) }
    var cachedFrontImageB64 by remember { mutableStateOf<String?>(null) }
    var cachedBackImageB64 by remember { mutableStateOf<String?>(null) }

    val nfcAdapter = remember(context) { NfcAdapter.getDefaultAdapter(context) }
    val isNfcDisabled = nfcAdapter == null || !nfcAdapter.isEnabled
    var showNfcWarning by rememberSaveable { mutableStateOf(isNfcDisabled) }

    fun triggerNfcScan() {
        focusManager.clearFocus()
        if (hasAutoCredentials) {
            if (activity == null) return
            reader.startReadingAuto(
                activity = activity,
                documentNumber = bacDocNumber.ifBlank { cachedFrontOcr?.cccdNumber ?: cachedFrontOcr?.documentNumber },
                birthDate = bacBirthDate.ifBlank { cachedMrzOcr?.birthDateYYMMDD ?: cachedFrontOcr?.birthDateYYMMDD },
                expiryDate = bacExpiryDate.ifBlank { cachedMrzOcr?.expiryDateYYMMDD ?: cachedFrontOcr?.expiryDateYYMMDD },
                canSixDigits = canInput,
            )
        } else {
            reader.stopReading()
            activeQuickScanMode = CardScanMode.FRONT_THEN_BACK
        }
    }

    DisposableEffect(Unit) {
        onDispose { reader.release() }
    }

    // Nạp khóa bảo mật từ Bước 1 (Camera CCCD OCR/QR/MRZ) hoặc hồ sơ đã lưu
    LaunchedEffect(repository, tokenStore) {
        val scannedFlag = tokenStore?.getValue("ekyc_card_scanned") == "true"
        cachedFrontImageB64 = tokenStore?.getValue("ekyc_front_image_b64")?.takeIf { it.isNotBlank() }
        cachedBackImageB64 = tokenStore?.getValue("ekyc_back_image_b64")?.takeIf { it.isNotBlank() }

        val ocrDoc = tokenStore?.getValue("ocr_doc_number")?.trim().orEmpty()
        val ocrDob = tokenStore?.getValue("ocr_dob_yymmdd")?.trim().orEmpty()
        val ocrDobDisplay = tokenStore?.getValue("ocr_dob_ddmmyyyy")?.trim().orEmpty()
        val ocrExp = tokenStore?.getValue("ocr_expiry_yymmdd")?.trim().orEmpty()
        val ocrExpDisplay = tokenStore?.getValue("ocr_expiry_ddmmyyyy")?.trim().orEmpty()
        val ocrCan = tokenStore?.getValue("ocr_can")?.filter { it.isDigit() }.orEmpty()

        val frontOcrLoaded = FrontCccdResult(
            cccdNumber = ocrDoc.takeIf { it.length >= 9 },
            documentNumber = ocrDoc.takeIf { it.length >= 6 }?.takeLast(9),
            birthDateYYMMDD = ocrDob.takeIf { it.length == 6 },
            expiryDateYYMMDD = ocrExp.takeIf { it.length == 6 },
            fullName = tokenStore?.getValue("ocr_full_name"),
            gender = tokenStore?.getValue("ocr_gender"),
            placeOfOrigin = tokenStore?.getValue("ocr_place_of_origin"),
            placeOfResidence = tokenStore?.getValue("ocr_place_of_residence"),
        )
        if (frontOcrLoaded.cccdNumber != null || frontOcrLoaded.fullName != null) {
            cachedFrontOcr = frontOcrLoaded
        }
        val backOcrLoaded = BackCccdResult(
            issueDate = tokenStore?.getValue("ocr_issue_date"),
            expiryDate = ocrExpDisplay.takeIf { it.isNotBlank() },
            issuingAuthority = tokenStore?.getValue("ocr_issuing_authority"),
            personalIdentification = tokenStore?.getValue("ocr_personal_id"),
            canNumber = ocrCan.takeIf { it.length == 6 },
        )
        if (backOcrLoaded.issueDate != null || backOcrLoaded.canNumber != null || backOcrLoaded.expiryDate != null) {
            cachedBackOcr = backOcrLoaded
        }
        if (ocrDoc.length >= 9 && ocrDob.length == 6 && ocrExp.length == 6) {
            cachedMrzOcr = MrzResult(
                documentNumber = ocrDoc.takeLast(9),
                birthDateYYMMDD = ocrDob,
                expiryDateYYMMDD = ocrExp,
                fullName = tokenStore?.getValue("ocr_full_name").orEmpty(),
                isValidChecksum = true,
                wasAutoCorrected = false,
                fullCccdNumber = ocrDoc,
                issueDate = tokenStore?.getValue("ocr_issue_date"),
                gender = tokenStore?.getValue("ocr_gender"),
            )
        }

        if (ocrCan.length == 6 && canInput.length < 6) canInput = ocrCan
        if (ocrDoc.length >= 6 && bacDocNumber.isBlank()) bacDocNumber = ocrDoc
        if (ocrDobDisplay.isNotBlank() && bacBirthDate.isBlank()) {
            bacBirthDate = ocrDobDisplay
        } else if (ocrDob.length == 6 && bacBirthDate.isBlank()) {
            bacBirthDate = CardOcrAndMrzParser.yymmddToDdMmYyyy(ocrDob, isBirth = true).orEmpty()
        }
        if (ocrExpDisplay.isNotBlank() && bacExpiryDate.isBlank()) {
            bacExpiryDate = ocrExpDisplay
        } else if (ocrExp.length == 6 && bacExpiryDate.isBlank()) {
            bacExpiryDate = CardOcrAndMrzParser.yymmddToDdMmYyyy(ocrExp, isBirth = false).orEmpty()
        }

        if (scannedFlag || ocrCan.length == 6 || (ocrDoc.length >= 9 && ocrDob.length == 6)) {
            hasAutoCredentials = true
        }

        val cachedCid = tokenStore?.getValue("citizen_id")?.filter { it.isDigit() }.orEmpty()
        if (cachedCid.length >= 6) {
            if (canInput.length < 6) canInput = cachedCid.takeLast(6)
            if (bacDocNumber.isBlank()) bacDocNumber = cachedCid
        }
        val repo = repository ?: return@LaunchedEffect
        val meCid = (repo.getUserProfile() as? AppResult.Success)?.data?.let { me ->
            (me["citizenId"] as? JsonPrimitive)?.contentOrNull
                ?: (me["nationalId"] as? JsonPrimitive)?.contentOrNull
                ?: (me["documentNumber"] as? JsonPrimitive)?.contentOrNull
        }?.filter { it.isDigit() }.orEmpty()
        if (meCid.length >= 6) {
            if (canInput.length < 6) canInput = meCid.takeLast(6)
            if (bacDocNumber.isBlank()) bacDocNumber = meCid
            return@LaunchedEffect
        }
        val kycDoc = (repo.getKycStatus(includeChipPhoto = false) as? AppResult.Success)?.data?.let { k ->
            (k["documentNumber"] as? JsonPrimitive)?.contentOrNull
        }?.filter { it.isDigit() }.orEmpty()
        if (kycDoc.length >= 6) {
            if (canInput.length < 6) canInput = kycDoc.takeLast(6)
            if (bacDocNumber.isBlank()) bacDocNumber = kycDoc
        }
    }

    // Tự động kích hoạt đọc NFC ngay khi có khóa từ camera (khớp Flutter _hasAutoCredentials -> startNfcSession)
    LaunchedEffect(hasAutoCredentials, isNfcDisabled, activeQuickScanMode) {
        if (
            hasAutoCredentials &&
            !didAutoStart &&
            !isNfcDisabled &&
            activeQuickScanMode == null &&
            activity != null &&
            state is NfcCccdState.Idle
        ) {
            didAutoStart = true
            triggerNfcScan()
        }
    }

    // Hợp nhất dữ liệu chip với OCR/MRZ từ camera trước khi hiển thị & đồng bộ máy chủ C06
    LaunchedEffect(state, repository, tokenStore) {
        val successState = state as? NfcCccdState.Success ?: return@LaunchedEffect
        val r = CardOcrAndMrzParser.mergeChipWithOcr(
            chip = successState.result,
            front = cachedFrontOcr,
            back = cachedBackOcr,
            mrz = cachedMrzOcr,
        )
        if (r.citizenId.isBlank()) return@LaunchedEffect

        val readAtFormatted = SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.getDefault()).format(Date())
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        persistChipResultLocally(tokenStore, r, readAtFormatted)
        r.facePhotoBase64?.takeIf { it.isNotBlank() }?.let { photo ->
            val encoded = photo.substringAfter("base64,", photo)
            onChipPhotoRead?.invoke("data:image/jpeg;base64,$encoded")
        }

        val repo = repository ?: return@LaunchedEffect
        if (syncedCitizenId == r.citizenId) return@LaunchedEffect
        nfcSyncStatus = "Đang đồng bộ dữ liệu chip C06 lên máy chủ..."
        val payloadMap = r.rawFields.filterKeys {
            it != "facePhotoBytes" && it != "dg13Bytes" && it != "paEvidence"
        } + mapOf(
            "source" to "NFC_CHIP",
            "documentNumber" to r.citizenId,
            "cccdNumber" to r.citizenId,
            "fullName" to r.fullName,
            "dateOfBirth" to r.dateOfBirth,
            "gender" to r.gender,
            "nationality" to r.nationality,
            "placeOfOrigin" to r.placeOfOrigin,
            "placeOfResidence" to r.placeOfResidence,
            "expiryDate" to r.expiryDate,
            "authMethod" to r.authMethod,
            "chipAuthMethod" to r.authMethod,
            "chipReadAt" to readAtFormatted,
        )
        val frontB64 = cachedFrontImageB64 ?: tokenStore?.getValue("ekyc_front_image_b64")
        val backB64 = cachedBackImageB64 ?: tokenStore?.getValue("ekyc_back_image_b64")
        when (
            val res = repo.syncKycNfc(
                documentNumber = r.citizenId,
                nfcData = payloadMap,
                chipPhotoBase64 = r.facePhotoBase64,
                frontImageBase64 = frontB64,
                backImageBase64 = backB64,
            )
        ) {
            is AppResult.Success -> {
                syncedCitizenId = r.citizenId
                val remoteStatus = (res.data?.get("verificationStatus") as? JsonPrimitive)?.contentOrNull
                    ?: (res.data?.get("status") as? JsonPrimitive)?.contentOrNull
                if (!remoteStatus.isNullOrBlank()) {
                    tokenStore?.putValue("profile_kyc_status", remoteStatus)
                    tokenStore?.putValue(
                        SessionKeys.KYC_VERIFIED,
                        (remoteStatus.equals("APPROVED", true) || remoteStatus.equals("VERIFIED", true)).toString(),
                    )
                }
                nfcSyncStatus = "Đã đồng bộ dữ liệu chip C06 lên hệ thống"
            }
            is AppResult.Failure -> {
                // Fallback đồng bộ thông tin nhân thân sang identity-service nếu nfc-sync gián đoạn (khớp Flutter)
                runCatching {
                    repo.updateUserProfile(
                        fullName = r.fullName,
                        email = tokenStore?.getValue("profile_email").orEmpty(),
                        dob = r.dateOfBirth,
                        address = r.placeOfResidence.ifBlank { r.placeOfOrigin },
                        gender = r.gender,
                    )
                }
                nfcSyncStatus = "Chưa đồng bộ máy chủ: ${res.error.message}"
            }
        }
    }

    val isScanningOverlayVisible = state is NfcCccdState.WaitingForCard || state is NfcCccdState.Reading

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFF8F9FB)),
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .navigationBarsPadding()
                .imePadding(),
        ) {
            // AppBar căn trái khớp Flutter _buildAppBar()
            NfcLeftAlignedAppBar(
                onBack = {
                    reader.stopReading()
                    onBack()
                },
            )

            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(scrollState)
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                if (isOnboarding) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(16.dp)) {
                        AuthFourStepTracker(
                            currentStep = 2,
                            modifier = Modifier.padding(horizontal = 12.dp, vertical = 12.dp),
                        )
                    }
                }

                // 1. Card Radar Quét NFC đứng đầu tiên (khớp Flutter)
                NfcRadarScanCard(
                    state = state,
                    isNfcDisabled = isNfcDisabled,
                    showNfcWarning = showNfcWarning,
                    placementSummary = PLACEMENT_GUIDES[selectedGuideTab].summary,
                    onTapRadar = { triggerNfcScan() },
                    onDismissWarning = { showNfcWarning = false },
                    onOpenNfcSettings = {
                        runCatching {
                            context.startActivity(Intent(Settings.ACTION_NFC_SETTINGS))
                        }
                    },
                    onScrollToDiagram = {
                        scope.launch { placementRequester.bringIntoView() }
                    },
                )

                // 2. Dữ liệu trích xuất chip / Khóa tự động từ camera (không dùng nhập tay thủ công)
                if (state is NfcCccdState.Success) {
                    val rawSuccess = (state as NfcCccdState.Success).result
                    val mergedResult = remember(rawSuccess, cachedFrontOcr, cachedBackOcr, cachedMrzOcr) {
                        CardOcrAndMrzParser.mergeChipWithOcr(
                            chip = rawSuccess,
                            front = cachedFrontOcr,
                            back = cachedBackOcr,
                            mrz = cachedMrzOcr,
                        )
                    }
                    CccdExtractedDataCard(
                        result = mergedResult,
                        syncStatus = nfcSyncStatus,
                        isSynced = syncedCitizenId == mergedResult.citizenId,
                    )
                } else if (hasAutoCredentials) {
                    NfcAutoCredentialsReadyBanner(
                        citizenIdHint = bacDocNumber.ifBlank { cachedFrontOcr?.cccdNumber ?: canInput },
                        onRescanCardCamera = {
                            reader.stopReading()
                            activeQuickScanMode = CardScanMode.FRONT_THEN_BACK
                        },
                    )
                } else {
                    NfcCameraRequiredCard(
                        onScanTwoSides = {
                            reader.stopReading()
                            activeQuickScanMode = CardScanMode.FRONT_THEN_BACK
                        },
                    )
                }

                // Lỗi đọc chip (nếu có) — chỉ dùng nút quét lại NFC hoặc quét lại camera CCCD
                if (state is NfcCccdState.Error) {
                    NfcErrorAlertCard(
                        message = (state as NfcCccdState.Error).message,
                        onRetry = { triggerNfcScan() },
                    )
                    OutlinedButton(
                        onClick = {
                            reader.stopReading()
                            activeQuickScanMode = CardScanMode.FRONT_THEN_BACK
                        },
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(44.dp),
                    ) {
                        Icon(Icons.Rounded.CameraAlt, contentDescription = null, modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(6.dp))
                        Text(
                            text = "Quét lại 2 mặt thẻ CCCD (Camera)",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }
                }

                // 3. Sơ đồ đặt thẻ trực quan theo dòng máy (Samsung / iPhone / Xiaomi)
                NfcPlacementGuideCard(
                    selectedTab = selectedGuideTab,
                    onSelectTab = { selectedGuideTab = it },
                    modifier = Modifier.bringIntoViewRequester(placementRequester),
                )

                Spacer(modifier = Modifier.height(8.dp))
            }

            // 4. Sticky Bottom Action Bar khớp Flutter _buildActionBottom()
            NfcStickyActionDock(
                isSuccess = state is NfcCccdState.Success,
                isReading = state is NfcCccdState.Reading,
                isWaiting = state is NfcCccdState.WaitingForCard,
                hasAutoCredentials = hasAutoCredentials,
                isOnboarding = isOnboarding,
                continueOnboardingLabel = continueOnboardingLabel,
                skipOnboardingLabel = skipOnboardingLabel,
                onStartScan = { triggerNfcScan() },
                onRescanOther = {
                    reader.reset()
                    activeQuickScanMode = CardScanMode.FRONT_THEN_BACK
                },
                onCompleteOrContinue = {
                    if (isOnboarding && onContinueOnboarding != null) {
                        onContinueOnboarding()
                    } else {
                        onBack()
                    }
                },
                onSkipOnboarding = onContinueOnboarding,
            )
        }

        // 5. Lớp phủ CoreNFC Scanning Sheet (Full-screen overlay khi WaitingForCard / Reading)
        AnimatedVisibility(
            visible = isScanningOverlayVisible && activeQuickScanMode == null,
            enter = fadeIn(tween(220)) + slideInVertically(tween(260)) { it / 5 },
            exit = fadeOut(tween(180)) + slideOutVertically(tween(200)) { it / 5 },
        ) {
            NfcScanningSheetOverlay(
                state = state,
                onCancel = { reader.reset() },
            )
        }

        // 6. Camera quét nhanh Mặt trước (OCR) hoặc Mặt sau (MRZ) khi bấm nút trong form thủ công
        activeQuickScanMode?.let { quickMode ->
            CccdCardScannerScreen(
                mode = quickMode,
                tokenStore = tokenStore,
                initialFrontData = cachedFrontOcr,
                isOnboarding = false,
                onBack = { activeQuickScanMode = null },
                onCompleted = { outcome ->
                    activeQuickScanMode = null
                    outcome.frontData?.let { front ->
                        cachedFrontOcr = front
                        front.cccdNumber?.takeIf { it.length >= 6 }?.let { cid ->
                            canInput = cid.takeLast(6)
                            bacDocNumber = cid
                        }
                        front.birthDateDDMMYYYY?.let { bacBirthDate = it }
                        front.expiryDateDDMMYYYY?.let { bacExpiryDate = it }
                    }
                    outcome.backData?.let { cachedBackOcr = it }
                    outcome.mrzResult?.let { mrz ->
                        cachedMrzOcr = mrz
                        val bestDoc = mrz.fullCccdNumber?.takeIf { it.length >= 6 } ?: mrz.documentNumber
                        if (bestDoc.length >= 6) {
                            bacDocNumber = bestDoc
                            bestDoc.filter(Char::isDigit).takeIf { it.length >= 6 }?.let { canInput = it.takeLast(6) }
                        }
                        CardOcrAndMrzParser.yymmddToDdMmYyyy(mrz.birthDateYYMMDD, isBirth = true)?.let {
                            bacBirthDate = it
                        }
                        CardOcrAndMrzParser.yymmddToDdMmYyyy(mrz.expiryDateYYMMDD, isBirth = false)?.let {
                            bacExpiryDate = it
                        }
                    }
                    outcome.frontBytes?.let { cachedFrontImageB64 = java.util.Base64.getEncoder().encodeToString(it) }
                    outcome.backBytes?.let { cachedBackImageB64 = java.util.Base64.getEncoder().encodeToString(it) }
                    hasAutoCredentials = true
                    didAutoStart = false
                    if (!isNfcDisabled && activity != null) {
                        triggerNfcScan()
                    }
                },
            )
        }
    }
}

@Composable
private fun NfcAutoCredentialsReadyBanner(
    citizenIdHint: String,
    onRescanCardCamera: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(if (tokens.isDark) Color(0xFF064E3B).copy(alpha = 0.25f) else Color(0xFFECFDF5))
            .border(0.85.dp, EMERALD_GREEN.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
            .padding(horizontal = 16.dp, vertical = 14.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(
                imageVector = Icons.Rounded.VerifiedUser,
                contentDescription = null,
                tint = EMERALD_GREEN,
                modifier = Modifier.size(18.dp),
            )
            Text(
                text = "Đã nạp khóa bảo mật tự động từ camera",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 13.5.sp,
                fontWeight = FontWeight.Bold,
                color = if (tokens.isDark) Color(0xFF6EE7B7) else EMERALD_BADGE_TEXT,
            )
        }
        val maskedId = if (citizenIdHint.length >= 6) "Số CCCD kết thúc ***${citizenIdHint.takeLast(4)} • " else ""
        Text(
            text = "${maskedId}Hãy áp thẻ CCCD vào đúng vùng NFC theo hướng dẫn bên dưới.",
            fontSize = 12.sp,
            color = tokens.textSecondary,
            textAlign = TextAlign.Center,
            lineHeight = 17.sp,
        )
        TextButton(
            onClick = onRescanCardCamera,
            modifier = Modifier.height(40.dp),
        ) {
            Icon(Icons.Rounded.CameraAlt, contentDescription = null, modifier = Modifier.size(15.dp), tint = tokens.brandPrimaryText)
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = "Quét lại 2 mặt thẻ CCCD",
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                color = tokens.brandPrimaryText,
            )
        }
    }
}

@Composable
private fun NfcCameraRequiredCard(
    onScanTwoSides: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(22.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(
            imageVector = Icons.Rounded.DocumentScanner,
            contentDescription = null,
            tint = tokens.brandPrimary,
            modifier = Modifier.size(30.dp),
        )
        Text(
            text = "Quét camera thẻ CCCD để đọc chip NFC",
            fontFamily = BeVietnamProFontFamily,
            fontSize = 14.5.sp,
            fontWeight = FontWeight.Bold,
            color = tokens.textPrimary,
            textAlign = TextAlign.Center,
        )
        Text(
            text = "Hệ thống tự động đọc mã QR mặt trước và dải mã MRZ mặt sau để mở khóa chip CCCD — hoàn toàn không cần nhập tay.",
            fontSize = 12.sp,
            color = tokens.textSecondary,
            textAlign = TextAlign.Center,
            lineHeight = 17.5.sp,
        )
        SenActionButton(
            text = "Quét 2 mặt thẻ CCCD (QR + MRZ)",
            onClick = onScanTwoSides,
            modifier = Modifier.fillMaxWidth(),
        )
    }
}

@Composable
private fun NfcLeftAlignedAppBar(onBack: () -> Unit) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.5.dp, tokens.surfaceHairlineBorder)
            .statusBarsPadding()
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            modifier = Modifier
                .size(44.dp)
                .shadow(
                    elevation = if (tokens.isDark) 0.dp else 2.dp,
                    shape = CircleShape,
                    ambientColor = Color.Black.copy(alpha = 0.08f),
                )
                .clip(CircleShape)
                .background(if (tokens.isDark) tokens.buttonSecondaryBg else Color.White)
                .border(0.75.dp, if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFCBD5E1), CircleShape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onBack()
                },
            contentAlignment = Alignment.Center,
        ) {
            Icon(Icons.Rounded.ChevronLeft, contentDescription = "Quay lại", tint = tokens.textPrimary, modifier = Modifier.size(24.dp))
        }

        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = "Xác thực Chip CCCD (NFC)",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 17.5.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = "Quyết định 2345/QĐ-NHNN",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                color = tokens.brandPrimary,
            )
        }

        Row(
            modifier = Modifier
                .clip(RoundedCornerShape(12.dp))
                .background(if (tokens.isDark) Color(0xFF064E3B).copy(alpha = 0.55f) else EMERALD_BADGE_BG)
                .border(0.75.dp, EMERALD_GREEN.copy(alpha = 0.55f), RoundedCornerShape(12.dp))
                .padding(horizontal = 9.dp, vertical = 5.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            Icon(
                imageVector = Icons.Rounded.Shield,
                contentDescription = null,
                tint = if (tokens.isDark) Color(0xFF34D399) else EMERALD_BADGE_TEXT,
                modifier = Modifier.size(13.dp),
            )
            Text(
                text = "C06 BCA",
                fontSize = 10.5.sp,
                fontWeight = FontWeight.Bold,
                color = if (tokens.isDark) Color(0xFF34D399) else EMERALD_BADGE_TEXT,
            )
        }
    }
}

@Composable
private fun NfcRadarScanCard(
    state: NfcCccdState,
    isNfcDisabled: Boolean,
    showNfcWarning: Boolean,
    placementSummary: String,
    onTapRadar: () -> Unit,
    onDismissWarning: () -> Unit,
    onOpenNfcSettings: () -> Unit,
    onScrollToDiagram: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val rippleTransition = rememberInfiniteTransition(label = "nfc_radar")
    val pulseScale by rippleTransition.animateFloat(
        initialValue = 0.94f,
        targetValue = 1.08f,
        animationSpec = infiniteRepeatable(tween(1300, easing = LinearEasing), RepeatMode.Reverse),
        label = "pulse",
    )

    val (accentColor, badgeText, heading, subheading) = when (state) {
        NfcCccdState.WaitingForCard, is NfcCccdState.Reading -> RadarStyle(
            color = APPLE_BLUE,
            badge = "ĐANG QUÉT CHIP – GIỮ YÊN THẺ",
            title = "Giữ thẻ sát mặt lưng điện thoại",
            subtitle = "Đang kết nối giao thức ICAO 9303, vui lòng không di chuyển thẻ trong vài giây.",
        )
        is NfcCccdState.Success -> RadarStyle(
            color = EMERALD_GREEN,
            badge = "ĐỌC CHIP C06 THÀNH CÔNG",
            title = "Đã xác thực dữ liệu CCCD",
            subtitle = "Thông tin định danh & ảnh chân dung DG2 đã sẵn sàng cho bước đối soát sinh trắc học.",
        )
        is NfcCccdState.Error -> RadarStyle(
            color = tokens.financialDebit,
            badge = "CHƯA ĐỌC ĐƯỢC – CHẠM ĐỂ THỬ LẠI",
            title = "Quá trình đọc bị gián đoạn",
            subtitle = "Kiểm tra lại mã CAN / thông tin BAC và đặt sát chip đồng vào đúng vùng NFC.",
        )
        NfcCccdState.Idle -> RadarStyle(
            color = tokens.brandPrimary,
            badge = "SẴN SÀNG QUÉT – ÁP THẺ VÀO LƯNG",
            title = "Chạm để bắt đầu đọc CCCD",
            subtitle = "Nhập 6 số CAN hoặc thông tin BAC bên dưới, bấm quét và áp mặt lưng thẻ vào điện thoại.",
        )
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(24.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(24.dp))
            .padding(18.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            modifier = Modifier
                .size(136.dp)
                .clip(CircleShape)
                .clickable(onClick = onTapRadar),
            contentAlignment = Alignment.Center,
        ) {
            Box(
                modifier = Modifier
                    .size(132.dp)
                    .graphicsLayer {
                        scaleX = pulseScale
                        scaleY = pulseScale
                    }
                    .clip(CircleShape)
                    .background(accentColor.copy(alpha = 0.08f)),
            )
            Box(
                modifier = Modifier
                    .size(104.dp)
                    .clip(CircleShape)
                    .background(accentColor.copy(alpha = 0.15f)),
            )
            Box(
                modifier = Modifier
                    .size(76.dp)
                    .clip(CircleShape)
                    .background(accentColor),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = when (state) {
                        is NfcCccdState.Success -> Icons.Rounded.VerifiedUser
                        is NfcCccdState.Error -> Icons.Rounded.ErrorOutline
                        else -> Icons.Rounded.Contactless
                    },
                    contentDescription = "NFC Radar",
                    tint = Color.White,
                    modifier = Modifier.size(38.dp),
                )
            }
        }

        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(14.dp))
                .background(accentColor.copy(alpha = 0.10f))
                .border(0.75.dp, accentColor.copy(alpha = 0.38f), RoundedCornerShape(14.dp))
                .padding(horizontal = 12.dp, vertical = 5.dp),
        ) {
            Text(
                text = badgeText,
                fontSize = 10.5.sp,
                fontWeight = FontWeight.Bold,
                color = accentColor,
            )
        }

        Text(
            text = heading,
            fontFamily = BeVietnamProFontFamily,
            fontSize = 19.sp,
            fontWeight = FontWeight.Bold,
            color = tokens.textPrimary,
            textAlign = TextAlign.Center,
        )
        Text(
            text = subheading,
            fontSize = 12.5.sp,
            color = tokens.textSecondary,
            textAlign = TextAlign.Center,
            lineHeight = 18.sp,
        )

        AnimatedVisibility(visible = isNfcDisabled && showNfcWarning) {
            val warnBg = if (tokens.isDark) Color(0xFF7F1D1D).copy(alpha = 0.36f) else Color(0xFFFEF2F2)
            val warnBorder = if (tokens.isDark) Color(0xFFEF4444).copy(alpha = 0.45f) else Color(0xFFFECACA)
            val warnText = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFB91C1C)
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(warnBg)
                    .border(0.75.dp, warnBorder, RoundedCornerShape(14.dp))
                    .padding(12.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Icon(Icons.Rounded.ErrorOutline, contentDescription = null, tint = warnText, modifier = Modifier.size(18.dp))
                    Text(
                        text = "Cảnh báo: NFC phần cứng chưa được bật trong Cài đặt máy!",
                        fontSize = 12.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = warnText,
                        modifier = Modifier.weight(1f),
                    )
                    Icon(
                        Icons.Rounded.Close,
                        contentDescription = "Ẩn",
                        tint = warnText,
                        modifier = Modifier.size(18.dp).clickable(onClick = onDismissWarning),
                    )
                }
                TextButton(
                    onClick = onOpenNfcSettings,
                    modifier = Modifier.align(Alignment.End),
                ) {
                    Text("Mở Cài đặt NFC →", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = warnText)
                }
            }
        }

        // Thanh nhắc nhanh vị trí + cuộn tới sơ đồ chi tiết (khớp Flutter _buildQuickPlacementBar)
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(14.dp))
                .background(if (tokens.isDark) tokens.buttonSecondaryBg else Color(0xFFF8FAFC))
                .border(0.5.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                .clickable(onClick = onScrollToDiagram)
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(Icons.Rounded.PhoneAndroid, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(18.dp))
            Text(
                text = placementSummary,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                color = tokens.textPrimary,
                modifier = Modifier.weight(1f),
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = "Xem sơ đồ ↓",
                fontSize = 11.5.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.brandPrimaryText,
            )
        }
    }
}

private data class RadarStyle(
    val color: Color,
    val badge: String,
    val title: String,
    val subtitle: String,
)

@Composable
private fun NfcErrorAlertCard(
    message: String,
    onRetry: () -> Unit,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(if (tokens.isDark) Color(0xFF7F1D1D).copy(alpha = 0.28f) else Color(0xFFFEF2F2))
            .border(0.75.dp, tokens.financialDebit.copy(alpha = 0.45f), RoundedCornerShape(18.dp))
            .padding(14.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Icon(Icons.Rounded.ErrorOutline, contentDescription = null, tint = tokens.financialDebit, modifier = Modifier.size(22.dp))
        Text(
            text = message,
            fontSize = 12.5.sp,
            color = tokens.financialDebit,
            modifier = Modifier.weight(1f),
        )
        TextButton(onClick = onRetry) {
            Text("Thử lại", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
        }
    }
}

@Composable
private fun CccdExtractedDataCard(
    result: CccdChipResult,
    syncStatus: String?,
    isSynced: Boolean,
) {
    val tokens = SenTheme.tokens
    val raw = result.rawFields
    fun fieldStr(vararg keys: String): String =
        keys.firstNotNullOfOrNull { k ->
            raw[k]?.toString()?.trim()?.takeIf { it.isNotEmpty() && it != "null" }
        }.orEmpty()

    val sodPresent = (raw["sodPresent"] as? Boolean) == true
    val dataGroupsStr = (raw["dataGroupsRead"] as? List<*>)
        ?.joinToString(", ") { it?.toString().orEmpty() }
        .orEmpty()
    val mrzRawStr = (raw["mrzRawLines"] as? List<*>)
        ?.joinToString(" / ") { it?.toString().orEmpty() }
        .orEmpty()
    val readTime = remember(result.citizenId) {
        SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.getDefault()).format(Date())
    }
    val portraitBitmap = remember(result.facePhotoBytes) {
        val bytes = result.facePhotoBytes
        if (bytes != null && bytes.isNotEmpty()) {
            runCatching { BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.asImageBitmap() }.getOrNull()
        } else {
            null
        }
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(22.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        // Header + Badge HỢP LỆ / ĐÃ ĐỌC
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = EMERALD_GREEN, modifier = Modifier.size(22.dp))
            Text(
                text = "Dữ liệu trích xuất từ Chip C06",
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
                modifier = Modifier.weight(1f),
            )
            Box(
                modifier = Modifier
                    .clip(RoundedCornerShape(10.dp))
                    .background(if (tokens.isDark) Color(0xFF064E3B).copy(alpha = 0.6f) else EMERALD_BADGE_BG)
                    .padding(horizontal = 8.dp, vertical = 4.dp),
            ) {
                Text(
                    text = if (sodPresent) "HỢP LỆ" else "ĐÃ ĐỌC",
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (tokens.isDark) Color(0xFF34D399) else EMERALD_BADGE_TEXT,
                )
            }
        }

        syncStatus?.let { status ->
            Text(
                text = status,
                fontSize = 11.5.sp,
                fontWeight = FontWeight.Medium,
                color = if (isSynced) EMERALD_GREEN else tokens.textSecondary,
            )
        }

        // Section 1 + Ảnh chân dung DG2 90x120
        CccdSectionTitle("1. Thông tin định danh (Chip & CCCD)")
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.Top,
        ) {
            Column(
                modifier = Modifier.weight(1f),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                CccdDataRow("Số CCCD (12 số):", result.citizenId)
                CccdDataRow("Họ và tên:", result.fullName)
                CccdDataRow("Ngày sinh:", result.dateOfBirth)
                CccdDataRow("Giới tính:", result.gender)
                CccdDataRow("Quốc tịch:", result.nationality)
            }
            Box(
                modifier = Modifier
                    .width(90.dp)
                    .height(120.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (tokens.isDark) tokens.buttonSecondaryBg else Color(0xFFF1F5F9))
                    .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(12.dp)),
                contentAlignment = Alignment.Center,
            ) {
                if (portraitBitmap != null) {
                    Image(
                        bitmap = portraitBitmap,
                        contentDescription = "Ảnh chip DG2",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                    )
                } else {
                    Column(
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                        modifier = Modifier.padding(6.dp),
                    ) {
                        Icon(Icons.Rounded.Person, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(28.dp))
                        Text(
                            text = if (result.facePhotoBytes?.isNotEmpty() == true) {
                                "Ảnh DG2 (.jp2)\nchờ đối soát AI"
                            } else {
                                "Chưa có ảnh DG2"
                            },
                            fontSize = 9.5.sp,
                            color = tokens.textSecondary,
                            textAlign = TextAlign.Center,
                            lineHeight = 12.sp,
                        )
                    }
                }
            }
        }

        // Section 2
        CccdSectionTitle("2. Quê quán, Cư trú & Nhân thân (EF.DG13)")
        CccdDataRow("Quê quán:", result.placeOfOrigin.ifBlank { fieldStr("placeOfOrigin") })
        CccdDataRow("Nơi thường trú:", result.placeOfResidence.ifBlank { fieldStr("placeOfResidence") })
        CccdDataRow("Dân tộc:", fieldStr("ethnicity"))
        CccdDataRow("Tôn giáo:", fieldStr("religion"))
        CccdDataRow("Số CMND cũ:", fieldStr("oldDocumentNumber"))
        CccdDataRow("Họ tên Cha:", fieldStr("fatherName"))
        CccdDataRow("Họ tên Mẹ:", fieldStr("motherName"))
        CccdDataRow("Vợ / Chồng:", fieldStr("spouseName"))

        // Section 3
        CccdSectionTitle("3. Thông tin mặt sau & Ngày tạo/cấp")
        CccdDataRow("Ngày cấp:", fieldStr("issueDate"))
        CccdDataRow("Ngày hết hạn:", result.expiryDate)
        CccdDataRow("Cơ quan cấp:", fieldStr("issuingAuthority"))
        CccdDataRow("Đặc điểm nhận dạng:", fieldStr("personalIdentification"))

        // Section 4
        CccdSectionTitle("4. Phần cứng Chip & Bảo mật")
        CccdDataRow("Giao thức mở khóa:", result.authMethod)
        CccdDataRow("Nhóm dữ liệu (EF):", dataGroupsStr)
        CccdDataRow("Chữ ký số SOD:", if (sodPresent) "Đã đọc EF.SOD (CSCA Ready)" else "Không có EF.SOD")
        CccdDataRow("Mã MRZ (DG1):", mrzRawStr)
        CccdDataRow("Thời điểm đọc:", readTime)
    }
}

@Composable
private fun CccdSectionTitle(title: String) {
    val tokens = SenTheme.tokens
    Text(
        text = title,
        fontSize = 12.5.sp,
        fontWeight = FontWeight.Bold,
        color = tokens.brandPrimaryText,
        modifier = Modifier.padding(top = 4.dp),
    )
}

@Composable
private fun CccdDataRow(label: String, value: String) {
    if (value.isBlank()) return
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.Top,
    ) {
        Text(
            text = label,
            fontSize = 11.5.sp,
            color = tokens.textSecondary,
            modifier = Modifier.weight(0.42f),
        )
        Text(
            text = value,
            fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold,
            color = tokens.textPrimary,
            textAlign = TextAlign.End,
            modifier = Modifier.weight(0.58f),
        )
    }
}

@Composable
private fun NfcModeSegmentTab(
    label: String,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Box(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(if (selected) (if (tokens.isDark) tokens.surfaceGlass else Color.White) else Color.Transparent)
            .then(if (selected) Modifier.border(0.5.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(10.dp)) else Modifier)
            .clickable(onClick = onClick)
            .padding(horizontal = 8.dp, vertical = 10.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = label,
            fontSize = 11.5.sp,
            fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
            color = if (selected) tokens.brandPrimary else tokens.textSecondary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun NfcPlacementGuideCard(
    selectedTab: Int,
    onSelectTab: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val guide = PLACEMENT_GUIDES[selectedTab]
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(22.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(22.dp))
            .padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Text(
            text = "Hướng dẫn vị trí đặt chip NFC",
            fontSize = 15.sp,
            fontWeight = FontWeight.Bold,
            color = tokens.textPrimary,
        )

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(12.dp))
                .background(if (tokens.isDark) tokens.buttonSecondaryBg else Color(0xFFF1F5F9))
                .padding(4.dp),
            horizontalArrangement = Arrangement.spacedBy(4.dp),
        ) {
            PLACEMENT_GUIDES.forEachIndexed { idx, item ->
                NfcModeSegmentTab(
                    label = item.tabLabel,
                    selected = selectedTab == idx,
                    onClick = { onSelectTab(idx) },
                    modifier = Modifier.weight(1f),
                )
            }
        }

        // Vector diagram khớp Flutter _NfcPlacementPainter
        NfcPlacementDiagramCanvas(deviceIndex = selectedTab)

        Box(
            modifier = Modifier
                .align(Alignment.CenterHorizontally)
                .clip(RoundedCornerShape(10.dp))
                .background(tokens.brandPrimary.copy(alpha = 0.10f))
                .padding(horizontal = 10.dp, vertical = 4.dp),
        ) {
            Text(
                text = guide.zoneTag,
                fontSize = 10.5.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.brandPrimaryText,
            )
        }

        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            guide.steps.forEachIndexed { index, stepText ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalAlignment = Alignment.Top,
                ) {
                    Box(
                        modifier = Modifier
                            .size(20.dp)
                            .clip(CircleShape)
                            .background(tokens.brandPrimary.copy(alpha = 0.14f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = "${index + 1}",
                            fontSize = 10.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                        )
                    }
                    Text(
                        text = stepText,
                        fontSize = 12.sp,
                        color = tokens.textSecondary,
                        modifier = Modifier.weight(1f),
                        lineHeight = 17.sp,
                    )
                }
            }
        }
    }
}

@Composable
private fun NfcPlacementDiagramCanvas(deviceIndex: Int) {
    val tokens = SenTheme.tokens
    val infinite = rememberInfiniteTransition(label = "nfc_guide_diagram")
    val phase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1500, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "phase",
    )
    val phoneColor = if (tokens.isDark) Color(0xFF1E293B) else Color(0xFF334155)
    val accent = tokens.brandPrimary

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .height(144.dp)
            .clip(RoundedCornerShape(16.dp))
            .background(if (tokens.isDark) tokens.buttonSecondaryBg else Color(0xFFF8FAFC)),
        contentAlignment = Alignment.Center,
    ) {
        Canvas(modifier = Modifier.fillMaxSize()) {
            val phoneW = 74.dp.toPx()
            val phoneH = 120.dp.toPx()
            val px = (size.width - phoneW) / 2f
            val py = (size.height - phoneH) / 2f

            // Thân điện thoại (mặt lưng)
            drawRoundRect(
                color = phoneColor,
                topLeft = Offset(px, py),
                size = Size(phoneW, phoneH),
                cornerRadius = CornerRadius(14.dp.toPx(), 14.dp.toPx()),
            )

            // Cụm camera đặc trưng theo từng dòng máy
            when (deviceIndex) {
                1 -> drawRoundRect(
                    color = Color(0xFF0F172A),
                    topLeft = Offset(px + 8.dp.toPx(), py + 8.dp.toPx()),
                    size = Size(24.dp.toPx(), 24.dp.toPx()),
                    cornerRadius = CornerRadius(6.dp.toPx(), 6.dp.toPx()),
                )
                2 -> drawRoundRect(
                    color = Color(0xFF0F172A),
                    topLeft = Offset(px + phoneW * 0.25f, py + 8.dp.toPx()),
                    size = Size(phoneW * 0.50f, 20.dp.toPx()),
                    cornerRadius = CornerRadius(6.dp.toPx(), 6.dp.toPx()),
                )
                else -> drawRoundRect(
                    color = Color(0xFF0F172A),
                    topLeft = Offset(px + 9.dp.toPx(), py + 8.dp.toPx()),
                    size = Size(13.dp.toPx(), 32.dp.toPx()),
                    cornerRadius = CornerRadius(5.dp.toPx(), 5.dp.toPx()),
                )
            }

            // Vùng ăng-ten NFC target + thẻ CCCD áp vào
            val targetCenter = when (deviceIndex) {
                1 -> Offset(size.width / 2f, py + 12.dp.toPx())
                2 -> Offset(size.width / 2f, py + phoneH * 0.36f)
                else -> Offset(size.width / 2f, py + phoneH * 0.54f)
            }
            drawCircle(
                color = accent.copy(alpha = 0.16f + 0.14f * phase),
                radius = 22.dp.toPx() + 5.dp.toPx() * phase,
                center = targetCenter,
            )
            drawCircle(
                color = accent,
                radius = 12.dp.toPx(),
                center = targetCenter,
                style = Stroke(width = 2.dp.toPx()),
            )

            val cardW = 54.dp.toPx()
            val cardH = 34.dp.toPx()
            val slideOffset = (1f - phase) * 14.dp.toPx()
            val cardTopLeft = Offset(targetCenter.x + slideOffset - cardW * 0.35f, targetCenter.y - cardH / 2f)
            drawRoundRect(
                color = Color(0xFFE0F2FE).copy(alpha = 0.90f),
                topLeft = cardTopLeft,
                size = Size(cardW, cardH),
                cornerRadius = CornerRadius(5.dp.toPx(), 5.dp.toPx()),
            )
            drawRoundRect(
                color = APPLE_BLUE,
                topLeft = cardTopLeft,
                size = Size(cardW, cardH),
                cornerRadius = CornerRadius(5.dp.toPx(), 5.dp.toPx()),
                style = Stroke(width = 1.4.dp.toPx()),
            )
            // Chip đồng vàng trên CCCD
            drawRoundRect(
                color = Color(0xFFF59E0B),
                topLeft = Offset(cardTopLeft.x + 8.dp.toPx(), cardTopLeft.y + 11.dp.toPx()),
                size = Size(11.dp.toPx(), 9.dp.toPx()),
                cornerRadius = CornerRadius(2.dp.toPx(), 2.dp.toPx()),
            )
        }
    }
}

@Composable
private fun NfcStickyActionDock(
    isSuccess: Boolean,
    isReading: Boolean,
    isWaiting: Boolean,
    hasAutoCredentials: Boolean,
    isOnboarding: Boolean,
    continueOnboardingLabel: String,
    skipOnboardingLabel: String,
    onStartScan: () -> Unit,
    onRescanOther: () -> Unit,
    onCompleteOrContinue: () -> Unit,
    onSkipOnboarding: (() -> Unit)?,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.5.dp, tokens.surfaceHairlineBorder)
            .padding(horizontal = 16.dp, vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        if (isSuccess) {
            Button(
                onClick = onCompleteOrContinue,
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = EMERALD_GREEN,
                    contentColor = Color.White,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(50.dp),
            ) {
                Text(
                    text = if (isOnboarding) continueOnboardingLabel else "Lưu thông tin CCCD & Hoàn tất",
                    fontSize = 14.5.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
            OutlinedButton(
                onClick = onRescanOther,
                shape = RoundedCornerShape(14.dp),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(44.dp),
            ) {
                Icon(Icons.Rounded.Refresh, contentDescription = null, modifier = Modifier.size(16.dp))
                Spacer(modifier = Modifier.width(6.dp))
                Text("Quét lại thẻ khác", fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold)
            }
        } else {
            SenActionButton(
                text = when {
                    !hasAutoCredentials -> "Quét 2 mặt thẻ CCCD (QR + MRZ)"
                    isReading -> "Đang đọc dữ liệu chip..."
                    isWaiting -> "Đang chờ áp thẻ CCCD..."
                    else -> "Bắt đầu đọc thẻ NFC"
                },
                loading = isReading,
                onClick = onStartScan,
                modifier = Modifier.fillMaxWidth(),
            )
            if (isOnboarding && onSkipOnboarding != null) {
                TextButton(onClick = onSkipOnboarding) {
                    Text(
                        text = skipOnboardingLabel,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = tokens.brandPrimaryText,
                        textAlign = TextAlign.Center,
                    )
                }
            }
        }
    }
}

@Composable
private fun NfcScanningSheetOverlay(
    state: NfcCccdState,
    onCancel: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val rawProgress = when (state) {
        is NfcCccdState.Reading -> state.progress.toFloat().coerceIn(0.04f, 1f)
        NfcCccdState.WaitingForCard -> 0.04f
        else -> 0f
    }
    val smoothProgress by animateFloatAsState(
        targetValue = rawProgress,
        animationSpec = tween(durationMillis = 320, easing = FastOutSlowInEasing),
        label = "nfc_sheet_progress",
    )

    val subtitle = when (state) {
        is NfcCccdState.Reading -> state.message.ifBlank { "Đang đọc dữ liệu chip (${state.stage})..." }
        else -> "Áp sát mặt lưng chứa chip CCCD vào vùng NFC và giữ yên thiết bị..."
    }

    val backdropBrush = remember {
        Brush.verticalGradient(
            colors = listOf(Color(0xEB3B4A62), Color(0xF5263245)),
        )
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(backdropBrush),
    ) {
        // Minh họa áp thẻ phía trên sheet (khớp Flutter _NfcBackdropHintPainter)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(top = 48.dp, start = 24.dp, end = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            NfcBackdropHintGraphic()
            Text(
                text = "Áp chip đồng vào mặt lưng điện thoại",
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
                color = Color.White,
                textAlign = TextAlign.Center,
            )
        }

        // Bottom CoreNFC sheet bo góc 30dp
        Column(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .fillMaxWidth()
                .clip(RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp))
                .background(if (tokens.isDark) Color(0xFF151923) else Color.White)
                .navigationBarsPadding()
                .padding(horizontal = 24.dp, vertical = 20.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Box(
                modifier = Modifier
                    .width(40.dp)
                    .height(4.dp)
                    .clip(CircleShape)
                    .background(Color(0xFFCBD5E1)),
            )

            Text(
                text = if (state is NfcCccdState.Reading) "Đang đọc Chip CCCD" else "Sẵn sàng quét thẻ",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 20.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
            )

            // Vòng tròn tiến độ Apple Blue #007AFF + số % tabular
            Box(
                modifier = Modifier.size(104.dp),
                contentAlignment = Alignment.Center,
            ) {
                Canvas(modifier = Modifier.fillMaxSize()) {
                    val strokeW = 7.dp.toPx()
                    drawCircle(
                        color = APPLE_BLUE.copy(alpha = 0.14f),
                        style = Stroke(width = strokeW),
                    )
                    drawArc(
                        color = APPLE_BLUE,
                        startAngle = -90f,
                        sweepAngle = 360f * smoothProgress,
                        useCenter = false,
                        style = Stroke(width = strokeW, cap = StrokeCap.Round),
                    )
                }
                if (state is NfcCccdState.Reading) {
                    Text(
                        text = "${(smoothProgress * 100).toInt()}%",
                        style = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 22.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = APPLE_BLUE,
                            fontFeatureSettings = "tnum",
                        ),
                    )
                } else {
                    Icon(
                        imageVector = Icons.Rounded.Contactless,
                        contentDescription = null,
                        tint = APPLE_BLUE,
                        modifier = Modifier.size(40.dp),
                    )
                }
            }

            Text(
                text = subtitle,
                fontSize = 13.sp,
                color = tokens.textSecondary,
                textAlign = TextAlign.Center,
                lineHeight = 18.sp,
            )

            // 4-Stage Stepper khớp Flutter (Kết nối -> Mở khóa -> Dữ liệu -> Chữ ký)
            NfcFourStageStepper(progress = smoothProgress)

            Button(
                onClick = onCancel,
                shape = RoundedCornerShape(14.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = if (tokens.isDark) Color(0xFF262D3D) else Color(0xFFF1F5F9),
                    contentColor = tokens.textPrimary,
                ),
                modifier = Modifier
                    .fillMaxWidth()
                    .height(48.dp),
            ) {
                Text(
                    text = "Hủy bỏ quá trình đọc",
                    fontSize = 14.5.sp,
                    fontWeight = FontWeight.SemiBold,
                )
            }
        }
    }
}

@Composable
private fun NfcBackdropHintGraphic() {
    val infinite = rememberInfiniteTransition(label = "nfc_sheet_hint")
    val pulse by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1300, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "sheet_pulse",
    )
    Canvas(modifier = Modifier.size(160.dp, 110.dp)) {
        val cx = size.width / 2f
        val cy = size.height / 2f
        for (i in 1..3) {
            drawCircle(
                color = Color.White.copy(alpha = (0.35f - i * 0.09f) * (0.6f + 0.4f * pulse)),
                radius = 22.dp.toPx() + i * 12.dp.toPx() + pulse * 6.dp.toPx(),
                center = Offset(cx, cy),
                style = Stroke(width = 1.6.dp.toPx()),
            )
        }
        val cardW = 72.dp.toPx()
        val cardH = 44.dp.toPx()
        drawRoundRect(
            color = Color.White.copy(alpha = 0.18f),
            topLeft = Offset(cx - cardW / 2f, cy - cardH / 2f),
            size = Size(cardW, cardH),
            cornerRadius = CornerRadius(7.dp.toPx(), 7.dp.toPx()),
        )
        drawRoundRect(
            color = Color.White.copy(alpha = 0.85f),
            topLeft = Offset(cx - cardW / 2f, cy - cardH / 2f),
            size = Size(cardW, cardH),
            cornerRadius = CornerRadius(7.dp.toPx(), 7.dp.toPx()),
            style = Stroke(width = 1.6.dp.toPx()),
        )
        drawRoundRect(
            color = Color(0xFFFBBF24),
            topLeft = Offset(cx - cardW / 2f + 10.dp.toPx(), cy - 6.dp.toPx()),
            size = Size(14.dp.toPx(), 11.dp.toPx()),
            cornerRadius = CornerRadius(3.dp.toPx(), 3.dp.toPx()),
        )
    }
}

@Composable
private fun NfcFourStageStepper(progress: Float) {
    val stages = remember {
        listOf(
            "Kết nối" to 0.12f,
            "Mở khóa" to 0.30f,
            "Dữ liệu" to 0.90f,
            "Chữ ký" to 0.98f,
        )
    }
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        stages.forEachIndexed { index, (label, threshold) ->
            val completed = progress >= threshold
            val active = !completed && (index == 0 || progress >= stages[index - 1].second)
            val tint = when {
                completed -> EMERALD_GREEN
                active -> APPLE_BLUE
                else -> Color(0xFF94A3B8)
            }
            Column(
                modifier = Modifier.weight(1f),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(5.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(28.dp)
                        .clip(CircleShape)
                        .background(tint.copy(alpha = if (completed || active) 0.16f else 0.10f))
                        .border(1.dp, tint, CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    if (completed) {
                        Icon(Icons.Rounded.Check, contentDescription = null, tint = tint, modifier = Modifier.size(16.dp))
                    } else {
                        Icon(
                            imageVector = when (index) {
                                0 -> Icons.Rounded.Contactless
                                1 -> Icons.Rounded.Key
                                2 -> Icons.Rounded.Badge
                                else -> Icons.Rounded.LockOpen
                            },
                            contentDescription = null,
                            tint = tint,
                            modifier = Modifier.size(14.dp),
                        )
                    }
                }
                Text(
                    text = label,
                    fontSize = 11.sp,
                    fontWeight = if (completed || active) FontWeight.Bold else FontWeight.Medium,
                    color = if (completed || active) tokens.textPrimary else tokens.textSecondary,
                    maxLines = 1,
                )
            }
        }
    }
}

private suspend fun persistChipResultLocally(
    tokenStore: TokenStore?,
    r: CccdChipResult,
    readAtFormatted: String = SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.getDefault()).format(Date()),
) {
    if (tokenStore == null) return
    tokenStore.putValue("citizen_id", r.citizenId)
    tokenStore.getValue(SessionKeys.USER_ID)
        ?.takeIf { it.isNotBlank() }
        ?.let { tokenStore.putValue("chip_owner_user_id", it) }
    if (r.expiryDate.isNotBlank()) tokenStore.putValue("expiry_date", r.expiryDate)
    r.facePhotoBase64?.takeIf { it.isNotBlank() }?.let { b64 ->
        tokenStore.putValue("chip_photo_base64", b64)
    }
    if (r.fullName.isNotBlank()) tokenStore.putValue(SessionKeys.FULL_NAME, r.fullName)

    fun rawStr(key: String): String? =
        r.rawFields[key]?.toString()?.trim()?.takeIf { it.isNotEmpty() && it != "null" }

    val fieldMappings = listOf(
        "date_of_birth" to "dateOfBirth",
        "gender" to "gender",
        "nationality" to "nationality",
        "place_of_origin" to "placeOfOrigin",
        "place_of_residence" to "placeOfResidence",
        "personal_identification" to "personalIdentification",
        "ethnicity" to "ethnicity",
        "religion" to "religion",
        "father_name" to "fatherName",
        "mother_name" to "motherName",
        "spouse_name" to "spouseName",
        "old_id_number" to "oldDocumentNumber",
        "issue_date" to "issueDate",
        "issuing_authority" to "issuingAuthority",
        "chip_auth_method" to "authMethod",
    )
    for ((storeKey, rawKey) in fieldMappings) {
        val v = rawStr(rawKey) ?: continue
        tokenStore.putValue(storeKey, v)
    }
    tokenStore.putValue("chip_read_at", readAtFormatted)
    (r.rawFields["mrzRawLines"] as? List<*>)?.takeIf { it.isNotEmpty() }?.let { lines ->
        tokenStore.putValue("mrz_raw_lines", lines.joinToString("\n") { it?.toString().orEmpty() })
    }
    (r.rawFields["dataGroupsRead"] as? List<*>)?.takeIf { it.isNotEmpty() }?.let { groups ->
        tokenStore.putValue("data_groups_read", groups.joinToString(", ") { it?.toString().orEmpty() })
    }
    val nfcJsonMap = r.rawFields.filterKeys {
        it != "facePhotoBytes" && it != "dg13Bytes" && it != "paEvidence"
    } + mapOf(
        "source" to "NFC_CHIP",
        "documentNumber" to r.citizenId,
        "cccdNumber" to r.citizenId,
        "fullName" to r.fullName,
        "dateOfBirth" to r.dateOfBirth,
        "gender" to r.gender,
        "nationality" to r.nationality,
        "placeOfOrigin" to r.placeOfOrigin,
        "placeOfResidence" to r.placeOfResidence,
        "expiryDate" to r.expiryDate,
        "authMethod" to r.authMethod,
        "chipAuthMethod" to r.authMethod,
        "chipReadAt" to readAtFormatted,
    )
    if (nfcJsonMap.isNotEmpty()) {
        tokenStore.putValue("nfc_data_json", EkycAiRepository.mapToJsonObject(nfcJsonMap).toString())
    }
    (r.rawFields["paEvidence"] as? Map<*, *>)?.takeIf { it.isNotEmpty() }?.let { paMap ->
        tokenStore.putValue("nfc_pa_evidence_json", EkycAiRepository.mapToJsonObject(paMap).toString())
    }
}
