package com.senhong.bank.nativeapp.feature.finance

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
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.DeleteOutline
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.LocalOffer
import androidx.compose.material.icons.rounded.RadioButtonUnchecked
import androidx.compose.material.icons.rounded.Savings
import androidx.compose.material.icons.rounded.Sync
import androidx.compose.material.icons.rounded.WaterDrop
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.BillLookupDto
import com.senhong.bank.core.data.api.BillSubscriptionDto
import com.senhong.bank.core.data.api.LoanAccountDto
import com.senhong.bank.core.data.api.LoanProductDto
import com.senhong.bank.core.data.api.SavingsAccountDto
import com.senhong.bank.core.data.api.SavingsProductDto
import com.senhong.bank.core.data.api.SavingsTermRateDto
import com.senhong.bank.core.data.repository.BillRepository
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.LoanRepository
import com.senhong.bank.core.data.repository.ProfileSupportRepository
import com.senhong.bank.core.data.repository.PromotionRepository
import com.senhong.bank.core.data.repository.SavingsRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.doubleOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.components.SenInnerTopBar
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.ekyc.PaymentAuthCoordinatorDialog
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import java.math.BigDecimal
import kotlin.math.roundToLong

private data class SavedBillTemplate(
    val title: String,
    val providerCode: String,
    val type: String,
    val dueDate: String,
    val amount: BigDecimal? = null,
)

private val SAVED_BILLS = listOf(
    SavedBillTemplate("Điện Nhà Riêng (Hà Nội)", "PE0100123456", "ELECTRICITY", "10/09/2026", BigDecimal("845000")),
    SavedBillTemplate("Nước Sinh Hoạt Chung Cư", "NW02998811", "WATER", "15/09/2026", BigDecimal("215000")),
    SavedBillTemplate("Cáp Quang FPT Gia Đình", "FPT88992200", "INTERNET", "20/09/2026", BigDecimal("295000")),
)

private val DEFAULT_SAVINGS_PRODUCTS = listOf(
    SavingsProductDto(
        productType = "TIET_KIEM_PHAT_LOC",
        productName = "Tiết kiệm Phát Lộc",
        description = "Lãi suất cao nhất · Bảo chứng tiền gửi 100%",
        badge = "Lãi cao nhất",
        minDeposit = 100_000.0,
        baseRate = 6.2,
        terms = listOf(
            SavingsTermRateDto(1, 4.5, "Ngắn hạn"),
            SavingsTermRateDto(3, 5.1, null),
            SavingsTermRateDto(6, 6.2, "Phổ biến"),
            SavingsTermRateDto(12, 7.1, "Ưu đãi"),
        ),
    ),
    SavingsProductDto(
        productType = "TIET_KIEM_TRA_LAI_THANG",
        productName = "Tiết kiệm Trả Lãi Hàng Tháng",
        description = "Nhận tiền lãi định kỳ mỗi tháng về ví chính",
        badge = "Thu nhập đều",
        minDeposit = 1_000_000.0,
        baseRate = 5.8,
        terms = listOf(
            SavingsTermRateDto(3, 4.8, null),
            SavingsTermRateDto(6, 5.8, "Phổ biến"),
            SavingsTermRateDto(12, 6.6, null),
        ),
    ),
    SavingsProductDto(
        productType = "TICH_LUY_GUI_GOP",
        productName = "Tích Lũy Gửi Góp",
        description = "Gửi góp linh hoạt · Rút gốc từng phần từ 100.000đ",
        badge = "Linh hoạt",
        minDeposit = 100_000.0,
        baseRate = 5.4,
        terms = listOf(
            SavingsTermRateDto(1, 4.0, null),
            SavingsTermRateDto(6, 5.4, null),
            SavingsTermRateDto(12, 6.4, null),
        ),
    ),
)

private val DEFAULT_LOAN_PRODUCTS = listOf(
    LoanProductDto(
        productType = "VAY_TIEU_DUNG_NHANH",
        productName = "Vay Tiêu Dùng Sen Hồng",
        description = "Duyệt tự động 15 phút, giải ngân trực tiếp vào ví Sen Hồng",
        minAmount = 5_000_000.0,
        maxAmount = 50_000_000.0,
        annualRate = 14.4,
        availableTerms = listOf(3, 6, 12, 24),
    ),
    LoanProductDto(
        productType = "VAY_THAU_CHI",
        productName = "Vay Thấu Chi Tiêu Dùng",
        description = "Chi tiêu trước trả tiền sau, miễn lãi tối đa 45 ngày",
        minAmount = 5_000_000.0,
        maxAmount = 30_000_000.0,
        annualRate = 13.5,
        availableTerms = listOf(3, 6, 12),
    ),
)

/**
 * Thanh Toán Hóa Đơn:
 * - Tích hợp Danh bạ hóa đơn, Auto-Debit Subscriptions (`/bills/subscriptions`),
 * - Nguồn tiền (`/funding-sources`), áp mã Voucher (`/promotions/apply`),
 * - Xác thực PIN + QĐ 2345 (khuôn mặt khi >= 10.000.000đ) trước khi gọi `/bills/pay`.
 */
@Composable
fun BillPaymentScreen(
    walletId: String,
    billRepository: BillRepository,
    dailySpentVnd: Long = 0L,
    profileSupportRepository: ProfileSupportRepository? = null,
    promotionRepository: PromotionRepository? = null,
    transferRepository: TransferRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    deviceId: String = "",
    onForgotPin: () -> Unit = {},
    onBack: () -> Unit,
    onPaidSuccess: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var billType by rememberSaveable { mutableStateOf("ELECTRICITY") }
    var customerCode by rememberSaveable { mutableStateOf("") }
    var providerCode by rememberSaveable { mutableStateOf("EVN_HANOI") }
    var serviceCatTab by rememberSaveable { mutableIntStateOf(0) }
    var lookupResult by remember { mutableStateOf<BillLookupDto?>(null) }

    var subscriptions by remember { mutableStateOf<List<BillSubscriptionDto>>(emptyList()) }
    var savedBillTemplates by remember { mutableStateOf(SAVED_BILLS) }

    var promoCodeInput by rememberSaveable { mutableStateOf("") }
    var appliedDiscountVnd by rememberSaveable { mutableStateOf(0L) }
    var appliedPromoLabel by rememberSaveable { mutableStateOf<String?>(null) }

    var isLoading by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }
    var pendingPayRequest by remember { mutableStateOf<Pair<String, BigDecimal>?>(null) }

    suspend fun reloadAuxiliary() {
        when (val r = billRepository.getSubscriptions()) {
            is AppResult.Success -> {
                subscriptions = r.data
                if (r.data.isNotEmpty()) {
                    savedBillTemplates = r.data.map { sub ->
                        val type = when {
                            sub.billType.contains("WATER", ignoreCase = true) -> "WATER"
                            sub.billType.contains("INTERNET", ignoreCase = true) -> "INTERNET"
                            else -> "ELECTRICITY"
                        }
                        SavedBillTemplate(
                            title = "${sub.providerCode} - ${sub.customerCode}",
                            providerCode = sub.customerCode,
                            type = type,
                            dueDate = "Ngày ${sub.autoDebitDay} hàng tháng",
                        )
                    }
                }
            }
            is AppResult.Failure -> Unit
        }
    }

    LaunchedEffect(Unit) { reloadAuxiliary() }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFFAF9F6))
            .imePadding(),
    ) {
        SenInnerTopBar(title = "Thanh Toán Hóa Đơn", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(Brush.horizontalGradient(listOf(tokens.brandPrimaryDark, tokens.brandPrimary)))
                    .padding(16.dp),
                horizontalArrangement = Arrangement.spacedBy(12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = Color.White, modifier = Modifier.size(30.dp))
                Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                    Text("HOÀN TIỀN 5% HÓA ĐƠN GIA ĐÌNH", fontSize = 13.5.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    Text(
                        text = "Nhập mã SENHONG5 khi thanh toán Điện, Nước, Internet để nhận ưu đãi.",
                        fontSize = 11.5.sp,
                        color = Color.White.copy(alpha = 0.88f),
                    )
                }
            }

            // Saved Bills Quick Templates
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                Text("Danh bạ hóa đơn của tôi", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                Text("${savedBillTemplates.size} mẫu", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
            }

            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(20.dp)) {
                Column(modifier = Modifier.padding(vertical = 4.dp)) {
                    savedBillTemplates.forEachIndexed { idx, tpl ->
                        val icon = when (tpl.type) {
                            "WATER" -> Icons.Rounded.WaterDrop
                            "INTERNET" -> Icons.Rounded.Wifi
                            else -> Icons.Rounded.Bolt
                        }
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 14.dp, vertical = 12.dp),
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            Icon(icon, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(22.dp))
                            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(tpl.title, style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                Text("Mã KH: ${tpl.providerCode}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                                Text("Hạn cước: ${tpl.dueDate}", fontSize = 11.sp, fontWeight = FontWeight.Medium, color = tokens.brandPrimary)
                            }
                            Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(5.dp)) {
                                Text(
                                    text = tpl.amount?.let { MoneyFormatter.formatVnd(it) } ?: "Tra cứu số tiền",
                                    style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                    color = tokens.textPrimary,
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(tokens.buttonSecondaryBg)
                                        .border(0.75.dp, tokens.brandPrimary.copy(alpha = 0.4f), RoundedCornerShape(12.dp))
                                        .clickable {
                                            billType = tpl.type
                                            customerCode = tpl.providerCode
                                            appliedDiscountVnd = 0L
                                            appliedPromoLabel = null
                                            scope.launch {
                                                isLoading = true
                                                feedback = null
                                                when (val lookup = billRepository.lookup(tpl.type, tpl.providerCode)) {
                                                    is AppResult.Success -> lookupResult = lookup.data
                                                    is AppResult.Failure -> feedback = lookup.error.message
                                                }
                                                isLoading = false
                                            }
                                        }
                                        .padding(horizontal = 10.dp, vertical = 4.dp),
                                ) {
                                    Text("Thanh toán", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                                }
                            }
                        }
                        if (idx < savedBillTemplates.lastIndex) {
                            HorizontalDivider(modifier = Modifier.padding(horizontal = 14.dp), thickness = 0.5.dp, color = tokens.surfaceHairlineBorder)
                        }
                    }
                }
            }

            // Category Tabs + Bill Lookup
            Text("Tra cứu & thanh toán hóa đơn", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("Thiết yếu", "Tài chính & TD", "Dịch vụ công").forEachIndexed { idx, label ->
                    val active = idx == serviceCatTab
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (active) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                            .clickable { serviceCatTab = idx }
                            .padding(vertical = 9.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(label, fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else tokens.textPrimary, maxLines = 1)
                    }
                }
            }

            LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(
                            Triple("ELECTRICITY", "Điện", "EVN_HCM"),
                            Triple("WATER", "Nước", "SAWACO"),
                            Triple("INTERNET", "Internet", "FPT_TELECOM"),
                        ).forEach { (id, label, defProv) ->
                            val active = billType == id
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                    .clickable {
                                        billType = id
                                        providerCode = defProv
                                    }
                                    .padding(vertical = 10.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(label, style = MaterialTheme.typography.labelSmall, color = if (active) Color.White else tokens.buttonSecondaryFg)
                            }
                        }
                    }

                    OutlinedTextField(
                        value = customerCode,
                        onValueChange = { customerCode = it },
                        label = { Text("Mã khách hàng") },
                        placeholder = { Text("Ví dụ: PE0100123456") },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )

                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        SenActionButton(
                            text = "Tra cứu hóa đơn",
                            loading = isLoading,
                            onClick = {
                                if (customerCode.isBlank()) {
                                    feedback = "Vui lòng nhập Mã khách hàng"
                                    return@SenActionButton
                                }
                                scope.launch {
                                    isLoading = true
                                    feedback = null
                                    appliedDiscountVnd = 0L
                                    appliedPromoLabel = null
                                    when (val res = billRepository.lookup(billType, customerCode)) {
                                        is AppResult.Success -> lookupResult = res.data
                                        is AppResult.Failure -> feedback = res.error.message
                                    }
                                    isLoading = false
                                }
                            },
                            modifier = Modifier.weight(1.2f),
                        )
                        SenActionButton(
                            text = "+ Auto-Debit",
                            secondary = true,
                            onClick = {
                                val cleanCode = customerCode.trim()
                                if (cleanCode.isEmpty()) {
                                    feedback = "Nhập Mã khách hàng để đăng ký trích nợ tự động"
                                    return@SenActionButton
                                }
                                scope.launch {
                                    isLoading = true
                                    when (val res = billRepository.createSubscription(walletId, billType, cleanCode, providerCode)) {
                                        is AppResult.Success -> {
                                            Toast.makeText(context, "Đã đăng ký trích nợ tự động cho $cleanCode", Toast.LENGTH_SHORT).show()
                                            reloadAuxiliary()
                                        }
                                        is AppResult.Failure -> feedback = res.error.message
                                    }
                                    isLoading = false
                                }
                            },
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }

            // Active Auto-Debit Subscriptions from Backend
            LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Rounded.Sync, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
                        Text(
                            text = "Lịch trích nợ tự động (${subscriptions.size})",
                            style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                            color = tokens.textPrimary,
                        )
                    }
                    if (subscriptions.isEmpty()) {
                        Text(
                            text = "Chưa có hóa đơn trích nợ tự động nào. Nhập mã KH bên trên và bấm + Auto-Debit.",
                            style = MaterialTheme.typography.labelSmall,
                            color = tokens.textSecondary,
                        )
                    } else {
                        subscriptions.forEach { sub ->
                            Row(
                                modifier = Modifier.fillMaxWidth().padding(vertical = 4.dp),
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Column(modifier = Modifier.weight(1f)) {
                                    Text("${sub.billType} · ${sub.customerCode}", style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.SemiBold), color = tokens.textPrimary)
                                    Text("${sub.providerCode} • Ngày ${sub.autoDebitDay} hàng tháng • ${sub.status}", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                                }
                                IconButton(
                                    onClick = {
                                        scope.launch {
                                            when (billRepository.cancelSubscription(sub.id)) {
                                                is AppResult.Success -> {
                                                    Toast.makeText(context, "Đã hủy lịch Auto-Debit", Toast.LENGTH_SHORT).show()
                                                    reloadAuxiliary()
                                                }
                                                is AppResult.Failure -> Unit
                                            }
                                        }
                                    },
                                ) {
                                    Icon(Icons.Rounded.DeleteOutline, contentDescription = "Hủy", tint = tokens.financialDebit)
                                }
                            }
                        }
                    }
                }
            }

            lookupResult?.let { bill ->
                val billId = bill.billId ?: bill.id ?: customerCode
                val rawAmount = BigDecimal.valueOf(bill.amount)
                val payableAmount = rawAmount.subtract(BigDecimal.valueOf(appliedDiscountVnd)).coerceAtLeast(BigDecimal("1000"))

                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        Text(bill.providerName ?: billType, style = MaterialTheme.typography.titleMedium, color = tokens.textPrimary)
                        bill.customerName?.let {
                            Text("Khách hàng: $it", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary)
                        }

                        // BE hiện chưa hỗ trợ chọn nguồn tiền cho thanh toán hóa đơn (mục 3.3),
                        // nên ghi rõ nguồn tiền thực tế thay vì hiển thị chip không có tác dụng.
                        Text(
                            text = "Nguồn tiền: Ví chính Sen Hồng (trừ trực tiếp khi thanh toán)",
                            style = MaterialTheme.typography.labelMedium,
                            color = tokens.textSecondary,
                        )

                        if (promotionRepository != null) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                OutlinedTextField(
                                    value = promoCodeInput,
                                    onValueChange = { promoCodeInput = it.uppercase() },
                                    label = { Text("Mã ưu đãi (VD: SENHONG5)") },
                                    leadingIcon = { Icon(Icons.Rounded.LocalOffer, contentDescription = null) },
                                    singleLine = true,
                                    shape = RoundedCornerShape(12.dp),
                                    modifier = Modifier.weight(1f),
                                )
                                SenActionButton(
                                    text = "Áp dụng",
                                    secondary = true,
                                    onClick = {
                                        if (promoCodeInput.isBlank()) return@SenActionButton
                                        scope.launch {
                                            when (val res = promotionRepository.applyCode(promoCodeInput, rawAmount.toLong())) {
                                                is AppResult.Success -> {
                                                    val dto = res.data
                                                    val disc = dto.discountValue
                                                        ?: dto.discountAmount?.toLong()
                                                        ?: dto.discountPercent?.let { (rawAmount.toLong() * it / 100.0).toLong() }
                                                        ?: 0L
                                                    appliedDiscountVnd = disc
                                                    appliedPromoLabel = "Đã giảm ${MoneyFormatter.formatVnd(BigDecimal(disc))}"
                                                }
                                                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                                            }
                                        }
                                    },
                                )
                            }
                            appliedPromoLabel?.let {
                                Text(it, fontSize = 12.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF059669))
                            }
                        }

                        Text(
                            text = MoneyFormatter.formatVnd(payableAmount),
                            style = MaterialTheme.typography.headlineSmall.withTabularFigures(),
                            color = tokens.brandPrimary,
                        )
                        SenActionButton(
                            text = if (payableAmount >= BigDecimal("10000000")) "Xác thực QĐ 2345 & Thanh toán" else "Thanh toán ngay",
                            loading = isLoading,
                            onClick = {
                                if (transferRepository != null && ekycAiRepository != null) {
                                    pendingPayRequest = billId to payableAmount
                                } else {
                                    scope.launch {
                                        isLoading = true
                                        when (val res = billRepository.payBill(walletId, billId, payableAmount)) {
                                            is AppResult.Success -> {
                                                feedback = "Thanh toán hóa đơn thành công!"
                                                lookupResult = null
                                                onPaidSuccess()
                                            }
                                            is AppResult.Failure -> feedback = res.error.message
                                        }
                                        isLoading = false
                                    }
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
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

    val pendingPay = pendingPayRequest
    if (transferRepository != null && ekycAiRepository != null) {
        PaymentAuthCoordinatorDialog(
            visible = pendingPay != null,
            amountVnd = pendingPay?.second?.toLong() ?: 0L,
            dailySpentVnd = dailySpentVnd,
            summaryText = pendingPay?.let { "Hóa đơn ${it.first} · ${MoneyFormatter.formatVnd(it.second)}" }.orEmpty(),
            ekycAiRepository = ekycAiRepository,
            transferRepository = transferRepository,
            deviceId = deviceId,
            onForgotPin = onForgotPin,
            onDismiss = { pendingPayRequest = null },
            onAuthorized = { pinToken, biometricToken ->
                val current = pendingPay ?: return@PaymentAuthCoordinatorDialog
                pendingPayRequest = null
                scope.launch {
                    isLoading = true
                    feedback = null
                    when (val res = billRepository.payBill(walletId, current.first, current.second, pinToken, biometricToken)) {
                        is AppResult.Success -> {
                            feedback = "Thanh toán hóa đơn thành công!"
                            lookupResult = null
                            onPaidSuccess()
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
 * Tiết Kiệm Sinh Lời (`savings-wealth-service`):
 * - Tải danh mục thật từ `GET /savings/products`.
 * - Mở sổ gửi kèm PIN, hiển thị đúng `principal` + `productName`,
 * - Bấm vào sổ mở màn `SavingsDetailScreen` để xem lãi dự thu, rút gốc một phần & tất toán.
 */
@Composable
fun SavingsScreen(
    walletId: String,
    savingsRepository: SavingsRepository,
    dailySpentVnd: Long = 0L,
    transferRepository: TransferRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    deviceId: String = "",
    onOpenSavingsDetail: (String) -> Unit = {},
    onForgotPin: () -> Unit = {},
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val scope = rememberCoroutineScope()
    var activeTab by rememberSaveable { mutableIntStateOf(0) }
    var selectedPackage by rememberSaveable { mutableIntStateOf(0) }
    var products by remember { mutableStateOf(DEFAULT_SAVINGS_PRODUCTS) }
    var accounts by remember { mutableStateOf<List<SavingsAccountDto>>(emptyList()) }
    var amountInput by rememberSaveable { mutableStateOf("5000000") }
    var termMonths by rememberSaveable { mutableIntStateOf(6) }
    var isLoading by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }

    var pendingOpenAmount by remember { mutableStateOf<BigDecimal?>(null) }

    fun reload() {
        scope.launch {
            isLoading = true
            coroutineScope {
                val prodDef = async { savingsRepository.getProducts() }
                val accDef = async { savingsRepository.getMySavings() }
                when (val pRes = prodDef.await()) {
                    is AppResult.Success -> if (pRes.data.isNotEmpty()) products = pRes.data
                    is AppResult.Failure -> Unit
                }
                when (val aRes = accDef.await()) {
                    is AppResult.Success -> accounts = aRes.data
                    is AppResult.Failure -> Unit
                }
            }
            isLoading = false
        }
    }

    LaunchedEffect(Unit) { reload() }

    val selectedProd = products[selectedPackage.coerceIn(0, products.lastIndex)]
    val availableTerms = selectedProd.terms.takeIf { it.isNotEmpty() }
        ?: listOf(
            SavingsTermRateDto(1, 4.5, null),
            SavingsTermRateDto(3, 5.1, null),
            SavingsTermRateDto(6, 6.2, null),
            SavingsTermRateDto(12, 7.1, null),
        )

    LaunchedEffect(selectedPackage, availableTerms) {
        if (availableTerms.none { it.months == termMonths }) {
            termMonths = availableTerms.firstOrNull()?.months ?: 6
        }
    }

    Column(modifier = Modifier.fillMaxSize().imePadding()) {
        SenInnerTopBar(title = "Tiết Kiệm Sinh Lời", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                listOf("✓ Mở sổ tiết kiệm", "Sổ của tôi (${accounts.size})").forEachIndexed { idx, label ->
                    val active = activeTab == idx
                    Box(
                        modifier = Modifier
                            .weight(1f)
                            .clip(RoundedCornerShape(16.dp))
                            .background(if (active) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, if (active) tokens.chipSelectedBg else tokens.surfaceHairlineBorder, RoundedCornerShape(16.dp))
                            .clickable { activeTab = idx }
                            .padding(vertical = 11.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(label, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) Color.White else tokens.textPrimary)
                    }
                }
            }

            if (activeTab == 0) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(22.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF0F7FF))
                        .border(0.75.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(22.dp))
                        .padding(16.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(Color.White)
                                .border(0.75.dp, tokens.brandPrimary, RoundedCornerShape(10.dp))
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                        ) {
                            Text("🔒 TIẾT KIỆM BẢO CHỨNG NHNN", fontSize = 9.5.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                        }
                        Text("Tiết Kiệm Sen Lộc Phát", fontSize = 18.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Text("Lãi suất vượt trội đến 7.4%/năm · Bảo hiểm tiền gửi 100%", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    SenAssetImage("images/banking_savings.webp", null, Modifier.size(80.dp).clip(RoundedCornerShape(14.dp)), ContentScale.Crop)
                }

                Text("Chọn gói tiết kiệm", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                products.forEachIndexed { idx, prod ->
                    val active = selectedPackage == idx
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(20.dp))
                            .background(if (active) tokens.brandPrimary.copy(alpha = 0.12f) else if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(if (active) 1.5.dp else 0.75.dp, if (active) tokens.brandPrimary else tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                            .clickable { selectedPackage = idx }
                            .padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Box(
                            modifier = Modifier.size(40.dp).clip(CircleShape).background(if (active) tokens.brandPrimary else tokens.buttonSecondaryBg),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.Savings, contentDescription = null, tint = if (active) Color.White else tokens.brandPrimary, modifier = Modifier.size(20.dp))
                        }
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Text(prod.resolvedName, style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = if (active) tokens.brandPrimary else tokens.textPrimary)
                            Text(prod.description ?: "Lãi suất cơ bản ${prod.baseRate ?: prod.interestRate}%/năm", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                        }
                        Icon(
                            imageVector = if (active) Icons.Rounded.CheckCircle else Icons.Rounded.RadioButtonUnchecked,
                            contentDescription = null,
                            tint = if (active) tokens.brandPrimary else tokens.textSecondary,
                        )
                    }
                }

                Text("Số tiền & Kỳ hạn gửi", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        OutlinedTextField(
                            value = amountInput,
                            onValueChange = { amountInput = it.filter { ch -> ch.isDigit() }.take(12) },
                            label = { Text("Số tiền gửi (VND)") },
                            supportingText = {
                                Text("Tối thiểu ${MoneyFormatter.formatVnd(BigDecimal.valueOf(selectedProd.resolvedMinDeposit))}")
                            },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                            shape = RoundedCornerShape(14.dp),
                            modifier = Modifier.fillMaxWidth(),
                        )
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            availableTerms.forEach { tr ->
                                val active = termMonths == tr.months
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                        .clickable { termMonths = tr.months }
                                        .padding(vertical = 8.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                ) {
                                    Text("${tr.months}T", style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontWeight = FontWeight.Bold), color = if (active) Color.White else tokens.buttonSecondaryFg)
                                    Text("${tr.rate}%", fontSize = 10.sp, color = if (active) Color.White.copy(alpha = 0.85f) else tokens.brandPrimary)
                                }
                            }
                        }
                        SenActionButton(
                            text = "Mở sổ tiết kiệm ngay",
                            loading = isLoading,
                            onClick = {
                                val amt = amountInput.toBigDecimalOrNull() ?: return@SenActionButton
                                if (transferRepository != null && ekycAiRepository != null) {
                                    pendingOpenAmount = amt
                                } else {
                                    scope.launch {
                                        isLoading = true
                                        when (val res = savingsRepository.openSavings(walletId, selectedProd.productType, termMonths, amt)) {
                                            is AppResult.Success -> {
                                                feedback = "Mở sổ tiết kiệm thành công!"
                                                onBalanceChanged()
                                                reload()
                                                activeTab = 1
                                            }
                                            is AppResult.Failure -> {
                                                feedback = res.error.message
                                                isLoading = false
                                            }
                                        }
                                    }
                                }
                            },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            } else {
                if (accounts.isEmpty()) {
                    LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                        Text("Bạn chưa có sổ tiết kiệm nào. Hãy mở sổ mới để hưởng lãi suất đến 7.4%/năm!", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary, modifier = Modifier.padding(18.dp))
                    }
                } else {
                    accounts.forEach { acc ->
                        val principal = BigDecimal.valueOf(acc.resolvedPrincipal)
                        LiquidGlassSurface(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clickable { onOpenSavingsDetail(acc.id) },
                        ) {
                            Column(modifier = Modifier.padding(16.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                    Text(acc.resolvedName, style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                                    Text(acc.status, style = MaterialTheme.typography.labelSmall, color = tokens.financialCredit)
                                }
                                Text(MoneyFormatter.formatVnd(principal), style = MaterialTheme.typography.titleLarge.withTabularFigures(), color = tokens.brandPrimary)
                                Text(
                                    text = "Số sổ: ${acc.accountNumber ?: acc.id.take(10)} · Kỳ hạn ${acc.termMonths} tháng · ${acc.interestRate}%/năm",
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                                    color = tokens.textSecondary,
                                )
                                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    SenActionButton(
                                        text = "Chi tiết & Rút một phần",
                                        secondary = true,
                                        onClick = { onOpenSavingsDetail(acc.id) },
                                        modifier = Modifier.weight(1f),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            feedback?.let {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Text(it, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText, modifier = Modifier.padding(14.dp))
                }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }

    val openAmt = pendingOpenAmount
    if (transferRepository != null && ekycAiRepository != null) {
        PaymentAuthCoordinatorDialog(
            visible = openAmt != null,
            amountVnd = openAmt?.toLong() ?: 0L,
            dailySpentVnd = dailySpentVnd,
            summaryText = openAmt?.let { "Mở sổ ${selectedProd.resolvedName} · ${MoneyFormatter.formatVnd(it)}" }.orEmpty(),
            requireFaceCheck = false,
            ekycAiRepository = ekycAiRepository,
            transferRepository = transferRepository,
            deviceId = deviceId,
            onForgotPin = onForgotPin,
            onDismiss = { pendingOpenAmount = null },
            onAuthorized = { pinToken, _ ->
                val currentAmt = openAmt ?: return@PaymentAuthCoordinatorDialog
                pendingOpenAmount = null
                scope.launch {
                    isLoading = true
                    when (val res = savingsRepository.openSavings(walletId, selectedProd.productType, termMonths, currentAmt, pinToken = pinToken)) {
                        is AppResult.Success -> {
                            feedback = "Mở sổ tiết kiệm thành công!"
                            onBalanceChanged()
                            reload()
                            activeTab = 1
                        }
                        is AppResult.Failure -> {
                            feedback = res.error.message
                            isLoading = false
                        }
                    }
                }
            },
        )
    }
}

/**
 * Vay Tiêu Dùng Tức Thì (`lending-service` C#):
 * - Tải danh mục thật `GET /loans/products` (`VAY_TIEU_DUNG_NHANH`, `VAY_THAU_CHI`).
 * - Bắt buộc xác thực OTP (`POST /auth/loan/otp` + `POST /auth/loan/otp/verify`) + PIN giao dịch (`pinToken`).
 * - Hỗ trợ điều hướng `LoanScheduleScreen` để xem lịch trả nợ / thanh toán từng kỳ / tất toán sớm.
 */
@Composable
fun QuickLoanScreen(
    walletId: String,
    loanRepository: LoanRepository,
    dailySpentVnd: Long = 0L,
    transferRepository: TransferRepository? = null,
    ekycAiRepository: EkycAiRepository? = null,
    deviceId: String = "",
    onOpenLoanSchedule: (String) -> Unit = {},
    onForgotPin: () -> Unit = {},
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var products by remember { mutableStateOf(DEFAULT_LOAN_PRODUCTS) }
    var loans by remember { mutableStateOf<List<LoanAccountDto>>(emptyList()) }
    var selectedPkg by rememberSaveable { mutableIntStateOf(0) }
    var sliderMillions by rememberSaveable { mutableFloatStateOf(15f) }
    var termMonths by rememberSaveable { mutableIntStateOf(6) }
    var repaymentMethod by rememberSaveable { mutableStateOf("REDUCING_BALANCE") }
    var purposeInput by rememberSaveable { mutableStateOf("Tiêu dùng cá nhân") }
    var isLoading by remember { mutableStateOf(false) }
    var feedback by remember { mutableStateOf<String?>(null) }

    var showOtpDialog by rememberSaveable { mutableStateOf(false) }
    var loanOtpInput by rememberSaveable { mutableStateOf("") }
    var verifiedLoanOtpToken by remember { mutableStateOf<String?>(null) }
    var pendingPinSubmit by remember { mutableStateOf(false) }
    var cicReport by remember { mutableStateOf<JsonObject?>(null) }
    var showCicDialog by remember { mutableStateOf(false) }
    var cicLoading by remember { mutableStateOf(false) }
    var cicError by remember { mutableStateOf<String?>(null) }

    fun reloadCic() {
        scope.launch {
            cicLoading = true
            cicError = null
            when (val c = loanRepository.getCicReport()) {
                is AppResult.Success -> cicReport = c.data
                is AppResult.Failure -> cicError = c.error.message
            }
            cicLoading = false
        }
    }

    fun reload() {
        scope.launch {
            isLoading = true
            coroutineScope {
                val pDef = async { loanRepository.getProducts() }
                val lDef = async { loanRepository.getMyLoans() }
                val cicDef = async { loanRepository.getCicReport() }
                when (val p = pDef.await()) {
                    is AppResult.Success -> if (p.data.isNotEmpty()) products = p.data
                    is AppResult.Failure -> Unit
                }
                when (val l = lDef.await()) {
                    is AppResult.Success -> loans = l.data
                    is AppResult.Failure -> Unit
                }
                when (val c = cicDef.await()) {
                    is AppResult.Success -> cicReport = c.data
                    is AppResult.Failure -> Unit
                }
            }
            isLoading = false
        }
    }

    LaunchedEffect(Unit) { reload() }

    val activeProduct = products[selectedPkg.coerceIn(0, products.lastIndex)]
    val minM = (activeProduct.minAmount / 1_000_000.0).toFloat().coerceAtLeast(1f)
    val maxM = (activeProduct.maxAmount / 1_000_000.0).toFloat().coerceAtLeast(minM + 1f)
    val availableTerms = activeProduct.availableTerms.takeIf { it.isNotEmpty() } ?: listOf(3, 6, 12, 24)

    LaunchedEffect(selectedPkg, products) {
        sliderMillions = sliderMillions.coerceIn(minM, maxM)
        if (!availableTerms.contains(termMonths)) {
            termMonths = availableTerms.firstOrNull() ?: 6
        }
    }

    val amountVnd = BigDecimal(sliderMillions.roundToLong() * 1_000_000L)

    Column(modifier = Modifier.fillMaxSize().imePadding()) {
        SenInnerTopBar(title = "Vay Tiêu Dùng Tức Thì", onBack = onBack)

        Column(
            modifier = Modifier
                .weight(1f)
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 16.dp, vertical = 10.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            loans.forEach { loanAcc ->
                val principal = BigDecimal.valueOf(loanAcc.remainingPrincipal ?: loanAcc.resolvedPrincipal)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFFFF7ED))
                        .border(0.75.dp, tokens.brandPrimary.copy(alpha = 0.35f), RoundedCornerShape(18.dp))
                        .clickable { onOpenLoanSchedule(loanAcc.id) }
                        .padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Icon(Icons.Rounded.Description, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(24.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text(loanAcc.contractNumber ?: "LN-${loanAcc.id.take(6).uppercase()}", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                            Box(
                                modifier = Modifier.clip(RoundedCornerShape(8.dp)).background(Color(0xFFD1FAE5)).padding(horizontal = 6.dp, vertical = 2.dp),
                            ) {
                                Text(loanAcc.status, fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                            }
                        }
                        Text(
                            text = "${loanAcc.resolvedName} · ${MoneyFormatter.formatVnd(principal)} · ${loanAcc.resolvedAnnualRate}%/năm",
                            style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                            color = tokens.textSecondary,
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(tokens.buttonPrimaryBg)
                            .clickable { onOpenLoanSchedule(loanAcc.id) }
                            .padding(horizontal = 10.dp, vertical = 6.dp),
                    ) {
                        Text("Lịch trả nợ", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    }
                }
            }

            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(22.dp))
                    .background(Brush.horizontalGradient(listOf(tokens.brandPrimaryDark, tokens.brandPrimary)))
                    .padding(18.dp),
                horizontalArrangement = Arrangement.spacedBy(14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = Color.White, modifier = Modifier.size(34.dp))
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("HẠN MỨC PHÊ DUYỆT TỰ ĐỘNG AI", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White.copy(alpha = 0.88f))
                    Text("Lên đến ${MoneyFormatter.formatVnd(BigDecimal.valueOf(activeProduct.maxAmount))}", fontSize = 24.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    Text("Ký hợp đồng bằng Gmail OTP + Mã PIN • Tuân thủ CIC NHNN", fontSize = 11.5.sp, color = Color.White.copy(alpha = 0.86f))
                }
            }

            LiquidGlassSurface(
                modifier = Modifier
                    .fillMaxWidth()
                    .clickable {
                        showCicDialog = true
                        if (cicReport == null) reloadCic()
                    },
            ) {
                val totalPrincipal = cicReport?.let {
                    it.longOrNull("totalPrincipalOutstanding")
                        ?: it.doubleOrNull("totalPrincipalOutstanding")?.roundToLong()
                        ?: it.strOrNull("totalPrincipalOutstanding")?.toBigDecimalOrNull()?.toLong()
                } ?: 0L
                val totalLoansCic = cicReport?.longOrNull("totalLoans") ?: loans.size.toLong()
                Row(
                    modifier = Modifier.padding(14.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text(
                            text = "Phân loại nợ 5 nhóm CIC (TT 11/2021)",
                            style = MaterialTheme.typography.titleSmall,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textPrimary,
                        )
                        Text(
                            text = "Tổng $totalLoansCic khoản · Dư nợ ${MoneyFormatter.formatVnd(BigDecimal.valueOf(totalPrincipal))}",
                            style = MaterialTheme.typography.bodySmall.withTabularFigures(),
                            color = tokens.textSecondary,
                        )
                    }
                    Text(
                        text = "Chi tiết >",
                        style = MaterialTheme.typography.labelLarge,
                        color = tokens.brandPrimaryText,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }

            Text("Các gói vay ưu đãi", style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
            LazyRow(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                itemsIndexed(
                    items = products,
                    key = { _, p -> p.productType },
                    contentType = { _, _ -> "loan_pkg" },
                ) { idx, prod ->
                    val active = selectedPkg == idx
                    Column(
                        modifier = Modifier
                            .width(268.dp)
                            .clip(RoundedCornerShape(20.dp))
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(if (active) 1.5.dp else 0.75.dp, if (active) tokens.brandPrimary else tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                            .clickable { selectedPkg = idx }
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        Box(
                            modifier = Modifier.clip(RoundedCornerShape(10.dp)).background(Color(0xFFFFEDD5)).padding(horizontal = 8.dp, vertical = 3.dp),
                        ) {
                            Text("Lãi ${prod.resolvedRate}%/năm", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFFB45309))
                        }
                        Text(prod.resolvedName, style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                        Text(prod.description ?: "Hạn mức đến ${MoneyFormatter.formatVnd(BigDecimal.valueOf(prod.maxAmount))}", style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                    }
                }
            }

            LiquidGlassSurface(modifier = Modifier.fillMaxWidth(), shape = RoundedCornerShape(22.dp)) {
                Column(modifier = Modifier.padding(18.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("Số tiền muốn vay", style = MaterialTheme.typography.bodyMedium, color = tokens.textSecondary)
                    Text(
                        text = MoneyFormatter.formatVnd(amountVnd),
                        style = MaterialTheme.typography.headlineMedium.withTabularFigures().copy(fontSize = 28.sp, fontWeight = FontWeight.Bold),
                        color = tokens.brandPrimary,
                    )
                    Text(
                        text = "${sliderMillions.roundToLong()} triệu đồng chẵn",
                        style = MaterialTheme.typography.labelSmall.copy(fontStyle = FontStyle.Italic),
                        color = tokens.brandPrimary,
                    )
                    Slider(
                        value = sliderMillions,
                        onValueChange = { sliderMillions = it.roundToLong().toFloat().coerceIn(minM, maxM) },
                        valueRange = minM..maxM,
                        steps = ((maxM - minM).toInt() - 1).coerceAtLeast(0),
                        colors = SliderDefaults.colors(thumbColor = tokens.brandPrimary, activeTrackColor = tokens.brandPrimary),
                    )
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text("Tối thiểu: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(activeProduct.minAmount))}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                        Text("Tối đa: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(activeProduct.maxAmount))}", style = MaterialTheme.typography.labelSmall.withTabularFigures(), color = tokens.textSecondary)
                    }

                    Text("Kỳ hạn trả góp", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        availableTerms.forEach { m ->
                            val active = termMonths == m
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                    .clickable { termMonths = m }
                                    .padding(vertical = 8.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text("${m}T", style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontWeight = FontWeight.Bold), color = if (active) Color.White else tokens.buttonSecondaryFg)
                            }
                        }
                    }

                    Text("Phương thức trả nợ", style = MaterialTheme.typography.labelLarge, color = tokens.textPrimary)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf("REDUCING_BALANCE" to "Dư nợ giảm dần", "ANNUITY" to "Trả đều hàng tháng").forEach { (key, label) ->
                            val active = repaymentMethod == key
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (active) tokens.chipSelectedBg else tokens.buttonSecondaryBg)
                                    .clickable { repaymentMethod = key }
                                    .padding(vertical = 8.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(label, style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold), color = if (active) Color.White else tokens.buttonSecondaryFg)
                            }
                        }
                    }

                    OutlinedTextField(
                        value = purposeInput,
                        onValueChange = { purposeInput = it },
                        label = { Text("Mục đích vay vốn") },
                        singleLine = true,
                        shape = RoundedCornerShape(12.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )

                    SenActionButton(
                        text = "Ký OTP & Gửi hồ sơ vay",
                        loading = isLoading,
                        onClick = {
                            scope.launch {
                                isLoading = true
                                feedback = null
                                when (val otpSend = loanRepository.requestLoanOtp()) {
                                    is AppResult.Success -> {
                                        loanOtpInput = ""
                                        verifiedLoanOtpToken = null
                                        showOtpDialog = true
                                    }
                                    is AppResult.Failure -> feedback = otpSend.error.message
                                }
                                isLoading = false
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            feedback?.let {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth()) {
                    Text(it, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText, modifier = Modifier.padding(14.dp))
                }
            }
            Spacer(modifier = Modifier.height(16.dp))
        }
    }

    if (showOtpDialog) {
        AlertDialog(
            onDismissRequest = { if (!isLoading) showOtpDialog = false },
            title = { Text("Xác Thực OTP Ký Hợp Đồng Vay", fontWeight = FontWeight.Bold) },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text("Mã OTP 6 số đã được gửi tới Gmail đăng ký của bạn.", style = MaterialTheme.typography.bodySmall)
                    OutlinedTextField(
                        value = loanOtpInput,
                        onValueChange = { loanOtpInput = it.filter { c -> c.isDigit() }.take(6) },
                        label = { Text("Mã OTP 6 số") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            },
            confirmButton = {
                TextButton(
                    enabled = loanOtpInput.length == 6 && !isLoading,
                    onClick = {
                        scope.launch {
                            isLoading = true
                            when (val vRes = loanRepository.verifyLoanOtp(loanOtpInput)) {
                                is AppResult.Success -> {
                                    verifiedLoanOtpToken = vRes.data
                                    showOtpDialog = false
                                    if (transferRepository != null && ekycAiRepository != null) {
                                        pendingPinSubmit = true
                                    } else {
                                        when (
                                            val applyRes = loanRepository.applyQuickLoan(
                                                walletId = walletId,
                                                productType = activeProduct.productType,
                                                amount = amountVnd,
                                                termMonths = termMonths,
                                                purpose = purposeInput,
                                                otpToken = vRes.data,
                                                otp = loanOtpInput,
                                                repaymentMethod = repaymentMethod,
                                            )
                                        ) {
                                            is AppResult.Success -> {
                                                feedback = "Hồ sơ vay ${applyRes.data.contractNumber ?: applyRes.data.id} đã tiếp nhận!"
                                                onBalanceChanged()
                                                reload()
                                            }
                                            is AppResult.Failure -> feedback = applyRes.error.message
                                        }
                                    }
                                }
                                is AppResult.Failure -> Toast.makeText(context, vRes.error.message, Toast.LENGTH_SHORT).show()
                            }
                            isLoading = false
                        }
                    },
                ) {
                    Text("Xác nhận OTP", fontWeight = FontWeight.Bold)
                }
            },
            dismissButton = {
                TextButton(onClick = { showOtpDialog = false }) { Text("Hủy") }
            },
        )
    }

    if (transferRepository != null && ekycAiRepository != null) {
        PaymentAuthCoordinatorDialog(
            visible = pendingPinSubmit && !verifiedLoanOtpToken.isNullOrBlank(),
            amountVnd = amountVnd.toLong(),
            dailySpentVnd = dailySpentVnd,
            summaryText = "${activeProduct.resolvedName} · ${MoneyFormatter.formatVnd(amountVnd)}",
            requireFaceCheck = false,
            ekycAiRepository = ekycAiRepository,
            transferRepository = transferRepository,
            deviceId = deviceId,
            onForgotPin = onForgotPin,
            onDismiss = {
                pendingPinSubmit = false
                verifiedLoanOtpToken = null
            },
            onAuthorized = { pinToken, _ ->
                pendingPinSubmit = false
                val otpTok = verifiedLoanOtpToken
                scope.launch {
                    isLoading = true
                    when (
                        val res = loanRepository.applyQuickLoan(
                            walletId = walletId,
                            productType = activeProduct.productType,
                            amount = amountVnd,
                            termMonths = termMonths,
                            purpose = purposeInput,
                            pinToken = pinToken,
                            otpToken = otpTok,
                            otp = loanOtpInput,
                            repaymentMethod = repaymentMethod,
                        )
                    ) {
                        is AppResult.Success -> {
                            feedback = "Hồ sơ vay ${res.data.contractNumber ?: res.data.id} đã được giải ngân!"
                            onBalanceChanged()
                            reload()
                        }
                        is AppResult.Failure -> feedback = res.error.message
                    }
                    isLoading = false
                }
            },
        )
    }

    if (showCicDialog) {
        CicDebtReportDialog(
            report = cicReport,
            isLoading = cicLoading,
            error = cicError,
            onRefresh = ::reloadCic,
            onDismiss = { showCicDialog = false },
        )
    }
}
