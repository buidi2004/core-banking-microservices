package com.senhong.bank.nativeapp.feature.flows

import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.widget.Toast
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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AccountBalanceWallet
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.LockClock
import androidx.compose.material.icons.rounded.PersonAdd
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.QrCodeScanner
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.senhong.bank.core.data.api.BankAccountDto
import com.senhong.bank.core.data.api.FxQuoteDto
import com.senhong.bank.core.data.api.FxRateDto
import com.senhong.bank.core.data.api.SwiftTransferDto
import com.senhong.bank.core.data.api.SwiftTransferRequestDto
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.BillRepository
import com.senhong.bank.core.data.repository.DepositWithdrawResult
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.RealQrCodeImage
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.components.generateQrBitmap
import com.senhong.bank.core.designsystem.kits.BankingFlowScaffold
import com.senhong.bank.core.designsystem.kits.BankingReceiptCard
import com.senhong.bank.core.designsystem.kits.QuickAmountChips
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.core.model.TransactionEntity
import com.senhong.bank.nativeapp.feature.ekyc.PaymentAuthCoordinatorDialog
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import java.math.BigDecimal

/**
 * Màn Nạp / Rút tiền thật kết nối `POST /wallets/deposit` & `POST /wallets/withdraw`
 * cùng chọn ngân hàng liên kết, lịch sử gần đây và xác thực PIN + QĐ 2345.
 */
@Composable
fun DepositWithdrawScreen(
    isDeposit: Boolean,
    walletAccountNumber: String,
    walletId: String = "",
    walletBalance: BigDecimal = BigDecimal.ZERO,
    dailySpentVnd: Long = 0L,
    walletRepository: WalletRepository? = null,
    profileSupportRepository: ProfileSupportRepository? = null,
    transferRepository: TransferRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    deviceId: String = "",
    onOpenBankAccounts: () -> Unit = {},
    onForgotPin: () -> Unit = {},
    onBalanceChanged: () -> Unit = {},
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var amountInput by rememberSaveable { mutableStateOf("500000") }
    var bankAccounts by remember { mutableStateOf<List<BankAccountDto>>(emptyList()) }
    var selectedBankId by rememberSaveable { mutableStateOf<String?>(null) }
    var recentTx by remember { mutableStateOf<List<TransactionEntity>>(emptyList()) }
    var isLoading by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }
    var receipt by remember { mutableStateOf<DepositWithdrawResult?>(null) }
    var pendingWithdrawAmount by remember { mutableStateOf<BigDecimal?>(null) }

    fun loadData() {
        scope.launch {
            coroutineScope {
                val banksDef = async { profileSupportRepository?.getBankAccounts() }
                val txDef = async {
                    if (walletRepository != null && walletId.isNotBlank()) {
                        walletRepository.getTransactionsPage(
                            walletId = walletId,
                            type = if (isDeposit) "DEPOSIT" else "WITHDRAWAL",
                            size = 5,
                        )
                    } else null
                }
                when (val bRes = banksDef.await()) {
                    is AppResult.Success -> {
                        bankAccounts = bRes.data
                        if (selectedBankId == null) {
                            selectedBankId = bRes.data.firstOrNull { it.isDefault }?.id ?: bRes.data.firstOrNull()?.id
                        }
                    }
                    else -> Unit
                }
                when (val tRes = txDef.await()) {
                    is AppResult.Success -> recentTx = tRes.data.items
                    else -> Unit
                }
            }
        }
    }

    LaunchedEffect(walletId, isDeposit) { loadData() }

    BankingFlowScaffold(
        title = if (isDeposit) "Nạp Tiền Vào Ví" else "Rút Tiền Về Ngân Hàng",
        onBack = onBack,
    ) {
        val doneReceipt = receipt
        if (doneReceipt != null) {
            BankingReceiptCard(
                title = if (isDeposit) "Nạp tiền vào ví thành công" else "Rút tiền thành công",
                amount = doneReceipt.amount,
                details = buildList {
                    add("Mã giao dịch" to (doneReceipt.transactionCode ?: doneReceipt.transactionId))
                    add("Tài khoản ví" to walletAccountNumber)
                    val bankLabel = bankAccounts.firstOrNull { it.id == selectedBankId }
                        ?.let { "${it.bankName ?: it.bankCode} (${it.accountNumber})" }
                        ?: "Ví Sen Hồng"
                    add("Ngân hàng liên kết" to bankLabel)
                    doneReceipt.balanceAfter?.let { add("Số dư sau GD" to MoneyFormatter.formatVnd(it)) }
                    add("Trạng thái" to doneReceipt.status)
                },
                onDone = onBack,
            )
        } else {
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(
                        text = "Số dư ví khả dụng: ${MoneyFormatter.formatVnd(walletBalance)}",
                        style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                        color = tokens.brandPrimary,
                    )
                    OutlinedTextField(
                        value = amountInput,
                        onValueChange = { amountInput = it.filter { c -> c.isDigit() }.take(12) },
                        label = { Text("Số tiền (VND)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    QuickAmountChips(onSelect = { amountInput = it })

                    Text(
                        text = if (isDeposit) "Nguồn tiền nạp" else "Tài khoản ngân hàng nhận tiền",
                        style = MaterialTheme.typography.labelLarge,
                        color = tokens.textPrimary,
                    )
                    if (bankAccounts.isEmpty()) {
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(14.dp))
                                .background(Color(0xFFFFFBEB))
                                .border(0.75.dp, Color(0xFFFCD34D), RoundedCornerShape(14.dp))
                                .clickable(onClick = onOpenBankAccounts)
                                .padding(12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text(
                                text = if (isDeposit) "Bạn có thể nạp qua Napas 24/7 hoặc liên kết ngân hàng." else "Cần liên kết tài khoản ngân hàng trước khi rút tiền.",
                                fontSize = 12.sp,
                                color = Color(0xFFB45309),
                                modifier = Modifier.weight(1f),
                            )
                            Text("Liên kết >", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                        }
                    } else {
                        bankAccounts.forEach { acc ->
                            val selected = acc.id == selectedBankId
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (selected) tokens.brandPrimary.copy(alpha = 0.1f) else Color.Transparent)
                                    .border(if (selected) 1.5.dp else 0.75.dp, if (selected) tokens.brandPrimary else tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                                    .clickable { selectedBankId = acc.id }
                                    .padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(10.dp),
                            ) {
                                Icon(Icons.Rounded.AccountBalance, contentDescription = null, tint = tokens.brandPrimary)
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(acc.bankName ?: acc.bankCode, style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                    Text("${acc.accountNumber} · ${acc.accountHolderName.orEmpty()}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                                }
                                if (selected) {
                                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = tokens.brandPrimary)
                                }
                            }
                        }
                    }

                    feedback?.let {
                        Text(it, style = MaterialTheme.typography.bodySmall, color = tokens.financialDebit)
                    }

                    SenActionButton(
                        text = if (isDeposit) "Xác nhận nạp tiền" else "Xác thực PIN & Rút tiền",
                        loading = isLoading,
                        onClick = {
                            val amt = amountInput.toBigDecimalOrNull() ?: BigDecimal.ZERO
                            if (amt < BigDecimal("10000")) {
                                feedback = "Số tiền tối thiểu là 10.000 đ"
                                return@SenActionButton
                            }
                            if (walletRepository == null) {
                                feedback = "Chưa sẵn sàng kết nối ví."
                                return@SenActionButton
                            }
                            if (isDeposit) {
                                scope.launch {
                                    isLoading = true
                                    feedback = null
                                    when (val res = walletRepository.deposit(walletId, amt)) {
                                        is AppResult.Success -> {
                                            receipt = res.data
                                            onBalanceChanged()
                                            loadData()
                                        }
                                        is AppResult.Failure -> feedback = res.error.message
                                    }
                                    isLoading = false
                                }
                            } else {
                                val bankId = selectedBankId
                                if (bankId.isNullOrBlank()) {
                                    feedback = "Vui lòng liên kết & chọn ngân hàng nhận tiền."
                                    return@SenActionButton
                                }
                                if (amt > walletBalance) {
                                    feedback = "Số dư ví khả dụng không đủ."
                                    return@SenActionButton
                                }
                                if (transferRepository != null && ekycAiRepository != null) {
                                    pendingWithdrawAmount = amt
                                } else {
                                    Toast.makeText(context, "Chưa khởi tạo bộ xác thực PIN", Toast.LENGTH_SHORT).show()
                                }
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            if (recentTx.isNotEmpty()) {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text(if (isDeposit) "Lịch sử nạp tiền gần đây" else "Lịch sử rút tiền gần đây", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                        recentTx.forEach { tx ->
                            SettingsKeyValueRow(
                                label = tx.description ?: tx.type,
                                value = MoneyFormatter.formatVnd(tx.amount),
                                showDivider = false,
                            )
                        }
                    }
                }
            }
        }
    }

    val wdAmt = pendingWithdrawAmount
    val chosenBank = selectedBankId
    if (!isDeposit && walletRepository != null && transferRepository != null && ekycAiRepository != null && !chosenBank.isNullOrBlank()) {
        PaymentAuthCoordinatorDialog(
            visible = wdAmt != null,
            amountVnd = wdAmt?.toLong() ?: 0L,
            dailySpentVnd = dailySpentVnd,
            summaryText = wdAmt?.let { "Rút tiền ${MoneyFormatter.formatVnd(it)}" }.orEmpty(),
            ekycAiRepository = ekycAiRepository,
            transferRepository = transferRepository,
            deviceId = deviceId,
            onForgotPin = onForgotPin,
            onDismiss = { pendingWithdrawAmount = null },
            onAuthorized = { pinToken, biometricToken ->
                val amt = wdAmt ?: return@PaymentAuthCoordinatorDialog
                pendingWithdrawAmount = null
                scope.launch {
                    isLoading = true
                    feedback = null
                    when (val res = walletRepository.withdraw(walletId, chosenBank, amt, pinToken, biometricToken)) {
                        is AppResult.Success -> {
                            receipt = res.data
                            onBalanceChanged()
                            loadData()
                        }
                        is AppResult.Failure -> feedback = res.error.message
                    }
                    isLoading = false
                }
            },
        )
    }
}

/**
 * Màn Nạp tiền điện thoại:
 * - Tải danh bạ thật (`GET /beneficiaries`), lịch sử nạp ĐT (`GET /transactions?type=TOPUP`),
 * - Chuyển tab Gói cước Data -> `onOpenDataTopup()`,
 * - Xác thực PIN + QĐ 2345 trước khi gọi `POST /bills/topup`.
 */
@Composable
fun PhoneTopupScreen(
    walletId: String,
    defaultPhone: String,
    billRepository: BillRepository,
    dailySpentVnd: Long = 0L,
    transferRepository: TransferRepository? = null,
    walletRepository: WalletRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    deviceId: String = "",
    onOpenDataTopup: () -> Unit = {},
    onForgotPin: () -> Unit = {},
    onBack: () -> Unit,
    onSuccess: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val scope = rememberCoroutineScope()
    var modeIdx by rememberSaveable { mutableIntStateOf(0) }
    var carrier by rememberSaveable { mutableStateOf("Viettel") }
    var phone by rememberSaveable { mutableStateOf(defaultPhone) }
    var selectedDenom by rememberSaveable { mutableStateOf("100000") }
    var beneficiaries by remember { mutableStateOf<List<BeneficiaryItem>>(emptyList()) }
    var recentTopups by remember { mutableStateOf<List<TransactionEntity>>(emptyList()) }
    var isLoading by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }
    var done by rememberSaveable { mutableStateOf(false) }
    var pendingAuth by remember { mutableStateOf(false) }

    LaunchedEffect(walletId) {
        coroutineScope {
            val bDef = async { transferRepository?.getBeneficiaries() }
            val hDef = async {
                if (walletRepository != null && walletId.isNotBlank()) {
                    walletRepository.getTransactionsPage(walletId, type = "TOPUP", size = 5)
                } else null
            }
            when (val bRes = bDef.await()) {
                is AppResult.Success -> beneficiaries = bRes.data
                else -> Unit
            }
            when (val hRes = hDef.await()) {
                is AppResult.Success -> recentTopups = hRes.data.items
                else -> Unit
            }
        }
    }

    val denomAmount = selectedDenom.toBigDecimalOrNull() ?: BigDecimal("100000")
    val discount = denomAmount.multiply(BigDecimal("0.03"))
    val payable = denomAmount.subtract(discount)

    BankingFlowScaffold(title = "Nạp Tiền Điện Thoại & 4G/5G", onBack = onBack) {
        if (done) {
            BankingReceiptCard(
                title = "Nạp điện thoại thành công",
                amount = payable,
                details = listOf(
                    "Số điện thoại" to phone,
                    "Nhà mạng" to carrier,
                    "Mệnh giá" to MoneyFormatter.formatVnd(denomAmount),
                    "Chiết khấu 3%" to "-${MoneyFormatter.formatVnd(discount)}",
                ),
                onDone = onBack,
            )
        } else {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Nạp trực tiếp", "Mua mã thẻ", "Gói cước Data").forEachIndexed { idx, label ->
                    val active = idx == modeIdx
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(16.dp))
                            .background(if (active) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, if (active) tokens.chipSelectedBg else tokens.surfaceHairlineBorder, RoundedCornerShape(16.dp))
                            .clickable {
                                if (idx == 2) {
                                    onOpenDataTopup()
                                } else {
                                    modeIdx = idx
                                }
                            }
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(label, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else tokens.textPrimary, maxLines = 1)
                    }
                }
            }

            Text("Số điện thoại nạp", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(18.dp))
                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                    .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(18.dp))
                    .padding(horizontal = 14.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Icon(Icons.Rounded.Phone, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
                OutlinedTextField(
                    value = phone,
                    onValueChange = { phone = it },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(12.dp),
                )
                if (phone.isNotEmpty()) {
                    Icon(
                        Icons.Rounded.Close,
                        contentDescription = "Xóa",
                        tint = tokens.textSecondary,
                        modifier = Modifier.size(20.dp).clickable { phone = "" },
                    )
                }
                Icon(Icons.Rounded.PersonAdd, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
            }

            val quickContactChips = remember(defaultPhone, beneficiaries) {
                buildList {
                    add(Triple("S", "Số của tôi ($defaultPhone)", defaultPhone))
                    beneficiaries.filter { it.accountNumber.isNotBlank() }.take(5).forEach { b ->
                        val initial = b.name.firstOrNull()?.uppercase() ?: "K"
                        add(Triple(initial, "${b.name} (${b.accountNumber})", b.accountNumber))
                    }
                }.distinctBy { it.third }
            }
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(
                    items = quickContactChips,
                    key = { it.third },
                    contentType = { "recent_contact" },
                ) { (initial, label, num) ->
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(20.dp))
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                            .clickable { phone = num }
                            .padding(horizontal = 10.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Box(
                            modifier = Modifier.size(22.dp).clip(CircleShape).background(Color(0xFFFFEDD5)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(initial, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                        }
                        Text(label, fontSize = 12.sp, color = tokens.textPrimary)
                    }
                }
            }

            Text("Chọn nhà mạng", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Viettel", "Vinaphone", "Mobifone").forEach { item ->
                    val active = carrier == item
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(16.dp))
                            .background(if (active) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, if (active) tokens.chipSelectedBg else tokens.surfaceHairlineBorder, RoundedCornerShape(16.dp))
                            .clickable { carrier = item }
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(item, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else tokens.textPrimary)
                    }
                }
            }

            Text("Chọn mệnh giá", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            val denoms = listOf("10000", "20000", "50000", "100000", "200000", "500000")
            denoms.chunked(3).forEach { row ->
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    row.forEach { d ->
                        val active = selectedDenom == d
                        Column(
                            modifier = Modifier
                                .weight(1f)
                                .clip(RoundedCornerShape(16.dp))
                                .background(
                                    if (active) tokens.brandPrimary.copy(alpha = 0.12f)
                                    else if (tokens.isDark) tokens.surfaceGlass
                                    else Color.White,
                                )
                                .border(
                                    width = if (active) 1.8.dp else 0.75.dp,
                                    color = if (active) tokens.brandPrimary else tokens.surfaceHairlineBorder,
                                    shape = RoundedCornerShape(16.dp),
                                )
                                .clickable { selectedDenom = d }
                                .padding(vertical = 12.dp, horizontal = 6.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(3.dp),
                        ) {
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal(d)),
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                color = if (active) tokens.brandPrimary else tokens.textPrimary,
                                maxLines = 1,
                            )
                            Text("Chiết khấu 3%", fontSize = 10.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF059669))
                        }
                    }
                }
            }

            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column {
                            Text("Giá thanh toán (Đã trừ 3%):", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                            Text(
                                text = MoneyFormatter.formatVnd(payable),
                                style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                color = Color(0xFF059669),
                            )
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color(0xFFFEF3C7))
                                .padding(horizontal = 10.dp, vertical = 5.dp),
                        ) {
                            Text(
                                text = "Tiết kiệm ${MoneyFormatter.formatVnd(discount)}",
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color(0xFFB45309),
                            )
                        }
                    }
                    error?.let { Text(it, style = MaterialTheme.typography.bodyMedium, color = tokens.financialDebit) }
                    SenActionButton(
                        text = "Xác nhận & Thanh toán",
                        loading = isLoading,
                        onClick = {
                            if (phone.filter { it.isDigit() }.length < 9) {
                                error = "Số điện thoại không hợp lệ"
                                return@SenActionButton
                            }
                            if (transferRepository != null && ekycAiRepository != null) {
                                pendingAuth = true
                            } else {
                                scope.launch {
                                    isLoading = true
                                    error = null
                                    when (val res = billRepository.topupPhone(walletId, phone, denomAmount)) {
                                        is AppResult.Success -> {
                                            done = true
                                            onSuccess()
                                        }
                                        is AppResult.Failure -> error = res.error.message
                                    }
                                    isLoading = false
                                }
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            if (recentTopups.isNotEmpty()) {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Nạp điện thoại gần đây", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                        recentTopups.forEach { tx ->
                            SettingsKeyValueRow(
                                label = tx.description ?: tx.counterpartyAccount ?: "Nạp ĐT",
                                value = MoneyFormatter.formatVnd(tx.amount),
                                showDivider = false,
                            )
                        }
                    }
                }
            }
        }
    }

    if (transferRepository != null && ekycAiRepository != null) {
        PaymentAuthCoordinatorDialog(
            visible = pendingAuth,
            amountVnd = denomAmount.toLong(),
            dailySpentVnd = dailySpentVnd,
            summaryText = "Nạp ĐT $phone · ${MoneyFormatter.formatVnd(denomAmount)}",
            ekycAiRepository = ekycAiRepository,
            transferRepository = transferRepository,
            deviceId = deviceId,
            onForgotPin = onForgotPin,
            onDismiss = { pendingAuth = false },
            onAuthorized = { pinToken, biometricToken ->
                pendingAuth = false
                scope.launch {
                    isLoading = true
                    error = null
                    when (val res = billRepository.topupPhone(walletId, phone, denomAmount, pinToken, biometricToken)) {
                        is AppResult.Success -> {
                            done = true
                            onSuccess()
                        }
                        is AppResult.Failure -> error = res.error.message
                    }
                    isLoading = false
                }
            },
        )
    }
}

/**
 * Chuyển Tiền Quốc Tế FX / SWIFT khớp 100% `fx-remittance-service`:
 * - Đọc đúng `buyRateVnd` / `sellRateVnd`, `defaultSwift`, `defaultBankName`, `countryName`.
 * - Khóa báo giá 60s (`POST /fx/quotes`) có đếm ngược.
 * - Đẩy đủ schema Zod (`currency`, `foreignAmount`, `beneficiaryName`, `beneficiaryAccount`, `swiftCode`, `bankName`, `countryCode`, `purpose`).
 */
@Composable
fun InternationalFxSwiftScreen(
    walletId: String,
    lifestyleRepository: LifestyleRepository,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var rates by remember { mutableStateOf<List<FxRateDto>>(emptyList()) }
    var history by remember { mutableStateOf<List<SwiftTransferDto>>(emptyList()) }
    var selectedSwiftDetail by remember { mutableStateOf<SwiftTransferDto?>(null) }
    var isLoadingSwiftDetail by remember { mutableStateOf(false) }

    var currency by rememberSaveable { mutableStateOf("USD") }
    var foreignAmount by rememberSaveable { mutableStateOf("100") }
    var swiftCode by rememberSaveable { mutableStateOf("CHASUS33") }
    var bankName by rememberSaveable { mutableStateOf("JPMorgan Chase Bank") }
    var countryCode by rememberSaveable { mutableStateOf("US") }
    var beneficiaryName by rememberSaveable { mutableStateOf("") }
    var beneficiaryAccount by rememberSaveable { mutableStateOf("") }
    var purpose by rememberSaveable { mutableStateOf("FAMILY_SUPPORT") }

    var activeQuote by remember { mutableStateOf<FxQuoteDto?>(null) }
    var quoteRemainingSeconds by rememberIntStateOfCompat(0)
    var isLoading by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }
    var lastSuccessSwift by remember { mutableStateOf<SwiftTransferDto?>(null) }

    fun reloadAll() {
        scope.launch {
            coroutineScope {
                val rDef = async { lifestyleRepository.getFxRates() }
                val hDef = async { lifestyleRepository.getSwiftHistory() }
                when (val r = rDef.await()) {
                    is AppResult.Success -> rates = r.data
                    is AppResult.Failure -> Unit
                }
                when (val h = hDef.await()) {
                    is AppResult.Success -> history = h.data
                    is AppResult.Failure -> Unit
                }
            }
        }
    }

    LaunchedEffect(Unit) { reloadAll() }

    LaunchedEffect(activeQuote?.id) {
        if (activeQuote != null) {
            quoteRemainingSeconds = 60
            while (quoteRemainingSeconds > 0) {
                delay(1000L)
                quoteRemainingSeconds--
            }
            activeQuote = null
        }
    }

    BankingFlowScaffold(title = "Chuyển Tiền Quốc Tế (FX/SWIFT)", onBack = onBack) {
        if (rates.isNotEmpty()) {
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Tỷ giá ngoại tệ niêm yết (chạm để chọn)", style = MaterialTheme.typography.labelLarge, color = tokens.brandPrimaryText)
                    Row(modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        rates.forEach { r ->
                            val selected = r.currency.equals(currency, ignoreCase = true)
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (selected) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                    .clickable {
                                        currency = r.currency
                                        r.defaultSwift?.takeIf { it.isNotBlank() }?.let { swiftCode = it }
                                        r.defaultBankName?.takeIf { it.isNotBlank() }?.let { bankName = it }
                                        activeQuote = null
                                    }
                                    .padding(horizontal = 12.dp, vertical = 7.dp),
                            ) {
                                Text(r.currency, fontWeight = FontWeight.Bold, fontSize = 12.sp, color = if (selected) Color.White else tokens.buttonSecondaryFg)
                            }
                        }
                    }
                    rates.take(5).forEach { r ->
                        SettingsKeyValueRow(
                            label = "${r.currency} (${r.countryName ?: "Quốc tế"})",
                            value = "Mua ${MoneyFormatter.formatVnd(BigDecimal.valueOf(r.resolvedBuyRate))} · Bán ${MoneyFormatter.formatVnd(BigDecimal.valueOf(r.resolvedSellRate))}",
                            showDivider = false,
                        )
                    }
                }
            }
        }

        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
            Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = foreignAmount,
                        onValueChange = {
                            foreignAmount = it.filter { c -> c.isDigit() || c == '.' }
                            activeQuote = null
                        },
                        label = { Text("Số tiền ($currency)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Decimal),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.weight(1.4f),
                    )
                    OutlinedTextField(
                        value = countryCode,
                        onValueChange = { countryCode = it.uppercase().take(2) },
                        label = { Text("Quốc gia (ISO)") },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.weight(1f),
                    )
                }

                OutlinedTextField(
                    value = swiftCode,
                    onValueChange = { swiftCode = it.uppercase().take(11) },
                    label = { Text("Mã SWIFT / BIC (8 hoặc 11 ký tự)") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = bankName,
                    onValueChange = { bankName = it },
                    label = { Text("Tên ngân hàng thụ hưởng") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = beneficiaryAccount,
                    onValueChange = { beneficiaryAccount = it.uppercase() },
                    label = { Text("Số tài khoản / Mã IBAN nhận") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = beneficiaryName,
                    onValueChange = { beneficiaryName = it },
                    label = { Text("Tên người thụ hưởng (không dấu)") },
                    singleLine = true,
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier.fillMaxWidth(),
                )

                Text("Mục đích chuyển tiền", style = MaterialTheme.typography.labelMedium, color = tokens.textSecondary)
                Row(modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(
                        "FAMILY_SUPPORT" to "Trợ cấp gia đình",
                        "STUDY" to "Du học",
                        "MEDICAL" to "Y tế",
                        "BUSINESS_TRAVEL" to "Công tác",
                        "TRANSFER" to "Chuyển khoản",
                    ).forEach { (code, label) ->
                        val active = purpose == code
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                .clickable { purpose = code }
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                        ) {
                            Text(label, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = if (active) Color.White else tokens.buttonSecondaryFg)
                        }
                    }
                }

                activeQuote?.let { q ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color(0xFFECFDF5))
                            .border(0.75.dp, Color(0xFF10B981), RoundedCornerShape(12.dp))
                            .padding(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Icon(Icons.Rounded.LockClock, contentDescription = null, tint = Color(0xFF059669))
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Đã khóa tỷ giá ${q.appliedRateVnd} VND (còn ${quoteRemainingSeconds}s)", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                            Text(
                                text = "Quy đổi: ${MoneyFormatter.formatVnd(BigDecimal(q.vndAmount))} + Phí ${MoneyFormatter.formatVnd(BigDecimal(q.feeVnd))} = ${MoneyFormatter.formatVnd(BigDecimal(q.totalVnd))}",
                                fontSize = 11.sp,
                                color = Color(0xFF065F46),
                            )
                        }
                    }
                }

                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    SenActionButton(
                        text = "Khóa tỷ giá 60s",
                        secondary = true,
                        loading = isLoading,
                        onClick = {
                            val parsedFx = foreignAmount.toDoubleOrNull()
                            if (parsedFx == null || !parsedFx.isFinite() || parsedFx <= 0.0) {
                                feedback = "Số tiền ngoại tệ phải lớn hơn 0"
                                return@SenActionButton
                            }
                            scope.launch {
                                isLoading = true
                                feedback = null
                                when (val res = lifestyleRepository.createFxQuote(currency, foreignAmount)) {
                                    is AppResult.Success -> activeQuote = res.data
                                    is AppResult.Failure -> feedback = res.error.message
                                }
                                isLoading = false
                            }
                        },
                        modifier = Modifier.weight(1f),
                    )
                    SenActionButton(
                        text = "Gửi lệnh SWIFT",
                        loading = isLoading,
                        onClick = {
                            if (beneficiaryName.isBlank() || beneficiaryAccount.length < 6 || swiftCode.length < 8) {
                                feedback = "Vui lòng nhập đầy đủ Tên thụ hưởng, STK/IBAN (>= 6 ký tự) và SWIFT (>= 8 ký tự)."
                                return@SenActionButton
                            }
                            scope.launch {
                                isLoading = true
                                feedback = null
                                when (
                                    val res = lifestyleRepository.submitSwiftTransfer(
                                        SwiftTransferRequestDto(
                                            quoteId = activeQuote?.id?.takeIf { it.isNotBlank() },
                                            currency = currency,
                                            foreignAmount = foreignAmount,
                                            beneficiaryName = beneficiaryName.trim(),
                                            beneficiaryAccount = beneficiaryAccount.trim(),
                                            swiftCode = swiftCode.trim().uppercase(),
                                            bankName = bankName.trim().ifBlank { "Partner Bank" },
                                            countryCode = countryCode.trim().uppercase().ifBlank { "US" },
                                            purpose = purpose,
                                        ),
                                    )
                                ) {
                                    is AppResult.Success -> {
                                        lastSuccessSwift = res.data
                                        activeQuote = null
                                        feedback = "Đã khởi tạo lệnh SWIFT ${res.data.mt103Ref} (UETR: ${res.data.uetr})"
                                        reloadAll()
                                    }
                                    is AppResult.Failure -> feedback = res.error.message
                                }
                                isLoading = false
                            }
                        },
                        modifier = Modifier.weight(1.2f),
                    )
                }

                feedback?.let {
                    Text(it, style = MaterialTheme.typography.bodyMedium, color = if (lastSuccessSwift != null) Color(0xFF047857) else tokens.financialDebit)
                }
            }
        }

        if (history.isNotEmpty()) {
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Lịch sử chuyển tiền quốc tế (${history.size})", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                    history.take(5).forEach { row ->
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable(enabled = !isLoadingSwiftDetail && row.id.isNotBlank()) {
                                    selectedSwiftDetail = row
                                    scope.launch {
                                        isLoadingSwiftDetail = true
                                        when (val dRes = lifestyleRepository.getSwiftTransferDetail(row.id)) {
                                            is AppResult.Success -> selectedSwiftDetail = dRes.data
                                            is AppResult.Failure -> Toast.makeText(context, dRes.error.message, Toast.LENGTH_SHORT).show()
                                        }
                                        isLoadingSwiftDetail = false
                                    }
                                },
                        ) {
                            SettingsKeyValueRow(
                                label = "${row.beneficiaryName} · ${row.mt103Ref}",
                                value = "${row.foreignAmount} ${row.currency} (${row.status})",
                                showDivider = false,
                            )
                        }
                    }
                }
            }
        }
    }

    selectedSwiftDetail?.let { detail ->
        AlertDialog(
            onDismissRequest = { if (!isLoadingSwiftDetail) selectedSwiftDetail = null },
            title = { Text("Chi tiết lệnh SWIFT", fontWeight = FontWeight.Bold) },
            text = {
                Column(
                    modifier = Modifier.verticalScroll(rememberScrollState()),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    SettingsKeyValueRow("UETR", detail.uetr.ifBlank { "—" })
                    SettingsKeyValueRow("Mã MT103", detail.mt103Ref.ifBlank { "—" })
                    SettingsKeyValueRow("Trạng thái", detail.status)
                    detail.amlScreeningStatus?.takeIf { it.isNotBlank() }?.let {
                        SettingsKeyValueRow("Kiểm tra AML", it)
                    }
                    SettingsKeyValueRow("Người thụ hưởng", detail.beneficiaryName.ifBlank { "—" })
                    SettingsKeyValueRow("STK / IBAN", detail.beneficiaryAccount.ifBlank { "—" })
                    SettingsKeyValueRow("SWIFT / BIC", detail.swiftCode.ifBlank { "—" })
                    SettingsKeyValueRow("Ngân hàng nhận", "${detail.bankName} (${detail.countryCode})")
                    SettingsKeyValueRow("Ngoại tệ gửi", "${detail.foreignAmount} ${detail.currency}")
                    SettingsKeyValueRow("Tỷ giá áp dụng", "${detail.appliedRateVnd} VND")
                    SettingsKeyValueRow("Quy đổi VND", MoneyFormatter.formatVnd(BigDecimal.valueOf(detail.vndAmount)))
                    SettingsKeyValueRow("Phí chuyển tiền", MoneyFormatter.formatVnd(BigDecimal.valueOf(detail.feeVnd)))
                    SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(detail.totalVnd)))
                    SettingsKeyValueRow("Mục đích", detail.purpose.ifBlank { "—" }, showDivider = false)
                }
            },
            confirmButton = {
                TextButton(onClick = { selectedSwiftDetail = null }) {
                    Text("Đóng", fontWeight = FontWeight.Bold)
                }
            },
        )
    }
}

@Composable
private fun rememberIntStateOfCompat(initial: Int) = remember { mutableIntStateOf(initial) }

/**
 * Màn Mã QR Của Tôi kết nối thật `GET /users/me/qrcode`, `POST /payments/vietqr/generate`,
 * `GET /transactions?type=TRANSFER_IN`, và lưu ảnh PNG xuống MediaStore / chia sẻ qua FileProvider.
 */
@Composable
fun MyQrScreen(
    session: UserSession,
    walletAccountNumber: String,
    walletId: String = "",
    transferRepository: TransferRepository? = null,
    walletRepository: WalletRepository? = null,
    onOpenScanQr: () -> Unit = {},
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var customAmount by rememberSaveable { mutableStateOf("") }
    var customPurpose by rememberSaveable { mutableStateOf("") }
    var showAmountDialog by rememberSaveable { mutableStateOf(false) }
    var serverQrString by rememberSaveable { mutableStateOf<String?>(null) }
    var serverAccountName by rememberSaveable { mutableStateOf(session.fullName) }
    var serverAccountNumber by rememberSaveable { mutableStateOf(walletAccountNumber) }
    var incomingTx by remember { mutableStateOf<List<TransactionEntity>>(emptyList()) }

    LaunchedEffect(Unit) {
        coroutineScope {
            val qrDef = async { transferRepository?.getMyQrCode() }
            val txDef = async {
                if (walletRepository != null && walletId.isNotBlank()) {
                    walletRepository.getTransactionsPage(walletId, type = "TRANSFER_IN", size = 5)
                } else null
            }
            when (val res = qrDef.await()) {
                is AppResult.Success -> {
                    res.data.qrString.takeIf { it.isNotBlank() }?.let { serverQrString = it }
                    res.data.accountName.takeIf { it.isNotBlank() }?.let { serverAccountName = it }
                    res.data.accountNumber.takeIf { it.isNotBlank() }?.let { serverAccountNumber = it }
                }
                else -> Unit
            }
            when (val tRes = txDef.await()) {
                is AppResult.Success -> incomingTx = tRes.data.items
                else -> Unit
            }
        }
    }

    LaunchedEffect(customAmount, customPurpose) {
        if (transferRepository != null && (customAmount.isNotBlank() || customPurpose.isNotBlank())) {
            val amt = customAmount.toLongOrNull()
            when (val gen = transferRepository.generateVietQr(serverAccountNumber, amt, customPurpose)) {
                is AppResult.Success -> {
                    gen.data.qrString.takeIf { it.isNotBlank() }?.let { serverQrString = it }
                }
                else -> Unit
            }
        }
    }

    val fallbackDeepLink = buildString {
        append("senhong://transfer?to=")
        append(session.phoneNumber)
        if (customAmount.isNotBlank()) append("&amount=$customAmount")
        if (customPurpose.isNotBlank()) append("&note=${customPurpose.replace(" ", "%20")}")
    }
    val qrPayload = serverQrString?.takeIf { it.isNotBlank() } ?: fallbackDeepLink

    fun saveQrToGallery() {
        scope.launch {
            val saved = withContext(Dispatchers.IO) {
                val bmp = generateQrBitmap(qrPayload, sizePx = 768) ?: return@withContext false
                val fileName = "SenHong_VietQR_${System.currentTimeMillis()}.png"
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                        put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/SenHongBank")
                    }
                    val uri = context.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                        ?: return@withContext false
                    context.contentResolver.openOutputStream(uri)?.use { out ->
                        bmp.compress(Bitmap.CompressFormat.PNG, 100, out)
                    } ?: return@withContext false
                    true
                } else {
                    val outFile = File(context.cacheDir, fileName)
                    FileOutputStream(outFile).use { out -> bmp.compress(Bitmap.CompressFormat.PNG, 100, out) }
                    true
                }
            }
            Toast.makeText(
                context,
                if (saved) "Đã lưu ảnh mã VietQR vào Thư viện ảnh!" else "Không thể lưu ảnh QR.",
                Toast.LENGTH_SHORT,
            ).show()
        }
    }

    fun shareQrSheet() {
        scope.launch {
            val uri = withContext(Dispatchers.IO) {
                val bmp = generateQrBitmap(qrPayload, sizePx = 768) ?: return@withContext null
                val outFile = File(context.cacheDir, "senhong_vietqr_share.png")
                FileOutputStream(outFile).use { out -> bmp.compress(Bitmap.CompressFormat.PNG, 100, out) }
                FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", outFile)
            }
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = if (uri != null) "image/png" else "text/plain"
                if (uri != null) {
                    putExtra(Intent.EXTRA_STREAM, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                putExtra(
                    Intent.EXTRA_TEXT,
                    "Chuyển tiền cho ${serverAccountName.uppercase()} (STK: $serverAccountNumber - Sen Hồng Bank): $qrPayload",
                )
            }
            context.startActivity(Intent.createChooser(intent, "Chia sẻ mã VietQR Sen Hồng"))
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Mã QR Của Tôi",
            onBack = onBack,
            trailing = {
                Icon(
                    Icons.Rounded.QrCodeScanner,
                    contentDescription = "Quét QR",
                    tint = tokens.brandPrimary,
                    modifier = Modifier.size(22.dp).clickable(onClick = onOpenScanQr),
                )
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .clip(CircleShape)
                        .background(tokens.brandPrimary)
                        .clickable { shareQrSheet() },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.Share, contentDescription = "Chia sẻ", tint = Color.White, modifier = Modifier.size(18.dp))
                }
            },
        )

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp)) {
                Column(
                    modifier = Modifier.fillMaxWidth().padding(22.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFFEFF6FF))
                                .padding(horizontal = 12.dp, vertical = 4.dp),
                        ) {
                            Text("VietQR", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color(0xFF0057B8))
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFF0F172A))
                                .padding(horizontal = 12.dp, vertical = 4.dp),
                        ) {
                            Text("Napas 24/7", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color.White)
                        }
                    }

                    RealQrCodeImage(
                        payload = qrPayload,
                        modifier = Modifier.size(218.dp),
                    )

                    Text(
                        text = serverAccountName.uppercase(),
                        fontSize = 20.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        textAlign = TextAlign.Center,
                    )
                    Text(
                        text = "STK: $serverAccountNumber • Sen Hồng Bank",
                        style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.SemiBold),
                        color = tokens.brandPrimary,
                    )
                    if (customAmount.isNotBlank()) {
                        val amt = customAmount.toBigDecimalOrNull() ?: BigDecimal.ZERO
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color(0xFFD1FAE5))
                                .padding(horizontal = 12.dp, vertical = 4.dp),
                        ) {
                            Text(
                                text = "Số tiền yêu cầu: ${MoneyFormatter.formatVnd(amt)}",
                                style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                                color = Color(0xFF047857),
                            )
                        }
                    }
                }
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f))
                    .border(1.dp, tokens.brandPrimary.copy(alpha = 0.45f), RoundedCornerShape(16.dp))
                    .clickable { showAmountDialog = true }
                    .padding(vertical = 13.dp),
                horizontalArrangement = Arrangement.Center,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.Edit, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(18.dp))
                Spacer(modifier = Modifier.width(6.dp))
                Text(
                    text = if (customAmount.isBlank()) "Nhập số tiền" else "Đổi số tiền & nội dung",
                    style = MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold),
                    color = tokens.brandPrimary,
                )
            }

            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                SenActionButton(
                    text = "Lưu ảnh QR",
                    onClick = { saveQrToGallery() },
                    modifier = Modifier.weight(1f),
                )
                SenActionButton(
                    text = "Chia sẻ mã",
                    onClick = { shareQrSheet() },
                    modifier = Modifier.weight(1f),
                )
            }

            Text("Tài khoản nhận tiền", style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Row(
                    modifier = Modifier.fillMaxWidth().padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Box(
                        modifier = Modifier.size(44.dp).clip(CircleShape).background(tokens.buttonSecondaryBg),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.AccountBalanceWallet, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(22.dp))
                    }
                    Column(modifier = Modifier.weight(1f)) {
                        Text("Ví Sen Hồng (Mặc định)", style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                        Text("$serverAccountNumber • Tài khoản ví chính", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                    }
                    Icon(Icons.Rounded.CheckCircle, contentDescription = null, tint = Color(0xFF059669), modifier = Modifier.size(24.dp))
                }
            }

            if (incomingTx.isNotEmpty()) {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                    Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Text("Tiền nhận gần đây", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                        incomingTx.forEach { tx ->
                            SettingsKeyValueRow(
                                label = tx.counterpartyName ?: tx.description ?: "Nhận chuyển khoản",
                                value = "+${MoneyFormatter.formatVnd(tx.amount)}",
                                showDivider = false,
                            )
                        }
                    }
                }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }

    if (showAmountDialog) {
        var tempAmt by rememberSaveable { mutableStateOf(customAmount) }
        var tempPurpose by rememberSaveable { mutableStateOf(customPurpose) }
        AlertDialog(
            onDismissRequest = { showAmountDialog = false },
            title = { Text("Tạo VietQR kèm số tiền", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    OutlinedTextField(
                        value = tempAmt,
                        onValueChange = { tempAmt = it.filter { ch -> ch.isDigit() }.take(12) },
                        label = { Text("Số tiền (VND)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    )
                    OutlinedTextField(
                        value = tempPurpose,
                        onValueChange = { tempPurpose = it },
                        label = { Text("Nội dung chuyển khoản (tuỳ chọn)") },
                        singleLine = true,
                    )
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        customAmount = tempAmt
                        customPurpose = tempPurpose
                        showAmountDialog = false
                    },
                ) {
                    Text("Cập nhật QR", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(
                    onClick = {
                        customAmount = ""
                        customPurpose = ""
                        serverQrString = null
                        showAmountDialog = false
                    },
                ) {
                    Text("Xóa số tiền")
                }
            },
        )
    }
}
