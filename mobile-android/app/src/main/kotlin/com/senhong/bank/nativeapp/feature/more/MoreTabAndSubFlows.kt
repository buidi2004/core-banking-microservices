package com.senhong.bank.nativeapp.feature.more

import android.content.ClipData
import android.content.ClipboardManager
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CardGiftcard
import androidx.compose.material.icons.outlined.ChevronRight
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.NotificationsActive
import androidx.compose.material.icons.rounded.Sms
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.automirrored.rounded.VolumeUp
import androidx.compose.material3.AlertDialog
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
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.BankAccountDto
import com.senhong.bank.core.data.api.BankDirectoryEntryDto
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.NotificationRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.data.repository.doubleOrNull
import com.senhong.bank.core.data.repository.intOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.BankingFlowScaffold
import com.senhong.bank.core.designsystem.kits.GlassSearchBar
import com.senhong.bank.core.designsystem.kits.GlassSettingsScaffold
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SettingsSectionCard
import com.senhong.bank.core.designsystem.kits.SettingsToggleRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.AppPreferences
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.intOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.math.BigDecimal

private fun bankIconForCode(bankCode: String): String = when (bankCode.uppercase()) {
    "VCB", "VIETCOMBANK" -> "icons/bank_vcb.png"
    "TCB", "TECHCOMBANK" -> "icons/bank_tcb.png"
    "MB", "MBB", "MBBANK" -> "icons/bank_mb.png"
    "AGR", "AGRIBANK" -> "icons/bank_agri.png"
    else -> "icons/bank_vcb.png"
}

private fun bankFullNameForCode(bankCode: String): String = when (bankCode.uppercase()) {
    "VCB" -> "Vietcombank"
    "TCB" -> "Techcombank"
    "MB", "MBB" -> "MB Bank"
    "AGRIBANK", "AGR" -> "Agribank"
    "BIDV" -> "BIDV"
    "ACB" -> "ACB"
    "VPB" -> "VPBank"
    "TPB" -> "TPBank"
    else -> bankCode
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BankCardsScreen(
    repository: ProfileSupportRepository,
    session: UserSession,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var accounts by remember { mutableStateOf<List<BankAccountDto>>(emptyList()) }
    var banks by remember { mutableStateOf<List<BankDirectoryEntryDto>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var loadingBanks by remember { mutableStateOf(true) }
    var showLinkSheet by remember { mutableStateOf(false) }
    var selectedBankCode by rememberSaveable { mutableStateOf("VCB") }
    var accountNumberInput by remember { mutableStateOf("") }
    var holderNameInput by remember { mutableStateOf(session.fullName.uppercase()) }
    var setAsDefault by remember { mutableStateOf(false) }
    var linking by remember { mutableStateOf(false) }
    var actionTarget by remember { mutableStateOf<BankAccountDto?>(null) }
    var confirmUnlinkTarget by remember { mutableStateOf<BankAccountDto?>(null) }

    suspend fun reloadAccounts() {
        loading = true
        when (val res = repository.getBankAccounts()) {
            is AppResult.Success -> accounts = res.data
            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
        }
        loading = false
    }

    LaunchedEffect(Unit) {
        reloadAccounts()
        when (val res = repository.getBanks()) {
            is AppResult.Success -> {
                banks = res.data
                res.data.firstOrNull()?.code?.takeIf { it.isNotBlank() }?.let { selectedBankCode = it }
            }
            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
        }
        loadingBanks = false
    }

    GlassSettingsScaffold(title = "Ngân hàng liên kết", onBack = onBack) {
        item {
            SenActionButton(
                text = "+ Liên kết tài khoản ngân hàng mới",
                onClick = { showLinkSheet = true },
                modifier = Modifier.fillMaxWidth(),
            )
        }
        if (loading) {
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Text(
                        text = "Đang tải danh sách ngân hàng liên kết...",
                        style = MaterialTheme.typography.bodyMedium,
                        color = tokens.textSecondary,
                        modifier = Modifier.padding(16.dp),
                    )
                }
            }
        } else if (accounts.isEmpty()) {
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Chưa có tài khoản ngân hàng liên kết", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                        Text("Liên kết tài khoản nội địa để nạp rút nhanh 24/7 qua Napas & VietQR.", style = MaterialTheme.typography.bodySmall, color = tokens.textSecondary)
                    }
                }
            }
        } else {
            accounts.forEach { acc ->
                item(key = acc.id) {
                    val displayBank = acc.bankName?.takeIf { it.isNotBlank() } ?: bankFullNameForCode(acc.bankCode)
                    val maskedAcc = if (acc.accountNumber.length > 4) "**** ${acc.accountNumber.takeLast(4)}" else acc.accountNumber
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { actionTarget = acc }
                                .padding(14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            SenAssetImage(
                                relativePath = bankIconForCode(acc.bankCode),
                                contentDescription = displayBank,
                                contentScale = ContentScale.Fit,
                                modifier = Modifier.size(40.dp).clip(RoundedCornerShape(10.dp)),
                            )
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                    Text(displayBank, style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                                    if (acc.isDefault) {
                                        Text(
                                            text = "Mặc định",
                                            fontSize = 10.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = Color(0xFF047857),
                                            modifier = Modifier
                                                .clip(CircleShape)
                                                .background(Color(0xFFD1FAE5))
                                                .padding(horizontal = 7.dp, vertical = 2.dp),
                                        )
                                    }
                                }
                                Text(
                                    text = "$maskedAcc · ${acc.accountHolderName ?: session.fullName.uppercase()}",
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                                    color = tokens.textSecondary,
                                )
                            }
                            Icon(Icons.Outlined.ChevronRight, contentDescription = null, tint = tokens.textSecondary)
                        }
                    }
                }
            }
        }
    }

    if (showLinkSheet) {
        val bankChoices = banks.mapNotNull { it.code.takeIf { code -> code.isNotBlank() } }.distinct()
        ModalBottomSheet(
            onDismissRequest = { showLinkSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Liên kết tài khoản ngân hàng", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                if (loadingBanks) {
                    Text("Đang tải danh sách ngân hàng...", fontSize = 12.sp, color = tokens.textSecondary)
                } else if (bankChoices.isEmpty()) {
                    Text("Chưa tải được danh sách ngân hàng. Vui lòng đóng và mở lại.", fontSize = 12.sp, color = Color(0xFFB91C1C))
                } else {
                    bankChoices.chunked(4).forEach { rowCodes ->
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                            rowCodes.forEach { code ->
                                val active = selectedBankCode == code
                                val displayName = banks.firstOrNull { it.code == code }?.shortName?.takeIf { it.isNotBlank() } ?: code
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                        .clickable { selectedBankCode = code }
                                        .padding(vertical = 8.dp),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(displayName, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else tokens.buttonSecondaryFg)
                                }
                            }
                            repeat(4 - rowCodes.size) { Spacer(modifier = Modifier.weight(1f)) }
                        }
                    }
                }
                OutlinedTextField(
                    value = accountNumberInput,
                    onValueChange = { accountNumberInput = it.filter { ch -> ch.isDigit() || ch.isLetter() } },
                    label = { Text("Số tài khoản ngân hàng") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = holderNameInput,
                    onValueChange = { holderNameInput = it.uppercase() },
                    label = { Text("Họ tên chủ tài khoản") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text("Đặt làm tài khoản mặc định", fontSize = 13.5.sp, color = tokens.textPrimary)
                    Switch(checked = setAsDefault, onCheckedChange = { setAsDefault = it })
                }
                SenActionButton(
                    text = "Xác nhận liên kết",
                    enabled = !loadingBanks && bankChoices.isNotEmpty() && accountNumberInput.trim().length >= 6 && holderNameInput.trim().isNotBlank(),
                    loading = linking,
                    onClick = {
                        scope.launch {
                            linking = true
                            when (val res = repository.linkBankAccount(selectedBankCode, accountNumberInput, holderNameInput, setAsDefault)) {
                                is AppResult.Success -> {
                                    showLinkSheet = false
                                    accountNumberInput = ""
                                    Toast.makeText(context, "Liên kết tài khoản ngân hàng thành công!", Toast.LENGTH_SHORT).show()
                                    reloadAccounts()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                            linking = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    actionTarget?.let { acc ->
        ModalBottomSheet(
            onDismissRequest = { actionTarget = null },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Text(
                    text = "${acc.bankName ?: bankFullNameForCode(acc.bankCode)} (${acc.accountNumber})",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                )
                if (!acc.isDefault) {
                    SenActionButton(
                        text = "Đặt làm tài khoản mặc định",
                        secondary = true,
                        onClick = {
                            actionTarget = null
                            scope.launch {
                                when (val res = repository.setDefaultBankAccount(acc.id)) {
                                    is AppResult.Success -> {
                                        Toast.makeText(context, "Đã đặt làm tài khoản mặc định", Toast.LENGTH_SHORT).show()
                                        reloadAccounts()
                                    }
                                    is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                                }
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                TextButton(
                    onClick = {
                        actionTarget = null
                        confirmUnlinkTarget = acc
                    },
                    modifier = Modifier.fillMaxWidth(),
                ) {
                    Text("Hủy liên kết tài khoản này", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
                Spacer(modifier = Modifier.height(8.dp))
            }
        }
    }

    confirmUnlinkTarget?.let { target ->
        AlertDialog(
            onDismissRequest = { confirmUnlinkTarget = null },
            title = { Text("Xác nhận hủy liên kết", fontWeight = FontWeight.Bold) },
            text = { Text("Bạn muốn hủy liên kết ${target.bankName ?: target.bankCode} (${target.accountNumber})?") },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirmUnlinkTarget = null
                        scope.launch {
                            when (val res = repository.unlinkBankAccount(target.id)) {
                                is AppResult.Success -> {
                                    Toast.makeText(context, "Đã hủy liên kết tài khoản", Toast.LENGTH_SHORT).show()
                                    reloadAccounts()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                        }
                    },
                ) {
                    Text("Hủy liên kết", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = { TextButton(onClick = { confirmUnlinkTarget = null }) { Text("Đóng") } },
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BeneficiariesScreen(
    transferRepository: TransferRepository,
    onSelectRecipientPhone: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var beneficiaries by remember { mutableStateOf<List<BeneficiaryItem>>(emptyList()) }
    var loading by remember { mutableStateOf(true) }
    var searchKeyword by rememberSaveable { mutableStateOf("") }
    var showAddSheet by remember { mutableStateOf(false) }
    var nicknameInput by remember { mutableStateOf("") }
    var accountInput by remember { mutableStateOf("") }
    var bankInput by remember { mutableStateOf("SENHONG") }
    var submittingAdd by remember { mutableStateOf(false) }
    var confirmDeleteTarget by remember { mutableStateOf<BeneficiaryItem?>(null) }

    suspend fun reloadBeneficiaries() {
        loading = true
        when (val res = transferRepository.getBeneficiaries()) {
            is AppResult.Success -> beneficiaries = res.data
            is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
        }
        loading = false
    }

    LaunchedEffect(Unit) { reloadBeneficiaries() }

    val filtered = remember(beneficiaries, searchKeyword) {
        if (searchKeyword.isBlank()) beneficiaries
        else beneficiaries.filter {
            it.name.contains(searchKeyword, ignoreCase = true) ||
                it.accountNumber.contains(searchKeyword, ignoreCase = true) ||
                it.bankCode.contains(searchKeyword, ignoreCase = true)
        }
    }

    GlassSettingsScaffold(title = "Danh bạ người thụ hưởng", onBack = onBack) {
        item {
            GlassSearchBar(
                query = searchKeyword,
                onQueryChange = { searchKeyword = it },
                placeholder = "Tìm tên, số tài khoản hoặc SĐT thụ hưởng...",
            )
        }
        item {
            SenActionButton(
                text = "+ Thêm người thụ hưởng mới",
                onClick = { showAddSheet = true },
                modifier = Modifier.fillMaxWidth(),
            )
        }
        if (loading) {
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Text("Đang tải danh bạ người thụ hưởng...", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary, modifier = Modifier.padding(16.dp))
                }
            }
        } else if (filtered.isEmpty()) {
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Text(
                        text = if (beneficiaries.isEmpty()) "Danh bạ người thụ hưởng chưa có mục nào." else "Không tìm thấy người thụ hưởng phù hợp.",
                        style = MaterialTheme.typography.bodyMedium,
                        color = tokens.textSecondary,
                        modifier = Modifier.padding(16.dp),
                    )
                }
            }
        } else {
            filtered.forEach { b ->
                item(key = b.id) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onSelectRecipientPhone(b.accountNumber) }
                                .padding(14.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Column(modifier = Modifier.weight(1f)) {
                                Text(b.name, style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                                Text("${b.accountNumber} · ${b.bankCode}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                            }
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("Chuyển >", style = MaterialTheme.typography.labelLarge, color = tokens.brandPrimary)
                                IconButton(onClick = { confirmDeleteTarget = b }) {
                                    Icon(Icons.Rounded.DeleteOutline, contentDescription = "Xóa", tint = Color(0xFFDC2626))
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showAddSheet) {
        ModalBottomSheet(
            onDismissRequest = { showAddSheet = false },
            containerColor = if (tokens.isDark) Color(0xFF1F090C) else Color.White,
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text("Thêm người thụ hưởng", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                OutlinedTextField(
                    value = nicknameInput,
                    onValueChange = { nicknameInput = it },
                    label = { Text("Tên gợi nhớ / Họ tên") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = accountInput,
                    onValueChange = { accountInput = it },
                    label = { Text("Số tài khoản hoặc SĐT") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = bankInput,
                    onValueChange = { bankInput = it.uppercase() },
                    label = { Text("Mã ngân hàng (SENHONG / VCB / TCB / MB)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                SenActionButton(
                    text = "Lưu người thụ hưởng",
                    enabled = nicknameInput.isNotBlank() && accountInput.isNotBlank(),
                    loading = submittingAdd,
                    onClick = {
                        scope.launch {
                            submittingAdd = true
                            val cleanAcc = accountInput.trim()
                            when (
                                val res = transferRepository.addBeneficiary(
                                    walletId = null,
                                    nickname = nicknameInput.trim(),
                                    accountNumber = cleanAcc,
                                    bankCode = bankInput.trim().ifBlank { "SENHONG" },
                                    name = nicknameInput.trim(),
                                    phoneNumber = if (bankInput.trim().equals("SENHONG", true)) cleanAcc else null,
                                )
                            ) {
                                is AppResult.Success -> {
                                    showAddSheet = false
                                    nicknameInput = ""
                                    accountInput = ""
                                    Toast.makeText(context, "Đã lưu người thụ hưởng", Toast.LENGTH_SHORT).show()
                                    reloadBeneficiaries()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                            submittingAdd = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    confirmDeleteTarget?.let { target ->
        AlertDialog(
            onDismissRequest = { confirmDeleteTarget = null },
            title = { Text("Xóa người thụ hưởng?", fontWeight = FontWeight.Bold) },
            text = { Text("Xóa ${target.name} (${target.accountNumber}) khỏi danh bạ thụ hưởng?") },
            confirmButton = {
                TextButton(
                    onClick = {
                        confirmDeleteTarget = null
                        scope.launch {
                            when (val res = transferRepository.deleteBeneficiary(target.id)) {
                                is AppResult.Success -> {
                                    Toast.makeText(context, "Đã xóa người thụ hưởng", Toast.LENGTH_SHORT).show()
                                    reloadBeneficiaries()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                        }
                    },
                ) {
                    Text("Xóa", color = Color(0xFFDC2626), fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = { TextButton(onClick = { confirmDeleteTarget = null }) { Text("Hủy") } },
        )
    }
}

@Composable
fun ReferralScreen(
    session: UserSession,
    repository: ProfileSupportRepository,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val fallbackCode = "SEN${session.phoneNumber.takeLast(6).ifBlank { "686868" }}"
    var refCode by rememberSaveable { mutableStateOf(fallbackCode) }
    var refMessage by rememberSaveable { mutableStateOf("Nhận ngay 50.000đ cho mỗi lời mời thành công!") }
    var totalInvited by rememberSaveable { mutableIntStateOf(0) }
    var totalEarned by rememberSaveable { mutableStateOf(0L) }
    var applyCodeInput by remember { mutableStateOf("") }
    var applyingCode by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        coroutineScope {
            val codeDeferred = async { repository.getReferralCode() }
            val historyDeferred = async { repository.getReferralHistory() }
            when (val res = codeDeferred.await()) {
                is AppResult.Success -> {
                    res.data.strOrNull("referralCode")?.takeIf { it.isNotBlank() }?.let { refCode = it }
                    res.data.strOrNull("message")?.takeIf { it.isNotBlank() }?.let { refMessage = it }
                }
                is AppResult.Failure -> Unit
            }
            when (val hRes = historyDeferred.await()) {
                is AppResult.Success -> {
                    totalInvited = hRes.data.intOrNull("totalInvited") ?: 0
                    totalEarned = hRes.data.doubleOrNull("totalEarned")?.toLong() ?: 0L
                }
                is AppResult.Failure -> Unit
            }
        }
    }

    BankingFlowScaffold(title = "Giới thiệu bạn bè nhận thưởng", onBack = onBack) {
        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(refMessage, style = MaterialTheme.typography.titleLarge, color = tokens.brandPrimary)
                Text("Chia sẻ mã giới thiệu bên dưới cho bạn bè khi mở tài khoản Sen Hồng Bank.", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary)
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(tokens.buttonSecondaryBg)
                        .padding(16.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(refCode, style = MaterialTheme.typography.headlineSmall.withTabularFigures(), color = tokens.brandPrimary)
                }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text("Đã mời thành công: $totalInvited bạn", style = MaterialTheme.typography.labelMedium.withTabularFigures(), color = tokens.textSecondary)
                    Text(
                        "Thưởng: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(totalEarned))}",
                        style = MaterialTheme.typography.labelMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                        color = tokens.financialCredit,
                    )
                }
                SenActionButton(
                    text = "Sao chép mã giới thiệu",
                    onClick = {
                        val cm = context.getSystemService(ClipboardManager::class.java)
                        cm?.setPrimaryClip(ClipData.newPlainText("Referral", refCode))
                        Toast.makeText(context, "Đã sao chép mã $refCode", Toast.LENGTH_SHORT).show()
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
        Spacer(modifier = Modifier.height(12.dp))
        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Nhập mã giới thiệu từ bạn bè", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                OutlinedTextField(
                    value = applyCodeInput,
                    onValueChange = { applyCodeInput = it.uppercase() },
                    label = { Text("Mã giới thiệu (VD: SEN123456)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                SenActionButton(
                    text = "Áp dụng mã giới thiệu",
                    secondary = true,
                    enabled = applyCodeInput.trim().length >= 4,
                    loading = applyingCode,
                    onClick = {
                        scope.launch {
                            applyingCode = true
                            when (val res = repository.applyReferralCode(applyCodeInput)) {
                                is AppResult.Success -> {
                                    applyCodeInput = ""
                                    Toast.makeText(context, "Áp dụng mã giới thiệu thành công!", Toast.LENGTH_SHORT).show()
                                }
                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                            }
                            applyingCode = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
            }
        }
    }
}

@Composable
fun NotificationSettingsScreen(
    appPrefs: AppPreferences,
    notificationRepository: NotificationRepository,
    onBack: () -> Unit,
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var ottBalance by rememberSaveable { mutableStateOf(appPrefs.notifTransactionEnabled) }
    var tingTingSound by rememberSaveable { mutableStateOf(appPrefs.notifTingTingSoundEnabled) }
    var smsBanking by rememberSaveable { mutableStateOf(appPrefs.notifSmsEnabled) }
    var promoPush by rememberSaveable { mutableStateOf(appPrefs.notifPromoEnabled) }

    LaunchedEffect(Unit) {
        when (val res = notificationRepository.getSettings()) {
            is AppResult.Success -> {
                ottBalance = res.data.transactionEnabled
                promoPush = res.data.promoEnabled
                appPrefs.notifTransactionEnabled = res.data.transactionEnabled
                appPrefs.notifPromoEnabled = res.data.promoEnabled
            }
            is AppResult.Failure -> Unit
        }
    }

    fun syncRemoteSettings(nextTx: Boolean, nextPromo: Boolean, prevTx: Boolean, prevPromo: Boolean) {
        ottBalance = nextTx
        promoPush = nextPromo
        appPrefs.notifTransactionEnabled = nextTx
        appPrefs.notifPromoEnabled = nextPromo
        scope.launch {
            when (val res = notificationRepository.updateSettings(transactionEnabled = nextTx, promoEnabled = nextPromo)) {
                is AppResult.Success -> Toast.makeText(context, "Đã lưu cài đặt thông báo", Toast.LENGTH_SHORT).show()
                is AppResult.Failure -> {
                    ottBalance = prevTx
                    promoPush = prevPromo
                    appPrefs.notifTransactionEnabled = prevTx
                    appPrefs.notifPromoEnabled = prevPromo
                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    GlassSettingsScaffold(title = "Cài đặt thông báo & Ting Ting", onBack = onBack) {
        item {
            SettingsSectionCard(title = "Biến động số dư & Âm thanh") {
                SettingsToggleRow(
                    icon = Icons.Rounded.NotificationsActive,
                    title = "Thông báo OTT miễn phí",
                    subtitle = "Nhận biến động số dư tức thì qua STOMP/FCM",
                    checked = ottBalance,
                ) { next ->
                    syncRemoteSettings(nextTx = next, nextPromo = promoPush, prevTx = ottBalance, prevPromo = promoPush)
                }
                SettingsToggleRow(
                    icon = Icons.AutoMirrored.Rounded.VolumeUp,
                    title = "Chuông Ting Ting khi nhận tiền",
                    subtitle = "Phát âm thanh báo có tài khoản",
                    checked = tingTingSound,
                ) {
                    tingTingSound = it
                    appPrefs.notifTingTingSoundEnabled = it
                }
                SettingsToggleRow(
                    icon = Icons.Rounded.Sms,
                    title = "SMS Banking truyền thống",
                    subtitle = "Nhận tin nhắn SMS qua nhà mạng",
                    checked = smsBanking,
                ) {
                    smsBanking = it
                    appPrefs.notifSmsEnabled = it
                }
                SettingsToggleRow(
                    icon = Icons.Outlined.CardGiftcard,
                    title = "Thông báo Ưu đãi & Khuyến mãi",
                    subtitle = "Voucher và sự kiện mới",
                    checked = promoPush,
                ) { next ->
                    syncRemoteSettings(nextTx = ottBalance, nextPromo = next, prevTx = ottBalance, prevPromo = promoPush)
                }
            }
        }
    }
}
