package com.senhong.bank.nativeapp.feature.transfer

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.ScheduledTransferDto
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.launch
import java.math.BigDecimal

@Composable
fun ScheduledTransfersScreen(
    transferRepository: TransferRepository,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var schedules by remember { mutableStateOf<List<ScheduledTransferDto>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var cancelingId by remember { mutableStateOf<String?>(null) }
    var pendingCancelItem by remember { mutableStateOf<ScheduledTransferDto?>(null) }
    var reloadTick by remember { mutableIntStateOf(0) }

    LaunchedEffect(reloadTick) {
        isLoading = true
        errorMessage = null
        when (val res = transferRepository.getScheduledTransfers()) {
            is AppResult.Success -> schedules = res.data
            is AppResult.Failure -> errorMessage = res.error.message
        }
        isLoading = false
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Chuyển tiền định kỳ",
            subtitle = "Lịch chuyển khoản hẹn giờ & định kỳ",
            onBack = onBack,
            trailing = {
                IconButton(
                    enabled = !isLoading,
                    onClick = { reloadTick++ },
                ) {
                    Icon(
                        imageVector = Icons.Rounded.Refresh,
                        contentDescription = "Làm mới",
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(22.dp),
                    )
                }
            },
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
                    .padding(horizontal = 16.dp, vertical = 8.dp),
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
            if (!isLoading && schedules.isEmpty()) {
                item {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(18.dp),
                            verticalArrangement = Arrangement.spacedBy(6.dp),
                        ) {
                            Text(
                                text = "Chưa có lịch chuyển tiền định kỳ",
                                style = MaterialTheme.typography.titleMedium,
                                color = tokens.textPrimary,
                                fontWeight = FontWeight.Bold,
                            )
                            Text(
                                text = "Sau khi chuyển tiền thành công, bạn có thể chọn \"Đặt lịch định kỳ\" tại màn hình biên lai để tự động lặp lại giao dịch hàng ngày, hàng tuần hoặc hàng tháng.",
                                style = MaterialTheme.typography.bodyMedium,
                                color = tokens.textSecondary,
                            )
                        }
                    }
                }
            } else {
                items(schedules, key = { it.id.ifBlank { "${it.targetPhoneNumber}-${it.amount}-${it.createdAt}" } }) { item ->
                    val statusUpper = item.status.uppercase()
                    val isActive = statusUpper == "ACTIVE" || statusUpper == "PENDING" || statusUpper == "SCHEDULED"
                    val (badgeBg, badgeFg, statusLabel) = when (statusUpper) {
                        "ACTIVE", "PENDING", "SCHEDULED" -> Triple(Color(0xFFDCFCE7), Color(0xFF047857), "Đang hoạt động")
                        "CANCELLED" -> Triple(Color(0xFFF1F5F9), Color(0xFF475569), "Đã hủy")
                        "COMPLETED" -> Triple(Color(0xFFDBEAFE), Color(0xFF1D4ED8), "Hoàn tất")
                        "FAILED" -> Triple(Color(0xFFFEE2E2), Color(0xFFB91C1C), "Thất bại")
                        else -> Triple(Color(0xFFFEF3C7), Color(0xFFB45309), statusUpper)
                    }
                    val recipientDisplay = item.targetCustomerName?.takeIf { it.isNotBlank() }
                        ?: item.targetPhoneNumber?.takeIf { it.isNotBlank() }
                        ?: item.targetUserId?.takeIf { it.isNotBlank() }
                        ?: "Người nhận"
                    val frequencyLabel = when (item.frequency.uppercase()) {
                        "DAILY" -> "Hàng ngày"
                        "WEEKLY" -> "Hàng tuần"
                        "MONTHLY" -> item.dayOfMonth?.let { "Hàng tháng (Ngày $it)" } ?: "Hàng tháng"
                        else -> "Một lần"
                    }

                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(
                            modifier = Modifier.padding(16.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = MoneyFormatter.formatVnd(BigDecimal.valueOf(item.amount)),
                                        style = MaterialTheme.typography.titleLarge.withTabularFigures(),
                                        color = tokens.textPrimary,
                                        fontWeight = FontWeight.ExtraBold,
                                    )
                                    Text(
                                        text = recipientDisplay,
                                        style = MaterialTheme.typography.bodyMedium,
                                        color = tokens.textSecondary,
                                    )
                                }
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(badgeBg)
                                        .padding(horizontal = 10.dp, vertical = 4.dp),
                                ) {
                                    Text(
                                        text = statusLabel,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = badgeFg,
                                    )
                                }
                            }

                            SettingsKeyValueRow("Tần suất", frequencyLabel)
                            item.targetPhoneNumber?.takeIf { it.isNotBlank() }?.let {
                                SettingsKeyValueRow("Số điện thoại / Ví", it)
                            }
                            SettingsKeyValueRow(
                                label = "Kỳ chạy tiếp theo",
                                value = item.nextExecutionAt?.takeIf { it.isNotBlank() }?.take(19)?.replace('T', ' ') ?: "—",
                            )
                            item.lastExecutedAt?.takeIf { it.isNotBlank() }?.let {
                                SettingsKeyValueRow("Lần chạy gần nhất", it.take(19).replace('T', ' '))
                            }
                            item.failureReason?.takeIf { it.isNotBlank() }?.let {
                                SettingsKeyValueRow("Lý do lỗi", it)
                            }
                            SettingsKeyValueRow(
                                label = "Nội dung",
                                value = item.note?.takeIf { it.isNotBlank() } ?: "—",
                                showDivider = false,
                            )

                            if (isActive && item.id.isNotBlank()) {
                                Spacer(Modifier.height(4.dp))
                                SenActionButton(
                                    text = "Hủy lịch định kỳ",
                                    secondary = true,
                                    loading = cancelingId == item.id,
                                    enabled = cancelingId == null,
                                    onClick = { pendingCancelItem = item },
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    pendingCancelItem?.let { target ->
        AlertDialog(
            onDismissRequest = { if (cancelingId == null) pendingCancelItem = null },
            title = { Text("Hủy lịch chuyển tiền định kỳ?") },
            text = {
                Text(
                    "Bạn có chắc muốn hủy lệnh định kỳ ${MoneyFormatter.formatVnd(BigDecimal.valueOf(target.amount))} tới ${target.targetCustomerName ?: target.targetPhoneNumber ?: "người nhận"}?",
                )
            },
            confirmButton = {
                TextButton(
                    enabled = cancelingId == null,
                    onClick = {
                        val id = target.id
                        pendingCancelItem = null
                        scope.launch {
                            cancelingId = id
                            when (val res = transferRepository.cancelScheduledTransfer(id)) {
                                is AppResult.Success -> {
                                    Toast.makeText(context, "Đã hủy lịch chuyển tiền định kỳ", Toast.LENGTH_SHORT).show()
                                    reloadTick++
                                }
                                is AppResult.Failure -> {
                                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                }
                            }
                            cancelingId = null
                        }
                    },
                ) {
                    Text("Xác nhận hủy", color = tokens.financialDebit)
                }
            },
            dismissButton = {
                TextButton(
                    enabled = cancelingId == null,
                    onClick = { pendingCancelItem = null },
                ) {
                    Text("Giữ lại")
                }
            },
        )
    }
}
