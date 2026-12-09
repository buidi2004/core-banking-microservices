package com.senhong.bank.nativeapp.feature.lifestyle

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
import com.senhong.bank.core.data.api.VasProductDto
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.boolOrNull
import com.senhong.bank.core.data.repository.intOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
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
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import java.math.BigDecimal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun LifestyleOrdersScreen(
    lifestyleRepository: LifestyleRepository,
    onOpenServiceCategory: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var tabId by rememberSaveable { mutableStateOf("orders") }
    var orders by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var providers by remember { mutableStateOf<List<JsonObject>>(emptyList()) }
    var products by remember { mutableStateOf<List<VasProductDto>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }
    var errorMessage by remember { mutableStateOf<String?>(null) }
    var reloadTick by remember { mutableIntStateOf(0) }

    var selectedOrder by remember { mutableStateOf<JsonObject?>(null) }
    var isLoadingOrderDetail by remember { mutableStateOf(false) }

    LaunchedEffect(reloadTick) {
        isLoading = true
        errorMessage = null
        coroutineScope {
            val ordersDef = async { lifestyleRepository.getLifestyleOrders() }
            val providersDef = async { lifestyleRepository.getProviders() }
            val productsDef = async { lifestyleRepository.getLifestyleProducts() }

            when (val oRes = ordersDef.await()) {
                is AppResult.Success -> orders = oRes.data
                is AppResult.Failure -> errorMessage = oRes.error.message
            }
            when (val pRes = providersDef.await()) {
                is AppResult.Success -> providers = pRes.data
                is AppResult.Failure -> Unit
            }
            when (val prodRes = productsDef.await()) {
                is AppResult.Success -> products = prodRes.data
                is AppResult.Failure -> Unit
            }
        }
        isLoading = false
    }

    Column(modifier = Modifier.fillMaxSize()) {
        SenInnerTopBar(
            title = "Đơn hàng Tiện ích & VAS",
            subtitle = "Lịch sử đơn hàng, nhà cung cấp & gói dịch vụ",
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
                "orders" to "Đơn của tôi (${orders.size})",
                "catalog" to "Đối tác & Gói (${providers.size + products.size})",
            ),
            selectedId = tabId,
            onSelect = { tabId = it },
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
            if (tabId == "orders") {
                if (!isLoading && orders.isEmpty()) {
                    item {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                            Column(
                                modifier = Modifier.padding(18.dp),
                                verticalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Text(
                                    text = "Chưa có đơn hàng VAS nào",
                                    style = MaterialTheme.typography.titleMedium,
                                    color = tokens.textPrimary,
                                    fontWeight = FontWeight.Bold,
                                )
                                Text(
                                    text = "Các đơn nạp Data 4G, thẻ Game, vé máy bay và bảo hiểm sẽ hiển thị tại đây ngay khi bạn thực hiện giao dịch.",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = tokens.textSecondary,
                                )
                                SenActionButton(
                                    text = "Khám phá gói dịch vụ VAS",
                                    onClick = { tabId = "catalog" },
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                } else {
                    items(
                        items = orders,
                        key = { it.strOrNull("id") ?: it.strOrNull("orderCode") ?: it.hashCode().toString() },
                    ) { order ->
                        val orderId = order.strOrNull("id").orEmpty().ifBlank { order.strOrNull("orderCode").orEmpty() }
                        val orderCode = order.strOrNull("orderCode").orEmpty().ifBlank { orderId.take(14) }
                        val status = order.strOrNull("status").orEmpty().uppercase().ifBlank { "PENDING" }
                        val amount = order.longOrNull("amountVnd") ?: 0L
                        val category = order.strOrNull("category").orEmpty().ifBlank { "VAS" }
                        val sku = order.strOrNull("productSku").orEmpty().ifBlank { "—" }
                        val provider = order.strOrNull("providerCode").orEmpty().ifBlank { "—" }
                        val createdAt = order.strOrNull("createdAt").orEmpty().take(19).replace('T', ' ')
                        val isDone = status == "FULFILLED" || status == "COMPLETED" || status == "SUCCESS"
                        val isFail = status == "FAILED" || status == "REFUNDED"

                        LiquidGlassSurface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable(enabled = !isLoadingOrderDetail && orderId.isNotBlank()) {
                                    selectedOrder = order
                                    scope.launch {
                                        isLoadingOrderDetail = true
                                        when (val dRes = lifestyleRepository.getLifestyleOrderDetail(orderId)) {
                                            is AppResult.Success -> dRes.data?.let { selectedOrder = it }
                                            is AppResult.Failure -> Toast.makeText(context, dRes.error.message, Toast.LENGTH_SHORT).show()
                                        }
                                        isLoadingOrderDetail = false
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
                                        text = MoneyFormatter.formatVnd(BigDecimal.valueOf(amount)),
                                        style = MaterialTheme.typography.titleMedium.withTabularFigures(),
                                        color = tokens.textPrimary,
                                        fontWeight = FontWeight.ExtraBold,
                                    )
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(8.dp))
                                            .background(
                                                when {
                                                    isDone -> Color(0xFFDCFCE7)
                                                    isFail -> Color(0xFFFEE2E2)
                                                    else -> Color(0xFFFEF3C7)
                                                },
                                            )
                                            .padding(horizontal = 8.dp, vertical = 3.dp),
                                    ) {
                                        Text(
                                            text = status,
                                            fontSize = 11.sp,
                                            fontWeight = FontWeight.Bold,
                                            color = when {
                                                isDone -> Color(0xFF047857)
                                                isFail -> Color(0xFFB91C1C)
                                                else -> Color(0xFFB45309)
                                            },
                                        )
                                    }
                                }
                                SettingsKeyValueRow("Mã đơn hàng", orderCode)
                                SettingsKeyValueRow("Danh mục / Đối tác", "$category · $provider")
                                SettingsKeyValueRow("Gói sản phẩm (SKU)", sku)
                                SettingsKeyValueRow("Thời gian", createdAt.ifBlank { "—" }, showDivider = false)
                            }
                        }
                    }
                }
            } else {
                if (providers.isNotEmpty()) {
                    item {
                        LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                            Column(
                                modifier = Modifier.padding(16.dp),
                                verticalArrangement = Arrangement.spacedBy(8.dp),
                            ) {
                                Text(
                                    text = "Nhà cung cấp liên kết (${providers.size})",
                                    style = MaterialTheme.typography.titleMedium,
                                    color = tokens.textPrimary,
                                    fontWeight = FontWeight.Bold,
                                )
                                providers.forEachIndexed { idx, p ->
                                    val name = p.strOrNull("name").orEmpty().ifBlank { p.strOrNull("code").orEmpty() }
                                    val cat = p.strOrNull("category").orEmpty()
                                    val active = p.boolOrNull("active") ?: true
                                    val bps = p.intOrNull("commissionBps") ?: 0
                                    val commLabel = if (bps > 0) " · ${bps / 100.0}%" else ""
                                    SettingsKeyValueRow(
                                        label = "$name ($cat)",
                                        value = (if (active) "Hoạt động" else "Tạm ngưng") + commLabel,
                                        showDivider = idx < providers.lastIndex,
                                    )
                                }
                            }
                        }
                    }
                }

                if (products.isNotEmpty()) {
                    item {
                        Text(
                            text = "Danh mục gói dịch vụ VAS (${products.size})",
                            style = MaterialTheme.typography.titleMedium,
                            color = tokens.textPrimary,
                            fontWeight = FontWeight.Bold,
                            modifier = Modifier.padding(top = 4.dp),
                        )
                    }
                    items(
                        items = products,
                        key = { "${it.sku}-${it.category}-${it.providerCode}" },
                    ) { prod ->
                        LiquidGlassSurface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onOpenServiceCategory(mapCategoryRoute(prod.category)) },
                        ) {
                            Row(
                                modifier = Modifier.padding(14.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                    Text(
                                        text = prod.name.ifBlank { prod.sku },
                                        style = MaterialTheme.typography.bodyLarge,
                                        fontWeight = FontWeight.Bold,
                                        color = tokens.textPrimary,
                                    )
                                    Text(
                                        text = "${prod.category} · ${prod.providerCode ?: "SEN"} · ${prod.sku}",
                                        style = MaterialTheme.typography.bodySmall,
                                        color = tokens.textSecondary,
                                    )
                                }
                                Text(
                                    text = MoneyFormatter.formatVnd(BigDecimal.valueOf(prod.priceVnd)),
                                    style = MaterialTheme.typography.titleSmall.withTabularFigures(),
                                    fontWeight = FontWeight.ExtraBold,
                                    color = tokens.brandPrimaryText,
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    selectedOrder?.let { order ->
        val amount = order.longOrNull("amountVnd") ?: 0L
        val commission = order.longOrNull("commissionVnd") ?: 0L
        val fulfillmentSummary = summarizeJsonElement(order["fulfillment"])
        val inputSummary = summarizeJsonElement(order["customerInput"])
        ModalBottomSheet(onDismissRequest = { if (!isLoadingOrderDetail) selectedOrder = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .verticalScroll(rememberScrollState())
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Chi tiết đơn hàng VAS",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary,
                )
                if (isLoadingOrderDetail) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                SettingsKeyValueRow("Mã đơn", order.strOrNull("orderCode") ?: order.strOrNull("id") ?: "—")
                SettingsKeyValueRow("Trạng thái", order.strOrNull("status") ?: "—")
                SettingsKeyValueRow("Danh mục", order.strOrNull("category") ?: "—")
                SettingsKeyValueRow("Nhà cung cấp", order.strOrNull("providerCode") ?: "—")
                SettingsKeyValueRow("Gói (SKU)", order.strOrNull("productSku") ?: "—")
                SettingsKeyValueRow("Số tiền thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(amount)))
                if (commission > 0L) {
                    SettingsKeyValueRow("Chiết khấu / Hoa hồng", MoneyFormatter.formatVnd(BigDecimal.valueOf(commission)))
                }
                order.strOrNull("providerRef")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Mã tham chiếu NCC", it)
                }
                order.strOrNull("walletTransactionId")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Mã giao dịch ví", it)
                }
                order.strOrNull("refundTransactionId")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Mã giao dịch hoàn tiền", it)
                }
                if (inputSummary.isNotBlank()) {
                    SettingsKeyValueRow("Thông tin khách hàng", inputSummary)
                }
                if (fulfillmentSummary.isNotBlank()) {
                    SettingsKeyValueRow("Kết quả trả về (Fulfillment)", fulfillmentSummary)
                }
                order.strOrNull("failureReason")?.takeIf { it.isNotBlank() }?.let {
                    SettingsKeyValueRow("Lý do lỗi", it)
                }
                SettingsKeyValueRow(
                    label = "Cập nhật gần nhất",
                    value = order.strOrNull("updatedAt")?.take(19)?.replace('T', ' ') ?: "—",
                    showDivider = false,
                )
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}

private fun mapCategoryRoute(category: String): String = when (category.uppercase()) {
    "DATA", "TELCO", "MOBILE", "TOPUP" -> "data_4g"
    "GAMECARD", "GAME_CARD" -> "game_card"
    "INSURANCE" -> "insurance"
    "FLIGHT" -> "flight"
    "LOTTERY" -> "vietlott"
    else -> "all_services"
}

private fun summarizeJsonElement(el: kotlinx.serialization.json.JsonElement?): String = when (el) {
    null -> ""
    is JsonPrimitive -> el.contentOrNull.orEmpty()
    is JsonObject -> el.entries.joinToString(" · ") { (k, v) ->
        val txt = (v as? JsonPrimitive)?.contentOrNull ?: v.toString()
        "$k: $txt"
    }.take(180)
    else -> el.toString().take(180)
}
