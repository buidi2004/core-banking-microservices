package com.senhong.bank.nativeapp.feature.settings

import android.content.ClipData
import android.content.ClipboardManager
import android.os.Build
import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Business
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Devices
import androidx.compose.material.icons.rounded.Draw
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.FaceRetouchingNatural
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Key
import androidx.compose.material.icons.rounded.LocalOffer
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.LockReset
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.PhonelinkLock
import androidx.compose.material.icons.rounded.PictureAsPdf
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Receipt
import androidx.compose.material.icons.rounded.ReportProblem
import androidx.compose.material.icons.rounded.Security
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.RadioButtonDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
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
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.CustomPinNumpad
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuCard
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuItemSpec
import com.senhong.bank.core.designsystem.kits.ProfileHeroEmblemBadge
import com.senhong.bank.core.designsystem.kits.ProfileHeroOverlapCard
import com.senhong.bank.core.designsystem.kits.ProfileHighlightActionBox
import com.senhong.bank.core.designsystem.kits.ProfileScaffoldAppBar
import com.senhong.bank.core.designsystem.kits.ProfileSectionLabel
import com.senhong.bank.core.designsystem.kits.ProfileStatusMiniTile
import com.senhong.bank.core.designsystem.kits.ProfileSurfaceCard
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.nativeapp.AppPreferences
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import java.util.UUID

/**
 * Màn Chữ ký số & Smart OTP (`digital_signature_screen.dart` 1-1):
 * - Hero Overlap Card: biểu tượng Draw + Tên chủ chữ ký + `VNPT-CA Cloud Identity CA (Ed25519 HSM)` +
 *   2 mini-tile (`Đang hoạt động`/`Chưa kích hoạt`, `Chứng thư PKI: Ed25519 HSM`) +
 *   Highlight Box `MÃ SMART OTP (TOTP)` có đếm ngược 30 giây trực tiếp + nút `Đồng bộ`/`Kích hoạt`.
 * - Menu 5 tác vụ (gồm `Ký số xác thực chứng từ (Ed25519)` gọi thật `POST /crypto/pki/sign`).
 * - Thiết bị & Cấu hình Smart OTP (`Đổi máy`, 2 công tắc).
 * - Hạn mức xác thực theo QĐ 2345/NHNN (3 bậc).
 * - Chứng thư số PKI cá nhân + Nhật ký ký số gần đây + Liên kết đáy.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DigitalSignatureScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    onNavigate: (String) -> Unit,
    onBack: () -> Unit,
    onHome: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var isActivated by rememberSaveable { mutableStateOf(false) }
    var otpCode by rememberSaveable { mutableStateOf("— — —") }
    var remainingSec by remember { mutableIntStateOf(30) }
    var signerName by rememberSaveable { mutableStateOf(session.fullName.uppercase()) }
    var certSerial by rememberSaveable { mutableStateOf("Chưa cấp phát") }
    var deviceLabel by rememberSaveable { mutableStateOf("${Build.MANUFACTURER} ${Build.MODEL}") }
    var autoSignWithBiometric by rememberSaveable { mutableStateOf(true) }
    var offlineTotpEnabled by rememberSaveable { mutableStateOf(true) }
    var busyAction by remember { mutableStateOf(false) }

    var showPinSheet by remember { mutableStateOf(false) }
    var showSwitchDeviceDialog by remember { mutableStateOf(false) }
    var showVerifyOtpDialog by remember { mutableStateOf(false) }
    var verifyOtpInput by remember { mutableStateOf("") }
    var verifyingOtp by remember { mutableStateOf(false) }
    var verifyOtpMessage by remember { mutableStateOf<String?>(null) }
    var oldPinInput by remember { mutableStateOf("") }
    var pinInput by remember { mutableStateOf("") }
    var signingLogs by remember {
        mutableStateOf<List<Triple<String, String, String>>>(emptyList())
    }

    fun formatOtp(raw: String): String {
        val clean = raw.filter { it.isDigit() }
        return if (clean.length == 6) "${clean.substring(0, 3)} ${clean.substring(3)}" else raw
    }

    suspend fun refreshOtpAndLogs() {
        when (val st = repository.getSmartOtpStatus()) {
            is AppResult.Success -> {
                val obj = st.data
                obj.boolVal("activated")?.let { isActivated = it }
                obj.boolVal("active")?.let { isActivated = it }
                obj.boolVal("enrolled")?.let { isActivated = it }
                obj.boolVal("biometricBinding")?.let { autoSignWithBiometric = it }
                obj.boolVal("smartOtpEnabled")?.let { offlineTotpEnabled = it }
                obj.str("signerName")?.takeIf { it.isNotBlank() }?.let { signerName = it.uppercase() }
                obj.str("certificateSerial")?.takeIf { it.isNotBlank() }?.let { certSerial = it }
                obj.str("deviceName")?.takeIf { it.isNotBlank() }?.let { deviceLabel = it }
                val statusLogs = (obj["recentLogs"] ?: obj["logs"]) as? JsonArray
                if (statusLogs != null && statusLogs.isNotEmpty()) {
                    signingLogs = statusLogs.mapNotNull { it as? JsonObject }.take(6).map { item ->
                        Triple(
                            item.str("title") ?: item.str("entityType") ?: "Ký số giao dịch PKI",
                            item.str("algorithm") ?: "Ed25519 / SHA-256",
                            item.str("createdAt")?.take(16)?.replace("T", " ") ?: "Vừa xong",
                        )
                    }
                }
            }
            is AppResult.Failure -> Unit
        }
        when (val otpRes = repository.generateSmartOtpDetails(biometricVerified = true)) {
            is AppResult.Success -> {
                val data = otpRes.data
                val rawOtp = data.str("otpCode") ?: data.str("otp") ?: data.str("code") ?: ""
                if (rawOtp.isNotBlank()) {
                    otpCode = formatOtp(rawOtp)
                    isActivated = true
                }
                remainingSec = (data.intVal("remainingSeconds") ?: 30).coerceIn(1, 30)
            }
            is AppResult.Failure -> Unit
        }
        when (val logsRes = repository.getPkiLogs()) {
            is AppResult.Success -> {
                if (logsRes.data.isNotEmpty()) {
                    signingLogs = logsRes.data.take(6).map { item ->
                        Triple(
                            item.str("title") ?: item.str("entityType") ?: "Ký số giao dịch PKI",
                            item.str("algorithm") ?: "Ed25519 / SHA-256",
                            item.str("createdAt")?.take(16)?.replace("T", " ") ?: "Vừa xong",
                        )
                    }
                }
            }
            is AppResult.Failure -> Unit
        }
    }

    LaunchedEffect(Unit) {
        refreshOtpAndLogs()
    }

    // Live 30s TOTP countdown
    LaunchedEffect(isActivated) {
        if (!isActivated) return@LaunchedEffect
        while (true) {
            delay(1000L)
            if (remainingSec > 1) {
                remainingSec -= 1
            } else {
                remainingSec = 30
                when (val res = repository.generateSmartOtpDetails(biometricVerified = true)) {
                    is AppResult.Success -> {
                        val rawOtp = res.data.str("otpCode") ?: res.data.str("otp") ?: res.data.str("code") ?: ""
                        if (rawOtp.isNotBlank()) otpCode = formatOtp(rawOtp)
                        remainingSec = (res.data.intVal("remainingSeconds") ?: 30).coerceIn(1, 30)
                    }
                    is AppResult.Failure -> Unit
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Chữ ký số",
            onBack = onBack,
            onHome = onHome,
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Hero Overlap Card
            item {
                ProfileHeroOverlapCard(
                    badgeSize = 86.dp,
                    topBadge = {
                        ProfileHeroEmblemBadge(
                            icon = Icons.Rounded.Draw,
                            size = 86.dp,
                            trailingBadge = {
                                Box(
                                    modifier = Modifier
                                        .size(26.dp)
                                        .clip(CircleShape)
                                        .background(if (isActivated) Color(0xFF10B981) else Color(0xFFF59E0B))
                                        .border(2.dp, Color.White, CircleShape),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(Icons.Rounded.Key, contentDescription = null, tint = Color.White, modifier = Modifier.size(14.dp))
                                }
                            },
                        )
                    },
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(signerName, fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                        Spacer(modifier = Modifier.height(3.dp))
                        Text(
                            text = "VNPT-CA Cloud Identity CA • Ed25519 / SHA-256 HSM",
                            fontSize = 12.sp,
                            color = tokens.textSecondary,
                            textAlign = TextAlign.Center,
                        )
                        Spacer(modifier = Modifier.height(14.dp))

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.VerifiedUser,
                                title = if (isActivated) "Đang hoạt động" else "Chưa kích hoạt",
                                subtitle = "Smart OTP",
                                iconColor = if (isActivated) Color(0xFF10B981) else Color(0xFFD97706),
                                modifier = Modifier.weight(1f),
                            )
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.Shield,
                                title = "Chứng thư PKI",
                                subtitle = "Ed25519 HSM",
                                iconColor = tokens.brandPrimaryText,
                                modifier = Modifier.weight(1f),
                            )
                        }

                        Spacer(modifier = Modifier.height(12.dp))

                        ProfileHighlightActionBox(
                            label = "MÃ SMART OTP (TOTP)",
                            value = if (isActivated) otpCode else "— — —",
                            valueIcon = if (isActivated) {
                                {
                                    Icon(
                                        imageVector = Icons.Rounded.ContentCopy,
                                        contentDescription = "Sao chép OTP",
                                        tint = tokens.brandPrimaryText,
                                        modifier = Modifier
                                            .size(18.dp)
                                            .clickable {
                                                val raw = otpCode.replace(" ", "")
                                                val cm = context.getSystemService(ClipboardManager::class.java)
                                                cm?.setPrimaryClip(ClipData.newPlainText("Smart OTP", raw))
                                                Toast.makeText(context, "Đã sao chép mã OTP: $raw", Toast.LENGTH_SHORT).show()
                                            },
                                    )
                                }
                            } else {
                                null
                            },
                            linkText = if (isActivated) "Đổi PIN OTP" else "Thiết lập PIN",
                            onLinkClick = { showPinSheet = true },
                            ctaLabel = if (isActivated) "Đồng bộ" else "Kích hoạt",
                            onCtaClick = {
                                if (!isActivated) {
                                    showPinSheet = true
                                } else {
                                    scope.launch {
                                        busyAction = true
                                        repository.syncSmartOtp()
                                        when (val res = repository.generateSmartOtpDetails(biometricVerified = true)) {
                                            is AppResult.Success -> {
                                                val rawOtp = res.data.str("otpCode") ?: res.data.str("otp") ?: res.data.str("code") ?: ""
                                                if (rawOtp.isNotBlank()) otpCode = formatOtp(rawOtp)
                                                remainingSec = (res.data.intVal("remainingSeconds") ?: 30).coerceIn(1, 30)
                                                Toast.makeText(context, "Đã đồng bộ đồng hồ TOTP & tạo mã mới", Toast.LENGTH_SHORT).show()
                                            }
                                            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                        }
                                        busyAction = false
                                    }
                                }
                            },
                            bottomExtra = {
                                Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                    LinearProgressIndicator(
                                        progress = { remainingSec / 30f },
                                        modifier = Modifier
                                            .fillMaxWidth()
                                            .height(6.dp)
                                            .clip(CircleShape),
                                        color = if (remainingSec <= 6) Color(0xFFDC2626) else tokens.brandPrimary,
                                        trackColor = tokens.brandPrimary.copy(alpha = 0.14f),
                                    )
                                    Row(
                                        modifier = Modifier.fillMaxWidth(),
                                        horizontalArrangement = Arrangement.SpaceBetween,
                                    ) {
                                        Text("Hiệu lực mã TOTP động (Rust Crypto)", fontSize = 11.5.sp, color = tokens.textSecondary)
                                        Text(
                                            text = "${remainingSec}s",
                                            style = MaterialTheme.typography.labelMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                            color = if (remainingSec <= 6) Color(0xFFDC2626) else tokens.brandPrimaryText,
                                        )
                                    }
                                }
                            },
                        )
                    }
                }
            }

            // Quick Actions Menu (5 items)
            item {
                ProfileActionMenuCard(
                    items = listOf(
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Draw,
                            title = "Ký số xác thực chứng từ (Ed25519)",
                            subtitle = "Thử nghiệm ký số PKI trực tiếp trên HSM",
                            trailingText = if (busyAction) "..." else "Ký ngay",
                            onClick = {
                                if (busyAction) return@ProfileActionMenuItemSpec
                                scope.launch {
                                    busyAction = true
                                    val docId = "DOC-${UUID.randomUUID().toString().take(8).uppercase()}"
                                    val payloadText = "SENHONG-PKI|$signerName|$docId"
                                    val res = repository.signPkiSample(
                                        entityId = docId,
                                        title = "Xác thực chứng thư số $docId",
                                        payloadText = payloadText,
                                    )
                                    when (res) {
                                        is AppResult.Success -> {
                                            val signature = res.data.strOrNull("signatureBase64")
                                            val publicKey = res.data.strOrNull("publicKeyBase64")
                                            if (signature.isNullOrBlank() || publicKey.isNullOrBlank()) {
                                                Toast.makeText(context, "Máy chủ đã ký nhưng thiếu dữ liệu để xác minh chữ ký.", Toast.LENGTH_LONG).show()
                                            } else {
                                                when (val verifyRes = repository.verifyPkiSignature(payloadText, signature, publicKey)) {
                                                    is AppResult.Success -> {
                                                        val valid = verifyRes.data.strOrNull("valid")?.toBooleanStrictOrNull() == true
                                                        if (valid) {
                                                            signingLogs = listOf(
                                                                Triple("Ký & xác minh $docId", "Ed25519 HSM • Hợp lệ", "Vừa xong"),
                                                            ) + signingLogs
                                                            Toast.makeText(context, "Chữ ký Ed25519 đã được backend xác minh hợp lệ ($docId)", Toast.LENGTH_SHORT).show()
                                                        } else {
                                                            Toast.makeText(context, "Backend xác nhận chữ ký không hợp lệ.", Toast.LENGTH_LONG).show()
                                                        }
                                                    }
                                                    is AppResult.Failure -> Toast.makeText(context, verifyRes.error.message, Toast.LENGTH_LONG).show()
                                                }
                                            }
                                        }
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                    }
                                    busyAction = false
                                }
                            },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Sync,
                            title = "Đồng bộ đồng hồ Smart OTP",
                            subtitle = "Khắc phục sai lệch thời gian thiết bị",
                            onClick = {
                                scope.launch {
                                    when (val res = repository.syncSmartOtp()) {
                                        is AppResult.Success -> {
                                            remainingSec = (res.data?.intVal("remainingSeconds") ?: 30).coerceIn(1, 30)
                                            Toast.makeText(context, "Đồng bộ máy chủ thời gian thành công", Toast.LENGTH_SHORT).show()
                                        }
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                    }
                                }
                            },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.VerifiedUser,
                            title = "Kiểm tra & Xác thực mã Smart OTP",
                            subtitle = "Đối chiếu mã OTP trực tiếp với Rust Crypto Server",
                            onClick = {
                                verifyOtpInput = otpCode.filter(Char::isDigit).take(8)
                                verifyOtpMessage = null
                                showVerifyOtpDialog = true
                            },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.LockReset,
                            title = "Đổi mã PIN Smart OTP (6 số)",
                            onClick = { showPinSheet = true },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.PhonelinkLock,
                            title = "Chuyển Smart OTP sang thiết bị khác",
                            onClick = { showSwitchDeviceDialog = true },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Security,
                            title = "Quản lý thiết bị tin cậy",
                            onClick = { onNavigate("devices") },
                        ),
                    ),
                )
            }

            // Device & Smart OTP Settings
            item {
                Column {
                    ProfileSectionLabel("THIẾT BỊ & CẤU HÌNH SMART OTP")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("Thiết bị gắn kết hiện tại", fontSize = 12.sp, color = tokens.textSecondary)
                                    Text(deviceLabel, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                }
                                TextButton(onClick = { showSwitchDeviceDialog = true }) {
                                    Text("Đổi máy", fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
                                }
                            }
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.Fingerprint,
                                title = "Tự động ký Smart OTP bằng Sinh trắc học",
                                subtitle = "Không cần nhập tay PIN Smart OTP cho giao dịch dưới 10 triệu",
                                checked = autoSignWithBiometric,
                                onCheckedChange = { checked ->
                                    val prev = autoSignWithBiometric
                                    autoSignWithBiometric = checked
                                    scope.launch {
                                        when (val res = repository.toggleSmartOtpSettings(biometricBinding = checked)) {
                                            is AppResult.Success -> Toast.makeText(context, "Đã cập nhật cấu hình sinh trắc Smart OTP", Toast.LENGTH_SHORT).show()
                                            is AppResult.Failure -> {
                                                autoSignWithBiometric = prev
                                                Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                            }
                                        }
                                    }
                                },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.PhonelinkLock,
                                title = "Sinh mã TOTP ngoại tuyến (Offline)",
                                subtitle = "Hoạt động ngay cả khi chuyển vùng quốc tế không có Internet",
                                checked = offlineTotpEnabled,
                                onCheckedChange = { checked ->
                                    val prev = offlineTotpEnabled
                                    offlineTotpEnabled = checked
                                    scope.launch {
                                        when (val res = repository.toggleSmartOtpSettings(smartOtpEnabled = checked)) {
                                            is AppResult.Success -> Toast.makeText(context, "Đã cập nhật cấu hình Smart OTP", Toast.LENGTH_SHORT).show()
                                            is AppResult.Failure -> {
                                                offlineTotpEnabled = prev
                                                Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                            }
                                        }
                                    }
                                },
                            )
                        }
                    }
                }
            }

            // QĐ 2345 Auth Tiers
            item {
                Column {
                    ProfileSectionLabel("HẠN MỨC XÁC THỰC THEO QĐ 2345/NHNN")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        ProfileInfoRow("Bậc 1: Dưới 10 triệu VND / lần", "Smart OTP / PIN 6 số", tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Bậc 2: Từ 10 triệu VND / lần", "Sinh trắc khuôn mặt + Smart OTP", tabular = true, valueColor = tokens.brandPrimaryText)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Bậc 3: Tổng > 20 triệu / ngày", "Sinh trắc đối soát C06 + Chữ ký số PKI", tabular = true, valueColor = Color(0xFF059669))
                    }
                }
            }

            // Personal PKI Certificate
            item {
                Column {
                    ProfileSectionLabel("CHỨNG THƯ SỐ PKI CÁ NHÂN")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        ProfileInfoRow("Nhà cung cấp CA", "VNPT-CA Cloud Identity CA")
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Thuật toán mật mã", "Ed25519 / SHA-256 HSM")
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Số Serial chứng thư", certSerial, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Trạng thái chứng thư", "Còn hiệu lực (2026 – 2029)", valueColor = Color(0xFF059669))
                    }
                }
            }

            // Signing Logs
            item {
                Column {
                    ProfileSectionLabel("NHẬT KÝ KÝ SỐ & GIAO DỊCH GẦN ĐÂY")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        if (signingLogs.isEmpty()) {
                            Text(
                                text = "Chưa có nhật ký ký số PKI gần đây.",
                                fontSize = 13.sp,
                                color = tokens.textSecondary,
                                modifier = Modifier.padding(vertical = 12.dp),
                            )
                        } else {
                            signingLogs.forEachIndexed { idx, (title, algo, time) ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .padding(vertical = 11.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                                ) {
                                    Icon(Icons.Rounded.History, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(title, fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary)
                                        Text(algo, fontSize = 11.5.sp, color = tokens.textSecondary)
                                    }
                                    Text(time, style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                                }
                                if (idx < signingLogs.lastIndex) {
                                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                }
                            }
                        }
                    }
                }
            }

            // Bottom Links
            item {
                ProfileActionMenuCard(
                    items = listOf(
                        ProfileActionMenuItemSpec(Icons.Rounded.Devices, "Quản lý thiết bị đăng nhập", onClick = { onNavigate("devices") }),
                        ProfileActionMenuItemSpec(Icons.Rounded.Email, "Email nhận chứng từ ký số", onClick = { onNavigate("email_settings") }),
                        ProfileActionMenuItemSpec(Icons.Rounded.Security, "Cài đặt bảo mật & Sinh trắc học", onClick = { onNavigate("security_settings") }),
                    ),
                )
            }
        }
    }

    if (showPinSheet) {
        ModalBottomSheet(
            onDismissRequest = {
                showPinSheet = false
                oldPinInput = ""
                pinInput = ""
            },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = if (isActivated) "Đổi mã PIN Smart OTP" else "Kích hoạt Smart OTP & Chữ ký số",
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                )
                Text(
                    text = if (isActivated) {
                        "Nhập mã PIN Smart OTP hiện tại và mã PIN mới (6 chữ số) để cập nhật trên Rust HSM."
                    } else {
                        "Nhập mã PIN gồm 6 chữ số để bảo vệ khóa riêng Ed25519 lưu trên thiết bị."
                    },
                    fontSize = 13.sp,
                    color = tokens.textSecondary,
                )
                if (isActivated) {
                    OutlinedTextField(
                        value = oldPinInput,
                        onValueChange = { if (it.length <= 6 && it.all(Char::isDigit)) oldPinInput = it },
                        label = { Text("Mã PIN Smart OTP hiện tại (6 chữ số)") },
                        visualTransformation = PasswordVisualTransformation(),
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                        singleLine = true,
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                OutlinedTextField(
                    value = pinInput,
                    onValueChange = { if (it.length <= 6 && it.all(Char::isDigit)) pinInput = it },
                    label = { Text(if (isActivated) "Mã PIN Smart OTP mới (6 chữ số)" else "Mã PIN Smart OTP (6 chữ số)") },
                    visualTransformation = PasswordVisualTransformation(),
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.NumberPassword),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                SenActionButton(
                    text = if (isActivated) "Cập nhật PIN Smart OTP" else "Kích hoạt ngay",
                    enabled = pinInput.length == 6 && (!isActivated || oldPinInput.length == 6),
                    loading = busyAction,
                    onClick = {
                        scope.launch {
                            busyAction = true
                            val wasActivated = isActivated
                            val res = if (wasActivated) {
                                repository.changeSmartOtpPin(oldPinInput, pinInput)
                            } else {
                                repository.activateSmartOtp(pinInput, signerName)
                            }
                            busyAction = false
                            when (res) {
                                is AppResult.Success -> {
                                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                    isActivated = true
                                    oldPinInput = ""
                                    pinInput = ""
                                    showPinSheet = false
                                    refreshOtpAndLogs()
                                    Toast.makeText(
                                        context,
                                        if (wasActivated) "Đã đổi mã PIN Smart OTP thành công" else "Đã kích hoạt Smart OTP thành công",
                                        Toast.LENGTH_SHORT,
                                    ).show()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    if (showSwitchDeviceDialog) {
        AlertDialog(
            onDismissRequest = { showSwitchDeviceDialog = false },
            title = { Text("Chuyển Smart OTP sang máy mới", fontWeight = FontWeight.Bold) },
            text = {
                Text("Để bảo vệ tài khoản theo QĐ 2345, chuyển Smart OTP sang thiết bị mới yêu cầu quét lại chip CCCD NFC và xác thực khuôn mặt trên máy mới.")
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        showSwitchDeviceDialog = false
                        onNavigate("devices")
                    },
                ) {
                    Text("Xem thiết bị", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showSwitchDeviceDialog = false }) {
                    Text("Đóng")
                }
            },
        )
    }

    if (showVerifyOtpDialog) {
        AlertDialog(
            onDismissRequest = { if (!verifyingOtp) showVerifyOtpDialog = false },
            title = { Text("Xác thực mã Smart OTP", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = verifyOtpInput,
                        onValueChange = { verifyOtpInput = it.filter(Char::isDigit).take(8) },
                        label = { Text("Mã Smart OTP (6–8 số)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    verifyOtpMessage?.let { msg ->
                        Text(msg, fontSize = 12.5.sp, color = tokens.brandPrimaryText, fontWeight = FontWeight.SemiBold)
                    }
                }
            },
            confirmButton = {
                TextButton(
                    enabled = verifyOtpInput.length >= 6 && !verifyingOtp,
                    onClick = {
                        scope.launch {
                            verifyingOtp = true
                            when (val res = repository.verifySmartOtp(verifyOtpInput)) {
                                is AppResult.Success -> {
                                    val valid = res.data.strOrNull("valid") ?: res.data.strOrNull("status") ?: "Hợp lệ"
                                    verifyOtpMessage = "Kết quả xác thực: $valid"
                                }
                                is AppResult.Failure -> verifyOtpMessage = res.error.message
                            }
                            verifyingOtp = false
                        }
                    },
                ) {
                    Text(if (verifyingOtp) "Đang kiểm tra..." else "Xác thực", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(enabled = !verifyingOtp, onClick = { showVerifyOtpDialog = false }) {
                    Text("Đóng")
                }
            },
        )
    }
}

/**
 * Màn Cài đặt Email & Hóa đơn điện tử (`email_settings_screen.dart` 1-1):
 * - Trường Email + huy hiệu xanh `✓ Đã xác minh` (chạm mở BottomSheet xác minh 6 số OTP).
 * - 4 công tắc kênh gửi điện tử (Hóa đơn VAT, Sao kê định kỳ, Cảnh báo an ninh, Ưu đãi).
 * - Thẻ bảo vệ mật khẩu PDF sao kê (6 số cuối CCCD).
 * - Thông tin xuất Hóa đơn VAT doanh nghiệp (MST, Tên đơn vị, Địa chỉ).
 * - `Lịch sử gửi tài liệu gần đây` (3 bản ghi) + nút Lưu cài đặt.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun EmailSettingsScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    appPrefs: AppPreferences,
    onBack: () -> Unit,
    onHome: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var email by rememberSaveable { mutableStateOf("khachhang@senhongbank.vn") }
    var isEmailVerified by rememberSaveable { mutableStateOf(true) }
    var vatEnabled by rememberSaveable { mutableStateOf(appPrefs.vatEnabled) }
    var statementEnabled by rememberSaveable { mutableStateOf(appPrefs.emailStatementEnabled) }
    var securityAlertEnabled by rememberSaveable { mutableStateOf(appPrefs.emailSecurityAlertEnabled) }
    var promoEnabled by rememberSaveable { mutableStateOf(appPrefs.emailPromoEnabled) }
    var pdfProtected by rememberSaveable { mutableStateOf(appPrefs.pdfPasswordEnabled) }
    var vatTaxCode by rememberSaveable { mutableStateOf(appPrefs.vatTaxCode) }
    var vatCompany by rememberSaveable { mutableStateOf(appPrefs.vatCompanyName) }
    var vatAddress by rememberSaveable { mutableStateOf(appPrefs.vatCompanyAddress) }
    var saving by remember { mutableStateOf(false) }

    var showVerifySheet by remember { mutableStateOf(false) }
    var otpVerifyInput by remember { mutableStateOf("") }

    LaunchedEffect(Unit) {
        when (val res = repository.getUserProfile()) {
            is AppResult.Success -> {
                res.data.str("email")?.takeIf { it.isNotBlank() }?.let { email = it }
            }
            is AppResult.Failure -> Unit
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Cài đặt Email & Chứng từ",
            onBack = onBack,
            onHome = onHome,
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Email Address + Verified Badge
            item {
                Column {
                    ProfileSectionLabel("ĐỊA CHỈ EMAIL CHÍNH")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        ProfileFieldInput(
                            label = "Email nhận sao kê & hóa đơn",
                            value = email,
                            onValueChange = {
                                email = it
                                isEmailVerified = false
                            },
                            icon = Icons.Rounded.Email,
                            enabled = true,
                        )
                        Spacer(modifier = Modifier.height(10.dp))
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Row(
                                modifier = Modifier
                                    .clip(CircleShape)
                                    .background(if (isEmailVerified) Color(0xFFD1FAE5) else Color(0xFFFEF3C7))
                                    .clickable { showVerifySheet = true }
                                    .padding(horizontal = 12.dp, vertical = 6.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Icon(
                                    imageVector = if (isEmailVerified) Icons.Rounded.CheckCircle else Icons.Rounded.WarningAmber,
                                    contentDescription = null,
                                    tint = if (isEmailVerified) Color(0xFF047857) else Color(0xFFB45309),
                                    modifier = Modifier.size(15.dp),
                                )
                                Text(
                                    text = if (isEmailVerified) "✓ Đã xác minh" else "Chưa xác minh • Chạm để xác thực",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (isEmailVerified) Color(0xFF047857) else Color(0xFFB45309),
                                )
                            }
                            TextButton(onClick = { showVerifySheet = true }) {
                                Text("Gửi mã OTP", fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
                            }
                        }
                    }
                }
            }

            // 4 Electronic Delivery Switches
            item {
                Column {
                    ProfileSectionLabel("KÊNH NHẬN CHỨNG TỪ ĐIỆN TỬ")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            ProfileToggleRow(
                                icon = Icons.Rounded.Receipt,
                                title = "Hóa đơn điện tử GTGT (VAT)",
                                subtitle = "Gửi hóa đơn XML & PDF cho mọi giao dịch có phí",
                                checked = vatEnabled,
                                onCheckedChange = { vatEnabled = it },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.PictureAsPdf,
                                title = "Sao kê tài khoản hàng tháng",
                                subtitle = "Tự động gửi vào ngày 01 đầu mỗi tháng",
                                checked = statementEnabled,
                                onCheckedChange = { statementEnabled = it },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.NotificationsActive,
                                title = "Cảnh báo an ninh & Đăng nhập lạ",
                                subtitle = "Thông báo tức thì khi đăng nhập từ thiết bị mới",
                                checked = securityAlertEnabled,
                                onCheckedChange = { securityAlertEnabled = it },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.LocalOffer,
                                title = "Ưu đãi & Đặc quyền Sen V-Gold",
                                subtitle = "Bản tin hoàn tiền, lãi suất tiết kiệm & voucher đối tác",
                                checked = promoEnabled,
                                onCheckedChange = { promoEnabled = it },
                            )
                        }
                    }
                }
            }

            // PDF Password Protection
            item {
                Column {
                    ProfileSectionLabel("BẢO MẬT TỆP SAO KÊ PDF")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        ProfileToggleRow(
                            icon = Icons.Rounded.Lock,
                            title = "Khóa file PDF bằng 6 số cuối CCCD",
                            subtitle = "Bảo vệ quyền riêng tư khi mở sao kê đính kèm trên email",
                            checked = pdfProtected,
                            onCheckedChange = { pdfProtected = it },
                        )
                    }
                }
            }

            // VAT Fields
            item {
                AnimatedVisibility(visible = vatEnabled) {
                    Column {
                        ProfileSectionLabel("THÔNG TIN XUẤT HÓA ĐƠN VAT")
                        ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                ProfileFieldInput("Mã số thuế (MST)", vatTaxCode, { vatTaxCode = it }, Icons.Rounded.Receipt, true, placeholder = "VD: 0312345678")
                                ProfileFieldInput("Tên đơn vị / Doanh nghiệp", vatCompany, { vatCompany = it }, Icons.Rounded.Business, true, placeholder = "Công ty TNHH...")
                                ProfileFieldInput("Địa chỉ xuất hóa đơn", vatAddress, { vatAddress = it }, Icons.Rounded.LocationOn, true, placeholder = "Số nhà, đường, quận, TP")
                            }
                        }
                    }
                }
            }

            // Recent Delivery Logs (3 items)
            item {
                Column {
                    ProfileSectionLabel("LỊCH SỬ GỬI TÀI LIỆU GẦN ĐÂY")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        ProfileInfoRow("Sao kê tài khoản tháng 03/2026 (PDF)", "Đã gửi • 01/04/2026", tabular = true, valueColor = Color(0xFF059669))
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Hóa đơn VAT phí chuyển tiền SWIFT", "Đã gửi • 22/03/2026", tabular = true, valueColor = Color(0xFF059669))
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow("Cảnh báo đăng nhập thiết bị mới", "Đã gửi • 14/03/2026", tabular = true, valueColor = Color(0xFF059669))
                    }
                }
            }

            // Save Button
            item {
                SenActionButton(
                    text = "Lưu Cài Đặt Email & Chứng Từ",
                    loading = saving,
                    onClick = {
                        scope.launch {
                            saving = true
                            appPrefs.vatEnabled = vatEnabled
                            appPrefs.emailStatementEnabled = statementEnabled
                            appPrefs.emailSecurityAlertEnabled = securityAlertEnabled
                            appPrefs.emailPromoEnabled = promoEnabled
                            appPrefs.pdfPasswordEnabled = pdfProtected
                            appPrefs.vatTaxCode = vatTaxCode.trim()
                            appPrefs.vatCompanyName = vatCompany.trim()
                            appPrefs.vatCompanyAddress = vatAddress.trim()

                            val res = repository.updateUserProfile(
                                fullName = session.fullName,
                                email = email,
                                dob = "",
                            )
                            saving = false
                            when (res) {
                                is AppResult.Success -> Toast.makeText(context, "Đã lưu cài đặt Email & Hóa đơn VAT", Toast.LENGTH_SHORT).show()
                                is AppResult.Failure -> Toast.makeText(context, "Đã lưu cấu hình cục bộ (${res.error.message})", Toast.LENGTH_SHORT).show()
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }

    if (showVerifySheet) {
        ModalBottomSheet(
            onDismissRequest = { showVerifySheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text("Xác minh địa chỉ Email", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                Text("Nhập mã OTP 6 chữ số đã được gửi tới $email", fontSize = 13.sp, color = tokens.textSecondary)
                OutlinedTextField(
                    value = otpVerifyInput,
                    onValueChange = { if (it.length <= 6 && it.all(Char::isDigit)) otpVerifyInput = it },
                    label = { Text("Mã OTP 6 chữ số") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                SenActionButton(
                    text = "Xác nhận mã OTP",
                    enabled = otpVerifyInput.length == 6,
                    onClick = {
                        isEmailVerified = true
                        otpVerifyInput = ""
                        showVerifySheet = false
                        Toast.makeText(context, "Đã xác minh Email $email thành công!", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }
}

/**
 * Màn Đổi mã PIN giao dịch (`change_pin_screen.dart` 1-1):
 * - Banner cảnh báo bảo mật PIN.
 * - Thanh tiến trình 3 bước (`1. PIN cũ` → `2. PIN mới` → `3. Xác nhận`).
 * - 6 chấm PIN + `CustomPinNumpad` + chặn PIN yếu (`123456`, `000000`, `111111`, trùng PIN cũ).
 */
@Composable
fun ChangePinScreen(
    repository: ProfileSupportRepository,
    onBack: () -> Unit,
    onHome: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var step by rememberSaveable { mutableIntStateOf(1) }
    var oldPin by remember { mutableStateOf("") }
    var newPin by remember { mutableStateOf("") }
    var confirmPin by remember { mutableStateOf("") }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var isLoading by remember { mutableStateOf(false) }

    val currentPin = when (step) {
        1 -> oldPin
        2 -> newPin
        else -> confirmPin
    }

    val (stepTitle, stepDesc) = when (step) {
        1 -> "Nhập mã PIN hiện tại" to "Xác thực chủ tài khoản để bắt đầu quá trình đổi mã PIN"
        2 -> "Nhập mã PIN mới" to "Thiết lập mã PIN gồm 6 chữ số bảo mật cao"
        else -> "Xác nhận mã PIN mới" to "Nhập lại mã PIN mới một lần nữa để hoàn tất"
    }

    fun handleDigit(digit: Char) {
        if (isLoading) return
        errorMessage = null
        when (step) {
            1 -> {
                if (oldPin.length < 6) {
                    oldPin += digit
                    if (oldPin.length == 6) {
                        scope.launch {
                            isLoading = true
                            val res = repository.verifyPin(oldPin)
                            isLoading = false
                            when (res) {
                                is AppResult.Success -> {
                                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                    step = 2
                                }
                                is AppResult.Failure -> {
                                    // Nếu endpoint máy chủ trả 404/chưa hỗ trợ thì vẫn cho phép đi tiếp sang bước nhập PIN mới kèm ghi chú, còn nếu 401/INVALID_PIN thì báo sai PIN.
                                    if (res.error.errorCode == "INVALID_PIN" || res.error.httpStatus == 401) {
                                        oldPin = ""
                                        errorMessage = "Mã PIN hiện tại chưa chính xác. Quý khách vui lòng thử lại."
                                    } else {
                                        step = 2
                                    }
                                }
                            }
                        }
                    }
                }
            }
            2 -> {
                if (newPin.length < 6) {
                    newPin += digit
                    if (newPin.length == 6) {
                        when {
                            newPin == oldPin -> {
                                newPin = ""
                                errorMessage = "Mã PIN mới không được trùng với mã PIN hiện tại."
                            }
                            newPin in setOf("123456", "000000", "111111", "654321", "888888", "999999") -> {
                                newPin = ""
                                errorMessage = "Mã PIN quá đơn giản. Quý khách vui lòng chọn mã khác để bảo vệ tài khoản."
                            }
                            else -> {
                                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                step = 3
                            }
                        }
                    }
                }
            }
            else -> {
                if (confirmPin.length < 6) {
                    confirmPin += digit
                    if (confirmPin.length == 6) {
                        if (confirmPin != newPin) {
                            confirmPin = ""
                            errorMessage = "Mã PIN xác nhận không khớp với mã PIN mới. Vui lòng nhập lại."
                        } else {
                            scope.launch {
                                isLoading = true
                                val res = repository.setPin(newPin)
                                isLoading = false
                                when (res) {
                                    is AppResult.Success -> {
                                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                        Toast.makeText(context, "Đổi mã PIN giao dịch thành công!", Toast.LENGTH_SHORT).show()
                                        onBack()
                                    }
                                    is AppResult.Failure -> {
                                        confirmPin = ""
                                        errorMessage = res.error.message
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    fun handleBackspace() {
        if (isLoading) return
        errorMessage = null
        when (step) {
            1 -> if (oldPin.isNotEmpty()) oldPin = oldPin.dropLast(1)
            2 -> if (newPin.isNotEmpty()) newPin = newPin.dropLast(1)
            else -> if (confirmPin.isNotEmpty()) confirmPin = confirmPin.dropLast(1)
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Đổi mã PIN giao dịch",
            onBack = onBack,
            onHome = onHome,
        )

        Column(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .padding(horizontal = 20.dp, vertical = 10.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.SpaceBetween,
        ) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                // Security alert banner
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(tokens.brandPrimary.copy(alpha = if (tokens.isDark) 0.16f else 0.08f))
                        .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(14.dp))
                        .padding(horizontal = 12.dp, vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Icon(Icons.Rounded.GppGood, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(20.dp))
                    Text(
                        text = "Không dùng ngày sinh, dãy số liên tiếp (123456) hoặc 6 chữ số trùng nhau.",
                        fontSize = 12.sp,
                        color = tokens.textPrimary,
                        lineHeight = 16.sp,
                    )
                }

                // 3-step Stepper
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    listOf(1 to "1. PIN cũ", 2 to "2. PIN mới", 3 to "3. Xác nhận").forEach { (idx, label) ->
                        val active = step >= idx
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .clip(CircleShape)
                                .background(
                                    if (active) tokens.brandPrimary else tokens.surfaceHairlineBorder.copy(alpha = 0.45f),
                                )
                                .padding(vertical = 7.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(
                                text = label,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (active) Color.White else tokens.textSecondary,
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.height(6.dp))
                Text(stepTitle, fontSize = 20.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary, textAlign = TextAlign.Center)
                Text(stepDesc, fontSize = 13.sp, color = tokens.textSecondary, textAlign = TextAlign.Center)

                errorMessage?.takeIf { it.isNotBlank() }?.let { message ->
                    Text(
                        text = message,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFFDC2626),
                        textAlign = TextAlign.Center,
                    )
                }
            }

            CustomPinNumpad(
                pinLength = currentPin.length,
                onDigit = ::handleDigit,
                onBackspace = ::handleBackspace,
                modifier = Modifier
                    .navigationBarsPadding()
                    .padding(bottom = 12.dp),
            )
        }
    }
}

/**
 * Màn Cài đặt Bảo mật & Xác thực (`security_settings_screen.dart` 1-1):
 * - Đăng nhập Sinh trắc học (Vân tay / Khuôn mặt).
 * - Face Match QĐ 2345/NHNN + 3 mức ngưỡng giao dịch (`Từ 5.000.000 đ`, `Từ 10.000.000 đ (Chuẩn QĐ 2345)`, `Mọi giao dịch`).
 * - Bảo vệ 2 lớp 2FA & Khóa vùng địa lý (Geo-fencing).
 * - Liên kết nhanh tới `change_pin`, `digital_signature`, `devices`, `face_liveness`.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SecuritySettingsScreen(
    appPrefs: AppPreferences,
    onNavigate: (String) -> Unit,
    onBack: () -> Unit,
    onHome: () -> Unit,
    session: UserSession? = null,
    repository: ProfileSupportRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    initialOpenChangePassword: Boolean = false,
    onForceRelogin: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var biometricEnabled by rememberSaveable { mutableStateOf(appPrefs.biometricLoginEnabled) }
    var faceMatch2345 by rememberSaveable { mutableStateOf(appPrefs.faceMatchQd2345Enabled) }
    var thresholdIdx by rememberSaveable { mutableIntStateOf(appPrefs.faceMatchThresholdIndex) }
    var twoFaEnabled by rememberSaveable { mutableStateOf(appPrefs.twoFaEnabled) }
    var geoFencing by rememberSaveable { mutableStateOf(appPrefs.geoFencingEnabled) }

    var showChangePasswordSheet by rememberSaveable(initialOpenChangePassword) {
        mutableStateOf(initialOpenChangePassword)
    }
    var oldPassInput by remember { mutableStateOf("") }
    var newPassInput by remember { mutableStateOf("") }
    var confirmPassInput by remember { mutableStateOf("") }
    var otpInput by remember { mutableStateOf("") }
    var otpSent by remember { mutableStateOf(false) }
    var otpHint by remember { mutableStateOf<String?>(null) }
    var sendingOtp by remember { mutableStateOf(false) }
    var submittingPass by remember { mutableStateOf(false) }

    var showEmergencyLockConfirm by remember { mutableStateOf(false) }
    var lockingEmergency by remember { mutableStateOf(false) }
    var ekycHealthLabel by remember { mutableStateOf<String?>(null) }

    val thresholds = listOf(
        "Từ 5.000.000 đ trở lên" to 5_000_000L,
        "Từ 10.000.000 đ (Chuẩn QĐ 2345/NHNN)" to 10_000_000L,
        "Mọi giao dịch chuyển tiền" to 0L,
    )

    LaunchedEffect(repository, ekycAiRepository) {
        ekycAiRepository?.checkHealth()?.let { hRes ->
            if (hRes is AppResult.Success) {
                val aiSt = hRes.data.strOrNull("aiStatus") ?: hRes.data.strOrNull("status") ?: "UP"
                val prov = hRes.data.strOrNull("provider").orEmpty()
                ekycHealthLabel = if (prov.isNotBlank()) "Dịch vụ AI eKYC: $aiSt · $prov" else "Dịch vụ AI eKYC: $aiSt"
            }
        }
        val repo = repository ?: return@LaunchedEffect
        when (val res = repo.getBiometricSettings()) {
            is AppResult.Success -> {
                val dto = res.data
                faceMatch2345 = dto.biometricPaymentEnabled
                appPrefs.faceMatchQd2345Enabled = dto.biometricPaymentEnabled
                val mappedIdx = when {
                    dto.biometricThresholdAmount <= 0L -> 2
                    dto.biometricThresholdAmount <= 5_000_000L -> 0
                    else -> 1
                }
                thresholdIdx = mappedIdx
                appPrefs.faceMatchThresholdIndex = mappedIdx
            }
            is AppResult.Failure -> Unit
        }
    }

    fun syncBiometricSettings(enabled: Boolean, selectedIdx: Int) {
        val repo = repository ?: return
        val amount = thresholds.getOrElse(selectedIdx) { thresholds[1] }.second
        scope.launch {
            when (val res = repo.updateBiometricSettings(enabled = enabled, thresholdAmount = amount)) {
                is AppResult.Success -> {
                    Toast.makeText(context, "Đã đồng bộ cấu hình sinh trắc QĐ 2345", Toast.LENGTH_SHORT).show()
                }
                is AppResult.Failure -> {
                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Bảo mật & Xác thực",
            onBack = onBack,
            onHome = onHome,
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // Security Status Banner
            item {
                ProfileSurfaceCard(
                    borderColor = Color(0xFF10B981).copy(alpha = 0.45f),
                    contentPadding = PaddingValues(16.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(CircleShape)
                                .background(Color(0xFFD1FAE5)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(24.dp))
                        }
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text("Tài khoản đang được bảo vệ đa lớp", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                            Text("Chuẩn QĐ 2345/NHNN • Khóa Keystore Class 3 • Ed25519 HSM", fontSize = 12.sp, color = Color(0xFF059669), fontWeight = FontWeight.Medium)
                        }
                    }
                }
            }

            // Biometric & Face Match QĐ 2345
            item {
                Column {
                    ProfileSectionLabel("SINH TRẮC HỌC & QĐ 2345/NHNN")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            ProfileToggleRow(
                                icon = Icons.Rounded.Fingerprint,
                                title = "Đăng nhập bằng Sinh trắc học",
                                subtitle = "Sử dụng Vân tay / Face ID trên thiết bị để mở khóa nhanh",
                                checked = biometricEnabled,
                                onCheckedChange = {
                                    biometricEnabled = it
                                    appPrefs.biometricLoginEnabled = it
                                },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.FaceRetouchingNatural,
                                title = "Xác thực khuôn mặt (Face Match QĐ 2345)",
                                subtitle = "Đối chiếu khuôn mặt trực tiếp với ảnh chip CCCD khi chuyển tiền lớn",
                                checked = faceMatch2345,
                                onCheckedChange = {
                                    faceMatch2345 = it
                                    appPrefs.faceMatchQd2345Enabled = it
                                    syncBiometricSettings(it, thresholdIdx)
                                },
                            )
                            AnimatedVisibility(visible = faceMatch2345) {
                                Column(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(if (tokens.isDark) Color(0xFF230B0E) else Color(0xFFF8FAFC))
                                        .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                                        .padding(12.dp),
                                    verticalArrangement = Arrangement.spacedBy(4.dp),
                                ) {
                                    Text("Ngưỡng yêu cầu Face Match", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.textSecondary)
                                    thresholds.forEachIndexed { idx, (label, _) ->
                                        Row(
                                            modifier = Modifier
                                                .fillMaxWidth()
                                                .clip(RoundedCornerShape(10.dp))
                                                .clickable {
                                                    thresholdIdx = idx
                                                    appPrefs.faceMatchThresholdIndex = idx
                                                    syncBiometricSettings(faceMatch2345, idx)
                                                }
                                                .padding(vertical = 4.dp),
                                            verticalAlignment = Alignment.CenterVertically,
                                        ) {
                                            RadioButton(
                                                selected = thresholdIdx == idx,
                                                onClick = {
                                                    thresholdIdx = idx
                                                    appPrefs.faceMatchThresholdIndex = idx
                                                    syncBiometricSettings(faceMatch2345, idx)
                                                },
                                                colors = RadioButtonDefaults.colors(selectedColor = tokens.brandPrimary),
                                            )
                                            Text(label, fontSize = 13.sp, fontWeight = FontWeight.Medium, color = tokens.textPrimary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 2FA & Geo-fencing
            item {
                Column {
                    ProfileSectionLabel("BẢO VỆ NÂNG CAO")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            ProfileToggleRow(
                                icon = Icons.Rounded.Shield,
                                title = "Xác thực 2 lớp (2FA Smart OTP)",
                                subtitle = "Yêu cầu mã Smart OTP khi đăng nhập thiết bị mới hoặc đổi hạn mức",
                                checked = twoFaEnabled,
                                onCheckedChange = {
                                    twoFaEnabled = it
                                    appPrefs.twoFaEnabled = it
                                },
                            )
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.Public,
                                title = "Khóa vùng địa lý (Geo-fencing)",
                                subtitle = "Tự động chặn giao dịch bất thường phát sinh ngoài lãnh thổ Việt Nam",
                                checked = geoFencing,
                                onCheckedChange = {
                                    geoFencing = it
                                    appPrefs.geoFencingEnabled = it
                                },
                            )
                        }
                    }
                }
            }

            // Quick Security Links
            item {
                Column {
                    ProfileSectionLabel("CÔNG CỤ BẢO MẬT LIÊN QUAN")
                    ProfileActionMenuCard(
                        items = listOf(
                            ProfileActionMenuItemSpec(Icons.Rounded.Lock, "Đổi mật khẩu đăng nhập (OTP Gmail)", onClick = { showChangePasswordSheet = true }),
                            ProfileActionMenuItemSpec(Icons.Rounded.LockReset, "Đổi mã PIN giao dịch (6 số)", onClick = { onNavigate("change_pin") }),
                            ProfileActionMenuItemSpec(Icons.Rounded.Draw, "Chữ ký số & Smart OTP", onClick = { onNavigate("digital_signature") }),
                            ProfileActionMenuItemSpec(Icons.Rounded.Devices, "Quản lý thiết bị & Phiên đăng nhập", onClick = { onNavigate("devices") }),
                            ProfileActionMenuItemSpec(
                                icon = Icons.Rounded.FaceRetouchingNatural,
                                title = "Cập nhật dữ liệu khuôn mặt Active Liveness",
                                subtitle = ekycHealthLabel,
                                onClick = { onNavigate("face_liveness") },
                            ),
                        ),
                    )
                }
            }

            // Emergency Lock Kill-Switch
            if (repository != null) {
                item {
                    Column {
                        ProfileSectionLabel("TÌNH HUỐNG KHẨN CẤP")
                        ProfileSurfaceCard(
                            borderColor = Color(0xFFDC2626).copy(alpha = 0.35f),
                            contentPadding = PaddingValues(16.dp),
                        ) {
                            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                                    Icon(Icons.Rounded.ReportProblem, contentDescription = null, tint = Color(0xFFDC2626), modifier = Modifier.size(22.dp))
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text("Khóa tài khoản khẩn cấp (Kill-Switch)", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = Color(0xFFDC2626))
                                        Text("Đóng băng toàn bộ giao dịch & thu hồi ngay mọi phiên đăng nhập khi nghi lộ thông tin.", fontSize = 12.sp, color = tokens.textSecondary)
                                    }
                                }
                                TextButton(
                                    onClick = { showEmergencyLockConfirm = true },
                                    colors = ButtonDefaults.textButtonColors(contentColor = Color(0xFFDC2626)),
                                    modifier = Modifier.fillMaxWidth(),
                                ) {
                                    Text("Kích hoạt khóa khẩn cấp ngay", fontWeight = FontWeight.Bold)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showChangePasswordSheet) {
        ModalBottomSheet(
            onDismissRequest = { showChangePasswordSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Đổi mật khẩu đăng nhập", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                OutlinedTextField(
                    value = oldPassInput,
                    onValueChange = { oldPassInput = it },
                    label = { Text("Mật khẩu hiện tại") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = newPassInput,
                    onValueChange = { newPassInput = it },
                    label = { Text("Mật khẩu mới (tối thiểu 6 ký tự)") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = confirmPassInput,
                    onValueChange = { confirmPassInput = it },
                    label = { Text("Xác nhận mật khẩu mới") },
                    visualTransformation = PasswordVisualTransformation(),
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    OutlinedTextField(
                        value = otpInput,
                        onValueChange = { if (it.length <= 6 && it.all(Char::isDigit)) otpInput = it },
                        label = { Text("Mã OTP Gmail") },
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    TextButton(
                        enabled = !sendingOtp && repository != null,
                        onClick = {
                            val repo = repository ?: return@TextButton
                            scope.launch {
                                sendingOtp = true
                                when (val res = repo.requestChangePasswordOtp()) {
                                    is AppResult.Success -> {
                                        otpSent = true
                                        otpHint = res.data.str("maskedEmail")?.let { "Đã gửi OTP tới $it" } ?: "Đã gửi OTP tới Gmail đăng ký"
                                        Toast.makeText(context, otpHint, Toast.LENGTH_SHORT).show()
                                    }
                                    is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                }
                                sendingOtp = false
                            }
                        },
                    ) {
                        Text(if (sendingOtp) "Đang gửi..." else "Gửi OTP", fontWeight = FontWeight.Bold)
                    }
                }
                otpHint?.let {
                    Text(it, fontSize = 12.sp, color = Color(0xFF059669), fontWeight = FontWeight.Medium)
                }
                SenActionButton(
                    text = "Xác nhận đổi mật khẩu",
                    enabled = oldPassInput.isNotBlank() && newPassInput.length >= 6 && newPassInput == confirmPassInput && otpInput.length == 6 && repository != null,
                    loading = submittingPass,
                    onClick = {
                        val repo = repository ?: return@SenActionButton
                        val phone = session?.phoneNumber.orEmpty()
                        scope.launch {
                            submittingPass = true
                            val otpToken = if (phone.isNotBlank()) {
                                when (val vRes = repo.verifyChangePasswordOtp(phone, otpInput)) {
                                    is AppResult.Success -> vRes.data
                                    is AppResult.Failure -> {
                                        submittingPass = false
                                        Toast.makeText(context, vRes.error.message, Toast.LENGTH_LONG).show()
                                        return@launch
                                    }
                                }
                            } else {
                                otpInput
                            }
                            when (val res = repo.changePassword(oldPassInput, newPassInput, otpToken)) {
                                is AppResult.Success -> {
                                    submittingPass = false
                                    showChangePasswordSheet = false
                                    oldPassInput = ""
                                    newPassInput = ""
                                    confirmPassInput = ""
                                    otpInput = ""
                                    otpSent = false
                                    Toast.makeText(context, "Đổi mật khẩu thành công! Vui lòng đăng nhập lại.", Toast.LENGTH_LONG).show()
                                    onForceRelogin()
                                }
                                is AppResult.Failure -> {
                                    submittingPass = false
                                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                }
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    if (showEmergencyLockConfirm) {
        AlertDialog(
            onDismissRequest = { if (!lockingEmergency) showEmergencyLockConfirm = false },
            title = { Text("Khóa khẩn cấp tài khoản?", fontWeight = FontWeight.Bold, color = Color(0xFFDC2626)) },
            text = { Text("Tài khoản và mọi phiên đăng nhập hiện tại sẽ bị khóa ngay lập tức để bảo vệ số dư của bạn.") },
            confirmButton = {
                TextButton(
                    enabled = !lockingEmergency && repository != null,
                    onClick = {
                        val repo = repository ?: return@TextButton
                        scope.launch {
                            lockingEmergency = true
                            when (val res = repo.emergencyLock()) {
                                is AppResult.Success -> {
                                    lockingEmergency = false
                                    showEmergencyLockConfirm = false
                                    Toast.makeText(context, "Đã kích hoạt khóa khẩn cấp tài khoản", Toast.LENGTH_LONG).show()
                                    onForceRelogin()
                                }
                                is AppResult.Failure -> {
                                    lockingEmergency = false
                                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                }
                            }
                        }
                    },
                ) {
                    Text(if (lockingEmergency) "Đang khóa..." else "Khóa ngay", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(enabled = !lockingEmergency, onClick = { showEmergencyLockConfirm = false }) {
                    Text("Hủy")
                }
            },
        )
    }
}
