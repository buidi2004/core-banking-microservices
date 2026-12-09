package com.senhong.bank.nativeapp.feature.settings

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.util.Base64
import android.widget.Toast
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.Image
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AlternateEmail
import androidx.compose.material.icons.rounded.Badge
import androidx.compose.material.icons.rounded.Business
import androidx.compose.material.icons.rounded.Cake
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Draw
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.GppGood
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Link
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.LockReset
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.PhotoLibrary
import androidx.compose.material.icons.rounded.PictureAsPdf
import androidx.compose.material.icons.rounded.Receipt
import androidx.compose.material.icons.rounded.Shield
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.Wc
import androidx.compose.material.icons.rounded.WorkspacePremium
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuCard
import com.senhong.bank.core.designsystem.kits.ProfileActionMenuItemSpec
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
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import java.io.ByteArrayOutputStream

/**
 * Màn Hồ sơ người dùng đối chiếu 1-1 với code Flutter hiện tại (`user_profile_screen.dart` + `profile_layout_kit.dart`):
 * - `ProfileScaffoldAppBar("Hồ sơ người dùng")` + nút `Chỉnh sửa` (`Hủy`/`Lưu`) + nút `Home`.
 * - Section 0: `ProfileHeroOverlapCard` (Avatar 92dp tràn nửa mép trên + bút chì, Tên in hoa, User ID copy,
 *   2 mini-tile `Đang được bảo vệ` / `Gói hội viên Sen`, khối `ĐIỂM LOYALTY` + `Tích điểm >` + nút `Đổi quà`).
 * - Section 1: `ProfileActionMenuCard` 5 mục (`Mức định danh`, `Chữ ký số`, `Giấy tờ tùy thân`, `Email`, `Đổi mật khẩu`).
 * - Section 2: `THÔNG TIN TÀI KHOẢN & CHI NHÁNH`.
 * - Section 3: `THÔNG TIN LIÊN HỆ & ĐỊNH DANH` (5 trường, chỉnh sửa trực tiếp & lưu API thật).
 * - Section 4: `HÓA ĐƠN VAT & DOANH NGHIỆP` + `Bảo vệ file sao kê PDF bằng 6 số cuối CCCD`.
 * - Section 5: `QUYỀN RIÊNG TƯ & DỮ LIỆU CÁ NHÂN` (Nghị định 13/2023 + BottomSheet trích xuất dữ liệu).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun UserProfileScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    appPrefs: AppPreferences,
    onNavigate: (String) -> Unit,
    onBack: () -> Unit,
    onHome: () -> Unit,
    onAvatarUpdated: (String) -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var isEditing by rememberSaveable { mutableStateOf(false) }
    var isSaving by remember { mutableStateOf(false) }
    var showAvatarSheet by remember { mutableStateOf(false) }
    var showAvatarUrlDialog by remember { mutableStateOf(false) }
    var avatarUrlDraft by remember { mutableStateOf("") }
    var showDecree13Sheet by remember { mutableStateOf(false) }

    // Dữ liệu hồ sơ (đồng bộ từ GET /users/me + GET /kyc/status)
    var fullName by rememberSaveable { mutableStateOf(session.fullName) }
    var phoneNumber by rememberSaveable { mutableStateOf(session.phoneNumber) }
    var alias by rememberSaveable { mutableStateOf("") }
    var originalAlias by rememberSaveable { mutableStateOf("") }
    var email by rememberSaveable { mutableStateOf("") }
    var dob by rememberSaveable { mutableStateOf("") }
    var address by rememberSaveable { mutableStateOf("") }
    var gender by rememberSaveable { mutableStateOf("") }
    var avatarUrl by rememberSaveable {
        mutableStateOf(
            session.avatarUrl?.takeIf { it.isNotBlank() }
                ?: appPrefs.profileAvatarLocalDataUri.takeIf { it.isNotBlank() }
                ?: "",
        )
    }
    val localAvatarBitmap = remember(avatarUrl) { decodeAvatarDataUri(avatarUrl) }
    var cidCode by rememberSaveable {
        mutableStateOf("SHB-${session.userId.take(10).uppercase().ifBlank { "SENHONG" }}")
    }
    var activatedDate by rememberSaveable { mutableStateOf("—") }
    var branchName by rememberSaveable { mutableStateOf("Hội sở chính - TP. Hồ Chí Minh") }
    var kycLevel by rememberSaveable { mutableStateOf(0) }
    var kycVerified by rememberSaveable { mutableStateOf(false) }
    var loyaltyPoints by rememberSaveable { mutableStateOf("0") }

    val galleryLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.PickVisualMedia(),
    ) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        scope.launch {
            val encoded = encodeAvatarUriToDataUrl(context, uri)
            if (encoded != null) {
                avatarUrl = encoded
                appPrefs.profileAvatarLocalDataUri = encoded
                onAvatarUpdated(encoded)
                Toast.makeText(
                    context,
                    "Đã cập nhật ảnh đại diện trên thiết bị (Backend hiện lưu avatar theo URL)",
                    Toast.LENGTH_SHORT,
                ).show()
            } else {
                Toast.makeText(context, "Không thể đọc ảnh đã chọn", Toast.LENGTH_SHORT).show()
            }
        }
    }

    val cameraLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.TakePicturePreview(),
    ) { bitmap: Bitmap? ->
        if (bitmap == null) return@rememberLauncherForActivityResult
        scope.launch {
            val encoded = encodeAvatarBitmapToDataUrl(bitmap)
            avatarUrl = encoded
            appPrefs.profileAvatarLocalDataUri = encoded
            onAvatarUpdated(encoded)
            Toast.makeText(
                context,
                "Đã chụp và áp dụng ảnh đại diện mới trên thiết bị",
                Toast.LENGTH_SHORT,
            ).show()
        }
    }

    // VAT & PDF preferences (lưu cục bộ bền vững)
    var vatEnabled by rememberSaveable { mutableStateOf(appPrefs.vatEnabled) }
    var pdfProtected by rememberSaveable { mutableStateOf(appPrefs.pdfPasswordEnabled) }
    var vatTaxCode by rememberSaveable { mutableStateOf(appPrefs.vatTaxCode) }
    var vatCompanyName by rememberSaveable { mutableStateOf(appPrefs.vatCompanyName) }
    var vatAddress by rememberSaveable { mutableStateOf(appPrefs.vatCompanyAddress) }

    LaunchedEffect(Unit) {
        coroutineScope {
            val profileDeferred = async { repository.getUserProfile() }
            val kycDeferred = async { repository.getKycStatus(includeChipPhoto = false) }
            when (val res = profileDeferred.await()) {
                is AppResult.Success -> {
                    val obj = res.data
                    obj.str("fullName")?.takeIf { it.isNotBlank() }?.let { fullName = it }
                    obj.str("phoneNumber")?.takeIf { it.isNotBlank() }?.let { phoneNumber = it }
                    (obj.str("accountAlias") ?: obj.str("alias"))?.takeIf { it.isNotBlank() }?.let {
                        alias = it
                        originalAlias = it
                    }
                    obj.str("email")?.takeIf { it.isNotBlank() }?.let { email = it }
                    obj.str("dateOfBirth")?.takeIf { it.isNotBlank() }?.let { dob = formatIsoDateDisplay(it) }
                    obj.str("address")?.takeIf { it.isNotBlank() }?.let { address = it }
                    obj.str("gender")?.takeIf { it.isNotBlank() }?.let { gender = it }
                    obj.str("avatarUrl")?.takeIf { it.isNotBlank() }?.let { avatarUrl = it }
                    (obj.str("userId") ?: obj.str("id"))?.takeIf { it.isNotBlank() }?.let {
                        cidCode = "SHB-${it.take(10).uppercase()}"
                    }
                    obj.str("createdAt")?.takeIf { it.isNotBlank() }?.let { activatedDate = formatIsoDateDisplay(it) }
                    val userKycStatus = obj.str("verificationStatus") ?: obj.str("kycStatus") ?: obj.str("status")
                    if (userKycStatus != null && !userKycStatus.equals("ACTIVE", ignoreCase = true)) {
                        kycVerified = userKycStatus.equals("VERIFIED", ignoreCase = true) ||
                            userKycStatus.equals("APPROVED", ignoreCase = true)
                    }
                    parseKycTier(obj.str("kycTier"), obj.intVal("kycLevel"))?.let { kycLevel = it }
                    obj.str("loyaltyPoints")?.takeIf { it.isNotBlank() }?.let { loyaltyPoints = it }
                }
                is AppResult.Failure -> Unit
            }
            when (val kyc = kycDeferred.await()) {
                is AppResult.Success -> {
                    val obj = kyc.data
                    if (obj != null) {
                        val status = obj.str("verificationStatus") ?: obj.str("status") ?: obj.str("kycStatus")
                        if (status != null) {
                            kycVerified = status.equals("VERIFIED", ignoreCase = true) ||
                                status.equals("APPROVED", ignoreCase = true)
                        }
                        parseKycTier(obj.str("currentKycTier") ?: obj.str("kycTier"), obj.intVal("kycLevel"))?.let {
                            kycLevel = it
                        }
                        obj.str("fullName")?.takeIf { it.isNotBlank() && fullName.isBlank() }?.let { fullName = it }
                    }
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    fun saveProfileChanges() {
        scope.launch {
            isSaving = true
            appPrefs.vatEnabled = vatEnabled
            appPrefs.pdfPasswordEnabled = pdfProtected
            appPrefs.vatTaxCode = vatTaxCode.trim()
            appPrefs.vatCompanyName = vatCompanyName.trim()
            appPrefs.vatCompanyAddress = vatAddress.trim()

            val profileRes = repository.updateUserProfile(
                fullName = fullName,
                email = email,
                dob = dob,
                address = address,
                gender = gender,
            )
            var aliasErr: String? = null
            if (alias.trim().isNotBlank() && !alias.trim().equals(originalAlias.trim(), ignoreCase = true)) {
                when (val aRes = repository.updateAlias(alias)) {
                    is AppResult.Success -> originalAlias = alias.trim().uppercase()
                    is AppResult.Failure -> aliasErr = aRes.error.message
                }
            }
            isSaving = false
            when (profileRes) {
                is AppResult.Success -> {
                    isEditing = false
                    val msg = if (aliasErr != null) {
                        "Đã lưu hồ sơ (Biệt danh: $aliasErr)"
                    } else {
                        "Đã cập nhật hồ sơ thành công"
                    }
                    Toast.makeText(context, msg, Toast.LENGTH_SHORT).show()
                }
                is AppResult.Failure -> {
                    Toast.makeText(context, profileRes.error.message, Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        ProfileScaffoldAppBar(
            title = "Hồ sơ người dùng",
            onBack = onBack,
            onHome = onHome,
            actions = {
                if (isEditing) {
                    TextButton(
                        onClick = { isEditing = false },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text("Hủy", fontSize = 13.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.textSecondary)
                    }
                    TextButton(
                        onClick = { if (!isSaving) saveProfileChanges() },
                        contentPadding = PaddingValues(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = if (isSaving) "Đang lưu..." else "Lưu",
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                        )
                    }
                } else {
                    TextButton(
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            isEditing = true
                        },
                        contentPadding = PaddingValues(horizontal = 10.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = "Chỉnh sửa",
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                        )
                    }
                }
            },
        )

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 36.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // SECTION 0: Hero Overlap Card (1-1 user_profile_screen.dart)
            item {
                val initials = remember(fullName) {
                    fullName.trim().split(Regex("\\s+")).filter { it.isNotBlank() }
                        .takeLast(2).joinToString("") { it.first().uppercase() }.ifBlank { "SH" }
                }
                ProfileHeroOverlapCard(
                    badgeSize = 92.dp,
                    topBadge = {
                        Box(
                            modifier = Modifier.size(96.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(92.dp)
                                    .shadow(8.dp, CircleShape, ambientColor = tokens.brandPrimary.copy(alpha = 0.22f))
                                    .clip(CircleShape)
                                    .background(if (tokens.isDark) Color(0xFF230B0E) else Color.White)
                                    .border(3.5.dp, if (tokens.isDark) Color(0xFF230B0E) else Color.White, CircleShape)
                                    .padding(3.5.dp)
                                    .clip(CircleShape)
                                    .background(
                                        Brush.linearGradient(
                                            listOf(tokens.brandPrimary, tokens.brandPrimaryDark),
                                        ),
                                    )
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        showAvatarSheet = true
                                    },
                                contentAlignment = Alignment.Center,
                            ) {
                                if (localAvatarBitmap != null) {
                                    Image(
                                        bitmap = localAvatarBitmap,
                                        contentDescription = fullName,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize(),
                                    )
                                } else if (avatarUrl.isNotBlank()) {
                                    AsyncImage(
                                        model = avatarUrl,
                                        contentDescription = fullName,
                                        contentScale = ContentScale.Crop,
                                        modifier = Modifier.fillMaxSize(),
                                    )
                                } else {
                                    Text(
                                        text = initials,
                                        fontSize = 28.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        color = Color.White,
                                    )
                                }
                            }
                            Box(
                                modifier = Modifier
                                    .align(Alignment.BottomEnd)
                                    .padding(2.dp)
                                    .size(30.dp)
                                    .shadow(4.dp, CircleShape)
                                    .clip(CircleShape)
                                    .background(if (tokens.isDark) Color(0xFF2D1216) else Color.White)
                                    .border(1.dp, tokens.surfaceHairlineBorder, CircleShape)
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        showAvatarSheet = true
                                    },
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Edit,
                                    contentDescription = "Đổi ảnh đại diện",
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.size(15.dp),
                                )
                            }
                        }
                    },
                ) {
                    Column(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalAlignment = Alignment.CenterHorizontally,
                    ) {
                        Text(
                            text = fullName.uppercase(),
                            fontSize = 19.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = tokens.textPrimary,
                            textAlign = TextAlign.Center,
                            maxLines = 2,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Spacer(modifier = Modifier.height(4.dp))
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    val cm = context.getSystemService(ClipboardManager::class.java)
                                    cm?.setPrimaryClip(ClipData.newPlainText("User ID", phoneNumber))
                                    Toast.makeText(context, "Đã sao chép User ID: $phoneNumber", Toast.LENGTH_SHORT).show()
                                }
                                .padding(horizontal = 8.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(5.dp),
                        ) {
                            Text(
                                text = "User ID: $phoneNumber",
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                ),
                                color = tokens.brandPrimaryText,
                            )
                            Icon(
                                imageVector = Icons.Rounded.ContentCopy,
                                contentDescription = "Sao chép User ID",
                                tint = tokens.brandPrimaryText,
                                modifier = Modifier.size(14.dp),
                            )
                        }

                        Spacer(modifier = Modifier.height(14.dp))

                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.VerifiedUser,
                                title = "Đang được bảo vệ",
                                iconColor = Color(0xFF10B981),
                                onClick = { onNavigate("security_settings") },
                                modifier = Modifier.weight(1f),
                            )
                            ProfileStatusMiniTile(
                                icon = Icons.Rounded.WorkspacePremium,
                                title = "Gói hội viên Sen",
                                subtitle = if (kycVerified || kycLevel >= 2) "V-Gold" else "Basic",
                                iconColor = Color(0xFFF59E0B),
                                onClick = { onNavigate("kyc_level") },
                                modifier = Modifier.weight(1f),
                            )
                        }

                        Spacer(modifier = Modifier.height(12.dp))

                        ProfileHighlightActionBox(
                            label = "ĐIỂM LOYALTY",
                            value = loyaltyPoints,
                            valueIcon = {
                                Box(
                                    modifier = Modifier
                                        .size(22.dp)
                                        .clip(CircleShape)
                                        .background(Color(0xFFFEF3C7)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = Icons.Rounded.WorkspacePremium,
                                        contentDescription = null,
                                        tint = Color(0xFFD97706),
                                        modifier = Modifier.size(14.dp),
                                    )
                                }
                            },
                            linkText = "Tích điểm",
                            onLinkClick = { onNavigate("tab:promotions") },
                            ctaLabel = "Đổi quà",
                            onCtaClick = { onNavigate("tab:promotions") },
                        )
                    }
                }
            }

            // SECTION 1: 5 Mục Điều Hướng Trung Tâm Hồ Sơ
            item {
                ProfileActionMenuCard(
                    items = listOf(
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.VerifiedUser,
                            title = "Mức định danh",
                            trailingText = if (kycVerified) "eKYC VERIFIED" else "Cấp $kycLevel",
                            trailingColor = if (kycVerified) Color(0xFF059669) else Color(0xFFD97706),
                            onClick = { onNavigate("kyc_level") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Draw,
                            title = "Chữ ký số",
                            onClick = { onNavigate("digital_signature") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Badge,
                            title = "Giấy tờ tùy thân",
                            onClick = { onNavigate("identity_document") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.Email,
                            title = "Email",
                            onClick = { onNavigate("email_settings") },
                        ),
                        ProfileActionMenuItemSpec(
                            icon = Icons.Rounded.LockReset,
                            title = "Đổi mật khẩu",
                            onClick = { onNavigate("change_password") },
                        ),
                    ),
                )
            }

            // SECTION 2: THÔNG TIN TÀI KHOẢN & CHI NHÁNH
            item {
                Column {
                    ProfileSectionLabel("THÔNG TIN TÀI KHOẢN & CHI NHÁNH")
                    ProfileSurfaceCard(contentPadding = PaddingValues(horizontal = 16.dp, vertical = 6.dp)) {
                        ProfileInfoRow(label = "Mã định danh (CID)", value = cidCode, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow(label = "Ngày kích hoạt tài khoản", value = activatedDate, tabular = true)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        ProfileInfoRow(label = "Chi nhánh quản lý", value = branchName)
                        HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 12.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Trạng thái tài khoản", fontSize = 13.5.sp, color = tokens.textSecondary)
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(8.dp)
                                        .clip(CircleShape)
                                        .background(Color(0xFF10B981)),
                                )
                                Text(
                                    text = "Hoạt động bình thường (Active)",
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = Color(0xFF059669),
                                )
                            }
                        }
                    }
                }
            }

            // SECTION 3: THÔNG TIN LIÊN HỆ & ĐỊNH DANH
            item {
                Column {
                    ProfileSectionLabel("THÔNG TIN LIÊN HỆ & ĐỊNH DANH")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            ProfileFieldInput(
                                label = "Họ và tên (theo CCCD)",
                                value = fullName,
                                onValueChange = { fullName = it },
                                icon = Icons.Rounded.Person,
                                enabled = isEditing,
                            )
                            ProfileFieldInput(
                                label = "Số điện thoại đăng ký",
                                value = phoneNumber,
                                onValueChange = {},
                                icon = Icons.Rounded.Phone,
                                enabled = false,
                                helperText = "Số điện thoại là tài khoản ngân hàng cố định",
                            )
                            ProfileFieldInput(
                                label = "Biệt danh tài khoản (Alias / Shop VietQR)",
                                value = alias,
                                onValueChange = { alias = it.uppercase() },
                                icon = Icons.Rounded.AlternateEmail,
                                enabled = isEditing,
                            )
                            ProfileFieldInput(
                                label = "Email nhận thông báo & Hóa đơn",
                                value = email,
                                onValueChange = { email = it },
                                icon = Icons.Rounded.Email,
                                enabled = isEditing,
                            )
                            ProfileFieldInput(
                                label = "Ngày tháng năm sinh",
                                value = dob,
                                onValueChange = { dob = it },
                                icon = Icons.Rounded.Cake,
                                enabled = isEditing,
                                placeholder = "dd/MM/yyyy",
                            )
                            ProfileFieldInput(
                                label = "Giới tính",
                                value = gender,
                                onValueChange = { gender = it },
                                icon = Icons.Rounded.Wc,
                                enabled = isEditing,
                                placeholder = "Nam / Nữ",
                            )
                            ProfileFieldInput(
                                label = "Địa chỉ liên hệ",
                                value = address,
                                onValueChange = { address = it },
                                icon = Icons.Rounded.Home,
                                enabled = isEditing,
                                placeholder = "Số nhà, đường, phường/xã, tỉnh/TP",
                            )
                        }
                    }
                }
            }

            // SECTION 4: HÓA ĐƠN VAT & DOANH NGHIỆP
            item {
                Column {
                    ProfileSectionLabel("HÓA ĐƠN VAT & DOANH NGHIỆP")
                    ProfileSurfaceCard(contentPadding = PaddingValues(16.dp)) {
                        Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                            ProfileToggleRow(
                                icon = Icons.Rounded.Receipt,
                                title = "Hóa đơn điện tử VAT",
                                subtitle = "Tự động xuất hóa đơn GTGT cho giao dịch phí dịch vụ",
                                checked = vatEnabled,
                                onCheckedChange = {
                                    vatEnabled = it
                                    appPrefs.vatEnabled = it
                                },
                            )
                            AnimatedVisibility(visible = vatEnabled) {
                                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                                    ProfileFieldInput(
                                        label = "Mã số thuế (MST)",
                                        value = vatTaxCode,
                                        onValueChange = {
                                            vatTaxCode = it
                                            appPrefs.vatTaxCode = it
                                        },
                                        icon = Icons.Rounded.Receipt,
                                        enabled = true,
                                        placeholder = "Nhập mã số thuế 10 hoặc 13 số",
                                    )
                                    ProfileFieldInput(
                                        label = "Tên cơ quan / Công ty",
                                        value = vatCompanyName,
                                        onValueChange = {
                                            vatCompanyName = it
                                            appPrefs.vatCompanyName = it
                                        },
                                        icon = Icons.Rounded.Business,
                                        enabled = true,
                                        placeholder = "VD: Công ty TNHH Sen Hồng Tech",
                                    )
                                    ProfileFieldInput(
                                        label = "Địa chỉ xuất hóa đơn VAT",
                                        value = vatAddress,
                                        onValueChange = {
                                            vatAddress = it
                                            appPrefs.vatCompanyAddress = it
                                        },
                                        icon = Icons.Rounded.LocationOn,
                                        enabled = true,
                                        placeholder = "Số nhà, đường, quận/huyện, tỉnh/TP",
                                    )
                                }
                            }
                            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
                            ProfileToggleRow(
                                icon = Icons.Rounded.PictureAsPdf,
                                title = "Bảo vệ file sao kê PDF bằng 6 số cuối CCCD",
                                subtitle = "Mã hóa mật khẩu file PDF khi gửi sao kê qua Email",
                                checked = pdfProtected,
                                onCheckedChange = {
                                    pdfProtected = it
                                    appPrefs.pdfPasswordEnabled = it
                                },
                            )
                        }
                    }
                }
            }

            // SECTION 5: QUYỀN RIÊNG TƯ & DỮ LIỆU CÁ NHÂN (Nghị định 13/2023)
            item {
                Column {
                    ProfileSectionLabel("QUYỀN RIÊNG TƯ & DỮ LIỆU CÁ NHÂN")
                    ProfileSurfaceCard {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    showDecree13Sheet = true
                                }
                                .padding(horizontal = 16.dp, vertical = 14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(36.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(Color(0xFF0EA5E9).copy(alpha = 0.12f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.GppGood, contentDescription = null, tint = Color(0xFF0284C7), modifier = Modifier.size(20.dp))
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(
                                    text = "Quyền bảo vệ dữ liệu (Nghị định 13/2023)",
                                    fontSize = 14.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.textPrimary,
                                )
                                Text(
                                    text = "Trích xuất bản sao dữ liệu cá nhân ký số PKI",
                                    fontSize = 12.sp,
                                    color = tokens.textSecondary,
                                )
                            }
                            Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(18.dp))
                        }
                    }
                }
            }

            // SECTION 6: Nút lưu khi đang ở chế độ Chỉnh sửa
            if (isEditing) {
                item {
                    SenActionButton(
                        text = "Lưu Thay Đổi Hồ Sơ",
                        loading = isSaving,
                        onClick = { saveProfileChanges() },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }
        }
    }

    // Avatar Action Bottom Sheet
    if (showAvatarSheet) {
        ModalBottomSheet(
            onDismissRequest = { showAvatarSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Text("Ảnh đại diện hồ sơ", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                Spacer(modifier = Modifier.height(6.dp))
                SheetActionRow(Icons.Rounded.CameraAlt, "Chụp ảnh mới", tokens.brandPrimaryText) {
                    showAvatarSheet = false
                    cameraLauncher.launch(null)
                }
                SheetActionRow(Icons.Rounded.PhotoLibrary, "Chọn ảnh từ thư viện", tokens.brandPrimaryText) {
                    showAvatarSheet = false
                    galleryLauncher.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly))
                }
                SheetActionRow(Icons.Rounded.Link, "Gắn URL ảnh đại diện (Cloud)", tokens.brandPrimaryText) {
                    showAvatarSheet = false
                    avatarUrlDraft = if (avatarUrl.startsWith("http", ignoreCase = true)) avatarUrl else ""
                    showAvatarUrlDialog = true
                }
                SheetActionRow(Icons.Rounded.DeleteOutline, "Dùng chữ cái viết tắt mặc định", Color(0xFFDC2626)) {
                    showAvatarSheet = false
                    appPrefs.profileAvatarLocalDataUri = ""
                    avatarUrl = ""
                    onAvatarUpdated("")
                    scope.launch {
                        when (val res = repository.updateUserAvatar("")) {
                            is AppResult.Success -> Toast.makeText(context, "Đã đặt lại ảnh đại diện mặc định", Toast.LENGTH_SHORT).show()
                            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                        }
                    }
                }
                Spacer(modifier = Modifier.height(14.dp))
            }
        }
    }

    if (showAvatarUrlDialog) {
        AlertDialog(
            onDismissRequest = { showAvatarUrlDialog = false },
            title = { Text("Cập nhật URL ảnh đại diện", fontWeight = FontWeight.Bold) },
            text = {
                OutlinedTextField(
                    value = avatarUrlDraft,
                    onValueChange = { avatarUrlDraft = it },
                    label = { Text("Đường dẫn ảnh (https://...)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val clean = avatarUrlDraft.trim()
                        if (clean.isBlank()) return@TextButton
                        showAvatarUrlDialog = false
                        scope.launch {
                            when (val res = repository.updateUserAvatar(clean)) {
                                is AppResult.Success -> {
                                    avatarUrl = clean
                                    appPrefs.profileAvatarLocalDataUri = ""
                                    onAvatarUpdated(clean)
                                    Toast.makeText(context, "Đã đồng bộ ảnh đại diện lên hệ thống", Toast.LENGTH_SHORT).show()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                        }
                    },
                ) {
                    Text("Lưu URL", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showAvatarUrlDialog = false }) {
                    Text("Hủy")
                }
            },
        )
    }

    // Decree 13/2023 Data Export Bottom Sheet
    if (showDecree13Sheet) {
        ModalBottomSheet(
            onDismissRequest = { showDecree13Sheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Icon(Icons.Rounded.Shield, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(24.dp))
                    Text("Trích Xuất Dữ Liệu Cá Nhân", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                }
                Text(
                    text = "Theo Nghị định 13/2023/NĐ-CP về bảo vệ dữ liệu cá nhân, Quý khách có quyền nhận toàn bộ bản sao hồ sơ định danh và nhật ký truy cập được mã hóa.",
                    fontSize = 13.5.sp,
                    color = tokens.textSecondary,
                    lineHeight = 20.sp,
                )
                ProfileSurfaceCard(
                    backgroundColor = if (tokens.isDark) Color(0xFF2B0E12) else Color(0xFFF8FAFC),
                    contentPadding = PaddingValues(14.dp),
                ) {
                    Text("• Định dạng gói dữ liệu: JSON / PDF có chữ ký số PKI", fontSize = 13.sp, color = tokens.textPrimary)
                    Spacer(modifier = Modifier.height(4.dp))
                    Text("• Email nhận bản sao: $email", fontSize = 13.sp, color = tokens.textPrimary)
                    Spacer(modifier = Modifier.height(4.dp))
                    Text("• Thời gian xử lý tối đa: 72 giờ làm việc", fontSize = 13.sp, color = tokens.textSecondary)
                }
                SenActionButton(
                    text = "Xác nhận & Gửi bản sao dữ liệu",
                    onClick = {
                        showDecree13Sheet = false
                        Toast.makeText(context, "Đã ghi nhận yêu cầu trích xuất dữ liệu gửi về $email", Toast.LENGTH_LONG).show()
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }
}

@Composable
internal fun ProfileInfoRow(
    label: String,
    value: String,
    tabular: Boolean = false,
    valueColor: Color? = null,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 12.dp),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label,
            fontSize = 13.5.sp,
            color = tokens.textSecondary,
            modifier = Modifier.weight(0.46f),
        )
        Spacer(modifier = Modifier.width(12.dp))
        Text(
            text = value,
            style = if (tabular) {
                MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.SemiBold, fontSize = 13.5.sp)
            } else {
                MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold, fontSize = 13.5.sp)
            },
            color = valueColor ?: tokens.textPrimary,
            textAlign = TextAlign.End,
            modifier = Modifier.weight(0.54f),
        )
    }
}

@Composable
internal fun ProfileFieldInput(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    icon: ImageVector,
    enabled: Boolean,
    helperText: String? = null,
    placeholder: String? = null,
) {
    val tokens = SenTheme.tokens
    Column(verticalArrangement = Arrangement.spacedBy(5.dp)) {
        Text(label, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = tokens.textSecondary)
        OutlinedTextField(
            value = value,
            onValueChange = onValueChange,
            enabled = enabled,
            singleLine = true,
            leadingIcon = {
                Icon(
                    imageVector = icon,
                    contentDescription = null,
                    tint = if (enabled) tokens.brandPrimaryText else tokens.textSecondary,
                    modifier = Modifier.size(19.dp),
                )
            },
            placeholder = placeholder?.let { { Text(it, fontSize = 13.sp, color = tokens.textSecondary.copy(alpha = 0.7f)) } },
            shape = RoundedCornerShape(14.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedBorderColor = tokens.brandPrimary,
                unfocusedBorderColor = tokens.surfaceHairlineBorder,
                disabledBorderColor = tokens.surfaceHairlineBorder,
                focusedContainerColor = if (tokens.isDark) Color(0xFF230B0E) else Color.White,
                unfocusedContainerColor = if (tokens.isDark) Color(0xFF230B0E) else Color(0xFFF8FAFC),
                disabledContainerColor = if (tokens.isDark) Color(0xFF1D090C) else Color(0xFFF8FAFC),
                disabledTextColor = tokens.textPrimary,
            ),
            modifier = Modifier.fillMaxWidth(),
        )
        if (!helperText.isNullOrBlank()) {
            Text(helperText, fontSize = 11.5.sp, color = tokens.textSecondary)
        }
    }
}

@Composable
internal fun ProfileToggleRow(
    icon: ImageVector,
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Box(
            modifier = Modifier
                .size(36.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(tokens.brandPrimary.copy(alpha = if (tokens.isDark) 0.18f else 0.08f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(19.dp))
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary)
            Text(subtitle, fontSize = 12.sp, color = tokens.textSecondary, lineHeight = 16.sp)
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = Color.White,
                checkedTrackColor = tokens.brandPrimary,
            ),
        )
    }
}

@Composable
private fun SheetActionRow(icon: ImageVector, label: String, tint: Color, onClick: () -> Unit) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 13.dp, horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        Icon(icon, contentDescription = null, tint = tint, modifier = Modifier.size(21.dp))
        Text(label, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary)
    }
}

internal fun JsonObject.str(key: String): String? =
    (this[key] as? JsonPrimitive)?.contentOrNull?.takeUnless { it == "null" }

internal fun JsonObject.intVal(key: String): Int? =
    (this[key] as? JsonPrimitive)?.contentOrNull?.toIntOrNull()

internal fun JsonObject.longVal(key: String): Long? =
    (this[key] as? JsonPrimitive)?.contentOrNull?.toDoubleOrNull()?.toLong()

internal fun JsonObject.boolVal(key: String): Boolean? =
    (this[key] as? JsonPrimitive)?.contentOrNull?.toBooleanStrictOrNull()

internal fun parseKycTier(tierRaw: String?, levelInt: Int?): Int? {
    if (levelInt != null) return levelInt
    val clean = tierRaw?.trim()?.uppercase() ?: return null
    return when {
        clean.contains("3") || clean.contains("FULL") -> 3
        clean.contains("2") || clean.contains("ENHANCED") || clean.contains("VERIFIED") -> 2
        clean.contains("1") || clean.contains("BASIC") -> 1
        clean.contains("0") || clean.contains("UNVERIFIED") -> 0
        else -> clean.filter(Char::isDigit).toIntOrNull()
    }
}

private suspend fun encodeAvatarUriToDataUrl(context: Context, uri: Uri): String? = withContext(Dispatchers.IO) {
    runCatching {
        context.contentResolver.openInputStream(uri)?.use { stream ->
            val bitmap = BitmapFactory.decodeStream(stream) ?: return@use null
            encodeAvatarBitmapToDataUrl(bitmap)
        }
    }.getOrNull()
}

private suspend fun encodeAvatarBitmapToDataUrl(source: Bitmap): String = withContext(Dispatchers.Default) {
    val maxSide = 512
    val scale = maxOf(source.width, source.height).let { if (it > maxSide) maxSide.toFloat() / it else 1f }
    val scaled = if (scale < 1f) {
        Bitmap.createScaledBitmap(
            source,
            (source.width * scale).toInt().coerceAtLeast(1),
            (source.height * scale).toInt().coerceAtLeast(1),
            true,
        )
    } else {
        source
    }
    val out = ByteArrayOutputStream()
    scaled.compress(Bitmap.CompressFormat.JPEG, 85, out)
    "data:image/jpeg;base64," + Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
}

internal fun formatIsoDateDisplay(raw: String): String {
    val clean = raw.trim().take(10)
    val parts = clean.split("-")
    return if (parts.size == 3 && parts[0].length == 4) {
        "${parts[2]}/${parts[1]}/${parts[0]}"
    } else {
        clean
    }
}
