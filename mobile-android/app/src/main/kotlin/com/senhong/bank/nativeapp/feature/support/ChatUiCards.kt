package com.senhong.bank.nativeapp.feature.support

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.CalendarMonth
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.CompareArrows
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.Fingerprint
import androidx.compose.material.icons.rounded.PieChart
import androidx.compose.material.icons.rounded.TrackChanges
import androidx.compose.material.icons.rounded.WarningAmber
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.fragment.app.FragmentActivity
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.designsystem.components.CustomPinNumpad
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.security.BiometricAuthManager
import com.senhong.bank.core.security.BiometricOutcome
import com.senhong.bank.nativeapp.feature.ekyc.Qd2345FaceVerifyDialog
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.longOrNull
import kotlinx.serialization.json.put
import java.math.BigDecimal
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

@Composable
internal fun ChatUiCardRenderer(
    card: JsonObject,
    tokens: SenThemeTokens,
    transferRepository: TransferRepository?,
    ekycAiRepository: EkycAiRepository?,
    walletRepository: WalletRepository?,
    deviceId: String?,
    onTransferCompleted: (originalCard: JsonObject, receiptCard: JsonObject) -> Unit,
) {
    when ((card["type"] as? kotlinx.serialization.json.JsonPrimitive)?.contentOrNull.orEmpty()) {
        "spending_pie_chart" -> SpendingPieChartCard(card = card, tokens = tokens)
        "loan_schedule_card" -> LoanScheduleCard(card = card, tokens = tokens)
        "goal_projection_card" -> GoalProjectionCard(card = card, tokens = tokens)
        "comparison_table_card" -> ComparisonTableCard(card = card, tokens = tokens)
        "transfer_confirm_card" -> TransferConfirmCard(
            card = card,
            tokens = tokens,
            transferRepository = transferRepository,
            ekycAiRepository = ekycAiRepository,
            walletRepository = walletRepository,
            deviceId = deviceId,
            onTransferCompleted = onTransferCompleted,
        )
        "transfer_receipt_card" -> TransferReceiptCard(card = card, tokens = tokens)
        else -> FallbackChatUiCardSummary(card = card, tokens = tokens)
    }
}

private fun JsonObject.str(key: String): String? =
    (get(key) as? JsonPrimitive)?.contentOrNull

private fun parseHexColorOrDefault(raw: String?, fallback: Color): Color {
    val clean = raw?.replace("#", "")?.trim().orEmpty()
    return when (clean.length) {
        6 -> clean.toLongOrNull(16)?.let { Color(0xFF000000L or it) } ?: fallback
        8 -> clean.toLongOrNull(16)?.let { Color(it) } ?: fallback
        else -> fallback
    }
}

@Composable
private fun SpendingPieChartCard(card: JsonObject, tokens: SenThemeTokens) {
    val categories = (card["categories"] as? JsonArray)?.mapNotNull { it as? JsonObject }.orEmpty()
    val warnings = (card["warnings"] as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }.orEmpty()
    val changePct = (card["change_pct"] as? JsonPrimitive)?.doubleOrNull
    val budgetUsedPct = (card["budget_used_pct"] as? JsonPrimitive)?.doubleOrNull ?: 0.0
    val monthlyBudget = (card["monthly_budget_vnd"] as? JsonPrimitive)?.longOrNull ?: 0L

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.PieChart, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
            Text(
                text = card.str("title") ?: "Cơ cấu chi tiêu",
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
                modifier = Modifier.weight(1f),
            )
            if (changePct != null) {
                val up = changePct > 0
                Text(
                    text = "${if (changePct >= 0) "+" else ""}${String.format(Locale.US, "%.1f", changePct)}%",
                    fontSize = 10.5.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (up) tokens.financialDebit else tokens.financialCredit,
                    style = TextStyle(fontFeatureSettings = "tnum"),
                )
            }
        }
        Text(
            text = "Tổng chi: ${card.str("fmt_total_spent") ?: card.str("total_formatted") ?: "0 VNĐ"}",
            style = TextStyle(fontSize = 15.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary).withTabularFigures(),
        )
        if (monthlyBudget > 0L) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Ngân sách: ${card.str("fmt_monthly_budget").orEmpty()}", fontSize = 11.sp, color = tokens.textSecondary)
                Text(
                    text = "${budgetUsedPct.toInt()}%",
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (budgetUsedPct >= 80.0) tokens.financialDebit else tokens.brandPrimaryText,
                    style = TextStyle(fontFeatureSettings = "tnum"),
                )
            }
            LinearProgressIndicator(
                progress = { (budgetUsedPct / 100.0).toFloat().coerceIn(0f, 1f) },
                modifier = Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(4.dp)),
                color = if (budgetUsedPct >= 80.0) tokens.financialDebit else tokens.brandPrimary,
            )
        }
        if (warnings.isNotEmpty()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(8.dp))
                    .background(Color(0xFFFEF3C7).copy(alpha = if (tokens.isDark) 0.16f else 1f))
                    .padding(8.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Icon(Icons.Rounded.WarningAmber, contentDescription = null, tint = Color(0xFFD97706), modifier = Modifier.size(14.dp))
                Text(warnings.joinToString(" "), fontSize = 11.sp, color = if (tokens.isDark) Color(0xFFFCD34D) else Color(0xFF92400E))
            }
        }
        if (categories.isNotEmpty()) {
            val total = categories.sumOf { (it["amount"] as? JsonPrimitive)?.doubleOrNull ?: 0.0 }
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                Canvas(modifier = Modifier.size(84.dp)) {
                    if (total <= 0.0) {
                        drawArc(
                            color = tokens.surfaceHairlineBorder,
                            startAngle = 0f,
                            sweepAngle = 360f,
                            useCenter = false,
                            style = Stroke(width = 24f),
                        )
                    } else {
                        var start = -90f
                        categories.forEach { cat ->
                            val valNum = (cat["amount"] as? JsonPrimitive)?.doubleOrNull ?: 0.0
                            if (valNum > 0.0) {
                                val sweep = ((valNum / total) * 360.0).toFloat()
                                val c = parseHexColorOrDefault(cat.str("color"), tokens.brandPrimary)
                                drawArc(
                                    color = c,
                                    startAngle = start,
                                    sweepAngle = (sweep - 2f).coerceAtLeast(3f),
                                    useCenter = false,
                                    style = Stroke(width = 26f, cap = StrokeCap.Butt),
                                )
                                start += sweep
                            }
                        }
                    }
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    categories.take(5).forEach { cat ->
                        val c = parseHexColorOrDefault(cat.str("color"), tokens.brandPrimary)
                        val pct = (cat["pct"] as? JsonPrimitive)?.doubleOrNull ?: 0.0
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            Box(modifier = Modifier.size(8.dp).clip(CircleShape).background(c))
                            Text(
                                text = cat.str("name").orEmpty(),
                                fontSize = 11.5.sp,
                                color = tokens.textPrimary,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                                modifier = Modifier.weight(1f),
                            )
                            Text(
                                text = "${pct.toInt()}%",
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.textSecondary,
                                style = TextStyle(fontFeatureSettings = "tnum"),
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun LoanScheduleCard(card: JsonObject, tokens: SenThemeTokens) {
    val rows = (card["rows"] as? JsonArray)?.mapNotNull { it as? JsonObject }.orEmpty()
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.CalendarMonth, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
            Text(card.str("title") ?: "Lịch trả nợ tham khảo", fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
        }
        Text(
            text = "Kỳ đầu: ${card.str("first_month_payment").orEmpty()} • Tổng lãi: ${card.str("total_interest").orEmpty()}",
            style = TextStyle(fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.brandPrimaryText).withTabularFigures(),
        )
        rows.take(5).forEach { r ->
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                Text("Kỳ ${r.str("month").orEmpty()}", fontSize = 11.sp, color = tokens.textSecondary)
                Text(
                    text = r.str("payment").orEmpty(),
                    style = TextStyle(fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary).withTabularFigures(),
                )
            }
        }
    }
}

@Composable
private fun GoalProjectionCard(card: JsonObject, tokens: SenThemeTokens) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.TrackChanges, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(16.dp))
            Text(card.str("title") ?: "Kế hoạch tích lũy", fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
        }
        Text(
            text = "Cần góp: ${card.str("monthly_deposit").orEmpty()}/tháng",
            style = TextStyle(fontSize = 14.sp, fontWeight = FontWeight.ExtraBold, color = tokens.brandPrimaryText).withTabularFigures(),
        )
        Text(
            text = "Mục tiêu ${card.str("fmt_target_amount").orEmpty()} trong ${card.str("term_months").orEmpty()} tháng • Lãi dự kiến: ${card.str("earned_interest").orEmpty()}",
            style = TextStyle(fontSize = 11.5.sp, color = tokens.textSecondary).withTabularFigures(),
        )
    }
}

@Composable
private fun ComparisonTableCard(card: JsonObject, tokens: SenThemeTokens) {
    val cols = (card["columns"] as? JsonArray)?.mapNotNull { (it as? JsonPrimitive)?.contentOrNull }.orEmpty()
    val rows = (card["rows"] as? JsonArray)?.mapNotNull { it as? JsonObject }.orEmpty()
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.CompareArrows, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(15.dp))
            Text(card.str("title") ?: "Bảng so sánh", fontSize = 12.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
        }
        if (cols.isNotEmpty()) {
            Row(modifier = Modifier.fillMaxWidth()) {
                cols.forEach { col ->
                    Text(col, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.textSecondary, modifier = Modifier.weight(1f))
                }
            }
            HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)
        }
        rows.forEach { r ->
            Row(modifier = Modifier.fillMaxWidth()) {
                cols.forEachIndexed { i, col ->
                    Text(
                        text = r.str(col).orEmpty(),
                        fontSize = 11.5.sp,
                        fontWeight = if (i == 0) FontWeight.SemiBold else FontWeight.Normal,
                        color = tokens.textPrimary,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun TransferConfirmCard(
    card: JsonObject,
    tokens: SenThemeTokens,
    transferRepository: TransferRepository?,
    ekycAiRepository: EkycAiRepository?,
    walletRepository: WalletRepository?,
    deviceId: String?,
    onTransferCompleted: (originalCard: JsonObject, receiptCard: JsonObject) -> Unit,
) {
    val haptics = LocalHapticFeedback.current
    val executed = (card["_executed"] as? JsonPrimitive)?.booleanOrNull == true
    val requireBio = (card["require_biometric"] as? JsonPrimitive)?.booleanOrNull == true
    val budgetWarning = card.str("budget_warning")
    val isSaved = (card["is_saved_beneficiary"] as? JsonPrimitive)?.booleanOrNull == true
    var showAuthSheet by remember { mutableStateOf(false) }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.brandPrimary.copy(alpha = 0.35f), RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.AutoMirrored.Rounded.Send, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(15.dp))
            Text(
                text = if (executed) "Đã xác nhận chuyển tiền" else "Xác nhận lệnh chuyển tiền",
                fontSize = 13.sp,
                fontWeight = FontWeight.Bold,
                color = if (executed) tokens.financialCredit else tokens.brandPrimaryText,
                modifier = Modifier.weight(1f),
            )
            if (isSaved) {
                Text(
                    text = "Danh bạ đã lưu",
                    fontSize = 10.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = tokens.brandPrimaryText,
                    modifier = Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(tokens.brandPrimary.copy(alpha = 0.14f))
                        .padding(horizontal = 6.dp, vertical = 2.dp),
                )
            }
        }
        Text(
            text = card.str("fmt_amount").orEmpty(),
            style = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary).withTabularFigures(),
        )
        CardKvRow("Người nhận", card.str("recipient_name").orEmpty(), tokens)
        card.str("recipient_phone")?.takeIf { it.isNotBlank() }?.let { CardKvRow("Số điện thoại", it, tokens) }
        CardKvRow("Phí giao dịch", card.str("fmt_fee") ?: "Miễn phí", tokens)
        CardKvRow("Nội dung", card.str("note").orEmpty(), tokens)

        if (!budgetWarning.isNullOrBlank()) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(8.dp))
                    .background(Color(0xFFFEF3C7).copy(alpha = if (tokens.isDark) 0.16f else 1f))
                    .padding(8.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                Icon(Icons.Rounded.WarningAmber, contentDescription = null, tint = Color(0xFFD97706), modifier = Modifier.size(14.dp))
                Text(budgetWarning, fontSize = 11.sp, color = if (tokens.isDark) Color(0xFFFCD34D) else Color(0xFF92400E))
            }
        }

        Spacer(modifier = Modifier.height(2.dp))
        Button(
            onClick = {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                showAuthSheet = true
            },
            enabled = !executed && transferRepository != null,
            colors = ButtonDefaults.buttonColors(
                containerColor = if (executed) tokens.financialCredit.copy(alpha = 0.16f) else tokens.buttonPrimaryBg,
                contentColor = if (executed) tokens.financialCredit else Color.White,
            ),
            shape = RoundedCornerShape(12.dp),
            modifier = Modifier.fillMaxWidth().height(44.dp),
        ) {
            Icon(
                imageVector = if (executed) Icons.Rounded.CheckCircle else Icons.Rounded.Fingerprint,
                contentDescription = null,
                modifier = Modifier.size(17.dp),
            )
            Spacer(modifier = Modifier.width(6.dp))
            Text(
                text = when {
                    executed -> "Giao dịch đã hoàn tất"
                    requireBio -> "Xác thực Khuôn mặt & PIN"
                    else -> "Xác nhận (Vân tay / Khuôn mặt / PIN)"
                },
                fontSize = 12.5.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }

    if (showAuthSheet && transferRepository != null) {
        ChatTransferAuthBottomSheet(
            card = card,
            tokens = tokens,
            requireFaceByDefault = requireBio,
            transferRepository = transferRepository,
            ekycAiRepository = ekycAiRepository,
            walletRepository = walletRepository,
            deviceId = deviceId,
            onDismiss = { showAuthSheet = false },
            onCompleted = { receiptCard ->
                showAuthSheet = false
                onTransferCompleted(card, receiptCard)
            },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChatTransferAuthBottomSheet(
    card: JsonObject,
    tokens: SenThemeTokens,
    requireFaceByDefault: Boolean,
    transferRepository: TransferRepository,
    ekycAiRepository: EkycAiRepository?,
    walletRepository: WalletRepository?,
    deviceId: String?,
    onDismiss: () -> Unit,
    onCompleted: (JsonObject) -> Unit,
) {
    val context = LocalContext.current
    val activity = context as? FragmentActivity
    val scope = rememberCoroutineScope()
    val biometricManager = remember(context) { BiometricAuthManager(context) }

    var pin by remember { mutableStateOf("") }
    var biometricToken by remember { mutableStateOf<String?>(null) }
    var bioLabel by remember { mutableStateOf<String?>(null) }
    var errorMsg by remember { mutableStateOf<String?>(null) }
    var isSubmitting by remember { mutableStateOf(false) }
    var showFaceDialog by remember { mutableStateOf(false) }
    var pendingPinAfterFace by remember { mutableStateOf<String?>(null) }

    fun executeTransferWithPin(pinCode: String, currentBioToken: String?) {
        scope.launch {
            isSubmitting = true
            errorMsg = null

            val amountLong = (card["amount"] as? JsonPrimitive)?.longOrNull
                ?: (card["amount"] as? JsonPrimitive)?.doubleOrNull?.toLong()
                ?: 0L
            val targetUserId = card.str("target_user_id")
                ?: card.str("target_wallet_id")
                ?: ""
            val recipientName = card.str("recipient_name").orEmpty()
            val note = card.str("note").orEmpty()
            val idempotencyKey = card.str("idempotency_key")?.takeIf { it.isNotBlank() } ?: UUID.randomUUID().toString()

            var dailySpent = 0L
            if (walletRepository != null) {
                val wRes = walletRepository.getMyWallet()
                if (wRes is AppResult.Success) {
                    dailySpent = wRes.data.dailySpent.toLong()
                }
            }

            val needFaceScan = requireFaceByDefault ||
                (ekycAiRepository?.isQd2345FaceScanRequired(amountLong, dailySpent)
                    ?: (amountLong >= 10_000_000L || (dailySpent + amountLong) > 20_000_000L))

            if (needFaceScan && (currentBioToken.isNullOrBlank() || currentBioToken == "DEVICE_FINGERPRINT_OK")) {
                isSubmitting = false
                if (ekycAiRepository == null) {
                    errorMsg = "Chưa sẵn sàng mô-đun xác thực khuôn mặt QĐ 2345."
                    return@launch
                }
                pendingPinAfterFace = pinCode
                showFaceDialog = true
                return@launch
            }

            when (val pinRes = transferRepository.verifyPin(pinCode)) {
                is AppResult.Failure -> {
                    isSubmitting = false
                    pin = ""
                    errorMsg = pinRes.error.message
                }
                is AppResult.Success -> {
                    val txRes = transferRepository.executeTransfer(
                        targetUserId = targetUserId,
                        recipientName = recipientName,
                        amount = BigDecimal.valueOf(amountLong),
                        note = note,
                        idempotencyKey = idempotencyKey,
                        pinToken = pinRes.data,
                        biometricToken = currentBioToken?.takeIf { it != "DEVICE_FINGERPRINT_OK" },
                    )
                    when (txRes) {
                        is AppResult.Success -> {
                            isSubmitting = false
                            val completedAt = SimpleDateFormat("HH:mm dd/MM/yyyy", Locale.getDefault()).format(Date())
                            val receipt = buildJsonObject {
                                put("type", "transfer_receipt_card")
                                put("transaction_id", txRes.data.transactionId)
                                put("recipient_name", recipientName)
                                put("amount", amountLong)
                                put("fmt_amount", card.str("fmt_amount").orEmpty())
                                put("note", note)
                                put("completed_at", completedAt)
                            }
                            onCompleted(receipt)
                        }
                        is AppResult.Failure -> {
                            isSubmitting = false
                            pin = ""
                            errorMsg = txRes.error.message
                        }
                    }
                }
            }
        }
    }

    ModalBottomSheet(
        onDismissRequest = { if (!isSubmitting) onDismiss() },
        containerColor = if (tokens.isDark) Color(0xFF140709) else Color(0xFFFFFDF9),
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp, vertical = 12.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Text(
                text = "Xác nhận chuyển ${card.str("fmt_amount").orEmpty()}",
                style = TextStyle(fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary).withTabularFigures(),
            )
            Text("Tới: ${card.str("recipient_name").orEmpty()}", fontSize = 13.sp, color = tokens.textSecondary)

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                OutlinedButton(
                    onClick = {
                        if (activity == null || !biometricManager.canAuthenticateStrong()) {
                            errorMsg = "Thiết bị chưa bật sinh trắc học mạnh."
                            return@OutlinedButton
                        }
                        biometricManager.authenticate(
                            activity = activity,
                            title = "Xác thực chuyển tiền",
                            subtitle = "Chuyển ${card.str("fmt_amount").orEmpty()} tới ${card.str("recipient_name").orEmpty()}",
                        ) { outcome ->
                            when (outcome) {
                                BiometricOutcome.Succeeded -> {
                                    biometricToken = "DEVICE_FINGERPRINT_OK"
                                    bioLabel = "Đã xác thực Vân tay — vui lòng nhập mã PIN để ký lệnh"
                                    errorMsg = null
                                }
                                is BiometricOutcome.Failed -> errorMsg = outcome.message
                                BiometricOutcome.Cancelled -> Unit
                            }
                        }
                    },
                    enabled = !isSubmitting,
                    modifier = Modifier.weight(1f).height(44.dp),
                ) {
                    Icon(Icons.Rounded.Fingerprint, contentDescription = null, modifier = Modifier.size(17.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text("Vân tay", fontSize = 12.5.sp)
                }
                OutlinedButton(
                    onClick = {
                        if (ekycAiRepository == null) {
                            errorMsg = "Chưa sẵn sàng xác thực khuôn mặt eKYC AI."
                            return@OutlinedButton
                        }
                        pendingPinAfterFace = null
                        showFaceDialog = true
                    },
                    enabled = !isSubmitting,
                    modifier = Modifier.weight(1f).height(44.dp),
                ) {
                    Icon(Icons.Rounded.Face, contentDescription = null, modifier = Modifier.size(17.dp))
                    Spacer(modifier = Modifier.width(6.dp))
                    Text("Khuôn mặt", fontSize = 12.5.sp)
                }
            }

            if (!bioLabel.isNullOrBlank()) {
                Text(
                    text = bioLabel.orEmpty(),
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = tokens.financialCredit,
                    textAlign = TextAlign.Center,
                )
            }
            if (!errorMsg.isNullOrBlank()) {
                Text(
                    text = errorMsg.orEmpty(),
                    fontSize = 12.sp,
                    color = tokens.financialDebit,
                    textAlign = TextAlign.Center,
                )
            }

            Text("Nhập mã PIN 6 số để xác nhận giao dịch", fontSize = 12.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.textPrimary)
            if (isSubmitting) {
                CircularProgressIndicator(modifier = Modifier.padding(vertical = 24.dp), color = tokens.brandPrimary)
            } else {
                CustomPinNumpad(
                    pinLength = pin.length,
                    onDigit = { digit ->
                        if (pin.length < 6) {
                            val next = pin + digit
                            pin = next
                            errorMsg = null
                            if (next.length == 6) {
                                executeTransferWithPin(next, biometricToken)
                            }
                        }
                    },
                    onBackspace = {
                        if (pin.isNotEmpty()) pin = pin.dropLast(1)
                    },
                    showDots = true,
                    showBiometricKey = false,
                )
            }
        }
    }

    if (showFaceDialog && ekycAiRepository != null) {
        Qd2345FaceVerifyDialog(
            ekycAiRepository = ekycAiRepository,
            deviceId = deviceId,
            subtitle = "Chuyển ${card.str("fmt_amount").orEmpty()} tới ${card.str("recipient_name").orEmpty()}",
            onVerified = { token ->
                showFaceDialog = false
                biometricToken = token
                bioLabel = "Đã quét khuôn mặt QĐ 2345 — đang xác nhận giao dịch"
                val queuedPin = pendingPinAfterFace
                pendingPinAfterFace = null
                if (!queuedPin.isNullOrBlank() && queuedPin.length == 6) {
                    executeTransferWithPin(queuedPin, token)
                }
            },
            onDismiss = {
                showFaceDialog = false
                pendingPinAfterFace = null
                pin = ""
                errorMsg = "Bạn đã hủy xác thực khuôn mặt bắt buộc theo QĐ 2345/QĐ-NHNN."
            },
        )
    }
}

@Composable
private fun TransferReceiptCard(card: JsonObject, tokens: SenThemeTokens) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.financialCredit.copy(alpha = 0.10f))
            .border(0.8.dp, tokens.financialCredit.copy(alpha = 0.45f), RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(5.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = tokens.financialCredit, modifier = Modifier.size(18.dp))
            Text("Chuyển tiền thành công", fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = tokens.financialCredit)
        }
        Text(
            text = card.str("fmt_amount").orEmpty(),
            style = TextStyle(fontSize = 18.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary).withTabularFigures(),
        )
        CardKvRow("Người nhận", card.str("recipient_name").orEmpty(), tokens)
        CardKvRow("Mã GD", card.str("transaction_id").orEmpty(), tokens)
        CardKvRow("Nội dung", card.str("note").orEmpty(), tokens)
        CardKvRow("Thời gian", card.str("completed_at").orEmpty(), tokens)
    }
}

@Composable
private fun CardKvRow(label: String, value: String, tokens: SenThemeTokens) {
    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, fontSize = 11.5.sp, color = tokens.textSecondary)
        Spacer(modifier = Modifier.width(8.dp))
        Text(
            text = value,
            fontSize = 11.5.sp,
            fontWeight = FontWeight.SemiBold,
            color = tokens.textPrimary,
            textAlign = TextAlign.End,
            maxLines = 2,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
private fun FallbackChatUiCardSummary(card: JsonObject, tokens: SenThemeTokens) {
    val title = card.str("title") ?: card.str("type") ?: return
    val subtitle = card.str("subtitle") ?: card.str("summary") ?: card.str("total_formatted")
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(tokens.tileIconPlate)
            .border(0.8.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Text(title, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
        if (!subtitle.isNullOrBlank()) {
            Text(subtitle, fontSize = 12.sp, color = tokens.brandPrimaryText, fontWeight = FontWeight.SemiBold)
        }
    }
}
