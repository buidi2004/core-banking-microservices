package com.senhong.bank.nativeapp.feature.finance

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import com.senhong.bank.core.data.api.SavingsAccountDto
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.SavingsRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.ekyc.PaymentAuthCoordinatorDialog
import kotlinx.coroutines.launch
import java.math.BigDecimal

@Composable
fun SavingsDetailScreen(
    accountId: String,
    dailySpentVnd: Long = 0L,
    savingsRepository: SavingsRepository,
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

    var account by remember { mutableStateOf<SavingsAccountDto?>(null) }
    var isLoading by remember { mutableStateOf(true) }
    var isSubmitting by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }
    var showPartialDialog by rememberSaveable { mutableStateOf(false) }
    var partialInput by rememberSaveable { mutableStateOf("500000") }
    var pendingAuthAction by remember { mutableStateOf<SavingsAuthAction?>(null) }

    fun reload() {
        scope.launch {
            isLoading = true
            when (val res = savingsRepository.getSavingsDetail(accountId)) {
                is AppResult.Success -> account = res.data
                is AppResult.Failure -> feedback = res.error.message
            }
            isLoading = false
        }
    }

    LaunchedEffect(accountId) { reload() }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFFAF9F6))
            .navigationBarsPadding()
            .imePadding(),
    ) {
        SenInnerTopBar(
            title = "Chi Tiết Sổ Tiết Kiệm",
            subtitle = account?.accountNumber,
            onBack = onBack,
        )

        if (isLoading && account == null) {
            Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                CircularProgressIndicator(color = tokens.brandPrimary)
            }
        } else {
            Column(
                modifier = Modifier
                    .weight(1f)
                    .verticalScroll(rememberScrollState())
                    .padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(14.dp),
            ) {
                account?.let { acc ->
                    val principal = BigDecimal.valueOf(acc.resolvedPrincipal)
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Text(acc.resolvedName, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                            Text(
                                text = MoneyFormatter.formatVnd(principal),
                                style = MaterialTheme.typography.headlineMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                color = tokens.brandPrimary,
                            )
                            SettingsKeyValueRow("Số sổ", acc.accountNumber ?: acc.id)
                            SettingsKeyValueRow("Trạng thái", acc.status)
                            SettingsKeyValueRow("Kỳ hạn", "${acc.termMonths} tháng")
                            SettingsKeyValueRow("Lãi suất", "${acc.interestRate}%/năm")
                            acc.expectedInterest?.let {
                                SettingsKeyValueRow("Tiền lãi dự kiến cuối kỳ", MoneyFormatter.formatVnd(BigDecimal.valueOf(it)))
                            }
                            acc.accruedInterest?.let {
                                SettingsKeyValueRow("Lãi dự thu hiện tại", MoneyFormatter.formatVnd(BigDecimal.valueOf(it)))
                            }
                            acc.startDate?.takeIf { it.isNotBlank() }?.let {
                                SettingsKeyValueRow("Ngày mở sổ", it.take(10))
                            }
                            acc.maturityDate?.takeIf { it.isNotBlank() }?.let {
                                SettingsKeyValueRow("Ngày đáo hạn", it.take(10), showDivider = false)
                            }
                        }
                    }

                    if (acc.status.equals("ACTIVE", ignoreCase = true)) {
                        SenActionButton(
                            text = "Rút gốc một phần (từ 100.000đ)",
                            secondary = true,
                            loading = isSubmitting,
                            onClick = { showPartialDialog = true },
                            modifier = Modifier.fillMaxWidth(),
                        )
                        SenActionButton(
                            text = "Tất toán toàn bộ sổ tiết kiệm",
                            loading = isSubmitting,
                            onClick = { pendingAuthAction = SavingsAuthAction.Settle(acc.resolvedPrincipal.toLong()) },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }

                feedback?.let { msg ->
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Text(msg, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText, modifier = Modifier.padding(14.dp))
                    }
                }
                Spacer(modifier = Modifier.height(16.dp))
            }
        }
    }

    if (showPartialDialog) {
        AlertDialog(
            onDismissRequest = { showPartialDialog = false },
            title = { Text("Rút gốc một phần", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Số tiền rút tối thiểu 100.000 đ. Phần gốc còn lại tiếp tục sinh lãi theo kỳ hạn hiện tại.", style = MaterialTheme.typography.bodySmall)
                    OutlinedTextField(
                        value = partialInput,
                        onValueChange = { partialInput = it.filter { c -> c.isDigit() }.take(12) },
                        label = { Text("Số tiền muốn rút (VND)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        val amt = partialInput.toLongOrNull() ?: 0L
                        if (amt < 100_000L) {
                            Toast.makeText(context, "Số tiền rút tối thiểu là 100.000đ", Toast.LENGTH_SHORT).show()
                        } else {
                            showPartialDialog = false
                            pendingAuthAction = SavingsAuthAction.PartialWithdraw(amt)
                        }
                    },
                ) {
                    Text("Tiếp tục xác thực PIN", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showPartialDialog = false }) { Text("Hủy") }
            },
        )
    }

    val act = pendingAuthAction
    PaymentAuthCoordinatorDialog(
        visible = act != null,
        amountVnd = act?.amountVnd ?: 0L,
        dailySpentVnd = dailySpentVnd,
        summaryText = when (act) {
            is SavingsAuthAction.PartialWithdraw -> "Rút một phần sổ tiết kiệm · ${MoneyFormatter.formatVnd(BigDecimal(act.amountVnd))}"
            is SavingsAuthAction.Settle -> "Tất toán sổ tiết kiệm · ${MoneyFormatter.formatVnd(BigDecimal(act.amountVnd))}"
            null -> ""
        },
        requireFaceCheck = false,
        ekycAiRepository = ekycAiRepository,
        transferRepository = transferRepository,
        deviceId = deviceId,
        onForgotPin = onForgotPin,
        onDismiss = { pendingAuthAction = null },
        onAuthorized = { pinToken, _ ->
            val current = act ?: return@PaymentAuthCoordinatorDialog
            pendingAuthAction = null
            scope.launch {
                isSubmitting = true
                feedback = null
                when (current) {
                    is SavingsAuthAction.PartialWithdraw -> {
                        when (val res = savingsRepository.withdrawPartial(accountId, BigDecimal(current.amountVnd), pinToken)) {
                            is AppResult.Success -> {
                                Toast.makeText(context, "Rút gốc một phần thành công!", Toast.LENGTH_SHORT).show()
                                onBalanceChanged()
                                reload()
                            }
                            is AppResult.Failure -> feedback = res.error.message
                        }
                    }
                    is SavingsAuthAction.Settle -> {
                        when (val res = savingsRepository.settleSavings(accountId, pinToken)) {
                            is AppResult.Success -> {
                                Toast.makeText(context, "Tất toán sổ tiết kiệm thành công!", Toast.LENGTH_SHORT).show()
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
}

private sealed interface SavingsAuthAction {
    val amountVnd: Long
    data class PartialWithdraw(override val amountVnd: Long) : SavingsAuthAction
    data class Settle(override val amountVnd: Long) : SavingsAuthAction
}
