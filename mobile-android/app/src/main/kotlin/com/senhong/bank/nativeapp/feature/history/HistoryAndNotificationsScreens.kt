package com.senhong.bank.nativeapp.feature.history

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.Download
import androidx.compose.material.icons.rounded.ReportProblem
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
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
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.FileProvider
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.FilterChipStrip
import com.senhong.bank.core.designsystem.kits.GlassSearchBar
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.core.model.TransactionEntity
import com.senhong.bank.nativeapp.feature.home.TransactionRowCard
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonObject
import java.io.File
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private val DETAIL_TIME_FMT = DateTimeFormatter.ofPattern("HH:mm - dd/MM/yyyy")
    .withZone(ZoneId.systemDefault())

internal fun shareCachedFile(
    context: Context,
    file: File,
    mimeType: String,
    chooserTitle: String,
    openViewFirst: Boolean = false,
) {
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
    val intent = if (openViewFirst) {
        Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    } else {
        Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }
    runCatching {
        context.startActivity(Intent.createChooser(intent, chooserTitle))
    }.onFailure {
        val fallbackSend = Intent(Intent.ACTION_SEND).apply {
            type = mimeType
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        runCatching { context.startActivity(Intent.createChooser(fallbackSend, chooserTitle)) }
            .onFailure {
                Toast.makeText(context, "Đã lưu tại: ${file.name}", Toast.LENGTH_LONG).show()
            }
    }
}

/**
 * Lịch sử giao dịch có phân trang server (`GET /transactions`), lọc theo loại
 * và xuất sao kê PDF/CSV (`GET /transactions/export/{format}`).
 */
@Composable
fun TransactionHistoryScreen(
    transactions: List<TransactionEntity>,
    walletId: String = "",
    walletRepository: WalletRepository? = null,
    onSelectTransaction: (TransactionEntity) -> Unit,
    onOpenDisputes: () -> Unit = {},
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()

    var query by rememberSaveable { mutableStateOf("") }
    var filter by rememberSaveable { mutableStateOf("ALL") }

    var serverItems by remember { mutableStateOf(transactions) }
    var currentPage by remember { mutableIntStateOf(0) }
    var isLastPage by remember { mutableStateOf(false) }
    var totalElements by remember { mutableStateOf(transactions.size.toLong()) }
    var isLoadingPage by remember { mutableStateOf(false) }
    var isExporting by remember { mutableStateOf(false) }
    var showExportDialog by rememberSaveable { mutableStateOf(false) }

    fun apiTypeForFilter(code: String): String? = when (code) {
        "IN" -> "DEPOSIT"
        "OUT" -> "TRANSFER_OUT"
        "TRANSFER_IN" -> "TRANSFER_IN"
        "BILL" -> "BILL_PAYMENT"
        else -> null
    }

    fun loadPage(page: Int, append: Boolean) {
        val repo = walletRepository
        if (repo == null || walletId.isBlank()) {
            serverItems = transactions
            isLastPage = true
            return
        }
        scope.launch {
            isLoadingPage = true
            when (
                val res = repo.getTransactionsPage(
                    walletId = walletId,
                    type = apiTypeForFilter(filter),
                    page = page,
                    size = 20,
                )
            ) {
                is AppResult.Success -> {
                    val p = res.data
                    serverItems = if (append) {
                        (serverItems + p.items).distinctBy { it.id }
                    } else {
                        p.items.ifEmpty { if (filter == "ALL" && page == 0) transactions else emptyList() }
                    }
                    currentPage = p.page
                    isLastPage = p.isLast || p.items.isEmpty()
                    totalElements = p.totalElements
                }
                is AppResult.Failure -> {
                    if (!append) serverItems = transactions
                    isLastPage = true
                }
            }
            isLoadingPage = false
        }
    }

    LaunchedEffect(walletId, filter) {
        loadPage(page = 0, append = false)
    }

    val shouldLoadMore by remember {
        derivedStateOf {
            val lastVisible = listState.layoutInfo.visibleItemsInfo.lastOrNull()?.index ?: 0
            val total = listState.layoutInfo.totalItemsCount
            total > 4 && lastVisible >= total - 3
        }
    }

    LaunchedEffect(shouldLoadMore, isLastPage, isLoadingPage) {
        if (shouldLoadMore && !isLastPage && !isLoadingPage && walletRepository != null && walletId.isNotBlank()) {
            loadPage(page = currentPage + 1, append = true)
        }
    }

    val filtered = remember(serverItems, query, filter) {
        serverItems.filter { tx ->
            val matchesText = query.isBlank() ||
                tx.description.orEmpty().contains(query, ignoreCase = true) ||
                tx.counterpartyName.orEmpty().contains(query, ignoreCase = true) ||
                tx.id.contains(query, ignoreCase = true)
            val isCredit = tx.type.contains("IN", ignoreCase = true) ||
                tx.type.contains("DEPOSIT", ignoreCase = true) ||
                tx.type.contains("CREDIT", ignoreCase = true)
            val matchesType = when (filter) {
                "IN" -> isCredit
                "OUT" -> !isCredit
                else -> true
            }
            matchesText && (if (walletRepository != null && walletId.isNotBlank()) true else matchesType)
        }
    }

    fun triggerExport(format: String) {
        val repo = walletRepository
        if (repo == null) {
            Toast.makeText(context, "Chức năng xuất sao kê cần kết nối máy chủ.", Toast.LENGTH_SHORT).show()
            return
        }
        scope.launch {
            isExporting = true
            when (val res = repo.exportTransactions(format = format, walletId = walletId.takeIf { it.isNotBlank() })) {
                is AppResult.Success -> {
                    val file = File(context.cacheDir, "senbank_sao_ke_${System.currentTimeMillis()}.$format")
                    withContext(Dispatchers.IO) { file.writeBytes(res.data) }
                    val mime = if (format == "csv") "text/csv" else "application/pdf"
                    shareCachedFile(
                        context = context,
                        file = file,
                        mimeType = mime,
                        chooserTitle = "Mở / Chia sẻ sao kê ${format.uppercase()}",
                        openViewFirst = format == "pdf",
                    )
                }
                is AppResult.Failure -> {
                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                }
            }
            isExporting = false
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Lịch Sử Giao Dịch",
            onBack = onBack,
            trailing = {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(tokens.buttonSecondaryBg)
                            .clickable(onClick = onOpenDisputes),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            Icons.Rounded.ReportProblem,
                            contentDescription = "Tra soát giao dịch",
                            tint = tokens.brandPrimary,
                            modifier = Modifier.size(19.dp),
                        )
                    }
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .clip(CircleShape)
                            .background(tokens.buttonSecondaryBg)
                            .clickable(enabled = !isExporting) {
                                if (walletRepository != null) showExportDialog = true
                                else Toast.makeText(context, "Sao kê (${filtered.size} giao dịch)", Toast.LENGTH_SHORT).show()
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        if (isExporting) {
                            CircularProgressIndicator(modifier = Modifier.size(18.dp), strokeWidth = 2.dp, color = tokens.brandPrimary)
                        } else {
                            Icon(Icons.Rounded.Download, contentDescription = "Xuất sao kê", tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
                        }
                    }
                }
            },
        )

        LazyColumn(
            state = listState,
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(key = "filter_strip", contentType = "filter_strip") {
                FilterChipStrip(
                    options = listOf(
                        "ALL" to "Tất cả",
                        "OUT" to "Chuyển đi",
                        "TRANSFER_IN" to "Nhận tiền",
                        "IN" to "Nạp ví",
                        "BILL" to "Hóa đơn",
                    ),
                    selectedId = filter,
                    onSelect = { filter = it },
                )
            }
            item(key = "search_bar", contentType = "search_bar") {
                GlassSearchBar(
                    query = query,
                    onQueryChange = { query = it },
                    placeholder = "Tìm theo nội dung, người nhận, mã GD...",
                )
            }
            if (isLoadingPage && filtered.isEmpty()) {
                item(key = "loading_state") {
                    Box(modifier = Modifier.fillMaxWidth().padding(28.dp), contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(color = tokens.brandPrimary)
                    }
                }
            } else if (filtered.isEmpty()) {
                item(key = "empty_state", contentType = "empty") {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Text(
                            text = "Không tìm thấy giao dịch phù hợp.",
                            style = MaterialTheme.typography.bodyMedium,
                            color = tokens.textSecondary,
                            modifier = Modifier.padding(18.dp),
                        )
                    }
                }
            } else {
                items(
                    items = filtered,
                    key = { it.id },
                    contentType = { "tx_row" },
                ) { tx ->
                    TransactionRowCard(tx = tx, onClick = { onSelectTransaction(tx) })
                }
                item(key = "history_footer", contentType = "footer") {
                    Column(modifier = Modifier.fillMaxWidth().padding(vertical = 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                        if (isLoadingPage) {
                            CircularProgressIndicator(modifier = Modifier.size(22.dp), strokeWidth = 2.dp, color = tokens.brandPrimary)
                        } else if (!isLastPage && walletRepository != null && walletId.isNotBlank()) {
                            TextButton(onClick = { loadPage(page = currentPage + 1, append = true) }) {
                                Text("Tải thêm giao dịch", color = tokens.brandPrimary, fontWeight = FontWeight.Bold)
                            }
                        } else {
                            Text(
                                text = "Đã hiển thị ${filtered.size} / ${maxOf(totalElements, filtered.size.toLong())} giao dịch",
                                style = MaterialTheme.typography.labelSmall,
                                color = tokens.textSecondary,
                                textAlign = TextAlign.Center,
                            )
                        }
                    }
                }
            }
        }
    }

    if (showExportDialog) {
        AlertDialog(
            onDismissRequest = { showExportDialog = false },
            title = { Text("Xuất sao kê tài khoản") },
            text = { Text("Chọn định dạng tệp sao kê tải trực tiếp từ máy chủ Ngân hàng lõi:") },
            confirmButton = {
                TextButton(onClick = {
                    showExportDialog = false
                    triggerExport("pdf")
                }) {
                    Text("Tải PDF", fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                }
            },
            dismissButton = {
                TextButton(onClick = {
                    showExportDialog = false
                    triggerExport("csv")
                }) {
                    Text("Tải CSV", fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                }
            },
        )
    }
}

/**
 * Biên Lai Điện Tử kèm chi tiết trực tiếp từ BE, ký số PKI (`POST /crypto/receipts/{id}/sign`),
 * tải biên lai PDF và gửi tra soát/ticket hỗ trợ.
 */
@Composable
fun TransactionDetailScreen(
    transaction: TransactionEntity,
    supportRepository: ProfileSupportRepository,
    walletId: String = "",
    walletRepository: WalletRepository? = null,
    transferRepository: TransferRepository? = null,
    onOpenDisputes: () -> Unit = {},
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var currentTx by remember(transaction.id) { mutableStateOf(transaction) }
    var transferMeta by remember(transaction.id) { mutableStateOf<JsonObject?>(null) }
    var pkiSha256 by remember(transaction.id) { mutableStateOf<String?>(null) }
    var pkiSerial by remember(transaction.id) { mutableStateOf<String?>(null) }
    var isDownloadingPdf by remember { mutableStateOf(false) }

    var showDisputeBox by rememberSaveable { mutableStateOf(false) }
    var disputeReason by rememberSaveable { mutableStateOf("") }
    var feedback by remember { mutableStateOf<String?>(null) }
    var isLoading by remember { mutableStateOf(false) }

    LaunchedEffect(transaction.id) {
        coroutineScope {
            val walletDef = walletRepository?.let { repo ->
                async { repo.getTransactionDetail(transaction.id, walletId.takeIf { it.isNotBlank() }) }
            }
            val transferDef = transferRepository?.let { repo ->
                async { repo.getTransferDetail(transaction.id) }
            }
            val detail = walletDef?.await()
            if (detail is AppResult.Success) {
                currentTx = detail.data
            }
            val tDetail = transferDef?.await()
            if (tDetail is AppResult.Success) {
                transferMeta = tDetail.data
            }
        }
    }

    val isCredit = currentTx.type.contains("IN", ignoreCase = true) ||
        currentTx.type.contains("DEPOSIT", ignoreCase = true) ||
        currentTx.type.contains("CREDIT", ignoreCase = true)

    fun shareReceiptSummary() {
        val shareText = buildString {
            appendLine("BIÊN LAI ĐIỆN TỬ SENBANK")
            appendLine("Mã giao dịch: ${currentTx.id}")
            appendLine("Số tiền: ${MoneyFormatter.formatSignedVnd(currentTx.amount, isCredit)}")
            appendLine("Đối tác: ${currentTx.counterpartyName ?: "Ví Sen Hồng"}")
            appendLine("Thời gian: ${DETAIL_TIME_FMT.format(currentTx.createdAt)}")
            appendLine("Nội dung: ${currentTx.description ?: "—"}")
            pkiSha256?.let { appendLine("Chữ ký PKI SHA-256: $it") }
        }
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, shareText)
        }
        runCatching { context.startActivity(Intent.createChooser(intent, "Chia sẻ biên lai")) }
            .onFailure {
                val cm = context.getSystemService(ClipboardManager::class.java)
                cm?.setPrimaryClip(ClipData.newPlainText("Biên lai SenBank", shareText))
                Toast.makeText(context, "Đã sao chép biên lai", Toast.LENGTH_SHORT).show()
            }
    }

    fun downloadSignedReceipt(shareMode: Boolean) {
        val repo = walletRepository
        if (repo == null) {
            shareReceiptSummary()
            return
        }
        scope.launch {
            isDownloadingPdf = true
            when (val res = repo.downloadReceiptPdf(currentTx.id, walletId.takeIf { it.isNotBlank() }, signPkiFirst = true)) {
                is AppResult.Success -> {
                    val data = res.data
                    pkiSha256 = data.payloadSha256
                    pkiSerial = data.certificateSerial
                    val file = File(context.cacheDir, "senbank_bien_lai_${currentTx.id.take(12)}.pdf")
                    withContext(Dispatchers.IO) { file.writeBytes(data.pdfBytes) }
                    shareCachedFile(
                        context = context,
                        file = file,
                        mimeType = "application/pdf",
                        chooserTitle = if (shareMode) "Chia sẻ biên lai PDF" else "Mở biên lai PDF ký số",
                        openViewFirst = !shareMode,
                    )
                }
                is AppResult.Failure -> {
                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                }
            }
            isDownloadingPdf = false
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Biên Lai Điện Tử",
            onBack = onBack,
            trailing = {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(CircleShape)
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                        .border(0.75.dp, tokens.surfaceHairlineBorder, CircleShape)
                        .clickable { downloadSignedReceipt(shareMode = true) },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.Share, contentDescription = "Chia sẻ", tint = tokens.brandPrimary, modifier = Modifier.size(19.dp))
                }
            },
        )

        Column(
            modifier = Modifier
                .weight(1f)
                .imePadding()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(24.dp)) {
                Column(
                    modifier = Modifier.padding(18.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            SenAssetImage(SenMediaPaths.LOTUS_MARK, null, Modifier.size(34.dp), ContentScale.Fit)
                            Column {
                                Text("SENBANK", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                                Text("NGÂN HÀNG SỐ VIỆT NAM", fontSize = 9.5.sp, color = tokens.textSecondary)
                            }
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color(0xFFEFF6FF))
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                        ) {
                            Text("NAPAS 24/7", fontSize = 10.5.sp, fontWeight = FontWeight.Bold, color = Color(0xFF1D4ED8))
                        }
                    }

                    Spacer(modifier = Modifier.height(4.dp))

                    Box(
                        modifier = Modifier.size(64.dp).clip(CircleShape).background(Color(0xFFDCFCE7)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Box(
                            modifier = Modifier.size(38.dp).clip(CircleShape).background(Color(0xFF059669)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.Check, contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
                        }
                    }

                    Text("GIAO DỊCH ${currentTx.status}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color(0xFF059669))
                    Text(
                        text = MoneyFormatter.formatSignedVnd(currentTx.amount, isCredit = isCredit),
                        style = MaterialTheme.typography.headlineMedium.withTabularFigures().copy(
                            fontSize = 28.sp,
                            fontWeight = FontWeight.Bold,
                        ),
                        color = tokens.textPrimary,
                    )
                    Text(
                        text = currentTx.description ?: if (isCredit) "Nhận tiền vào tài khoản" else "Chuyển tiền tới người nhận",
                        style = MaterialTheme.typography.bodyMedium,
                        color = tokens.textSecondary,
                        textAlign = TextAlign.Center,
                    )

                    HorizontalDivider(thickness = 0.75.dp, color = tokens.surfaceHairlineBorder)

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clickable {
                                val cm = context.getSystemService(ClipboardManager::class.java)
                                cm?.setPrimaryClip(ClipData.newPlainText("TxID", currentTx.id))
                                Toast.makeText(context, "Đã sao chép mã giao dịch", Toast.LENGTH_SHORT).show()
                            }
                            .padding(horizontal = 16.dp, vertical = 10.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text("Mã giao dịch (TxID)", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary)
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                            Text(currentTx.id.take(18), style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.SemiBold), color = tokens.textPrimary)
                            Icon(Icons.Rounded.ContentCopy, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(14.dp))
                        }
                    }
                    SettingsKeyValueRow("Thời gian thực hiện", DETAIL_TIME_FMT.format(currentTx.createdAt))
                    SettingsKeyValueRow("Phí giao dịch", if (currentTx.fee.signum() == 0) "0 đ (Miễn phí)" else MoneyFormatter.formatVnd(currentTx.fee))
                    SettingsKeyValueRow("Đối tác / Thụ hưởng", currentTx.counterpartyName ?: "Ví Sen Hồng")
                    SettingsKeyValueRow("Nội dung giao dịch", currentTx.description ?: "—")
                    val paymentRef = transferMeta.strOrNull("transactionCode")
                    val paymentStatus = transferMeta.strOrNull("status")
                    if (!paymentRef.isNullOrBlank()) {
                        SettingsKeyValueRow("Mã chuẩn chi hệ thống", paymentRef)
                    }
                    if (!paymentStatus.isNullOrBlank()) {
                        SettingsKeyValueRow("Trạng thái đối soát Saga", paymentStatus)
                    }
                    SettingsKeyValueRow("Kênh giao dịch", "Sen Mobile Native", showDivider = pkiSha256 != null)

                    pkiSha256?.let { sha ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color(0xFFECFDF5))
                                .padding(10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(18.dp))
                            Column {
                                Text("Biên lai đã ký số PKI${pkiSerial?.let { " • Serial $it" } ?: ""}", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                                Text("SHA-256: ${sha.take(28)}...", fontSize = 10.5.sp, color = Color(0xFF065F46))
                            }
                        }
                    }
                }
            }

            if (walletRepository != null) {
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    SenActionButton(
                        text = "Ký số & Tải PDF",
                        loading = isDownloadingPdf,
                        onClick = { downloadSignedReceipt(shareMode = false) },
                        modifier = Modifier.weight(1f),
                    )
                    SenActionButton(
                        text = "Chia sẻ biên lai",
                        secondary = true,
                        onClick = ::shareReceiptSummary,
                        modifier = Modifier.weight(1f),
                    )
                }
            }

            SenActionButton(
                text = if (showDisputeBox) "Ẩn khung tra soát" else "Yêu cầu tra soát / Khiếu nại",
                secondary = true,
                onClick = { showDisputeBox = !showDisputeBox },
                modifier = Modifier.fillMaxWidth(),
            )
            TextButton(
                onClick = onOpenDisputes,
                modifier = Modifier.align(Alignment.CenterHorizontally),
            ) {
                Text("Xem danh sách tra soát & khiếu nại", color = tokens.brandPrimaryText, fontWeight = FontWeight.SemiBold)
            }

            if (showDisputeBox) {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text("Gửi yêu cầu tra soát / khiếu nại", style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                        OutlinedTextField(
                            value = disputeReason,
                            onValueChange = { disputeReason = it },
                            label = { Text("Lý do tra soát") },
                            shape = RoundedCornerShape(14.dp),
                            modifier = Modifier.fillMaxWidth(),
                        )
                        feedback?.let { Text(it, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText) }
                        SenActionButton(
                            text = "Gửi tra soát",
                            loading = isLoading,
                            onClick = {
                                if (disputeReason.isBlank()) return@SenActionButton
                                scope.launch {
                                    isLoading = true
                                    val reasonText = disputeReason.trim()
                                    val res = supportRepository.createDispute(currentTx.id, reasonText)
                                    val finalOk = if (res is AppResult.Success) {
                                        true
                                    } else {
                                        supportRepository.createSupportTicket(
                                            subject = "Tra soát giao dịch ${currentTx.id.take(12)}",
                                            initialMessage = reasonText,
                                            category = "TRANSACTION_DISPUTE",
                                        ) is AppResult.Success
                                    }
                                    if (finalOk) {
                                        feedback = "Đã ghi nhận yêu cầu tra soát cho giao dịch này."
                                        disputeReason = ""
                                    } else {
                                        feedback = (res as? AppResult.Failure)?.error?.message ?: "Không gửi được tra soát"
                                    }
                                    isLoading = false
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
