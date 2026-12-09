package com.senhong.bank.nativeapp.feature.finance

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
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
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Schedule
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.TextButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.LoanAccountDto
import com.senhong.bank.core.data.api.LoanScheduleItemDto
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.LoanRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.arrOrNull
import com.senhong.bank.core.data.repository.doubleOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.ekyc.PaymentAuthCoordinatorDialog
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import java.math.BigDecimal
import kotlin.math.roundToLong

@Composable
fun LoanScheduleScreen(
    loanId: String,
    dailySpentVnd: Long = 0L,
    loanRepository: LoanRepository,
    transferRepository: TransferRepository,
    ekycAiRepository: EkycAiRepository,
    deviceId: String,
    onForgotPin: () -> Unit = {},
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var loan by remember { mutableStateOf<LoanAccountDto?>(null) }
    var schedule by remember { mutableStateOf<List<LoanScheduleItemDto>>(emptyList()) }
    var contractNumber by remember { mutableStateOf("") }
    var isLoading by remember { mutableStateOf(true) }
    var isSubmitting by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }

    var pendingAction by remember { mutableStateOf<LoanAuthAction?>(null) }
    var showCicDialog by remember { mutableStateOf(false) }
    var cicReport by remember { mutableStateOf<JsonObject?>(null) }
    var cicLoading by remember { mutableStateOf(false) }
    var cicError by remember { mutableStateOf<String?>(null) }

    fun loadCicReport() {
        scope.launch {
            cicLoading = true
            cicError = null
            when (val res = loanRepository.getCicReport()) {
                is AppResult.Success -> cicReport = res.data
                is AppResult.Failure -> cicError = res.error.message
            }
            cicLoading = false
        }
    }

    fun reload() {
        scope.launch {
            isLoading = true
            val detailDef = async { loanRepository.getLoanDetail(loanId) }
            val schedDef = async { loanRepository.getLoanSchedule(loanId) }
            when (val d = detailDef.await()) {
                is AppResult.Success -> loan = d.data
                is AppResult.Failure -> feedback = d.error.message
            }
            when (val s = schedDef.await()) {
                is AppResult.Success -> {
                    contractNumber = s.data.contractNumber
                    schedule = s.data.schedule
                }
                is AppResult.Failure -> feedback = s.error.message
            }
            isLoading = false
        }
    }

    LaunchedEffect(loanId) { reload() }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFFAF9F6))
            .navigationBarsPadding(),
    ) {
        SenInnerTopBar(
            title = "Chi Tiết Khoản Vay & Lịch Trả Nợ",
            subtitle = contractNumber.takeIf { it.isNotBlank() },
            onBack = onBack,
        )

        if (isLoading && loan == null) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = tokens.brandPrimary)
            }
        } else {
            LazyColumn(
                modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                loan?.let { acc ->
                    item {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically,
                                ) {
                                    Text(acc.resolvedName, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(8.dp))
                                            .background(tokens.buttonSecondaryBg)
                                            .padding(horizontal = 8.dp, vertical = 3.dp),
                                    ) {
                                        Text(acc.status, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                                    }
                                }
                                SettingsKeyValueRow("Số hợp đồng", acc.contractNumber ?: acc.id)
                                SettingsKeyValueRow(
                                    "Số tiền vay gốc",
                                    MoneyFormatter.formatVnd(BigDecimal.valueOf(acc.resolvedPrincipal)),
                                )
                                SettingsKeyValueRow(
                                    "Lãi suất năm",
                                    "${acc.resolvedAnnualRate}%/năm (${acc.termMonths} tháng)",
                                )
                                acc.monthlyPayment?.let { mp ->
                                    SettingsKeyValueRow("Trả hàng tháng (dự kiến)", MoneyFormatter.formatVnd(BigDecimal.valueOf(mp)))
                                }
                                acc.totalRepayment?.let { tr ->
                                    SettingsKeyValueRow("Tổng gốc + lãi", MoneyFormatter.formatVnd(BigDecimal.valueOf(tr)))
                                }
                                acc.cicGroupName?.takeIf { it.isNotBlank() }?.let { cic ->
                                    SettingsKeyValueRow(
                                        "Phân nhóm nợ CIC",
                                        "Nhóm ${acc.cicGroup ?: 1} · $cic",
                                        showDivider = false,
                                    )
                                }
                            }
                        }
                    }

                    val canRepayOrSettle = acc.status.equals("ACTIVE", ignoreCase = true) ||
                        acc.status.equals("DISBURSED", ignoreCase = true) ||
                        acc.status.equals("OVERDUE", ignoreCase = true)

                    if (canRepayOrSettle) {
                        val remainingEstimate = acc.remainingPrincipal ?: acc.totalRepayment ?: acc.resolvedPrincipal
                        item {
                            SenActionButton(
                                text = "Tất toán toàn bộ khoản vay sớm",
                                secondary = true,
                                loading = isSubmitting,
                                onClick = {
                                    pendingAction = LoanAuthAction.Settle(remainingEstimate.toLong())
                                },
                                modifier = Modifier.fillMaxWidth(),
                            )
                        }
                    }
                }

                item {
                    SenActionButton(
                        text = "Báo cáo nợ 5 nhóm CIC (TT 11/2021)",
                        secondary = true,
                        onClick = {
                            showCicDialog = true
                            loadCicReport()
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }

                item {
                    Text(
                        text = "Lịch trả nợ theo kỳ (${schedule.size} kỳ)",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = tokens.textPrimary,
                    )
                }

                items(
                    items = schedule,
                    key = { "term_${it.termNumber}" },
                    contentType = { "loan_schedule_item" },
                ) { item ->
                    val isPaid = item.status.equals("PAID", ignoreCase = true)
                    val isOverdue = item.status.equals("OVERDUE", ignoreCase = true)
                    val statusColor = when {
                        isPaid -> Color(0xFF059669)
                        isOverdue -> Color(0xFFDC2626)
                        else -> Color(0xFFD97706)
                    }
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                    Icon(
                                        imageVector = when {
                                            isPaid -> Icons.Rounded.CheckCircle
                                            isOverdue -> Icons.Rounded.Warning
                                            else -> Icons.Rounded.Schedule
                                        },
                                        contentDescription = null,
                                        tint = statusColor,
                                        modifier = Modifier.size(18.dp),
                                    )
                                    Text(
                                        text = "Kỳ ${item.termNumber} · Hạn ${item.dueDate.take(10)}",
                                        style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold),
                                        color = tokens.textPrimary,
                                    )
                                }
                                Text(item.status, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = statusColor)
                            }
                            HorizontalDivider(thickness = 0.5.dp, color = tokens.surfaceHairlineBorder)
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text("Gốc: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(item.principalAmount))}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                                Text("Lãi: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(item.interestAmount))}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "Tổng kỳ: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(item.totalAmount))}",
                                    style = MaterialTheme.typography.titleSmall.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                    color = tokens.brandPrimary,
                                )
                                if (!isPaid) {
                                    SenActionButton(
                                        text = "Thanh toán kỳ này",
                                        loading = isSubmitting,
                                        onClick = {
                                            pendingAction = LoanAuthAction.RepayTerm(
                                                termNumber = item.termNumber,
                                                amountVnd = item.totalAmount.toLong(),
                                            )
                                        },
                                    )
                                }
                            }
                        }
                    }
                }

                feedback?.let { msg ->
                    item {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                            Text(msg, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText, modifier = Modifier.padding(14.dp))
                        }
                    }
                }
            }
        }
    }

    val action = pendingAction
    PaymentAuthCoordinatorDialog(
        visible = action != null,
        amountVnd = action?.amountVnd ?: 0L,
        dailySpentVnd = dailySpentVnd,
        summaryText = when (action) {
            is LoanAuthAction.RepayTerm -> "Trả nợ kỳ ${action.termNumber} · ${MoneyFormatter.formatVnd(BigDecimal(action.amountVnd))}"
            is LoanAuthAction.Settle -> "Tất toán khoản vay · ${MoneyFormatter.formatVnd(BigDecimal(action.amountVnd))}"
            null -> ""
        },
        requireFaceCheck = false,
        ekycAiRepository = ekycAiRepository,
        transferRepository = transferRepository,
        deviceId = deviceId,
        onForgotPin = onForgotPin,
        onDismiss = { pendingAction = null },
        onAuthorized = { pinToken, _ ->
            val current = action ?: return@PaymentAuthCoordinatorDialog
            pendingAction = null
            scope.launch {
                isSubmitting = true
                feedback = null
                when (current) {
                    is LoanAuthAction.RepayTerm -> {
                        when (val res = loanRepository.repayLoanTerm(loanId, current.termNumber, BigDecimal(current.amountVnd), pinToken)) {
                            is AppResult.Success -> {
                                Toast.makeText(context, res.data.message.ifBlank { "Đã thanh toán kỳ ${current.termNumber}!" }, Toast.LENGTH_SHORT).show()
                                onBalanceChanged()
                                reload()
                            }
                            is AppResult.Failure -> feedback = res.error.message
                        }
                    }
                    is LoanAuthAction.Settle -> {
                        when (val res = loanRepository.settleLoanEarly(loanId, pinToken)) {
                            is AppResult.Success -> {
                                Toast.makeText(context, "Tất toán khoản vay thành công!", Toast.LENGTH_SHORT).show()
                                onBalanceChanged()
                                reload()
                            }
                            is AppResult.Failure -> feedback = res.error.message
                        }
                    }
                }
                isSubmitting = false
            }
        },
    )

    if (showCicDialog) {
        CicDebtReportDialog(
            report = cicReport,
            isLoading = cicLoading,
            error = cicError,
            onRefresh = ::loadCicReport,
            onDismiss = { showCicDialog = false },
        )
    }
}

@Composable
internal fun CicDebtReportDialog(
    report: JsonObject?,
    isLoading: Boolean,
    error: String?,
    onRefresh: () -> Unit,
    onDismiss: () -> Unit,
) {
    val tokens = SenTheme.tokens
    fun JsonObject?.cicAmount(key: String): Long =
        this?.longOrNull(key)
            ?: this?.doubleOrNull(key)?.roundToLong()
            ?: this?.strOrNull(key)?.toBigDecimalOrNull()?.toLong()
            ?: 0L

    AlertDialog(
        onDismissRequest = { if (!isLoading) onDismiss() },
        title = { Text("Phân loại nợ 5 nhóm CIC", fontWeight = FontWeight.Bold) },
        text = {
            Column(
                modifier = Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = "Theo Thông tư 11/2021/TT-NHNN của Ngân hàng Nhà nước",
                    fontSize = 12.sp,
                    color = tokens.textSecondary,
                )
                if (isLoading) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                error?.let {
                    Text(it, fontSize = 12.5.sp, color = tokens.financialDebit)
                }
                report?.let { obj ->
                    val totalLoans = obj.cicAmount("totalLoans")
                    val totalPrincipal = obj.cicAmount("totalPrincipalOutstanding")
                    val totalProvision = obj.cicAmount("totalRiskProvision")
                    val contractCount = obj.arrOrNull("contracts")?.size ?: totalLoans.toInt()
                    SettingsKeyValueRow("Tổng hợp đồng", "$contractCount khoản vay")
                    SettingsKeyValueRow("Tổng dư nợ gốc", MoneyFormatter.formatVnd(BigDecimal.valueOf(totalPrincipal)))
                    SettingsKeyValueRow("Dự phòng rủi ro trích lập", MoneyFormatter.formatVnd(BigDecimal.valueOf(totalProvision)))
                    HorizontalDivider(thickness = 0.6.dp, color = tokens.surfaceHairlineBorder)

                    val groups = listOf(
                        Triple("Nhóm 1 · Đủ tiêu chuẩn (0%)", obj.cicAmount("group1Count"), obj.cicAmount("group1Amount")),
                        Triple("Nhóm 2 · Cần chú ý (5%)", obj.cicAmount("group2Count"), obj.cicAmount("group2Amount")),
                        Triple("Nhóm 3 · Dưới tiêu chuẩn (20%)", obj.cicAmount("group3Count"), obj.cicAmount("group3Amount")),
                        Triple("Nhóm 4 · Nghi ngờ (50%)", obj.cicAmount("group4Count"), obj.cicAmount("group4Amount")),
                        Triple("Nhóm 5 · Có khả năng mất vốn (100%)", obj.cicAmount("group5Count"), obj.cicAmount("group5Amount")),
                    )
                    groups.forEachIndexed { idx, (label, cnt, amt) ->
                        SettingsKeyValueRow(
                            label = label,
                            value = "$cnt HĐ · ${MoneyFormatter.formatVnd(BigDecimal.valueOf(amt))}",
                            showDivider = idx < groups.lastIndex,
                        )
                    }
                }
            }
        },
        confirmButton = {
            TextButton(enabled = !isLoading, onClick = onDismiss) {
                Text("Đóng", fontWeight = FontWeight.Bold)
            }
        },
        dismissButton = {
            TextButton(enabled = !isLoading, onClick = onRefresh) {
                Text("Làm mới")
            }
        },
    )
}

private sealed interface LoanAuthAction {
    val amountVnd: Long
    data class RepayTerm(val termNumber: Int, override val amountVnd: Long) : LoanAuthAction
    data class Settle(override val amountVnd: Long) : LoanAuthAction
}
