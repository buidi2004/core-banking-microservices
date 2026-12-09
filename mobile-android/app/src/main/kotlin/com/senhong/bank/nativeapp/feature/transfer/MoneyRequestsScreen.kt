package com.senhong.bank.nativeapp.feature.transfer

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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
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
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.MoneyRequestDto
import com.senhong.bank.core.data.repository.RecipientProfile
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
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.math.BigDecimal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MoneyRequestsScreen(
    transferRepository: TransferRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit = {},
    onAcceptRequest: (MoneyRequestDto) -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var tabIndex by rememberSaveable { mutableIntStateOf(0) }
    var received by remember { mutableStateOf<List<MoneyRequestDto>>(emptyList()) }
    var sent by remember { mutableStateOf<List<MoneyRequestDto>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    var showCreateSheet by rememberSaveable { mutableStateOf(false) }
    var detailRequest by remember { mutableStateOf<MoneyRequestDto?>(null) }
    var isLoadingDetail by remember { mutableStateOf(false) }

    var recipientQuery by rememberSaveable { mutableStateOf("") }
    var resolvedProfile by remember { mutableStateOf<RecipientProfile?>(null) }
    var amountInput by rememberSaveable { mutableStateOf("200000") }
    var noteInput by rememberSaveable { mutableStateOf("Nhắc chuyển tiền") }
    var isSubmitting by remember { mutableStateOf(false) }
    var createError by remember { mutableStateOf<String?>(null) }

    fun reload() {
        scope.launch {
            isLoading = true
            coroutineScope {
                val rDef = async { transferRepository.getReceivedMoneyRequests() }
                val sDef = async { transferRepository.getSentMoneyRequests() }
                val r = rDef.await()
                val s = sDef.await()
                if (r is AppResult.Success) received = r.data
                if (s is AppResult.Success) sent = s.data
            }
            isLoading = false
        }
    }

    LaunchedEffect(Unit) { reload() }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(title = "Nhắc Chuyển Tiền", onBack = onBack)

        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 8.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            SenActionButton(
                text = "+ Tạo yêu cầu nhận tiền mới",
                onClick = {
                    createError = null
                    showCreateSheet = true
                },
                modifier = Modifier.fillMaxWidth(),
            )
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Nhận được (${received.size})", "Đã gửi (${sent.size})").forEachIndexed { idx, label ->
                    val active = tabIndex == idx
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (active) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, if (active) tokens.chipSelectedBg else tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                            .clickable { tabIndex = idx }
                            .padding(vertical = 10.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(label, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else tokens.textPrimary)
                    }
                }
            }
        }

        if (isLoading) {
            LinearProgressIndicator(modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp))
        }

        val itemsList = if (tabIndex == 0) received else sent
        LazyColumn(
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 8.dp, bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            if (!isLoading && itemsList.isEmpty()) {
                item {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = if (tabIndex == 0) "Chưa có yêu cầu chuyển tiền nào gửi đến bạn." else "Bạn chưa tạo yêu cầu nhắc chuyển tiền nào.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = tokens.textSecondary,
                            modifier = Modifier.padding(18.dp),
                        )
                    }
                }
            } else {
                items(itemsList, key = { it.id }) { req ->
                    val pending = req.status.equals("PENDING", ignoreCase = true)
                    LiquidGlassSurface(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable(enabled = !isLoadingDetail) {
                                detailRequest = req
                                scope.launch {
                                    isLoadingDetail = true
                                    when (val res = transferRepository.getMoneyRequestDetail(req.id)) {
                                        is AppResult.Success -> detailRequest = res.data
                                        is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                    }
                                    isLoadingDetail = false
                                }
                            },
                    ) {
                        Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = MoneyFormatter.formatVnd(BigDecimal.valueOf(req.amount)),
                                    style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                    color = tokens.brandPrimary,
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(if (pending) Color(0xFFFEF3C7) else Color(0xFFDCFCE7))
                                        .padding(horizontal = 8.dp, vertical = 3.dp),
                                ) {
                                    Text(req.status, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = if (pending) Color(0xFFB45309) else Color(0xFF047857))
                                }
                            }
                            SettingsKeyValueRow("Mã yêu cầu", req.id.take(16))
                            SettingsKeyValueRow(
                                label = if (tabIndex == 0) "Người yêu cầu" else "Người nhận",
                                value = if (tabIndex == 0) req.requesterId.take(18) else req.targetUserId.take(18),
                            )
                            SettingsKeyValueRow("Lời nhắn", req.note ?: "—", showDivider = false)

                            if (pending) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    if (tabIndex == 0) {
                                        SenActionButton(
                                            text = "Từ chối",
                                            secondary = true,
                                            onClick = {
                                                scope.launch {
                                                    when (val r = transferRepository.rejectMoneyRequest(req.id)) {
                                                        is AppResult.Success -> reload()
                                                        is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_SHORT).show()
                                                    }
                                                }
                                            },
                                            modifier = Modifier.weight(1f),
                                        )
                                        SenActionButton(
                                            text = "Chấp nhận",
                                            onClick = {
                                                scope.launch {
                                                    when (val r = transferRepository.acceptMoneyRequest(req.id)) {
                                                        is AppResult.Success -> {
                                                            // BE `accept` chỉ chuyển trạng thái sang ACCEPTED;
                                                            // tiền chỉ được chuyển khi hoàn tất luồng chuyển tiền thật.
                                                            Toast.makeText(context, "Đã chấp nhận yêu cầu. Tiếp tục xác nhận chuyển tiền.", Toast.LENGTH_SHORT).show()
                                                            onAcceptRequest(req)
                                                        }
                                                        is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_LONG).show()
                                                    }
                                                }
                                            },
                                            modifier = Modifier.weight(1f),
                                        )
                                    } else {
                                        SenActionButton(
                                            text = "Hủy yêu cầu",
                                            secondary = true,
                                            onClick = {
                                                scope.launch {
                                                    when (val r = transferRepository.cancelMoneyRequest(req.id)) {
                                                        is AppResult.Success -> reload()
                                                        is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_SHORT).show()
                                                    }
                                                }
                                            },
                                            modifier = Modifier.fillMaxWidth(),
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    if (showCreateSheet) {
        ModalBottomSheet(onDismissRequest = { if (!isSubmitting) showCreateSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .imePadding()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text("Tạo yêu cầu chuyển tiền", style = MaterialTheme.typography.titleLarge, color = tokens.textPrimary)
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    OutlinedTextField(
                        value = recipientQuery,
                        onValueChange = {
                            recipientQuery = it
                            resolvedProfile = null
                        },
                        label = { Text("SĐT / Alias người trả") },
                        singleLine = true,
                        modifier = Modifier.weight(1f),
                    )
                    SenActionButton(
                        text = "Tìm",
                        onClick = {
                            scope.launch {
                                createError = null
                                when (val res = transferRepository.lookupRecipient(recipientQuery)) {
                                    is AppResult.Success -> resolvedProfile = res.data
                                    is AppResult.Failure -> createError = res.error.message
                                }
                            }
                        },
                    )
                }
                resolvedProfile?.let { prof ->
                    Text(
                        "Tìm thấy: ${prof.fullName} (${prof.phoneNumber ?: prof.userId})",
                        style = MaterialTheme.typography.labelLarge,
                        color = Color(0xFF047857),
                    )
                }
                OutlinedTextField(
                    value = amountInput,
                    onValueChange = { amountInput = it.filter { ch -> ch.isDigit() }.take(12) },
                    label = { Text("Số tiền (VND)") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = noteInput,
                    onValueChange = { noteInput = it },
                    label = { Text("Nội dung nhắc tiền") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                createError?.let { Text(it, color = tokens.financialDebit, fontSize = 12.5.sp) }
                SenActionButton(
                    text = "Gửi yêu cầu",
                    loading = isSubmitting,
                    onClick = {
                        val amt = amountInput.toBigDecimalOrNull()
                        if (amt == null || amt < BigDecimal("1000")) {
                            createError = "Số tiền tối thiểu 1.000đ"
                            return@SenActionButton
                        }
                        scope.launch {
                            isSubmitting = true
                            createError = null
                            val prof = resolvedProfile ?: when (val res = transferRepository.lookupRecipient(recipientQuery)) {
                                is AppResult.Success -> res.data.also { resolvedProfile = it }
                                is AppResult.Failure -> {
                                    isSubmitting = false
                                    createError = res.error.message
                                    return@launch
                                }
                            }
                            when (val reqRes = transferRepository.createMoneyRequest(prof.userId, amt, noteInput)) {
                                is AppResult.Success -> {
                                    isSubmitting = false
                                    showCreateSheet = false
                                    tabIndex = 1
                                    reload()
                                    Toast.makeText(context, "Đã gửi yêu cầu nhắc tiền tới ${prof.fullName}", Toast.LENGTH_SHORT).show()
                                }
                                is AppResult.Failure -> {
                                    isSubmitting = false
                                    createError = reqRes.error.message
                                }
                            }
                        }
                    },
                )
                Spacer(Modifier.height(10.dp))
            }
        }
    }

    detailRequest?.let { detail ->
        val detailPending = detail.status.equals("PENDING", ignoreCase = true)
        ModalBottomSheet(onDismissRequest = { if (!isLoadingDetail) detailRequest = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Chi tiết yêu cầu chuyển tiền",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary,
                )
                if (isLoadingDetail) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                SettingsKeyValueRow("Mã yêu cầu", detail.id)
                SettingsKeyValueRow("Số tiền", MoneyFormatter.formatVnd(BigDecimal.valueOf(detail.amount)))
                SettingsKeyValueRow("Trạng thái", detail.status)
                SettingsKeyValueRow("Người gửi yêu cầu", detail.requesterId)
                SettingsKeyValueRow("Người nhận yêu cầu", detail.targetUserId)
                SettingsKeyValueRow("Lời nhắn", detail.note ?: "—", showDivider = false)

                if (detailPending) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        if (tabIndex == 0) {
                            SenActionButton(
                                text = "Từ chối",
                                secondary = true,
                                modifier = Modifier.weight(1f),
                                onClick = {
                                    scope.launch {
                                        when (val r = transferRepository.rejectMoneyRequest(detail.id)) {
                                            is AppResult.Success -> {
                                                detailRequest = null
                                                reload()
                                            }
                                            is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_LONG).show()
                                        }
                                    }
                                },
                            )
                            SenActionButton(
                                text = "Chấp nhận",
                                modifier = Modifier.weight(1f),
                                onClick = {
                                    scope.launch {
                                        when (val r = transferRepository.acceptMoneyRequest(detail.id)) {
                                            is AppResult.Success -> {
                                                detailRequest = null
                                                onBalanceChanged()
                                                onAcceptRequest(r.data)
                                                reload()
                                            }
                                            is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_LONG).show()
                                        }
                                    }
                                },
                            )
                        } else {
                            SenActionButton(
                                text = "Hủy yêu cầu",
                                secondary = true,
                                modifier = Modifier.fillMaxWidth(),
                                onClick = {
                                    scope.launch {
                                        when (val r = transferRepository.cancelMoneyRequest(detail.id)) {
                                            is AppResult.Success -> {
                                                detailRequest = null
                                                reload()
                                            }
                                            is AppResult.Failure -> Toast.makeText(context, r.error.message, Toast.LENGTH_LONG).show()
                                        }
                                    }
                                },
                            )
                        }
                    }
                }
                Spacer(Modifier.height(10.dp))
            }
        }
    }
}
