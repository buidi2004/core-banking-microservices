package com.senhong.bank.nativeapp.feature.history

import android.widget.Toast
import androidx.compose.foundation.background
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
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.arrOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.FilterChipStrip
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import java.math.BigDecimal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DisputesScreen(
    supportRepository: ProfileSupportRepository,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var selectedStatus by rememberSaveable { mutableStateOf("ALL") }
    var disputes by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var reloadTick by remember { mutableIntStateOf(0) }

    var selectedDispute by remember { mutableStateOf<JsonObject?>(null) }
    var disputeEvents by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var isLoadingDetail by remember { mutableStateOf(false) }

    LaunchedEffect(selectedStatus, reloadTick) {
        isLoading = true
        errorMessage = null
        val statusParam = selectedStatus.takeUnless { it == "ALL" }
        when (val res = supportRepository.getDisputes(status = statusParam, page = 0, size = 30)) {
            is AppResult.Success -> {
                val root = res.data
                val array = (root as? JsonArray)
                    ?: (root as? JsonObject)?.arrOrNull("content")
                    ?: (root as? JsonObject)?.arrOrNull("items")
                    ?: (root as? JsonObject)?.arrOrNull("disputes")
                disputes = array?.mapNotNull { it as? JsonObject }.orEmpty()
            }
            is AppResult.Failure -> errorMessage = res.error.message
        }
        isLoading = false
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Tra soát & Khiếu nại",
            subtitle = "Theo dõi xử lý giao dịch",
            onBack = onBack,
            trailing = {
                IconButton(enabled = !isLoading, onClick = { reloadTick++ }) {
                    Icon(
                        imageVector = Icons.Rounded.Refresh,
                        contentDescription = "Làm mới",
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(22.dp),
                    )
                }
            },
        )

        FilterChipStrip(
            options = listOf(
                "ALL" to "Tất cả",
                "OPEN" to "Chờ xử lý",
                "UNDER_REVIEW" to "Đang duyệt",
                "APPROVED_REFUND" to "Duyệt hoàn",
                "REVERSED" to "Đã hoàn tiền",
                "REJECTED" to "Từ chối",
            ),
            selectedId = selectedStatus,
            onSelect = { selectedStatus = it },
            modifier = Modifier.padding(horizontal = 16.dp, vertical = 6.dp),
        )

        if (isLoading) {
            LinearProgressIndicator(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
            )
        }

        errorMessage?.let { err ->
            LiquidGlassSurface(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 6.dp),
            ) {
                Text(
                    text = err,
                    color = tokens.financialDebit,
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.padding(14.dp),
                )
            }
        }

        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(
                start = 16.dp,
                end = 16.dp,
                top = 8.dp,
                bottom = LiquidGlassBottomBarClearance,
            ),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (!isLoading && disputes.isEmpty()) {
                item {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Text(
                                text = "Chưa có yêu cầu tra soát nào",
                                style = MaterialTheme.typography.titleMedium,
                                color = tokens.textPrimary,
                                fontWeight = FontWeight.Bold,
                            )
                            Text(
                                text = "Bạn có thể gửi yêu cầu tra soát ngay trong chi tiết từng giao dịch tại màn hình Lịch sử giao dịch.",
                                style = MaterialTheme.typography.bodyMedium,
                                color = tokens.textSecondary,
                            )
                        }
                    }
                }
            } else {
                items(
                    items = disputes,
                    key = { obj -> obj.strOrNull("id") ?: obj.hashCode().toString() },
                ) { item ->
                    val id = item.strOrNull("id").orEmpty()
                    val status = item.strOrNull("status").orEmpty().uppercase()
                    val txId = item.strOrNull("transactionId").orEmpty()
                    val reason = item.strOrNull("reason").orEmpty().ifBlank { "Không có mô tả" }
                    val refundAmt = item.longOrNull("refundAmount") ?: 0L
                    val disputeType = item.strOrNull("disputeType").orEmpty().ifBlank { "TRA_SOAT" }
                    val createdAt = item.strOrNull("createdAt").orEmpty().take(19).replace('T', ' ')
                    val (badgeBg, badgeFg) = disputeStatusColors(status)

                    LiquidGlassSurface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable(enabled = !isLoadingDetail && id.isNotBlank()) {
                                selectedDispute = item
                                disputeEvents = emptyList()
                                scope.launch {
                                    isLoadingDetail = true
                                    coroutineScope {
                                        val detailJob = async { supportRepository.getDisputeDetail(id) }
                                        val eventsJob = async { supportRepository.getDisputeEvents(id) }
                                        val dRes = detailJob.await()
                                        val eRes = eventsJob.await()
                                        if (dRes is AppResult.Success) {
                                            (dRes.data as? JsonObject)?.let { selectedDispute = it }
                                        } else if (dRes is AppResult.Failure) {
                                            Toast.makeText(context, dRes.error.message, Toast.LENGTH_SHORT).show()
                                        }
                                        if (eRes is AppResult.Success) {
                                            disputeEvents = eRes.data
                                        }
                                    }
                                    isLoadingDetail = false
                                }
                            },
                    ) {
                        Column(
                            modifier = Modifier.padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = MoneyFormatter.formatVnd(BigDecimal.valueOf(refundAmt)),
                                    style = MaterialTheme.typography.titleMedium.withTabularFigures(),
                                    color = tokens.textPrimary,
                                    fontWeight = FontWeight.ExtraBold,
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(badgeBg)
                                        .padding(horizontal = 8.dp, vertical = 3.dp),
                                ) {
                                    Text(
                                        text = status.ifBlank { "OPEN" },
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = badgeFg,
                                    )
                                }
                            }
                            SettingsKeyValueRow("Loại tra soát", disputeType)
                            SettingsKeyValueRow("Mã giao dịch", txId.take(20).ifBlank { "—" })
                            SettingsKeyValueRow("Thời gian tạo", createdAt.ifBlank { "—" })
                            SettingsKeyValueRow("Lý do", reason, showDivider = false)
                        }
                    }
                }
            }
        }
    }

    selectedDispute?.let { detail ->
        val status = detail.strOrNull("status").orEmpty().uppercase()
        val refundAmt = detail.longOrNull("refundAmount") ?: 0L
        ModalBottomSheet(onDismissRequest = { if (!isLoadingDetail) selectedDispute = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Chi tiết yêu cầu tra soát",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary,
                )
                if (isLoadingDetail) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                SettingsKeyValueRow("Mã tra soát", detail.strOrNull("id") ?: "—")
                SettingsKeyValueRow("Trạng thái", status.ifBlank { "OPEN" })
                SettingsKeyValueRow("Mã giao dịch", detail.strOrNull("transactionId") ?: "—")
                SettingsKeyValueRow("Số tiền hoàn dự kiến", MoneyFormatter.formatVnd(BigDecimal.valueOf(refundAmt)))
                SettingsKeyValueRow("Phân loại", detail.strOrNull("disputeType") ?: "—")
                SettingsKeyValueRow("Lý do", detail.strOrNull("reason") ?: "—")
                detail.strOrNull("resolutionNote")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Kết quả xử lý", it)
                }
                detail.strOrNull("assignedTo")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Giao dịch viên phụ trách", it)
                }
                SettingsKeyValueRow(
                    label = "Cập nhật gần nhất",
                    value = detail.strOrNull("updatedAt")?.take(19)?.replace('T', ' ') ?: "—",
                    showDivider = disputeEvents.isNotEmpty(),
                )

                if (disputeEvents.isNotEmpty()) {
                    HorizontalDivider(thickness = 0.75.dp, color = tokens.surfaceHairlineBorder)
                    Text(
                        text = "Nhật ký xử lý (${disputeEvents.size})",
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.textPrimary,
                        fontWeight = FontWeight.Bold,
                    )
                    disputeEvents.forEach { ev ->
                        val action = ev.strOrNull("action").orEmpty().ifBlank { "EVENT" }
                        val note = ev.strOrNull("note").orEmpty()
                        val actor = ev.strOrNull("actorId").orEmpty()
                        val time = ev.strOrNull("createdAt").orEmpty().take(19).replace('T', ' ')
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                            Column(
                                modifier = Modifier.padding(12.dp),
                                verticalArrangement = Arrangement.spacedBy(4.dp),
                            ) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                ) {
                                    Text(
                                        text = action,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = tokens.brandPrimaryText,
                                    )
                                    Text(
                                        text = time,
                                        fontSize = 11.5.sp,
                                        color = tokens.textSecondary,
                                    )
                                }
                                if (note.isNotBlank()) {
                                    Text(note, style = MaterialTheme.typography.bodySmall, color = tokens.textPrimary)
                                }
                                if (actor.isNotBlank()) {
                                    Text("Thực hiện: $actor", fontSize = 11.sp, color = tokens.textSecondary)
                                }
                            }
                        }
                    }
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

private fun disputeStatusColors(status: String): Pair<Color, Color> = when (status) {
    "OPEN" -> Color(0xFFFEF3C7) to Color(0xFFB45309)
    "UNDER_REVIEW" -> Color(0xFFDBEAFE) to Color(0xFF1D4ED8)
    "APPROVED_REFUND", "REVERSED" -> Color(0xFFDCFCE7) to Color(0xFF047857)
    "REJECTED" -> Color(0xFFFEE2E2) to Color(0xFFB91C1C)
    else -> Color(0xFFF1F5F9) to Color(0xFF475569)
}
