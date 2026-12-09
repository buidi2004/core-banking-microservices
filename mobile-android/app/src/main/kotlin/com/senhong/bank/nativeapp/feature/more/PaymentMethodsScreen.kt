package com.senhong.bank.nativeapp.feature.more

import android.widget.Toast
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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.FundingSourceDto
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.BankingFlowScaffold
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.launch
import java.math.BigDecimal

private val LINKABLE_BANKS = listOf(
    "VCB" to "Vietcombank",
    "TCB" to "Techcombank",
    "MB" to "MB Bank",
    "ACB" to "ACB",
    "BIDV" to "BIDV",
    "VPB" to "VPBank",
    "AGR" to "Agribank",
)

/**
 * Quản lý Nguồn tiền & Phương thức thanh toán (`/api/v1/funding-sources`)
 * đồng bộ với `payment_methods_screen.dart` bên Flutter.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PaymentMethodsScreen(
    repository: ProfileSupportRepository,
    session: UserSession,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var sources by remember { mutableStateOf<List<FundingSourceDto>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    var showLinkSheet by rememberSaveable { mutableStateOf(false) }
    var selectedBank by rememberSaveable { mutableStateOf("VCB") }
    var accountNumber by rememberSaveable { mutableStateOf("") }
    var holderName by rememberSaveable { mutableStateOf(session.fullName.uppercase()) }
    var isDefault by rememberSaveable { mutableStateOf(false) }
    var isLinking by remember { mutableStateOf(false) }
    var pendingDelete by remember { mutableStateOf<FundingSourceDto?>(null) }

    suspend fun loadSources() {
        isLoading = true
        when (val res = repository.getFundingSources()) {
            is AppResult.Success -> sources = res.data
            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
        }
        isLoading = false
    }

    LaunchedEffect(Unit) { loadSources() }

    BankingFlowScaffold(
        title = "Nguồn tiền & Thanh toán",
        onBack = onBack,
    ) {
        LazyColumn(
            modifier = Modifier
                .fillMaxSize()
                .imePadding(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(key = "add_action") {
                SenActionButton(
                    text = "+ Liên kết nguồn tiền ngân hàng",
                    onClick = { showLinkSheet = true },
                    modifier = Modifier.fillMaxWidth(),
                )
            }

            if (isLoading) {
                item(key = "loading") {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Row(
                            modifier = Modifier.padding(18.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            CircularProgressIndicator(modifier = Modifier.size(20.dp), color = tokens.brandPrimary)
                            Text("Đang tải danh sách nguồn tiền...", color = tokens.textSecondary)
                        }
                    }
                }
            } else if (sources.isEmpty()) {
                item(key = "empty") {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Text("Chưa có nguồn tiền khả dụng", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                            Text("Hãy liên kết tài khoản ngân hàng nội địa để nạp/rút và thanh toán hóa đơn tức thì.", style = MaterialTheme.typography.bodySmall, color = tokens.textSecondary)
                        }
                    }
                }
            } else {
                items(sources, key = { it.id.ifBlank { "${it.sourceType}_${it.maskedNumber}" } }) { src ->
                    val isWallet = src.sourceType.equals("WALLET", ignoreCase = true)
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(44.dp)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(tokens.brandPrimary.copy(alpha = 0.12f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = if (isWallet) Icons.Rounded.AccountBalanceWallet else Icons.Rounded.AccountBalance,
                                    contentDescription = null,
                                    tint = tokens.brandPrimary,
                                )
                            }
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(
                                        text = src.label.ifBlank { if (isWallet) "Ví Sen Hồng" else (src.bankCode ?: "Ngân hàng liên kết") },
                                        style = MaterialTheme.typography.titleSmall,
                                        color = tokens.textPrimary,
                                    )
                                    if (src.isDefault) {
                                        Box(
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(Color(0xFFD1FAE5))
                                                .padding(horizontal = 8.dp, vertical = 2.dp),
                                        ) {
                                            Text("Mặc định", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                                        }
                                    }
                                }
                                Text(
                                    text = src.maskedNumber.ifBlank { "—" },
                                    style = MaterialTheme.typography.bodySmall.withTabularFigures(),
                                    color = tokens.textSecondary,
                                )
                                src.balance?.let { bal ->
                                    Text(
                                        text = "Số dư: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(bal))}",
                                        style = MaterialTheme.typography.labelMedium.withTabularFigures(),
                                        color = tokens.brandPrimary,
                                    )
                                }
                            }
                            if (!isWallet && src.id.isNotBlank()) {
                                IconButton(onClick = { pendingDelete = src }) {
                                    Icon(
                                        imageVector = Icons.Rounded.DeleteOutline,
                                        contentDescription = "Hủy liên kết",
                                        tint = Color(0xFFDC2626),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            item(key = "spacer") { Spacer(modifier = Modifier.height(24.dp)) }
        }
    }

    pendingDelete?.let { target ->
        AlertDialog(
            onDismissRequest = { pendingDelete = null },
            title = { Text("Hủy liên kết nguồn tiền?") },
            text = { Text("Bạn muốn hủy liên kết ${target.label} (${target.maskedNumber}) khỏi Ví Sen Hồng?") },
            confirmButton = {
                TextButton(onClick = {
                    val item = target
                    pendingDelete = null
                    scope.launch {
                        when (val res = repository.removeFundingSource(item.id)) {
                            is AppResult.Success -> {
                                Toast.makeText(context, "Đã hủy liên kết nguồn tiền", Toast.LENGTH_SHORT).show()
                                loadSources()
                            }
                            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                        }
                    }
                }) {
                    Text("Hủy liên kết", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { pendingDelete = null }) { Text("Đóng") }
            },
        )
    }

    if (showLinkSheet) {
        ModalBottomSheet(onDismissRequest = { if (!isLinking) showLinkSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp)
                    .padding(bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text("Liên kết tài khoản ngân hàng mới", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    items(LINKABLE_BANKS, key = { it.first }) { (code, name) ->
                        val active = selectedBank == code
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(if (active) tokens.brandPrimary else tokens.buttonSecondaryBg)
                                .border(0.6.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(12.dp))
                                .clickable { selectedBank = code }
                                .padding(horizontal = 12.dp, vertical = 8.dp),
                        ) {
                            Text(
                                text = "$code • $name",
                                style = MaterialTheme.typography.labelMedium,
                                color = if (active) Color.White else tokens.textPrimary,
                            )
                        }
                    }
                }
                OutlinedTextField(
                    value = accountNumber,
                    onValueChange = { accountNumber = it.filter { ch -> ch.isLetterOrDigit() } },
                    label = { Text("Số tài khoản ngân hàng") },
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = holderName,
                    onValueChange = { holderName = it.uppercase() },
                    label = { Text("Tên chủ tài khoản (Không dấu)") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("Đặt làm nguồn thanh toán mặc định", style = MaterialTheme.typography.bodyMedium, color = tokens.textPrimary)
                    Switch(checked = isDefault, onCheckedChange = { isDefault = it })
                }
                SenActionButton(
                    text = if (isLinking) "Đang liên kết..." else "Xác nhận liên kết",
                    loading = isLinking,
                    enabled = accountNumber.length >= 6 && holderName.isNotBlank() && !isLinking,
                    onClick = {
                        scope.launch {
                            isLinking = true
                            when (
                                val res = repository.linkFundingSource(
                                    bankCode = selectedBank,
                                    accountNumber = accountNumber.trim(),
                                    accountHolderName = holderName.trim(),
                                    isDefault = isDefault,
                                )
                            ) {
                                is AppResult.Success -> {
                                    Toast.makeText(context, "Liên kết $selectedBank thành công!", Toast.LENGTH_SHORT).show()
                                    accountNumber = ""
                                    showLinkSheet = false
                                    loadSources()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                            isLinking = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}
