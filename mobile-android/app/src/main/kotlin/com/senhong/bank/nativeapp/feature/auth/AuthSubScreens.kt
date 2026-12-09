package com.senhong.bank.nativeapp.feature.auth

import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.HelpOutline
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.DownloadForOffline
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.ErrorOutline
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.LockReset
import androidx.compose.material.icons.rounded.MarkEmailRead
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Sms
import androidx.compose.material.icons.rounded.SupportAgent
import androidx.compose.material.icons.rounded.Timer
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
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
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.AuthRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.AnimatedServiceIcon
import com.senhong.bank.core.designsystem.components.CustomPinNumpad
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.MorphEyeButton
import com.senhong.bank.core.designsystem.components.PinDotsIndicator
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.components.ServiceIconMotion
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.nativeapp.feature.history.shareCachedFile
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.io.File

/**
 * Cổng Điều khoản Dịch vụ & Mở tài khoản (khớp 1-1 `terms_of_service_screen.dart`).
 * Hỗ trợ 2 chế độ:
 * - `isRegistrationGate = true`: Bắt buộc tích đồng ý & nhấn "Chấp Nhận Điều Khoản & Mở Tài Khoản"
 *   ở StickyBottomDock trước khi vào RegisterScreen.
 * - `isRegistrationGate = false`: Xem điều khoản tự do + tải PDF + liên hệ pháp lý.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TermsOfServiceScreen(
    isRegistrationGate: Boolean = false,
    onAcceptForRegistration: () -> Unit = {},
    onOpenHelpCenter: () -> Unit = {},
    repository: ProfileSupportRepository? = null,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var isAgreed by rememberSaveable(isRegistrationGate) { mutableStateOf(!isRegistrationGate) }
    var selectedCategoryIndex by rememberSaveable { mutableIntStateOf(0) }
    var showLegalSheet by remember { mutableStateOf(false) }
    var termsVersion by rememberSaveable { mutableStateOf("2.4") }
    var termsEffectiveDate by rememberSaveable { mutableStateOf("01/01/2026") }
    var serverLegalSummary by rememberSaveable { mutableStateOf("") }

    LaunchedEffect(repository) {
        val repo = repository ?: return@LaunchedEffect
        when (val res = repo.getLegalTerms()) {
            is AppResult.Success -> {
                res.data.strOrNull("version")?.takeIf { it.isNotBlank() }?.let {
                    termsVersion = it
                }
                res.data.strOrNull("effectiveDate")?.takeIf { it.isNotBlank() }?.let { raw ->
                    val clean = raw.trim().take(10)
                    val p = clean.split("-")
                    termsEffectiveDate = if (p.size == 3 && p[0].length == 4) "${p[2]}/${p[1]}/${p[0]}" else clean
                }
                val tos = res.data.strOrNull("termsOfService").orEmpty()
                val privacy = res.data.strOrNull("privacyPolicy").orEmpty()
                if (tos.isNotBlank() || privacy.isNotBlank()) {
                    serverLegalSummary = buildString {
                        if (tos.isNotBlank()) appendLine(tos)
                        if (privacy.isNotBlank()) appendLine(privacy)
                    }.trim()
                }
            }
            is AppResult.Failure -> Unit
        }
    }

    val categories = remember {
        listOf(
            "Toàn bộ điều khoản",
            "Bảo vệ dữ liệu (NĐ 13)",
            "Sinh trắc học (QĐ 2345)",
            "Hạn mức & Biểu phí",
            "Tra soát & Khiếu nại",
        )
    }

    Box(modifier = Modifier.fillMaxSize()) {
        Column(modifier = Modifier.fillMaxSize()) {
            SenInnerTopBar(
                title = if (isRegistrationGate) "Điều Khoản Mở Tài Khoản" else "Điều Khoản Dịch Vụ",
                onBack = onBack,
                trailing = {
                    IconButton(
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            scope.launch {
                                val docText = buildString {
                                    appendLine("ĐIỀU KHOẢN DỊCH VỤ & CHÍNH SÁCH BẢO MẬT - SEN HỒNG BANK")
                                    appendLine("Phiên bản: $termsVersion | Hiệu lực: $termsEffectiveDate")
                                    appendLine("====================================================")
                                    if (serverLegalSummary.isNotBlank()) {
                                        appendLine(serverLegalSummary)
                                        appendLine()
                                    }
                                    appendLine("Tuân thủ Nghị định 52/2024/NĐ-CP, Nghị định 13/2023/NĐ-CP và Quyết định 2345/QĐ-NHNN.")
                                }
                                val file = File(context.cacheDir, "senbank_dieu_khoan_v${termsVersion}.txt")
                                withContext(Dispatchers.IO) { file.writeText(docText) }
                                shareCachedFile(
                                    context = context,
                                    file = file,
                                    mimeType = "text/plain",
                                    chooserTitle = "Lưu / Chia sẻ Điều khoản SenBank v$termsVersion",
                                    openViewFirst = false,
                                )
                            }
                        },
                    ) {
                        Icon(
                            Icons.Rounded.DownloadForOffline,
                            contentDescription = "Tải PDF",
                            tint = tokens.brandPrimaryText,
                        )
                    }
                    IconButton(
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            showLegalSheet = true
                        },
                    ) {
                        Icon(
                            Icons.AutoMirrored.Rounded.HelpOutline,
                            contentDescription = "Liên hệ pháp lý",
                            tint = tokens.brandPrimaryText,
                        )
                    }
                },
            )

            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                if (isRegistrationGate) {
                    val bannerBg = if (tokens.isDark) Color(0xFF064E3B).copy(alpha = 0.42f) else Color(0xFFECFDF5)
                    val bannerBorder = if (tokens.isDark) Color(0xFF10B981).copy(alpha = 0.45f) else Color(0xFFA7F3D0)
                    val bannerBadgeBg = Color(0xFF10B981).copy(alpha = if (tokens.isDark) 0.24f else 0.16f)
                    val bannerHeading = if (tokens.isDark) Color(0xFF6EE7B7) else Color(0xFF047857)
                    val bannerBody = if (tokens.isDark) tokens.textPrimary else Color(0xFF0F172A)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(bannerBg)
                            .border(0.8.dp, bannerBorder, RoundedCornerShape(14.dp))
                            .padding(14.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.Top,
                    ) {
                        Box(
                            modifier = Modifier
                                .size(30.dp)
                                .clip(CircleShape)
                                .background(bannerBadgeBg),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                Icons.Rounded.VerifiedUser,
                                contentDescription = null,
                                tint = if (tokens.isDark) Color(0xFF34D399) else Color(0xFF059669),
                                modifier = Modifier.size(16.dp),
                            )
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(
                                text = "BƯỚC 1 • XÁC NHẬN THỎA THUẬN NGÂN HÀNG SỐ",
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = bannerHeading,
                            )
                            Text(
                                text = "Theo Nghị định 13/2023/NĐ-CP & Thông tư 17/2024/TT-NHNN, quý khách vui lòng đọc và chấp thuận điều khoản trước khi mở tài khoản ví.",
                                fontSize = 12.5.sp,
                                color = bannerBody,
                                lineHeight = 18.sp,
                            )
                        }
                    }
                }

                // Header Notice Card
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(
                            Brush.linearGradient(
                                listOf(
                                    if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.96f),
                                    tokens.buttonSecondaryBg,
                                ),
                            ),
                        )
                        .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), RoundedCornerShape(16.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Box(
                            modifier = Modifier
                                .size(32.dp)
                                .clip(CircleShape)
                                .background(tokens.buttonSecondaryBg)
                                .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), CircleShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                Icons.Rounded.Description,
                                contentDescription = null,
                                tint = tokens.brandPrimary,
                                modifier = Modifier.size(18.dp),
                            )
                        }
                        Text(
                            text = "CƠ SỞ PHÁP LÝ & AN NINH TÀI CHÍNH",
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                    }
                    Text(
                        text = "Hệ thống Ví điện tử và Dịch vụ Ngân hàng số Sen Hồng tuân thủ nghiêm ngặt theo Giấy phép Hoạt động Cung ứng Dịch vụ Trung gian Thanh toán do Ngân hàng Nhà nước Việt Nam cấp, Nghị định 13/2023/NĐ-CP và Quyết định 2345/QĐ-NHNN.",
                        fontSize = 12.5.sp,
                        color = tokens.textSecondary,
                        lineHeight = 18.5.sp,
                    )
                    Row(
                        modifier = Modifier.horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        TermsMetaBadge("Phiên bản $termsVersion")
                        TermsMetaBadge("Hiệu lực $termsEffectiveDate")
                        TermsMetaBadge("QĐ 108/2026/QĐ-SHB")
                    }
                }

                // Category filter pills
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .horizontalScroll(rememberScrollState()),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    categories.forEachIndexed { idx, label ->
                        val selected = selectedCategoryIndex == idx
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(20.dp))
                                .background(
                                    if (selected) tokens.chipSelectedBg
                                    else if (tokens.isDark) tokens.surfaceGlass
                                    else Color.White.copy(alpha = 0.90f),
                                )
                                .border(
                                    width = 0.8.dp,
                                    color = if (selected) tokens.chipSelectedBorder else tokens.surfaceHairlineBorder,
                                    shape = RoundedCornerShape(20.dp),
                                )
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    selectedCategoryIndex = idx
                                }
                                .padding(horizontal = 14.dp, vertical = 9.dp),
                        ) {
                            Text(
                                text = label,
                                fontSize = 12.5.sp,
                                fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                                color = if (selected) tokens.chipSelectedFg else tokens.textPrimary,
                            )
                        }
                    }
                }

                // Terms Content Card
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(22.dp)) {
                    Column(
                        modifier = Modifier.padding(20.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Text(
                            text = "ĐIỀU KHOẢN & ĐIỀU KIỆN SỬ DỤNG VÍ ĐIỆN TỬ SEN HỒNG",
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                            lineHeight = 22.sp,
                        )
                        Text(
                            text = "Phiên bản 2.4 • Cập nhật: 01/01/2026 • Ban hành kèm Quyết định số 108/2026/QĐ-SHB",
                            fontSize = 11.5.sp,
                            color = tokens.textSecondary,
                        )
                        HorizontalDivider(color = tokens.surfaceHairlineBorder)

                        if (selectedCategoryIndex == 0) {
                            TermsChapterSection(
                                title = "Chương I: Định nghĩa & Quy định chung",
                                body = "1.1. \"Ví Sen Hồng\" là tài khoản thanh toán điện tử mở trên hệ sinh thái ứng dụng của Công ty Cổ phần Tài chính Sen Hồng, được kết nối liên thông với các Ngân hàng thương mại tại Việt Nam.\n" +
                                    "1.2. \"Khách hàng\" là cá nhân từ đủ 15 tuổi trở lên có đầy đủ năng lực hành vi dân sự đăng ký sử dụng dịch vụ.\n" +
                                    "1.3. Bằng việc bấm \"Đồng ý\", khách hàng xác nhận đã đọc kỹ và cam kết tuân thủ toàn bộ quy định trong Thỏa thuận này.",
                            )
                        }
                        if (selectedCategoryIndex == 0 || selectedCategoryIndex == 1) {
                            TermsChapterSection(
                                title = "Chương II: Bảo vệ Dữ liệu Cá nhân (Nghị định 13/2023/NĐ-CP)",
                                body = "2.1. Sen Hồng thu thập và xử lý dữ liệu cá nhân cơ bản (Họ tên, số CCCD, chân dung, SĐT, email) và dữ liệu nhạy cảm (sinh trắc học khuôn mặt, lịch sử giao dịch) tuân thủ Nghị định 13/2023/NĐ-CP.\n" +
                                    "2.2. Mục đích xử lý: Định danh điện tử (eKYC), phòng chống rửa tiền (AML/CFT), xác thực sinh trắc học và phát hiện gian lận.\n" +
                                    "2.3. Quyền chủ thể dữ liệu: Khách hàng có quyền xem, chỉnh sửa hoặc rút lại sự đồng ý qua email legal@senhongbank.vn.",
                            )
                        }
                        if (selectedCategoryIndex == 0 || selectedCategoryIndex == 2) {
                            TermsChapterSection(
                                title = "Chương III: Xác thực Sinh Trắc Học & Quyết Định 2345/QĐ-NHNN",
                                body = "3.1. Tuân thủ Quyết định 2345/QĐ-NHNN, mọi giao dịch chuyển tiền trên 10.000.000 VNĐ/lần hoặc tổng lũy kế trong ngày vượt 20.000.000 VNĐ BẮT BUỘC xác thực khuôn mặt (Face Match) khớp với dữ liệu chip CCCD.\n" +
                                    "3.2. Sen Hồng áp dụng mã hóa khóa công khai PKI (Sen Smart OTP) nhằm chống giả mạo SIM và ngăn chặn đánh cắp OTP.",
                            )
                        }
                        if (selectedCategoryIndex == 0 || selectedCategoryIndex == 3) {
                            TermsChapterSection(
                                title = "Chương IV: Hạn Mức Giao Dịch & Biểu Phí Dịch Vụ",
                                body = "4.1. Hạn mức giao dịch theo cấp độ định danh:\n" +
                                    "• Cấp 1 (Chưa eKYC): Tối đa 5.000.000 VNĐ/ngày.\n" +
                                    "• Cấp 2 (Đã KYC CCCD gắn chip): Tối đa 100.000.000 VNĐ/ngày.\n" +
                                    "• Cấp 3 (Định danh nâng cao): Tối đa 500.000.000 VNĐ/ngày.\n" +
                                    "4.2. Miễn 100% phí chuyển tiền nội bộ ví Sen Hồng và thanh toán hóa đơn thiết yếu.",
                            )
                        }
                        if (selectedCategoryIndex == 0 || selectedCategoryIndex == 4) {
                            TermsChapterSection(
                                title = "Chương V: Quy Trình Xử Lý Khiếu Nại, Tra Soát & SLA",
                                body = "5.1. Thời hạn tiếp nhận khiếu nại: Trong vòng 60 ngày kể từ ngày phát sinh giao dịch.\n" +
                                    "5.2. Cam kết SLA: Lỗi nội bộ hoàn tiền tối đa 24h làm việc; NAPAS 24/7 phối hợp xử lý trong 3–5 ngày làm việc.",
                            )
                        }
                        if (selectedCategoryIndex == 0) {
                            TermsChapterSection(
                                title = "Chương VI: Trách Nhiệm Bảo Mật Của Khách Hàng",
                                body = "Khách hàng cam kết giữ bí mật tuyệt đối mật khẩu, mã PIN 6 số và mã OTP; không chia sẻ mã bảo mật hoặc truy cập liên kết lạ giả mạo ngân hàng.",
                            )
                        }
                    }
                }

                // Agreement Checkbox Card (>= 44dp touch target)
                LiquidGlassSurface(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            isAgreed = !isAgreed
                        },
                    shape = RoundedCornerShape(18.dp),
                ) {
                    Row(
                        modifier = Modifier.padding(horizontal = 12.dp, vertical = 12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = isAgreed,
                            onCheckedChange = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                isAgreed = it
                            },
                            colors = CheckboxDefaults.colors(
                                checkedColor = tokens.buttonPrimaryBg,
                                checkmarkColor = tokens.buttonPrimaryFg,
                            ),
                        )
                        Spacer(modifier = Modifier.width(4.dp))
                        Text(
                            text = "Tôi xác nhận đã đọc, hiểu rõ toàn bộ nội dung và đồng ý chịu ràng buộc bởi các Điều khoản & Chính sách bảo mật trên.",
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = tokens.textPrimary,
                            lineHeight = 18.sp,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }

                if (!isRegistrationGate) {
                    SenActionButton(
                        text = "Tôi Đã Đọc Và Hoàn Toàn Đồng Ý",
                        enabled = isAgreed,
                        onClick = {
                            scope.launch {
                                repository?.let { runCatching { it.recordLegalConsent(termsVersion) } }
                                Toast.makeText(
                                    context,
                                    "Xác nhận đồng ý Điều khoản & Điều kiện thành công!",
                                    Toast.LENGTH_SHORT,
                                ).show()
                                onBack()
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp)) {
                        Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp)) {
                            AuthRouterTile(
                                icon = Icons.Rounded.SupportAgent,
                                label = "Trung tâm trợ giúp & Pháp lý CSKH 24/7",
                                onClick = onOpenHelpCenter,
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(20.dp))
                } else {
                    Spacer(modifier = Modifier.height(12.dp))
                }
            }

            if (isRegistrationGate) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(
                            if (tokens.isDark) Color(0xE6140507) else Color.White.copy(alpha = 0.92f),
                        )
                        .border(0.5.dp, tokens.surfaceHairlineBorder)
                        .navigationBarsPadding()
                        .padding(horizontal = 20.dp, vertical = 12.dp),
                ) {
                    SenActionButton(
                        text = if (isAgreed) {
                            "Chấp Nhận Điều Khoản & Mở Tài Khoản"
                        } else {
                            "Vui lòng đánh dấu đồng ý ở trên"
                        },
                        secondary = !isAgreed,
                        onClick = {
                            if (!isAgreed) {
                                Toast.makeText(
                                    context,
                                    "Vui lòng đánh dấu đồng ý điều khoản để tiếp tục.",
                                    Toast.LENGTH_SHORT,
                                ).show()
                            } else {
                                scope.launch {
                                    repository?.let { runCatching { it.recordLegalConsent(termsVersion) } }
                                    onAcceptForRegistration()
                                }
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }
        }
    }

    if (showLegalSheet) {
        ModalBottomSheet(
            onDismissRequest = { showLegalSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1B0A0D) else Color.White,
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 24.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Box(
                        modifier = Modifier
                            .size(42.dp)
                            .clip(CircleShape)
                            .background(tokens.buttonSecondaryBg),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.Phone, contentDescription = null, tint = tokens.brandPrimary)
                    }
                    Text(
                        text = "Phòng Pháp Chế & CSKH",
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.brandPrimaryText,
                    )
                }
                Text(
                    text = "Nếu quý khách có thắc mắc về điều khoản sử dụng, chính sách bảo vệ dữ liệu cá nhân hoặc thủ tục tra soát khiếu nại, vui lòng liên hệ:",
                    fontSize = 13.5.sp,
                    color = tokens.textSecondary,
                    lineHeight = 20.sp,
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Hotline Pháp Lý 24/7", fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = tokens.textPrimary)
                        Text("1900 6868 (1.000đ/phút) • Nhánh 3", fontSize = 12.sp, color = tokens.textSecondary)
                    }
                    SenActionButton(
                        text = "Gọi ngay",
                        onClick = {
                            showLegalSheet = false
                            Toast.makeText(
                                context,
                                "Đang gọi Tổng đài Hỗ trợ Pháp lý Sen Hồng 1900 6868...",
                                Toast.LENGTH_SHORT,
                            ).show()
                        },
                    )
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text("Hộp Thư Tiếp Nhận Khiếu Nại", fontWeight = FontWeight.Bold, fontSize = 13.5.sp, color = tokens.textPrimary)
                    Text("legal@senhongbank.vn", fontSize = 12.5.sp, color = tokens.brandPrimaryText)
                }
                Spacer(modifier = Modifier.height(8.dp))
            }
        }
    }
}

@Composable
private fun TermsMetaBadge(text: String) {
    val tokens = SenTheme.tokens
    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(20.dp))
            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
            .border(0.8.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), RoundedCornerShape(20.dp))
            .padding(horizontal = 10.dp, vertical = 4.dp),
    ) {
        Text(text = text, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = tokens.brandPrimaryText)
    }
}

@Composable
private fun TermsChapterSection(title: String, body: String) {
    val tokens = SenTheme.tokens
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Box(
                modifier = Modifier
                    .width(3.5.dp)
                    .height(16.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(tokens.brandPrimary),
            )
            Text(
                text = title,
                fontSize = 14.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
            )
        }
        body.split('\n').filter { it.isNotBlank() }.forEach { line ->
            Text(
                text = line,
                fontSize = 13.sp,
                color = tokens.textSecondary,
                lineHeight = 20.sp,
            )
        }
    }
}

/**
 * Bố cục dùng chung chuẩn `PinAuthBottomSheet` (nền kem ấm `#FFFFFDF9` / `#140709`, bo góc trên `30.dp`,
 * drag handle `#D0C5B4`, pill ngữ cảnh `#F6EFE6`, `PinDotsIndicator` phát sáng & `CustomPinNumpad` liền khối)
 * cho cả màn Xác thực OTP và Thiết lập Mã PIN khi đăng ký.
 */
@Composable
private fun PinSheetStyleAuthScaffold(
    topBarTitle: String,
    isBusy: Boolean,
    headline: String,
    subheadline: String,
    codeLength: Int,
    errorMessage: String?,
    onDigit: (Char) -> Unit,
    onBackspace: () -> Unit,
    onBack: () -> Unit,
    stepperContent: (@Composable () -> Unit)? = null,
    contextHeaderContent: @Composable () -> Unit,
    belowDotsContent: @Composable () -> Unit,
) {
    val tokens = SenTheme.tokens
    val sheetBg = if (tokens.isDark) Color(0xFF140709) else Color(0xFFFFFDF9)
    val sheetBorder = if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFE8E2D8)
    val primaryText = if (tokens.isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (tokens.isDark) Color.White.copy(alpha = 0.72f) else Color(0xFF475569)

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(title = topBarTitle, onBack = onBack)

        if (stepperContent != null) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 8.dp),
                contentAlignment = Alignment.Center,
            ) {
                stepperContent()
            }
        }

        // Bottom-anchored rounded warm cream sheet matching PinAuthBottomSheet 1-1
        Column(
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth()
                .clip(RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp))
                .background(sheetBg)
                .border(0.75.dp, sheetBorder, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp)),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 12.dp, bottom = 6.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    modifier = Modifier
                        .size(width = 40.dp, height = 4.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(Color(0xFFD0C5B4)),
                )
            }

            Column(
                modifier = Modifier
                    .weight(1f)
                    .fillMaxWidth()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.Center,
            ) {
                contextHeaderContent()

                Spacer(modifier = Modifier.height(14.dp))

                AnimatedContent(
                    targetState = headline to subheadline,
                    transitionSpec = { fadeIn(tween(180)) togetherWith fadeOut(tween(140)) },
                    label = "pin_style_headline",
                ) { (head, sub) ->
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Text(
                            text = head,
                            textAlign = TextAlign.Center,
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Bold,
                            color = primaryText,
                        )
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(
                            text = sub,
                            textAlign = TextAlign.Center,
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 13.sp,
                            color = secondaryText,
                        )
                    }
                }

                if (!errorMessage.isNullOrBlank()) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(top = 12.dp)
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (tokens.isDark) Color(0xFF3A0D12) else Color(0xFFFEF2F2))
                            .border(1.dp, Color(0xFFFCA5A5), RoundedCornerShape(12.dp))
                            .padding(horizontal = 12.dp, vertical = 9.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.ErrorOutline,
                            contentDescription = null,
                            tint = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFDC2626),
                            modifier = Modifier.size(16.dp),
                        )
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = errorMessage,
                            color = if (tokens.isDark) Color(0xFFFCA5A5) else Color(0xFFB91C1C),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                            modifier = Modifier.weight(1f),
                        )
                    }
                }

                Spacer(modifier = Modifier.height(22.dp))

                if (isBusy) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        CircularProgressIndicator(
                            color = tokens.brandPrimary,
                            modifier = Modifier.size(34.dp),
                        )
                    }
                } else {
                    PinDotsIndicator(length = codeLength, maxDigits = 6)
                }

                Spacer(modifier = Modifier.height(10.dp))

                belowDotsContent()
            }

            // Unified bottom thumb-zone keypad seamlessly inside cream sheet
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(start = 12.dp, top = 4.dp, end = 12.dp, bottom = 14.dp),
            ) {
                CustomPinNumpad(
                    pinLength = codeLength,
                    maxLength = 6,
                    showDots = false,
                    showBiometricKey = false,
                    onDigit = onDigit,
                    onBackspace = onBackspace,
                )
            }
        }
    }
}

/**
 * Màn hình Xác thực OTP 3 kênh (Gmail / SMS / Smart OTP) đồng bộ giao diện `PinAuthBottomSheet`:
 * nền kem ấm bo góc, pill ngữ cảnh kênh & số nhận mã, 6 chấm phát sáng và bàn phím số liền khối.
 */
@Composable
fun OtpVerificationScreen(
    phoneNumber: String,
    email: String?,
    isRegistration: Boolean,
    isVerifying: Boolean,
    errorMessage: String?,
    onVerifyOtp: (String) -> Unit,
    onResendOtp: () -> Unit,
    onOpenHelpCenter: () -> Unit,
    onBack: () -> Unit,
    isResending: Boolean = false,
    errorNonce: Int = 0,
    onClearError: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val hasEmail = !email.isNullOrBlank()
    var otp by rememberSaveable { mutableStateOf("") }
    var selectedChannel by rememberSaveable { mutableIntStateOf(if (hasEmail) 0 else 1) }

    val channels: List<Pair<String, ImageVector>> = remember {
        listOf(
            "Gmail" to Icons.Rounded.Email,
            "SMS" to Icons.Rounded.Sms,
            "Smart OTP" to Icons.Rounded.Lock,
        )
    }

    val maskedPhone = if (phoneNumber.length >= 7) {
        "${phoneNumber.take(3)} ••• ${phoneNumber.takeLast(3)}"
    } else {
        phoneNumber.ifBlank { "số điện thoại đã đăng ký" }
    }

    val recipientSummary = when (selectedChannel) {
        0 -> if (hasEmail) "Gửi mã tới $email" else "Kiểm tra hộp thư Gmail đã đăng ký"
        2 -> "Lấy mã Smart OTP trên thiết bị"
        else -> "Gửi SMS tới $maskedPhone"
    }
    val primaryText = if (tokens.isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (tokens.isDark) Color.White.copy(alpha = 0.72f) else Color(0xFF475569)
    val pillBg = if (tokens.isDark) Color(0xFF200A0C) else Color(0xFFF6EFE6)
    val pillBorder = if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFE8E2D8)

    // Tự xóa OTP khi có lỗi mới (kể cả khi server trả thông báo trùng lần trước)
    LaunchedEffect(errorMessage, errorNonce) {
        if (!errorMessage.isNullOrBlank()) {
            otp = ""
        }
    }

    PinSheetStyleAuthScaffold(
        topBarTitle = "Xác thực OTP",
        isBusy = isVerifying,
        headline = if (isVerifying) "Đang xác thực mã OTP..." else "Nhập mã OTP 6 số để xác thực",
        subheadline = if (isVerifying) {
            "Vui lòng không tắt ứng dụng trong lúc xử lý"
        } else {
            "Bảo mật 2 lớp PCI-DSS • Xác minh tài khoản SenBank"
        },
        codeLength = otp.length,
        errorMessage = errorMessage,
        onDigit = { ch ->
            if (!isVerifying && !isResending && otp.length < 6) {
                if (otp.isEmpty()) onClearError()
                val next = otp + ch
                otp = next
                if (next.length == 6) {
                    onVerifyOtp(next)
                }
            }
        },
        onBackspace = {
            if (!isVerifying && !isResending && otp.isNotEmpty()) {
                otp = otp.dropLast(1)
            }
        },
        onBack = onBack,
        stepperContent = if (isRegistration) {
            {
                FittedStepRow {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.Center,
                    ) {
                        AuthStepBadge(1, "Thông tin", isActive = false, isDone = true)
                        AuthStepConnector(isDone = true)
                        AuthStepBadge(2, "Xác thực", isActive = true, isDone = false)
                        AuthStepConnector(isDone = false)
                        AuthStepBadge(3, "eKYC & PIN", isActive = false, isDone = false)
                    }
                }
            }
        } else {
            null
        },
        contextHeaderContent = {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                // Warm pill 3-channel switcher matching cream PIN sheet palette
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(pillBg)
                        .border(1.dp, pillBorder, RoundedCornerShape(14.dp))
                        .padding(4.dp),
                ) {
                    channels.forEachIndexed { idx, (label, icon) ->
                        val selected = selectedChannel == idx
                        val bg by animateColorAsState(
                            targetValue = if (selected) {
                                if (tokens.isDark) tokens.buttonSecondaryBg else Color(0xFFFFFDF9)
                            } else {
                                Color.Transparent
                            },
                            animationSpec = tween(220),
                            label = "otp_channel_$idx",
                        )
                        Row(
                            modifier = Modifier
                                .weight(1f)
                                .then(
                                    if (selected && !tokens.isDark) {
                                        Modifier.shadow(2.dp, RoundedCornerShape(10.dp), ambientColor = Color.Black.copy(alpha = 0.08f))
                                    } else {
                                        Modifier
                                    },
                                )
                                .clip(RoundedCornerShape(10.dp))
                                .background(bg)
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    selectedChannel = idx
                                }
                                .padding(vertical = 8.dp),
                            horizontalArrangement = Arrangement.Center,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                imageVector = icon,
                                contentDescription = null,
                                modifier = Modifier.size(14.dp),
                                tint = if (selected) tokens.brandPrimaryText else secondaryText,
                            )
                            Spacer(modifier = Modifier.width(5.dp))
                            Text(
                                text = label,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (selected) tokens.brandPrimaryText else secondaryText,
                                maxLines = 1,
                            )
                        }
                    }
                }

                // Compact context summary pill matching Transfer PIN summary pill
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(14.dp))
                        .background(pillBg)
                        .border(1.dp, pillBorder, RoundedCornerShape(14.dp))
                        .padding(horizontal = 14.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = channels[selectedChannel].second,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(15.dp),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = recipientSummary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 13.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = primaryText,
                    )
                }
            }
        },
        belowDotsContent = {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center,
            ) {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .clickable(enabled = !isVerifying && !isResending) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            otp = ""
                            onClearError()
                            onResendOtp()
                        }
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Refresh,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(15.dp),
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = if (isResending) "Đang gửi lại..." else "Gửi lại mã OTP",
                        color = tokens.brandPrimaryText,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
                Text("•", color = secondaryText, fontSize = 12.sp)
                TextButton(onClick = onOpenHelpCenter) {
                    Text(
                        text = "Cần hỗ trợ?",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = secondaryText,
                    )
                }
            }
        },
    )
}

/**
 * Màn hình Thiết lập mã PIN 6 số đồng bộ trực tiếp giao diện `PinAuthBottomSheet` của chuyển khoản:
 * nền kem ấm bo góc, pill trạng thái Tạo / Xác nhận, `PinDotsIndicator` phát sáng, bàn phím liền khối
 * và bottom sheet tùy chọn phụ gọn gàng.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SetPinScreen(
    isSubmitting: Boolean,
    showOnboardingSteps: Boolean = true,
    onSubmitPin: (pin: String, onError: (String) -> Unit) -> Unit,
    onSkipToHome: () -> Unit,
    onNavigateAuthRoute: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var pin by rememberSaveable { mutableStateOf("") }
    var firstPin by rememberSaveable { mutableStateOf<String?>(null) }
    var isConfirm by rememberSaveable { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var showMoreOptions by remember { mutableStateOf(false) }

    val primaryText = if (tokens.isDark) Color.White else Color(0xFF0F172A)
    val secondaryText = if (tokens.isDark) Color.White.copy(alpha = 0.72f) else Color(0xFF475569)
    val pillBg = if (tokens.isDark) Color(0xFF200A0C) else Color(0xFFF6EFE6)
    val pillBorder = if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFE8E2D8)

    PinSheetStyleAuthScaffold(
        topBarTitle = "Thiết Lập Mã PIN",
        isBusy = isSubmitting,
        headline = when {
            isSubmitting -> "Đang mã hóa & kích hoạt mã PIN..."
            isConfirm -> "Nhập lại mã PIN 6 số để xác nhận"
            else -> "Nhập mã PIN 6 số mới cho tài khoản"
        },
        subheadline = when {
            isSubmitting -> "Vui lòng không tắt ứng dụng trong lúc xử lý"
            isConfirm -> "Đảm bảo 6 chữ số khớp với bước vừa nhập"
            else -> "Bảo mật 2 lớp PCI-DSS • Ký số mọi giao dịch chuyển tiền"
        },
        codeLength = pin.length,
        errorMessage = errorMsg,
        onDigit = { ch ->
            if (isSubmitting || pin.length >= 6) return@PinSheetStyleAuthScaffold
            errorMsg = null
            val next = pin + ch
            pin = next
            if (next.length == 6) {
                if (!isConfirm) {
                    if (next in WEAK_PIN_CODES) {
                        errorMsg = "Mã PIN quá đơn giản, vui lòng chọn mã khác"
                        pin = ""
                    } else {
                        firstPin = next
                        pin = ""
                        isConfirm = true
                    }
                } else {
                    if (next == firstPin) {
                        onSubmitPin(next) { err ->
                            haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                            errorMsg = "Lỗi thiết lập mã PIN: $err"
                            pin = ""
                            firstPin = null
                            isConfirm = false
                        }
                    } else {
                        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                        errorMsg = "Mã PIN xác nhận không khớp, vui lòng thử lại"
                        Toast.makeText(context, errorMsg, Toast.LENGTH_SHORT).show()
                        pin = ""
                        firstPin = null
                        isConfirm = false
                    }
                }
            }
        },
        onBackspace = {
            if (!isSubmitting && pin.isNotEmpty()) {
                pin = pin.dropLast(1)
            }
        },
        onBack = onBack,
        stepperContent = if (showOnboardingSteps) {
            { AuthFourStepTracker(currentStep = 4) }
        } else {
            null
        },
        contextHeaderContent = {
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(14.dp))
                    .background(pillBg)
                    .border(1.dp, pillBorder, RoundedCornerShape(14.dp))
                    .padding(horizontal = 14.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    imageVector = if (isConfirm) Icons.Rounded.VerifiedUser else Icons.Rounded.Lock,
                    contentDescription = null,
                    tint = tokens.brandPrimaryText,
                    modifier = Modifier.size(15.dp),
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = if (isConfirm) "Bước 2/2 • Xác nhận mã PIN 6 số" else "Bước 1/2 • Tạo mã PIN giao dịch 6 số",
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 13.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = primaryText,
                )
            }
        },
        belowDotsContent = {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center,
            ) {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .clickable(enabled = !isSubmitting) {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            if (isConfirm) {
                                pin = ""
                                firstPin = null
                                isConfirm = false
                                errorMsg = null
                            } else {
                                onSkipToHome()
                            }
                        }
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = if (isConfirm) Icons.Rounded.Refresh else Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(15.dp),
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = if (isConfirm) "Nhập lại từ đầu" else "Bỏ qua, thiết lập sau",
                        color = tokens.brandPrimaryText,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
                Text("•", color = secondaryText, fontSize = 12.sp)
                TextButton(
                    enabled = !isSubmitting,
                    onClick = { showMoreOptions = true },
                ) {
                    Text(
                        text = "Tùy chọn khác",
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = secondaryText,
                    )
                }
            }
        },
    )

    if (showMoreOptions) {
        val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)
        ModalBottomSheet(
            onDismissRequest = { showMoreOptions = false },
            sheetState = sheetState,
            containerColor = if (tokens.isDark) Color(0xFF140709) else Color(0xFFFFFDF9),
            shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(start = 18.dp, end = 18.dp, bottom = 20.dp),
                verticalArrangement = Arrangement.spacedBy(4.dp),
            ) {
                Text(
                    text = "Tùy chọn thiết lập & hỗ trợ",
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = primaryText,
                    modifier = Modifier.padding(bottom = 8.dp),
                )
                AuthRouterTile(Icons.AutoMirrored.Rounded.HelpOutline, "Quên mã PIN cũ? Lấy lại mã PIN") {
                    showMoreOptions = false
                    onNavigateAuthRoute("forgot_pin")
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                AuthRouterTile(Icons.Rounded.LockReset, "Quên mật khẩu đăng nhập? Khôi phục") {
                    showMoreOptions = false
                    onNavigateAuthRoute("forgot_password")
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                if (showOnboardingSteps) {
                    AuthRouterTile(Icons.AutoMirrored.Rounded.ArrowBack, "Quay lại xác thực khuôn mặt eKYC") {
                        showMoreOptions = false
                        onBack()
                    }
                } else {
                    AuthRouterTile(Icons.AutoMirrored.Rounded.ArrowBack, "Quay lại thông tin đăng ký") {
                        showMoreOptions = false
                        onNavigateAuthRoute("register")
                    }
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                AuthRouterTile(Icons.Rounded.AccountCircle, "Về màn hình Đăng nhập") {
                    showMoreOptions = false
                    onNavigateAuthRoute("login")
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                AuthRouterTile(Icons.Rounded.Description, "Điều khoản dịch vụ & Quy định bảo mật") {
                    showMoreOptions = false
                    onNavigateAuthRoute("terms")
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                AuthRouterTile(Icons.Rounded.Home, "Bỏ qua, thiết lập mã PIN sau (Vào trang chủ)") {
                    showMoreOptions = false
                    onSkipToHome()
                }
                HorizontalDivider(color = tokens.surfaceHairlineBorder)
                AuthRouterTile(Icons.Rounded.SupportAgent, "Trung tâm trợ giúp bảo mật & CSKH 24/7") {
                    showMoreOptions = false
                    onNavigateAuthRoute("help_center")
                }
            }
        }
    }
}

/**
 * Màn Quên mật khẩu (khớp `forgot_password_screen.dart`): 3-step bar + gửi OTP rồi chuyển ResetPasswordScreen.
 */
@Composable
fun ForgotPasswordScreen(
    authRepository: AuthRepository,
    defaultPhone: String = "",
    onOtpSent: (phone: String) -> Unit,
    onNavigateAuthRoute: (String) -> Unit = {},
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var phone by rememberSaveable { mutableStateOf(defaultPhone) }
    var isLoading by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var expandedFaqIndex by rememberSaveable { mutableIntStateOf(-1) }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding(),
    ) {
        SenInnerTopBar(title = "Quên Mật Khẩu", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 14.dp),
            verticalArrangement = Arrangement.spacedBy(18.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Box(
                modifier = Modifier
                    .size(76.dp)
                    .clip(CircleShape)
                    .background(tokens.buttonSecondaryBg)
                    .border(1.5.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                Icon(Icons.Rounded.LockReset, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(38.dp))
            }

            Column(horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text(
                    text = "Khôi Phục Mật Khẩu",
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = tokens.textPrimary,
                )
                Text(
                    text = "Xác thực số điện thoại để cấp lại mã đăng nhập an toàn",
                    style = MaterialTheme.typography.bodySmall,
                    color = tokens.textSecondary,
                    textAlign = TextAlign.Center,
                )
            }

            // 3-Step Progression Card (FittedStepRow khớp Flutter FittedBox)
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(18.dp)) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    FittedStepRow {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.Center,
                        ) {
                            AuthStepBadge(1, "Nhập SĐT", isActive = true, isDone = false)
                            AuthStepConnector(isDone = false)
                            AuthStepBadge(2, "Xác thực OTP", isActive = false, isDone = false)
                            AuthStepConnector(isDone = false)
                            AuthStepBadge(3, "Tạo mật khẩu", isActive = false, isDone = false)
                        }
                    }
                }
            }

            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(22.dp)) {
                Column(
                    modifier = Modifier.padding(20.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Text(
                        text = "Số điện thoại đăng ký ví",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = tokens.textPrimary,
                    )
                    OutlinedTextField(
                        value = phone,
                        onValueChange = {
                            phone = it
                            errorMessage = null
                        },
                        leadingIcon = { Icon(Icons.Rounded.Phone, contentDescription = null, tint = tokens.brandPrimary) },
                        placeholder = { Text("Nhập số điện thoại đăng ký") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                        shape = RoundedCornerShape(14.dp),
                        colors = OutlinedTextFieldDefaults.colors(
                            focusedBorderColor = tokens.brandPrimary,
                            unfocusedBorderColor = tokens.surfaceHairlineBorder,
                        ),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Text(
                        text = "Mã xác thực OTP 6 số sẽ được gửi qua tin nhắn SMS Brandname SenHongBank đến số thuê bao trên.",
                        fontSize = 12.sp,
                        color = tokens.textSecondary,
                        lineHeight = 17.sp,
                    )
                    errorMessage?.let {
                        AuthInlineErrorBanner(message = it)
                    }
                    SenActionButton(
                        text = "Tiếp tục & Nhận mã OTP",
                        loading = isLoading,
                        onClick = {
                            val clean = phone.trim()
                            if (clean.isEmpty()) {
                                errorMessage = "Vui lòng nhập số điện thoại đã đăng ký để nhận mã OTP khôi phục."
                                return@SenActionButton
                            }
                            scope.launch {
                                isLoading = true
                                errorMessage = null
                                when (val res = authRepository.forgotPassword(clean)) {
                                    is AppResult.Success -> {
                                        Toast.makeText(
                                            context,
                                            "Mã OTP khôi phục mật khẩu đã được gửi đến số điện thoại của bạn",
                                            Toast.LENGTH_SHORT,
                                        ).show()
                                        onOtpSent(AuthRepository.normalizeVnPhone(clean))
                                    }
                                    is AppResult.Failure -> errorMessage = res.error.message
                                }
                                isLoading = false
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            // Phương thức khôi phục khác (khớp forgot_password_screen.dart L245-363)
            Text(
                text = "Phương thức khôi phục khác",
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                color = tokens.textPrimary,
                modifier = Modifier.fillMaxWidth(),
            )
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(horizontal = 14.dp, vertical = 6.dp)) {
                    AuthRouterTile(Icons.Rounded.Face, "Xác thực khuôn mặt & CCCD gắn chip") {
                        onNavigateAuthRoute("ekyc")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.AccountBalance, "Đến phòng giao dịch gần nhất (350+ chi nhánh)") {
                        Toast.makeText(
                            context,
                            "Vui lòng mang theo CCCD gốc đến chi nhánh Sen Hồng Bank gần nhất.",
                            Toast.LENGTH_SHORT,
                        ).show()
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.SupportAgent, "Tổng đài hỗ trợ 24/7 (Hotline: 1900 6868)") {
                        onNavigateAuthRoute("help_center")
                    }
                }
            }

            // Câu hỏi thường gặp (khớp forgot_password_screen.dart L366-390)
            Text(
                text = "Câu hỏi thường gặp",
                style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                color = tokens.textPrimary,
                modifier = Modifier.fillMaxWidth(),
            )
            val faqs = remember {
                listOf(
                    "Tôi không nhận được mã xác thực OTP?" to "Vui lòng kiểm tra lại sóng điện thoại, trạng thái chặn tin nhắn quảng cáo hoặc thử chọn \"Gửi lại OTP\" sau 60 giây.",
                    "Tài khoản có bị khóa nếu nhập sai OTP nhiều lần?" to "Để bảo đảm an toàn, tài khoản sẽ tạm khóa đăng nhập trong 30 phút nếu nhập sai OTP quá 5 lần liên tiếp.",
                    "Làm thế nào để đổi số điện thoại nhận thông báo?" to "Bạn vui lòng thực hiện định danh lại CCCD gắn chip tại mục eKYC hoặc liên hệ trực tiếp quầy giao dịch.",
                )
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                faqs.forEachIndexed { idx, (q, a) ->
                    val expanded = expandedFaqIndex == idx
                    LiquidGlassSurface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable { expandedFaqIndex = if (expanded) -1 else idx },
                        shape = RoundedCornerShape(14.dp),
                    ) {
                        Column(
                            modifier = Modifier.padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Text(q, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                            if (expanded) {
                                Text(a, fontSize = 12.sp, color = tokens.textSecondary, lineHeight = 17.sp)
                            }
                        }
                    }
                }
            }

            // Auth Navigation Router Hub (khớp forgot_password_screen.dart L393-435)
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                    AuthRouterTile(Icons.AutoMirrored.Rounded.HelpOutline, "Quên mã PIN giao dịch? Cấp lại mã PIN") {
                        onNavigateAuthRoute("forgot_pin")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.PersonAdd, "Chưa có tài khoản ví? Đăng ký ngay") {
                        onNavigateAuthRoute("register")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Lock, "Chưa tạo mã PIN bảo mật? Thiết lập PIN") {
                        onNavigateAuthRoute("set_pin")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Description, "Điều khoản dịch vụ & Chính sách bảo mật") {
                        onNavigateAuthRoute("terms")
                    }
                }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }
}

/**
 * Màn Đặt lại mật khẩu mới (khớp 1-1 `reset_password_screen.dart`):
 * OTP 6 số + bộ đếm 60s gửi lại + mật khẩu mới + độ mạnh + xác nhận + Router Hub.
 */
@Composable
fun ResetPasswordScreen(
    phoneNumber: String,
    authRepository: AuthRepository,
    onResetSuccess: () -> Unit,
    onNavigateAuthRoute: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var otp by rememberSaveable { mutableStateOf("") }
    var newPassword by rememberSaveable { mutableStateOf("") }
    var confirmPassword by rememberSaveable { mutableStateOf("") }
    var showNewPass by rememberSaveable { mutableStateOf(false) }
    var showConfirmPass by rememberSaveable { mutableStateOf(false) }
    var secondsLeft by rememberSaveable { mutableIntStateOf(60) }
    var isLoading by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(secondsLeft) {
        if (secondsLeft > 0) {
            delay(1000L)
            secondsLeft -= 1
        }
    }

    val passStrength = remember(newPassword) {
        if (newPassword.isEmpty()) 0
        else {
            var score = 0
            if (newPassword.length >= 6) score++
            if (newPassword.any { it.isDigit() } && newPassword.any { it.isLetter() }) score++
            if (newPassword.length >= 8 && newPassword.any { !it.isLetterOrDigit() }) score++
            if (score == 0) 1 else score
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .imePadding(),
    ) {
        SenInnerTopBar(title = "Đặt Lại Mật Khẩu", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Text(
                text = "Thiết lập mật khẩu mới",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
            )
            Text(
                text = "Mã OTP đã được gửi đến Gmail và số điện thoại ${phoneNumber.ifBlank { "đăng ký" }}. Vui lòng kiểm tra hòm thư và thiết lập mật khẩu bảo mật mới.",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.textSecondary,
            )

            // OTP Input
            Text("Mã xác thực OTP (6 số)", fontWeight = FontWeight.Bold, fontSize = 14.sp, color = tokens.textPrimary)
            OutlinedTextField(
                value = otp,
                onValueChange = { otp = it.filter { c -> c.isDigit() }.take(6) },
                leadingIcon = { Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = tokens.brandPrimary) },
                placeholder = { Text("• • • • • •") },
                singleLine = true,
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                textStyle = TextStyle(
                    color = tokens.brandPrimaryText,
                    fontSize = 20.sp,
                    letterSpacing = 8.sp,
                    fontWeight = FontWeight.Bold,
                ),
                shape = RoundedCornerShape(16.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = tokens.brandPrimary,
                    unfocusedBorderColor = tokens.surfaceHairlineBorder,
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            // Countdown & Resend Row
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                if (secondsLeft > 0) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                        Icon(Icons.Rounded.Timer, contentDescription = null, tint = tokens.textSecondary, modifier = Modifier.size(15.dp))
                        Text("Gửi lại mã sau ${secondsLeft}s", fontSize = 12.sp, color = tokens.textSecondary)
                    }
                    Text(
                        text = "Gọi Voice OTP",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = tokens.brandPrimaryText,
                        modifier = Modifier.clickable {
                            Toast.makeText(
                                context,
                                "Xác thực giọng nói chưa khả dụng. Vui lòng liên hệ Hotline 1900 6868.",
                                Toast.LENGTH_SHORT,
                            ).show()
                        },
                    )
                } else {
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text(
                            text = "Gửi lại SMS OTP",
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                            modifier = Modifier.clickable {
                                scope.launch {
                                    secondsLeft = 60
                                    when (val res = authRepository.forgotPassword(phoneNumber)) {
                                        is AppResult.Success -> Toast.makeText(
                                            context,
                                            "Mã OTP khôi phục mới đã được gửi",
                                            Toast.LENGTH_SHORT,
                                        ).show()
                                        is AppResult.Failure -> errorMessage = res.error.message
                                    }
                                }
                            },
                        )
                        Text(
                            text = "Nhận cuộc gọi Voice OTP",
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                            modifier = Modifier.clickable {
                                Toast.makeText(
                                    context,
                                    "Xác thực giọng nói chưa khả dụng. Vui lòng liên hệ Hotline 1900 6868.",
                                    Toast.LENGTH_SHORT,
                                ).show()
                            },
                        )
                    }
                }
            }

            // New Password
            Text("Mật khẩu mới", fontWeight = FontWeight.Bold, fontSize = 14.sp, color = tokens.textPrimary)
            OutlinedTextField(
                value = newPassword,
                onValueChange = { newPassword = it },
                leadingIcon = { Icon(Icons.Rounded.Lock, contentDescription = null, tint = tokens.brandPrimary) },
                trailingIcon = {
                    MorphEyeButton(
                        isHidden = !showNewPass,
                        onTap = { showNewPass = !showNewPass },
                        tint = tokens.textSecondary,
                    )
                },
                placeholder = { Text("Tối thiểu 6 ký tự") },
                singleLine = true,
                visualTransformation = if (showNewPass) VisualTransformation.None else PasswordVisualTransformation(),
                shape = RoundedCornerShape(16.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = tokens.brandPrimary,
                    unfocusedBorderColor = tokens.surfaceHairlineBorder,
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            if (newPassword.isNotEmpty()) {
                val (sLabel, sColor) = when (passStrength) {
                    1 -> "Mật khẩu yếu" to Color(0xFFDC2626)
                    2 -> "Mức độ trung bình" to Color(0xFFD97706)
                    else -> "Mật khẩu rất mạnh" to Color(0xFF059669)
                }
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    LinearProgressIndicator(
                        progress = { passStrength / 3f },
                        modifier = Modifier
                            .weight(1f)
                            .height(5.dp)
                            .clip(CircleShape),
                        color = sColor,
                        trackColor = tokens.surfaceHairlineBorder,
                    )
                    Text(sLabel, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = sColor)
                }
            }

            // Confirm Password
            Text("Xác nhận mật khẩu mới", fontWeight = FontWeight.Bold, fontSize = 14.sp, color = tokens.textPrimary)
            OutlinedTextField(
                value = confirmPassword,
                onValueChange = { confirmPassword = it },
                leadingIcon = { Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = tokens.brandPrimary) },
                trailingIcon = {
                    MorphEyeButton(
                        isHidden = !showConfirmPass,
                        onTap = { showConfirmPass = !showConfirmPass },
                        tint = tokens.textSecondary,
                    )
                },
                placeholder = { Text("Nhập lại mật khẩu mới") },
                singleLine = true,
                visualTransformation = if (showConfirmPass) VisualTransformation.None else PasswordVisualTransformation(),
                shape = RoundedCornerShape(16.dp),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedBorderColor = tokens.brandPrimary,
                    unfocusedBorderColor = tokens.surfaceHairlineBorder,
                ),
                modifier = Modifier.fillMaxWidth(),
            )

            // Checklist
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(12.dp)) {
                Column(modifier = Modifier.padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color(0xFF059669), modifier = Modifier.size(16.dp))
                        Text("Độ dài tối thiểu 6 ký tự", fontSize = 12.sp, color = tokens.textSecondary)
                    }
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color(0xFF059669), modifier = Modifier.size(16.dp))
                        Text("Nên bao gồm cả chữ và số để tăng độ an toàn", fontSize = 12.sp, color = tokens.textSecondary)
                    }
                }
            }

            errorMessage?.let {
                Text(it, style = MaterialTheme.typography.bodySmall, color = tokens.financialDebit)
            }

            SenActionButton(
                text = "Hoàn tất đặt lại mật khẩu",
                loading = isLoading,
                onClick = {
                    when {
                        otp.length < 6 -> errorMessage = "Vui lòng nhập đủ 6 chữ số mã OTP"
                        newPassword.length < 6 -> errorMessage = "Mật khẩu mới phải có tối thiểu 6 ký tự"
                        newPassword != confirmPassword -> errorMessage = "Xác nhận mật khẩu không trùng khớp"
                        else -> {
                            scope.launch {
                                isLoading = true
                                errorMessage = null
                                val verifyRes = authRepository.verifyOtp(
                                    phoneNumber = phoneNumber,
                                    code = otp,
                                    purpose = "FORGOT_PASSWORD",
                                    skipAuth = true,
                                )
                                when (verifyRes) {
                                    is AppResult.Failure -> errorMessage = verifyRes.error.message
                                    is AppResult.Success -> {
                                        val otpToken = verifyRes.data.otpToken ?: otp
                                        when (val resetRes = authRepository.resetPassword(phoneNumber, otpToken, newPassword)) {
                                            is AppResult.Success -> {
                                                Toast.makeText(
                                                    context,
                                                    "Đặt lại mật khẩu thành công! Vui lòng đăng nhập lại.",
                                                    Toast.LENGTH_SHORT,
                                                ).show()
                                                onResetSuccess()
                                            }
                                            is AppResult.Failure -> errorMessage = resetRes.error.message
                                        }
                                    }
                                }
                                isLoading = false
                            }
                        }
                    }
                },
                modifier = Modifier.fillMaxWidth(),
            )

            // Auth Router Hub Card
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                    AuthRouterTile(Icons.Rounded.Phone, "Quay lại bước nhập số điện thoại nhận OTP") {
                        onNavigateAuthRoute("forgot_password")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.AccountCircle, "Đã nhớ lại mật khẩu? Đăng nhập ngay") {
                        onNavigateAuthRoute("login")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.AutoMirrored.Rounded.HelpOutline, "Cần cấp lại mã PIN giao dịch? Cấp lại PIN") {
                        onNavigateAuthRoute("forgot_pin")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Lock, "Chưa tạo mã PIN bảo mật? Thiết lập PIN") {
                        onNavigateAuthRoute("set_pin")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.PersonAdd, "Chưa có tài khoản ví Sen Hồng? Đăng ký") {
                        onNavigateAuthRoute("register")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Description, "Xem Điều khoản dịch vụ & Quy định bảo mật") {
                        onNavigateAuthRoute("terms")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.SupportAgent, "Trợ giúp khẩn cấp CSKH 24/7") {
                        onNavigateAuthRoute("help_center")
                    }
                }
            }
            Spacer(modifier = Modifier.height(20.dp))
        }
    }
}

/** Bộ PIN yếu dùng chung cho SetPinScreen và ForgotPinScreen. */
private val WEAK_PIN_CODES = setOf("123456", "000000", "111111", "654321", "888888", "999999")

/**
 * Màn Cấp lại mã PIN (khớp 1-1 `forgot_pin_screen.dart`):
 * Bước 1: Nhập OTP (purpose = RESET_PIN) -> Bước 2: Nhập & Xác nhận PIN mới bằng numpad.
 */
@Composable
fun ForgotPinScreen(
    defaultPhone: String?,
    authRepository: AuthRepository,
    onPinResetSuccess: () -> Unit,
    onNavigateAuthRoute: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var phoneInput by rememberSaveable { mutableStateOf(defaultPhone.orEmpty()) }
    var currentStep by rememberSaveable { mutableIntStateOf(1) }
    var otp by rememberSaveable { mutableStateOf("") }
    var pin by rememberSaveable { mutableStateOf("") }
    var confirmPin by rememberSaveable { mutableStateOf("") }
    var isConfirming by rememberSaveable { mutableStateOf(false) }
    var isLoading by remember { mutableStateOf(false) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var activeOtpPurpose by rememberSaveable { mutableStateOf("RESET_PIN") }
    var activeSkipAuth by rememberSaveable { mutableStateOf(true) }

    suspend fun dispatchPinOtp(showFeedback: Boolean = false) {
        val targetPhone = AuthRepository.normalizeVnPhone(phoneInput)
        val changeOtpRes = authRepository.requestChangePinOtp()
        if (changeOtpRes is AppResult.Success) {
            activeOtpPurpose = "CHANGE_PIN"
            activeSkipAuth = false
            if (showFeedback) {
                Toast.makeText(context, "Đã gửi lại mã OTP cấp lại PIN", Toast.LENGTH_SHORT).show()
            }
            return
        }
        if (targetPhone.isBlank()) {
            // Người dùng chưa đăng nhập: bắt buộc tự nhập SĐT, không dùng số mặc định.
            if (showFeedback) {
                errorMessage = "Vui lòng nhập số điện thoại đã đăng ký để nhận mã OTP."
            }
            return
        }
        when (
            val finalRes = authRepository.sendOtp(
                phoneNumber = targetPhone,
                purpose = "RESET_PIN",
                skipAuth = true,
            )
        ) {
            is AppResult.Success -> {
                activeOtpPurpose = "RESET_PIN"
                activeSkipAuth = true
                if (showFeedback) {
                    Toast.makeText(context, "Đã gửi lại mã OTP cấp lại PIN", Toast.LENGTH_SHORT).show()
                }
            }
            is AppResult.Failure -> errorMessage = finalRes.error.message
        }
    }

    LaunchedEffect(Unit) {
        dispatchPinOtp(showFeedback = false)
    }

    fun verifyOtpStep() {
        if (otp.length < 6) {
            errorMessage = "Vui lòng nhập đủ 6 chữ số mã OTP xác thực"
            return
        }
        val targetPhone = AuthRepository.normalizeVnPhone(phoneInput)
        if (targetPhone.isBlank()) {
            errorMessage = "Vui lòng nhập số điện thoại đã đăng ký để xác thực OTP."
            return
        }
        scope.launch {
            isLoading = true
            errorMessage = null
            when (
                val res = authRepository.verifyOtp(
                    phoneNumber = targetPhone,
                    code = otp,
                    purpose = activeOtpPurpose,
                    skipAuth = activeSkipAuth,
                )
            ) {
                is AppResult.Success -> {
                    if (res.data.verified) {
                        currentStep = 2
                    } else {
                        errorMessage = "Mã OTP không chính xác hoặc đã hết hạn"
                    }
                }
                is AppResult.Failure -> errorMessage = res.error.message
            }
            isLoading = false
        }
    }

    fun submitNewPin(finalConfirm: String) {
        if (pin != finalConfirm) {
            errorMessage = "Mã PIN xác nhận không khớp! Vui lòng nhập lại."
            pin = ""
            confirmPin = ""
            isConfirming = false
            return
        }
        if (pin in WEAK_PIN_CODES) {
            errorMessage = "Mã PIN quá đơn giản. Quý khách vui lòng chọn mã khác để bảo mật tài khoản."
            pin = ""
            confirmPin = ""
            isConfirming = false
            return
        }
        scope.launch {
            isLoading = true
            errorMessage = null
            when (val res = authRepository.setPin(pin)) {
                is AppResult.Success -> {
                    Toast.makeText(context, "Cấp lại mã PIN giao dịch thành công!", Toast.LENGTH_SHORT).show()
                    onPinResetSuccess()
                }
                is AppResult.Failure -> {
                    errorMessage = res.error.message
                    pin = ""
                    confirmPin = ""
                    isConfirming = false
                }
            }
            isLoading = false
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(title = "Cấp Lại Mã PIN", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 12.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (currentStep == 1) {
                Box(
                    modifier = Modifier
                        .size(72.dp)
                        .clip(CircleShape)
                        .background(tokens.buttonSecondaryBg)
                        .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), CircleShape),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.Lock, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(34.dp))
                }
                Text(
                    text = "Xác minh danh tính",
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    modifier = Modifier.fillMaxWidth(),
                )
                Text(
                    text = "Hệ thống đã gửi mã xác thực OTP 6 số đến Gmail và số điện thoại đăng ký tài khoản của bạn để xác thực yêu cầu cấp lại mã PIN.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.textSecondary,
                )
                OutlinedTextField(
                    value = phoneInput,
                    onValueChange = { input ->
                        phoneInput = input.filter { c -> c.isDigit() || c == '+' }.take(15)
                    },
                    leadingIcon = { Icon(Icons.Rounded.Phone, contentDescription = null, tint = tokens.brandPrimary) },
                    label = { Text("Số điện thoại đã đăng ký") },
                    placeholder = { Text("VD: 0987654321") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    shape = RoundedCornerShape(16.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = tokens.brandPrimary,
                        unfocusedBorderColor = tokens.surfaceHairlineBorder,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = otp,
                    onValueChange = {
                        val clean = it.filter { c -> c.isDigit() }.take(6)
                        otp = clean
                        if (clean.length == 6) verifyOtpStep()
                    },
                    leadingIcon = { Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = tokens.brandPrimary) },
                    placeholder = { Text("• • • • • •") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    textStyle = TextStyle(
                        color = tokens.brandPrimaryText,
                        fontSize = 22.sp,
                        letterSpacing = 8.sp,
                        fontWeight = FontWeight.Bold,
                    ),
                    shape = RoundedCornerShape(16.dp),
                    colors = OutlinedTextFieldDefaults.colors(
                        focusedBorderColor = tokens.brandPrimary,
                        unfocusedBorderColor = tokens.surfaceHairlineBorder,
                    ),
                    modifier = Modifier.fillMaxWidth(),
                )
                errorMessage?.let {
                    Text(it, style = MaterialTheme.typography.bodySmall, color = tokens.financialDebit)
                }
                SenActionButton(
                    text = if (isLoading) "Đang xác thực..." else "Xác thực mã OTP",
                    loading = isLoading,
                    onClick = { verifyOtpStep() },
                    modifier = Modifier.fillMaxWidth(),
                )
                TextButton(
                    onClick = {
                        scope.launch {
                            errorMessage = null
                            dispatchPinOtp(showFeedback = true)
                        }
                    },
                ) {
                    Text(
                        if (otp.isBlank()) "Gửi mã OTP" else "Gửi lại mã OTP",
                        color = tokens.brandPrimary,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
            } else {
                Text(
                    text = if (isConfirming) "Xác nhận lại mã PIN mới" else "Thiết lập mã PIN mới",
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 24.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                )
                Text(
                    text = if (isConfirming) {
                        "Nhập lại 6 chữ số để hoàn tất xác thực"
                    } else {
                        "Mã PIN gồm 6 số dùng để ký chuyển tiền & thanh toán"
                    },
                    style = MaterialTheme.typography.bodyMedium,
                    color = tokens.textSecondary,
                    textAlign = TextAlign.Center,
                )
                PinDotsIndicator(
                    length = if (isConfirming) confirmPin.length else pin.length,
                    maxDigits = 6,
                )
                errorMessage?.let {
                    Text(it, style = MaterialTheme.typography.bodySmall, color = tokens.financialDebit, textAlign = TextAlign.Center)
                }
                CustomPinNumpad(
                    pinLength = if (isConfirming) confirmPin.length else pin.length,
                    maxLength = 6,
                    showDots = false,
                    onDigit = { ch ->
                        if (isLoading) return@CustomPinNumpad
                        errorMessage = null
                        if (!isConfirming) {
                            if (pin.length < 6) {
                                pin += ch
                                if (pin.length == 6) isConfirming = true
                            }
                        } else {
                            if (confirmPin.length < 6) {
                                val next = confirmPin + ch
                                confirmPin = next
                                if (next.length == 6) submitNewPin(next)
                            }
                        }
                    },
                    onBackspace = {
                        if (isLoading) return@CustomPinNumpad
                        if (isConfirming) {
                            if (confirmPin.isNotEmpty()) confirmPin = confirmPin.dropLast(1)
                            else isConfirming = false
                        } else if (pin.isNotEmpty()) {
                            pin = pin.dropLast(1)
                        }
                    },
                )
            }

            // Auth Navigation Hub Card
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(horizontal = 16.dp, vertical = 8.dp)) {
                    AuthRouterTile(Icons.Rounded.LockReset, "Quên mật khẩu đăng nhập? Khôi phục mật khẩu") {
                        onNavigateAuthRoute("forgot_password")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Lock, "Quay lại trang Thiết lập mã PIN") {
                        onNavigateAuthRoute("set_pin")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.AccountCircle, "Quay lại màn hình Đăng nhập") {
                        onNavigateAuthRoute("login")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.PersonAdd, "Chưa có tài khoản? Đăng ký ví mới") {
                        onNavigateAuthRoute("register")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Face, "Xác thực khuôn mặt eKYC để cấp lại PIN") {
                        onNavigateAuthRoute("ekyc")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.Description, "Xem Điều khoản dịch vụ & Quy định bảo mật") {
                        onNavigateAuthRoute("terms")
                    }
                    HorizontalDivider(color = tokens.surfaceHairlineBorder)
                    AuthRouterTile(Icons.Rounded.SupportAgent, "Hỗ trợ khách hàng 24/7 (Hotline 1900 6868)") {
                        onNavigateAuthRoute("help_center")
                    }
                }
            }
            Spacer(modifier = Modifier.height(20.dp))
        }
    }
}

@Composable
internal fun FittedStepRow(
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    Layout(
        content = content,
        modifier = modifier,
    ) { measurables, constraints ->
        val maxWidth = constraints.maxWidth
        val placeables = measurables.map {
            it.measure(constraints.copy(minWidth = 0, maxWidth = Constraints.Infinity))
        }
        val contentWidth = placeables.sumOf { it.width }.coerceAtLeast(1)
        val contentHeight = placeables.maxOfOrNull { it.height } ?: 0
        val scale = if (maxWidth != Constraints.Infinity && contentWidth > maxWidth) {
            maxWidth.toFloat() / contentWidth.toFloat()
        } else {
            1f
        }
        val layoutWidth = if (maxWidth != Constraints.Infinity) {
            (contentWidth * scale).toInt().coerceAtMost(maxWidth)
        } else {
            contentWidth
        }
        val layoutHeight = (contentHeight * scale).toInt().coerceAtLeast(1)
        layout(layoutWidth, layoutHeight) {
            var x = 0
            placeables.forEach { placeable ->
                val scaledW = (placeable.width * scale).toInt()
                val y = ((layoutHeight - placeable.height * scale) / 2f).toInt()
                if (scale < 0.999f) {
                    placeable.placeWithLayer(x, y) {
                        transformOrigin = TransformOrigin(0f, 0f)
                        scaleX = scale
                        scaleY = scale
                    }
                } else {
                    placeable.placeRelative(x, (layoutHeight - placeable.height) / 2)
                }
                x += scaledW
            }
        }
    }
}

@Composable
internal fun AuthFourStepTracker(
    currentStep: Int,
    modifier: Modifier = Modifier,
) {
    val steps = listOf(
        1 to "Thông tin",
        2 to "Quét CCCD",
        3 to "Khuôn mặt",
        4 to "Tạo mã PIN",
    )
    Box(
        modifier = modifier.fillMaxWidth(),
        contentAlignment = Alignment.Center,
    ) {
        FittedStepRow {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center,
            ) {
                steps.forEachIndexed { idx, (stepNum, label) ->
                    AuthStepBadge(
                        step = stepNum,
                        label = label,
                        isActive = stepNum == currentStep,
                        isDone = stepNum < currentStep,
                    )
                    if (idx < steps.lastIndex) {
                        AuthStepConnector(isDone = stepNum < currentStep)
                    }
                }
            }
        }
    }
}

@Composable
internal fun AuthInlineErrorBanner(
    message: String,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(tokens.financialDebit.copy(alpha = if (tokens.isDark) 0.18f else 0.08f))
            .border(
                width = 0.8.dp,
                color = tokens.financialDebit.copy(alpha = 0.42f),
                shape = RoundedCornerShape(12.dp),
            )
            .padding(horizontal = 12.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Icon(
            imageVector = Icons.Rounded.ErrorOutline,
            contentDescription = null,
            tint = tokens.financialDebit,
            modifier = Modifier.size(18.dp),
        )
        Text(
            text = message,
            fontSize = 12.5.sp,
            fontWeight = FontWeight.Medium,
            color = tokens.financialDebit,
            lineHeight = 17.5.sp,
            modifier = Modifier.weight(1f),
        )
    }
}

@Composable
internal fun AuthStepBadge(
    step: Int,
    label: String,
    isActive: Boolean,
    isDone: Boolean,
) {
    val tokens = SenTheme.tokens
    val circleColor = when {
        isDone -> Color(0xFF059669)
        isActive -> tokens.brandPrimary
        else -> Color(0xFF94A3B8)
    }
    val textColor = when {
        isDone -> Color(0xFF059669)
        isActive -> tokens.brandPrimaryText
        else -> tokens.textSecondary
    }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .size(20.dp)
                .clip(CircleShape)
                .background(circleColor),
            contentAlignment = Alignment.Center,
        ) {
            if (isDone) {
                Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(12.dp))
            } else {
                Text(
                    text = "$step",
                    fontSize = 10.sp,
                    fontWeight = FontWeight.Bold,
                    color = Color.White,
                )
            }
        }
        Spacer(modifier = Modifier.width(4.dp))
        Text(
            text = label,
            fontSize = 10.5.sp,
            fontWeight = if (isActive) FontWeight.Bold else FontWeight.Medium,
            color = textColor,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
internal fun AuthStepConnector(isDone: Boolean) {
    val tokens = SenTheme.tokens
    Box(
        modifier = Modifier
            .padding(horizontal = 5.dp)
            .width(18.dp)
            .height(2.dp)
            .background(if (isDone) Color(0xFF10B981) else tokens.surfaceHairlineBorder),
    )
}

@Composable
internal fun AuthRouterTile(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clickable {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onClick()
            }
            .padding(vertical = 11.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(icon, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
        Spacer(modifier = Modifier.width(12.dp))
        Text(
            text = label,
            fontSize = 12.sp,
            fontWeight = FontWeight.SemiBold,
            color = tokens.textPrimary,
            modifier = Modifier.weight(1f),
        )
        Icon(
            Icons.AutoMirrored.Rounded.KeyboardArrowRight,
            contentDescription = null,
            tint = tokens.textSecondary.copy(alpha = 0.7f),
            modifier = Modifier.size(16.dp),
        )
    }
}
