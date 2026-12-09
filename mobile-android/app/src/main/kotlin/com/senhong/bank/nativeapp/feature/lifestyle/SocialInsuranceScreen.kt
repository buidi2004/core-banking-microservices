package com.senhong.bank.nativeapp.feature.lifestyle

import android.widget.Toast
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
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
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.HealthAndSafety
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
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
import com.senhong.bank.core.data.api.InsurancePayRequestDto
import com.senhong.bank.core.data.api.InsuranceQuoteDto
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.launch
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonPrimitive
import java.math.BigDecimal

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SocialInsuranceScreen(
    defaultFullName: String,
    defaultCccd: String = "",
    lifestyleRepository: LifestyleRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var serviceType by rememberSaveable { mutableIntStateOf(0) } // 0 = BHXH, 1 = BHYT
    var bhxhCode by rememberSaveable { mutableStateOf("7912345678") }
    var fullName by rememberSaveable { mutableStateOf(defaultFullName.ifBlank { "NGUYEN VAN AN" }) }
    var cccd by rememberSaveable { mutableStateOf(defaultCccd) }
    var province by rememberSaveable { mutableStateOf("TP. Hồ Chí Minh") }
    var monthlyIncome by rememberSaveable { mutableLongStateOf(5_000_000L) }
    var durationMonths by rememberSaveable { mutableIntStateOf(6) }
    var subsidyRate by rememberSaveable { mutableIntStateOf(10) }

    var quote by remember { mutableStateOf<InsuranceQuoteDto?>(null) }
    var isQuoting by remember { mutableStateOf(false) }
    var quoteError by remember { mutableStateOf<String?>(null) }
    var showConfirm by remember { mutableStateOf(false) }
    var isPaying by remember { mutableStateOf(false) }
    var payError by remember { mutableStateOf<String?>(null) }

    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG

    LaunchedEffect(serviceType, monthlyIncome, durationMonths, subsidyRate) {
        isQuoting = true
        quoteError = null
        when (
            val res = lifestyleRepository.quoteInsurance(
                serviceType = serviceType,
                monthlyIncome = monthlyIncome,
                durationMonths = durationMonths,
                subsidyRate = subsidyRate,
            )
        ) {
            is AppResult.Success -> quote = res.data
            is AppResult.Failure -> quoteError = res.error.message
        }
        isQuoting = false
    }

    val fallbackGross = if (serviceType == 0) {
        (monthlyIncome * 0.22 * durationMonths).toLong()
    } else {
        (2_340_000L * 0.045 * durationMonths).toLong()
    }
    val grossVnd = quote?.grossAmountVnd?.takeIf { it > 0L } ?: fallbackGross
    val supportVnd = quote?.stateSupportVnd ?: ((grossVnd * subsidyRate) / 100L)
    val netVnd = quote?.netAmountVnd?.takeIf { it > 0L } ?: (grossVnd - supportVnd).coerceAtLeast(1_000L)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(screenBg)
            .imePadding(),
    ) {
        LifestyleTopBar(
            title = "BHXH & BHYT Điện Tử",
            onBack = onBack,
            badge = {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFFECFDF5))
                        .border(0.5.dp, Color(0xFF10B981), RoundedCornerShape(12.dp))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Icon(Icons.Rounded.VerifiedUser, contentDescription = null, tint = Color(0xFF047857), modifier = Modifier.size(14.dp))
                    Text("VssID Liên thông", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                }
            },
        )

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item {
                LifestyleSegmentedTrack(
                    tabs = listOf("BHXH tự nguyện", "BHYT hộ gia đình"),
                    selectedIndex = serviceType,
                    onSelect = { serviceType = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Rounded.HealthAndSafety, contentDescription = null, tint = tokens.brandPrimary)
                        Text("Thông tin người tham gia", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    }
                    OutlinedTextField(
                        value = bhxhCode,
                        onValueChange = { bhxhCode = it.filter { ch -> ch.isDigit() }.take(10) },
                        label = { Text("Mã số BHXH (10 chữ số)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    OutlinedTextField(
                        value = fullName,
                        onValueChange = { fullName = it.uppercase() },
                        label = { Text("Họ và tên người thụ hưởng") },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    OutlinedTextField(
                        value = cccd,
                        onValueChange = { cccd = it.filter { ch -> ch.isDigit() }.take(12) },
                        label = { Text("Số CCCD (tùy chọn)") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    OutlinedTextField(
                        value = province,
                        onValueChange = { province = it },
                        label = { Text("Tỉnh / Thành phố đăng ký") },
                        singleLine = true,
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            if (serviceType == 0) {
                item {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(20.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text("Mức thu nhập làm căn cứ đóng BHXH", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Row(
                            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            listOf(2_500_000L, 5_000_000L, 8_000_000L, 12_000_000L).forEach { income ->
                                val active = monthlyIncome == income
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                        .clickable { monthlyIncome = income }
                                        .padding(horizontal = 12.dp, vertical = 9.dp),
                                ) {
                                    Text(
                                        MoneyFormatter.formatVnd(BigDecimal.valueOf(income)),
                                        style = MaterialTheme.typography.labelMedium.withTabularFigures(),
                                        color = if (active) tokens.chipSelectedFg else Color(0xFF1E293B),
                                    )
                                }
                            }
                        }
                    }
                }
            }

            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text("Kỳ hạn đóng & Đối tượng hỗ trợ", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(3, 6, 12).forEach { m ->
                            val active = durationMonths == m
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                    .clickable { durationMonths = m }
                                    .padding(vertical = 10.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text("$m tháng", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else Color(0xFF1E293B))
                            }
                        }
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        listOf(10 to "Phổ thông (10%)", 25 to "Cận nghèo (25%)", 30 to "Hộ nghèo (30%)").forEach { (rate, label) ->
                            val active = subsidyRate == rate
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                    .clickable { subsidyRate = rate }
                                    .padding(vertical = 9.dp, horizontal = 6.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(label, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = if (active) tokens.chipSelectedFg else Color(0xFF334155))
                            }
                        }
                    }
                }
            }

            // Live Quote Summary Card
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Text("Dự toán mức đóng từ BHXH", fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    if (isQuoting) {
                        LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                    }
                    SettingsKeyValueRow("Mức đóng gốc", MoneyFormatter.formatVnd(BigDecimal.valueOf(grossVnd)))
                    SettingsKeyValueRow("Ngân sách Nhà nước hỗ trợ", "-${MoneyFormatter.formatVnd(BigDecimal.valueOf(supportVnd))}")
                    HorizontalDivider(color = LIFESTYLE_CARD_BORDER)
                    SettingsKeyValueRow("Số tiền cần thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(netVnd)), showDivider = false)
                    quoteError?.let {
                        Text("Tạm tính cục bộ ($it)", fontSize = 11.5.sp, color = Color(0xFFD97706))
                    }
                }
            }

            item {
                SenActionButton(
                    text = "Thanh toán BHXH/BHYT — ${MoneyFormatter.formatVnd(BigDecimal.valueOf(netVnd))}",
                    onClick = {
                        if (bhxhCode.length < 10 || fullName.isBlank()) {
                            Toast.makeText(context, "Vui lòng nhập đủ mã BHXH 10 số và họ tên.", Toast.LENGTH_SHORT).show()
                        } else {
                            payError = null
                            showConfirm = true
                        }
                    },
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                )
            }
        }
    }

    if (showConfirm) {
        ModalBottomSheet(onDismissRequest = { if (!isPaying) showConfirm = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("XÁC NHẬN ĐÓNG BẢO HIỂM", fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                SettingsKeyValueRow("Loại hình", if (serviceType == 0) "BHXH tự nguyện" else "BHYT hộ gia đình")
                SettingsKeyValueRow("Mã BHXH", bhxhCode)
                SettingsKeyValueRow("Người thụ hưởng", fullName)
                SettingsKeyValueRow("Thời hạn", "$durationMonths tháng")
                SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(netVnd)), showDivider = false)
                payError?.let { Text(it, fontSize = 12.5.sp, color = Color(0xFFDC2626)) }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    SenActionButton("Hủy", secondary = true, enabled = !isPaying, onClick = { showConfirm = false }, modifier = Modifier.weight(1f))
                    SenActionButton(
                        text = if (isPaying) "Đang xử lý..." else "Xác nhận đóng",
                        loading = isPaying,
                        onClick = {
                            scope.launch {
                                isPaying = true
                                payError = null
                                val res = lifestyleRepository.payInsurance(
                                    InsurancePayRequestDto(
                                        serviceType = serviceType,
                                        monthlyIncome = monthlyIncome,
                                        durationMonths = durationMonths,
                                        subsidyRate = subsidyRate,
                                        bhxhCode = bhxhCode.trim(),
                                        fullName = fullName.trim(),
                                        cccd = cccd.trim().takeIf { it.isNotEmpty() },
                                        province = province.trim().takeIf { it.isNotEmpty() },
                                    ),
                                )
                                isPaying = false
                                when (res) {
                                    is AppResult.Success -> {
                                        val orderCode = res.data.strOrNull("orderCode") ?: bhxhCode
                                        showConfirm = false
                                        onBalanceChanged()
                                        Toast.makeText(context, "Đóng bảo hiểm thành công! Mã giao dịch: $orderCode", Toast.LENGTH_LONG).show()
                                    }
                                    is AppResult.Failure -> payError = res.error.message
                                }
                            }
                        },
                        modifier = Modifier.weight(1f),
                    )
                }
                Spacer(Modifier.height(14.dp))
            }
        }
    }
}
