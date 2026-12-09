package com.senhong.bank.nativeapp.feature.transfer

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.widget.Toast
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.EaseOutBack
import androidx.compose.animation.core.tween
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.CalendarToday
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.EventRepeat
import androidx.compose.material.icons.rounded.History
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Repeat
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.designsystem.components.RealQrCodeImage
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.history.shareCachedFile
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.math.BigDecimal
import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.time.temporal.TemporalAdjusters
import kotlin.math.cos
import kotlin.math.sin

private val DARK_BG_TOP = Color(0xFF0B3A32)
private val DARK_BG_MID = Color(0xFF071D20)
private val DARK_BG_BOTTOM = Color(0xFF060A12)
private val LIME_ACCENT = Color(0xFFB7F34D)
private val LIME_LIGHT = Color(0xFFD9F97A)
private val LIME_TEXT_DARK = Color(0xFF072117)

private val RECURRING_CYCLES = listOf(
    "Hàng ngày (09:00)",
    "Hàng tuần (Thứ 2 hàng tuần)",
    "Ngày 01 hàng tháng (Đầu tháng)",
    "Ngày 05 hàng tháng (Ngày nhận lương)",
    "Ngày 15 hàng tháng (Giữa tháng)",
    "Ngày 25 hàng tháng",
    "Ngày cuối cùng của tháng",
)

private fun formatVietnameseDateTime(zdt: ZonedDateTime): String {
    val wd = when (zdt.dayOfWeek) {
        DayOfWeek.MONDAY -> "Thứ Hai"
        DayOfWeek.TUESDAY -> "Thứ Ba"
        DayOfWeek.WEDNESDAY -> "Thứ Tư"
        DayOfWeek.THURSDAY -> "Thứ Năm"
        DayOfWeek.FRIDAY -> "Thứ Sáu"
        DayOfWeek.SATURDAY -> "Thứ Bảy"
        DayOfWeek.SUNDAY -> "Chủ Nhật"
    }
    return "%02d:%02d %s %02d/%02d/%04d".format(
        zdt.hour,
        zdt.minute,
        wd,
        zdt.dayOfMonth,
        zdt.monthValue,
        zdt.year,
    )
}

private fun computeNextRunIso(cycleLabel: String): Pair<String, String> {
    val now = ZonedDateTime.now(ZoneId.systemDefault())
    return when {
        cycleLabel.contains("Hàng ngày") -> "DAILY" to now.plusDays(1).toInstant().toString()
        cycleLabel.contains("Hàng tuần") -> {
            val nextMonday = now.with(TemporalAdjusters.next(DayOfWeek.MONDAY))
            "WEEKLY" to nextMonday.toInstant().toString()
        }
        cycleLabel.contains("cuối cùng") -> {
            val lastDay = LocalDate.now().with(TemporalAdjusters.lastDayOfMonth())
            val targetDate = if (lastDay.isAfter(LocalDate.now())) {
                lastDay
            } else {
                LocalDate.now().plusMonths(1).with(TemporalAdjusters.lastDayOfMonth())
            }
            "MONTHLY" to targetDate.atTime(9, 0).atZone(ZoneId.systemDefault()).toInstant().toString()
        }
        else -> {
            val day = Regex("""Ngày (\d{1,2})""").find(cycleLabel)?.groupValues?.getOrNull(1)?.toIntOrNull() ?: 5
            val today = LocalDate.now()
            val candidate = today.withDayOfMonth(day.coerceAtMost(today.lengthOfMonth()))
            val nextDate = if (candidate.isAfter(today)) candidate else today.plusMonths(1).withDayOfMonth(day.coerceAtMost(today.plusMonths(1).lengthOfMonth()))
            "MONTHLY" to nextDate.atTime(9, 0).atZone(ZoneId.systemDefault()).toInstant().toString()
        }
    }
}

/**
 * Màn hình Biên lai Giao dịch Thành công khớp 1-1 `transfer_result_screen.dart`:
 * - Nền chuyển sắc Emerald-Obsidian `#0B3A32 -> #071D20 -> #060A12` + họa tiết Mandala 16 cánh.
 * - Header `Sen Hồng Digibank` + nút Home tròn 44dp.
 * - Badge tick phát sáng `#B7F34D` hiệu ứng EaseOutBack + số tiền lớn + timestamp Thứ/ngày.
 * - Thẻ biên lai 7 dòng chính + thẻ công cụ phụ (Nguồn tiền, Mã Napas, Số dư sau GD ẩn/hiện,
 *   mã QR tra cứu biên lai điện tử `RealQrCodeImage`, 4 nút `Định kỳ` / `Tải PDF` / `Chia sẻ` / `Lịch sử`).
 * - Thanh đáy cố định: công tắc `Lưu mẫu chuyển tiền` + nút pill gradient `Thực hiện giao dịch mới`.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun TransferResultScreen(
    recipientName: String,
    recipientAccount: String,
    amount: BigDecimal,
    fee: BigDecimal,
    note: String,
    transactionId: String,
    status: String,
    sourceAccountNumber: String,
    postTransferBalance: BigDecimal?,
    initialSavedTemplate: Boolean,
    walletRepository: WalletRepository? = null,
    walletId: String = "",
    onSaveTemplate: suspend () -> Result<Unit>,
    onScheduleRecurring: suspend (frequency: String, nextIso: String, cycleLabel: String) -> Result<Unit>,
    onOpenHistory: () -> Unit,
    onNewTransfer: () -> Unit,
    onGoHome: () -> Unit,
) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val tokens = SenTheme.tokens

    val isSuccess = !status.equals("FAILED", ignoreCase = true)
    val now = remember(transactionId) { ZonedDateTime.now(ZoneId.systemDefault()) }
    val timestampText = remember(transactionId) { formatVietnameseDateTime(now) }
    val napasTraceNo = remember(transactionId) {
        "882%02d%03d".format(now.second, (now.nano / 1_000_000) % 1000)
    }
    val txDisplayId = transactionId.ifBlank {
        "SHB%04d%02d%02d%03d882".format(now.year, now.monthValue, now.dayOfMonth, (now.nano / 1_000_000) % 1000)
    }
    val accountDisplay = recipientAccount.trim().ifEmpty { "Ví Sen Hồng" }

    var isBalanceVisible by remember { mutableStateOf(true) }
    var isTemplateSaved by remember { mutableStateOf(initialSavedTemplate) }
    var isRecurringScheduled by remember { mutableStateOf(false) }
    var isPdfLoading by remember { mutableStateOf(false) }
    var showScheduleSheet by remember { mutableStateOf(false) }
    var showCycleDialog by remember { mutableStateOf(false) }
    var selectedCycle by remember { mutableStateOf("Ngày 05 hàng tháng (Ngày nhận lương)") }

    val badgeScale = remember { Animatable(0.68f) }
    LaunchedEffect(Unit) {
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        badgeScale.animateTo(1f, animationSpec = tween(durationMillis = 500, easing = EaseOutBack))
    }

    fun copyWithToast(value: String, label: String) {
        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        val cm = context.getSystemService(ClipboardManager::class.java)
        cm?.setPrimaryClip(ClipData.newPlainText(label, value))
        Toast.makeText(context, "Đã sao chép $label: $value", Toast.LENGTH_SHORT).show()
    }

    val backdropBgBrush = remember {
        Brush.verticalGradient(
            colorStops = arrayOf(
                0.0f to DARK_BG_TOP,
                0.42f to DARK_BG_MID,
                1.0f to DARK_BG_BOTTOM,
            ),
        )
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(backdropBgBrush),
    ) {
        // Radial Mandala Backdrop (cached in drawWithCache)
        Spacer(
            modifier = Modifier
                .fillMaxSize()
                .drawWithCache {
                    val center = Offset(size.width * 0.5f, size.height * 0.22f)
                    val accent = if (isSuccess) LIME_ACCENT else Color(0xFFF87171)
                    val ringColor = accent.copy(alpha = 0.08f)
                    val ringStroke = Stroke(width = 0.9.dp.toPx())
                    val ringRadii = floatArrayOf(
                        74.dp.toPx(),
                        118.dp.toPx(),
                        168.dp.toPx(),
                        224.dp.toPx(),
                    )
                    val innerR = 52.dp.toPx()
                    val outerR = 224.dp.toPx()
                    val rayColor = Color.White.copy(alpha = 0.045f)
                    val rayStroke = 0.7.dp.toPx()
                    val rayStarts = Array(16) { i ->
                        val angle = (2.0 * Math.PI / 16.0) * i
                        Offset((center.x + cos(angle) * innerR).toFloat(), (center.y + sin(angle) * innerR).toFloat())
                    }
                    val rayEnds = Array(16) { i ->
                        val angle = (2.0 * Math.PI / 16.0) * i
                        Offset((center.x + cos(angle) * outerR).toFloat(), (center.y + sin(angle) * outerR).toFloat())
                    }
                    onDrawBehind {
                        ringRadii.forEach { radiusPx ->
                            drawCircle(
                                color = ringColor,
                                radius = radiusPx,
                                center = center,
                                style = ringStroke,
                            )
                        }
                        for (i in 0 until 16) {
                            drawLine(
                                color = rayColor,
                                start = rayStarts[i],
                                end = rayEnds[i],
                                strokeWidth = rayStroke,
                            )
                        }
                    }
                },
        )

        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding(),
        ) {
            // Top Branding + Circular Home Button
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 18.dp, top = 6.dp, end = 16.dp, bottom = 4.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.weight(1f),
                ) {
                    Text(
                        text = "Sen Hồng ",
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White,
                        fontSize = 19.sp,
                        fontWeight = FontWeight.ExtraBold,
                        letterSpacing = (-0.3).sp,
                    )
                    Text(
                        text = "Digibank",
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.88f),
                        fontSize = 18.sp,
                        fontWeight = FontWeight.Medium,
                        letterSpacing = (-0.2).sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                Spacer(modifier = Modifier.width(8.dp))
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .background(Color(0x281B5E4B))
                        .border(0.9.dp, LIME_ACCENT.copy(alpha = 0.35f), CircleShape)
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onGoHome()
                        },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Home,
                        contentDescription = "Về trang chủ",
                        tint = LIME_ACCENT,
                        modifier = Modifier.size(20.dp),
                    )
                }
            }

            // Scrollable Body
            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 14.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                // Glowing Checkmark Badge
                Box(
                    modifier = Modifier
                        .size(54.dp)
                        .graphicsLayer {
                            val s = badgeScale.value
                            scaleX = s
                            scaleY = s
                            alpha = s.coerceIn(0f, 1f)
                        }
                        .shadow(
                            elevation = 14.dp,
                            shape = CircleShape,
                            ambientColor = (if (isSuccess) LIME_ACCENT else Color(0xFFEF4444)).copy(alpha = 0.45f),
                            spotColor = (if (isSuccess) LIME_ACCENT else Color(0xFFEF4444)).copy(alpha = 0.45f),
                        )
                        .clip(CircleShape)
                        .background(
                            Brush.linearGradient(
                                if (isSuccess) listOf(LIME_LIGHT, LIME_ACCENT)
                                else listOf(Color(0xFFFCA5A5), Color(0xFFEF4444)),
                            ),
                        ),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = if (isSuccess) Icons.Rounded.Check else Icons.Rounded.Close,
                        contentDescription = if (isSuccess) "Thành công" else "Thất bại",
                        tint = if (isSuccess) LIME_TEXT_DARK else Color.White,
                        modifier = Modifier.size(27.dp),
                    )
                }

                Spacer(modifier = Modifier.height(12.dp))

                Text(
                    text = if (isSuccess) "Giao dịch thành công!" else "Giao dịch thất bại!",
                    fontFamily = BeVietnamProFontFamily,
                    color = Color.White,
                    fontSize = 17.5.sp,
                    fontWeight = FontWeight.Bold,
                )
                Spacer(modifier = Modifier.height(6.dp))

                Row(
                    verticalAlignment = Alignment.Top,
                    horizontalArrangement = Arrangement.Center,
                ) {
                    Text(
                        text = MoneyFormatter.formatVnd(amount, includeSymbol = false),
                        style = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            color = if (isSuccess) LIME_ACCENT else Color(0xFFFCA5A5),
                            fontSize = 34.sp,
                            fontWeight = FontWeight.ExtraBold,
                            letterSpacing = (-0.6).sp,
                        ).withTabularFigures(),
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = "VND",
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.72f),
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.padding(top = 4.dp),
                    )
                }

                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = timestampText,
                    style = TextStyle(
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.70f),
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Medium,
                    ).withTabularFigures(),
                )

                Spacer(modifier = Modifier.height(16.dp))

                // Primary 7-row Dark Frosted Receipt Card
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(20.dp))
                        .background(
                            Brush.linearGradient(
                                listOf(Color(0xD90E1A22), Color(0xDE101824), Color(0xE0261433)),
                            ),
                        )
                        .border(0.8.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(20.dp))
                        .padding(16.dp),
                ) {
                    DarkReceiptRow("Tài khoản nhận", accountDisplay, isBold = true)
                    DarkReceiptDivider()
                    DarkReceiptRow("Tên người nhận", recipientName.uppercase(), isBold = true)
                    DarkReceiptDivider()
                    ReceivingBankRow()
                    DarkReceiptDivider()
                    DarkReceiptRow("Nội dung", note.ifBlank { "Chuyển tiền" }, isBold = true)
                    DarkReceiptDivider()
                    DarkReceiptRow(
                        label = "Phí chuyển tiền",
                        value = if (fee > BigDecimal.ZERO) MoneyFormatter.formatVnd(fee) else "Miễn phí",
                        isBold = true,
                    )
                    DarkReceiptDivider()
                    DarkReceiptRow("Hình thức chuyển", "Chuyển tiền nhanh 24/7", isBold = true)
                    DarkReceiptDivider()
                    DarkCopyableRow(
                        label = "Mã giao dịch",
                        value = txDisplayId,
                        onCopy = { copyWithToast(txDisplayId, "Mã giao dịch") },
                    )
                }

                Spacer(modifier = Modifier.height(14.dp))

                // Secondary Card: Source, Napas, Post-Transfer Balance, QR Receipt, 4 Quick Tools
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(Color(0xCC0D161F))
                        .border(0.8.dp, Color.White.copy(alpha = 0.10f), RoundedCornerShape(18.dp))
                        .padding(14.dp),
                ) {
                    DarkReceiptRow(
                        label = "Nguồn tiền",
                        value = "${sourceAccountNumber.ifBlank { "Tài khoản chính" }} • Ví Sen Hồng",
                    )
                    DarkReceiptDivider()
                    DarkCopyableRow(
                        label = "Mã Napas",
                        value = napasTraceNo,
                        onCopy = { copyWithToast(napasTraceNo, "Mã Napas Trace") },
                    )
                    DarkReceiptDivider()

                    // Số dư sau giao dịch
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = "Số dư sau GD",
                                color = Color.White.copy(alpha = 0.68f),
                                fontSize = 13.sp,
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Icon(
                                imageVector = if (isBalanceVisible) Icons.Rounded.Visibility else Icons.Rounded.VisibilityOff,
                                contentDescription = "Ẩn/Hiện số dư sau GD",
                                tint = Color.White.copy(alpha = 0.78f),
                                modifier = Modifier
                                    .size(16.dp)
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        isBalanceVisible = !isBalanceVisible
                                    },
                            )
                        }
                        Spacer(modifier = Modifier.width(8.dp))
                        val computedBal = postTransferBalance?.let { MoneyFormatter.formatVnd(it) } ?: "Đang cập nhật..."
                        Text(
                            text = if (isBalanceVisible) computedBal else "******** đ",
                            textAlign = TextAlign.End,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            style = TextStyle(
                                fontFamily = BeVietnamProFontFamily,
                                color = Color.White,
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.Bold,
                            ).withTabularFigures(),
                        )
                    }

                    Spacer(modifier = Modifier.height(12.dp))

                    // QR Receipt box
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color.White.copy(alpha = 0.06f))
                            .border(0.8.dp, Color.White.copy(alpha = 0.10f), RoundedCornerShape(12.dp))
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        RealQrCodeImage(
                            payload = "https://verify.senbank.vn/receipt/$txDisplayId?amount=${amount.toLong()}",
                            modifier = Modifier.size(54.dp),
                        )
                        Spacer(modifier = Modifier.width(10.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Tra cứu biên lai điện tử",
                                color = Color.White,
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                            )
                            Spacer(modifier = Modifier.height(2.dp))
                            Text(
                                text = "Quét QR xem chứng từ gốc (NĐ 52/2024/NĐ-CP)",
                                color = Color.White.copy(alpha = 0.68f),
                                fontSize = 11.sp,
                                maxLines = 2,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                    }

                    Spacer(modifier = Modifier.height(12.dp))

                    // 4 Compact Quick Actions
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        CompactQuickAction(
                            icon = Icons.Rounded.EventRepeat,
                            label = if (isRecurringScheduled) "Đã đặt" else "Định kỳ",
                            modifier = Modifier.weight(1f),
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                showScheduleSheet = true
                            },
                        )
                        CompactQuickAction(
                            icon = Icons.Rounded.Download,
                            label = if (isPdfLoading) "Đang tải..." else "Tải PDF",
                            modifier = Modifier.weight(1f),
                            onClick = {
                                if (isPdfLoading) return@CompactQuickAction
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                val repo = walletRepository
                                if (repo != null && transactionId.isNotBlank()) {
                                    scope.launch {
                                        isPdfLoading = true
                                        when (val res = repo.downloadReceiptPdf(transactionId, walletId.takeIf { it.isNotBlank() }, signPkiFirst = true)) {
                                            is AppResult.Success -> {
                                                val pdfFile = File(context.cacheDir, "senbank_bien_lai_${txDisplayId.take(12)}.pdf")
                                                withContext(Dispatchers.IO) { pdfFile.writeBytes(res.data.pdfBytes) }
                                                shareCachedFile(
                                                    context = context,
                                                    file = pdfFile,
                                                    mimeType = "application/pdf",
                                                    chooserTitle = "Mở biên lai PDF ký số",
                                                    openViewFirst = true,
                                                )
                                            }
                                            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                        }
                                        isPdfLoading = false
                                    }
                                } else {
                                    Toast.makeText(
                                        context,
                                        "Biên lai chưa đồng bộ mã giao dịch để tải PDF từ máy chủ",
                                        Toast.LENGTH_SHORT,
                                    ).show()
                                }
                            },
                        )
                        CompactQuickAction(
                            icon = Icons.Rounded.Share,
                            label = "Chia sẻ",
                            modifier = Modifier.weight(1f),
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                val repo = walletRepository
                                if (repo != null && transactionId.isNotBlank()) {
                                    scope.launch {
                                        isPdfLoading = true
                                        val res = repo.downloadReceiptPdf(transactionId, walletId.takeIf { it.isNotBlank() }, signPkiFirst = true)
                                        isPdfLoading = false
                                        if (res is AppResult.Success) {
                                            val pdfFile = File(context.cacheDir, "senbank_bien_lai_${txDisplayId.take(12)}.pdf")
                                            withContext(Dispatchers.IO) { pdfFile.writeBytes(res.data.pdfBytes) }
                                            shareCachedFile(
                                                context = context,
                                                file = pdfFile,
                                                mimeType = "application/pdf",
                                                chooserTitle = "Chia sẻ biên lai điện tử",
                                                openViewFirst = false,
                                            )
                                            return@launch
                                        }
                                        val summary = "Biên lai SenBank: Chuyển ${MoneyFormatter.formatVnd(amount)} tới $recipientName ($accountDisplay) • Mã GD: $txDisplayId"
                                        runCatching {
                                            context.startActivity(
                                                Intent.createChooser(
                                                    Intent(Intent.ACTION_SEND).apply {
                                                        type = "text/plain"
                                                        putExtra(Intent.EXTRA_TEXT, summary)
                                                    },
                                                    "Chia sẻ biên lai",
                                                ),
                                            )
                                        }.onFailure { copyWithToast(summary, "Biên lai") }
                                    }
                                } else {
                                    val summary = "Biên lai SenBank: Chuyển ${MoneyFormatter.formatVnd(amount)} tới $recipientName ($accountDisplay) • Mã GD: $txDisplayId"
                                    runCatching {
                                        context.startActivity(
                                            Intent.createChooser(
                                                Intent(Intent.ACTION_SEND).apply {
                                                    type = "text/plain"
                                                    putExtra(Intent.EXTRA_TEXT, summary)
                                                },
                                                "Chia sẻ biên lai",
                                            ),
                                        )
                                    }.onFailure { copyWithToast(summary, "Biên lai") }
                                }
                            },
                        )
                        CompactQuickAction(
                            icon = Icons.Rounded.History,
                            label = "Lịch sử",
                            modifier = Modifier.weight(1f),
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onOpenHistory()
                            },
                        )
                    }
                }
            }

            // Bottom Sticky Toggle ("Lưu mẫu chuyển tiền") + Full-width Lime CTA
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .background(DARK_BG_BOTTOM)
                    .navigationBarsPadding()
                    .padding(start = 18.dp, top = 8.dp, end = 18.dp, bottom = 14.dp),
            ) {
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = "Lưu mẫu chuyển tiền",
                        color = Color.White,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        modifier = Modifier.weight(1f),
                    )
                    Switch(
                        checked = isTemplateSaved,
                        onCheckedChange = { next ->
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            if (!next) {
                                isTemplateSaved = false
                            } else {
                                scope.launch {
                                    onSaveTemplate()
                                        .onSuccess {
                                            isTemplateSaved = true
                                            Toast.makeText(
                                                context,
                                                "Đã lưu \"$recipientName\" vào mẫu chuyển tiền & danh bạ!",
                                                Toast.LENGTH_SHORT,
                                            ).show()
                                        }
                                        .onFailure { err ->
                                            isTemplateSaved = false
                                            Toast.makeText(
                                                context,
                                                err.message ?: "Không lưu được mẫu chuyển tiền",
                                                Toast.LENGTH_SHORT,
                                            ).show()
                                        }
                                }
                            }
                        },
                        colors = SwitchDefaults.colors(
                            checkedThumbColor = LIME_TEXT_DARK,
                            checkedTrackColor = LIME_ACCENT,
                            uncheckedThumbColor = Color.White,
                            uncheckedTrackColor = Color.White.copy(alpha = 0.24f),
                        ),
                    )
                }

                Spacer(modifier = Modifier.height(10.dp))

                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(52.dp)
                        .clip(RoundedCornerShape(28.dp))
                        .background(Brush.horizontalGradient(listOf(LIME_ACCENT, LIME_LIGHT)))
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onNewTransfer()
                        },
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = "Thực hiện giao dịch mới",
                        fontFamily = BeVietnamProFontFamily,
                        color = LIME_TEXT_DARK,
                        fontSize = 15.5.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
        }
    }

    // Modal Đặt lịch chuyển tiền định kỳ (khớp 1-1 `_showScheduleModal`)
    if (showScheduleSheet) {
        ModalBottomSheet(
            onDismissRequest = { showScheduleSheet = false },
            sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
            containerColor = Color.White,
            shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 24.dp, vertical = 12.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(
                        imageVector = Icons.Rounded.CalendarToday,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(20.dp),
                    )
                    Spacer(modifier = Modifier.width(10.dp))
                    Text(
                        text = "Đặt lịch chuyển tiền định kỳ",
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 16.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color(0xFF0F172A),
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                Text(
                    text = "Tự động chuyển ${MoneyFormatter.formatVnd(amount)} đến \"$recipientName\" theo chu kỳ bạn chọn.",
                    fontSize = 13.sp,
                    color = Color(0xFF475569),
                )
                Spacer(modifier = Modifier.height(16.dp))

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(12.dp))
                        .clickable { showCycleDialog = true }
                        .padding(vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.Repeat, contentDescription = null, tint = tokens.brandPrimaryText)
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Chu kỳ", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF0F172A))
                        Text(selectedCycle, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
                    }
                    Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = Color(0xFF64748B))
                }
                HorizontalDivider(color = Color(0xFFE2E8F0))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.Verified, contentDescription = null, tint = Color(0xFF059669))
                    Spacer(modifier = Modifier.width(12.dp))
                    Column {
                        Text("Xác thực Smart OTP", fontSize = 14.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF0F172A))
                        Text("Tự động ký theo QĐ 2345/QĐ-NHNN", fontSize = 12.sp, color = Color(0xFF475569))
                    }
                }
                Spacer(modifier = Modifier.height(14.dp))

                Button(
                    onClick = {
                        showScheduleSheet = false
                        val (freq, nextIso) = computeNextRunIso(selectedCycle)
                        scope.launch {
                            onScheduleRecurring(freq, nextIso, selectedCycle)
                                .onSuccess {
                                    isRecurringScheduled = true
                                    Toast.makeText(
                                        context,
                                        "Đã thiết lập lịch chuyển tiền định kỳ: $selectedCycle!",
                                        Toast.LENGTH_SHORT,
                                    ).show()
                                }
                                .onFailure { err ->
                                    Toast.makeText(
                                        context,
                                        err.message ?: "Không thể thiết lập lịch định kỳ",
                                        Toast.LENGTH_SHORT,
                                    ).show()
                                }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = tokens.buttonPrimaryBg,
                        contentColor = tokens.buttonPrimaryFg,
                    ),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth().height(48.dp),
                ) {
                    Text("Xác nhận đặt lịch", fontWeight = FontWeight.Bold)
                }
                Spacer(modifier = Modifier.height(8.dp))
            }
        }
    }

    if (showCycleDialog) {
        AlertDialog(
            onDismissRequest = { showCycleDialog = false },
            containerColor = Color.White,
            title = { Text("Chọn chu kỳ chuyển tiền", fontSize = 16.sp, fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    RECURRING_CYCLES.forEach { cycle ->
                        val selected = selectedCycle == cycle
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .clickable {
                                    selectedCycle = cycle
                                    showCycleDialog = false
                                }
                                .padding(horizontal = 10.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                text = cycle,
                                fontSize = 13.sp,
                                fontWeight = if (selected) FontWeight.Bold else FontWeight.Normal,
                                color = if (selected) tokens.brandPrimaryText else Color(0xFF0F172A),
                                modifier = Modifier.weight(1f),
                            )
                            if (selected) {
                                Icon(
                                    imageVector = Icons.Rounded.CheckCircle,
                                    contentDescription = null,
                                    tint = tokens.brandPrimaryText,
                                    modifier = Modifier.size(18.dp),
                                )
                            }
                        }
                    }
                }
            },
            confirmButton = {},
        )
    }
}

@Composable
private fun DarkReceiptDivider() {
    HorizontalDivider(
        modifier = Modifier.padding(vertical = 9.dp),
        thickness = 0.7.dp,
        color = Color.White.copy(alpha = 0.08f),
    )
}

@Composable
private fun ReceivingBankRow() {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Top,
    ) {
        Text(
            text = "Ngân hàng nhận",
            color = Color.White.copy(alpha = 0.68f),
            fontSize = 13.5.sp,
            modifier = Modifier.weight(0.42f),
        )
        Column(
            modifier = Modifier.weight(0.58f),
            horizontalAlignment = Alignment.End,
        ) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .size(20.dp)
                        .clip(CircleShape)
                        .background(Color.White),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.AccountBalance,
                        contentDescription = null,
                        tint = LIME_TEXT_DARK,
                        modifier = Modifier.size(12.dp),
                    )
                }
                Spacer(modifier = Modifier.width(6.dp))
                Text(
                    text = "SHB",
                    color = Color.White,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = "Ngân hàng Số Sen Hồng",
                color = Color.White.copy(alpha = 0.72f),
                fontSize = 12.5.sp,
                fontWeight = FontWeight.Medium,
                textAlign = TextAlign.End,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun DarkReceiptRow(
    label: String,
    value: String,
    isBold: Boolean = false,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.Top,
    ) {
        Text(
            text = label,
            color = Color.White.copy(alpha = 0.68f),
            fontSize = 13.5.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(0.42f),
        )
        Spacer(modifier = Modifier.width(10.dp))
        Text(
            text = value,
            textAlign = TextAlign.End,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
            style = TextStyle(
                fontFamily = BeVietnamProFontFamily,
                color = Color.White,
                fontSize = 13.5.sp,
                fontWeight = if (isBold) FontWeight.Bold else FontWeight.Medium,
            ).withTabularFigures(),
            modifier = Modifier.weight(0.58f),
        )
    }
}

@Composable
private fun DarkCopyableRow(
    label: String,
    value: String,
    onCopy: () -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.SpaceBetween,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = label,
            color = Color.White.copy(alpha = 0.68f),
            fontSize = 13.5.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(0.42f),
        )
        Spacer(modifier = Modifier.width(10.dp))
        Row(
            modifier = Modifier
                .weight(0.58f)
                .clickable(onClick = onCopy),
            horizontalArrangement = Arrangement.End,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = value,
                textAlign = TextAlign.End,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                style = TextStyle(
                    fontFamily = BeVietnamProFontFamily,
                    color = Color.White,
                    fontWeight = FontWeight.Bold,
                    fontSize = 13.5.sp,
                ).withTabularFigures(),
                modifier = Modifier.weight(1f, fill = false),
            )
            Spacer(modifier = Modifier.width(6.dp))
            Icon(
                imageVector = Icons.Rounded.ContentCopy,
                contentDescription = "Sao chép",
                tint = Color.White.copy(alpha = 0.70f),
                modifier = Modifier.size(14.dp),
            )
        }
    }
}

@Composable
private fun CompactQuickAction(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(12.dp))
            .background(Color.White.copy(alpha = 0.06f))
            .border(0.8.dp, Color.White.copy(alpha = 0.10f), RoundedCornerShape(12.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 10.dp, horizontal = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(icon, contentDescription = null, tint = LIME_ACCENT, modifier = Modifier.size(17.dp))
        Spacer(modifier = Modifier.height(5.dp))
        Text(
            text = label,
            fontSize = 11.sp,
            fontWeight = FontWeight.SemiBold,
            color = Color.White,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            textAlign = TextAlign.Center,
        )
    }
}
