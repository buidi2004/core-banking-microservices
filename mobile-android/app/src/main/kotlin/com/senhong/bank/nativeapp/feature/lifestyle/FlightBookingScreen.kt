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
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Flight
import androidx.compose.material.icons.rounded.FlightTakeoff
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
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
import com.senhong.bank.core.data.repository.BillRepository
import com.senhong.bank.core.data.repository.EkycAiRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.WalletRepository
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.ekyc.Qd2345FaceVerifyDialog
import com.senhong.bank.nativeapp.feature.transfer.PinAuthBottomSheet
import kotlinx.coroutines.launch
import java.math.BigDecimal

private data class AirportItem(val code: String, val city: String)

private val AIRPORTS = listOf(
    AirportItem("SGN", "TP.HCM"),
    AirportItem("HAN", "Hà Nội"),
    AirportItem("DAD", "Đà Nẵng"),
    AirportItem("PQC", "Phú Quốc"),
    AirportItem("CXR", "Nha Trang"),
    AirportItem("DLI", "Đà Lạt"),
)

private data class FlightOffer(
    val code: String,
    val airline: String,
    val departTime: String,
    val arriveTime: String,
    val duration: String,
    val pricePerPax: Long,
    val badgeColor: Color,
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun FlightBookingScreen(
    walletId: String,
    deviceId: String? = null,
    walletRepository: WalletRepository,
    billRepository: BillRepository,
    transferRepository: TransferRepository,
    ekycAiRepository: EkycAiRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
    onForgotPin: (() -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var originIdx by rememberSaveable { mutableIntStateOf(0) }
    var destIdx by rememberSaveable { mutableIntStateOf(1) }
    var dateIdx by rememberSaveable { mutableIntStateOf(1) }
    var paxCount by rememberSaveable { mutableIntStateOf(1) }
    var businessClass by rememberSaveable { mutableStateOf(false) }

    var resolvedWalletId by remember { mutableStateOf(walletId) }
    var selectedOffer by remember { mutableStateOf<FlightOffer?>(null) }
    var showPinSheet by remember { mutableStateOf(false) }
    var showQd2345Dialog by remember { mutableStateOf(false) }
    var verifiedPinToken by remember { mutableStateOf<String?>(null) }
    var pinValue by remember { mutableStateOf("") }
    var pinError by remember { mutableStateOf<String?>(null) }
    var isSubmitting by remember { mutableStateOf(false) }

    LaunchedEffect(Unit) {
        if (resolvedWalletId.isBlank()) {
            val w = walletRepository.getMyWallet()
            if (w is AppResult.Success) {
                resolvedWalletId = w.data.id
            }
        }
    }

    val origin = AIRPORTS[originIdx]
    val dest = AIRPORTS[destIdx]
    val dateLabels = listOf("Hôm nay", "Ngày mai", "+3 ngày", "+7 ngày")
    val classMultiplier = if (businessClass) 1.85 else 1.0

    val offers = remember(origin.code, dest.code, businessClass) {
        val baseSeed = ((origin.code.hashCode() + dest.code.hashCode()).let { kotlin.math.abs(it) } % 400_000L)
        listOf(
            FlightOffer("VN246", "Vietnam Airlines", "07:15", "09:20", "2g 05p", ((1_450_000L + baseSeed) * classMultiplier).toLong(), Color(0xFF0284C7)),
            FlightOffer("VJ128", "Vietjet Air", "10:40", "12:45", "2g 05p", ((980_000L + baseSeed) * classMultiplier).toLong(), Color(0xFFDC2626)),
            FlightOffer("QH204", "Bamboo Airways", "14:55", "17:00", "2g 05p", ((1_280_000L + baseSeed) * classMultiplier).toLong(), Color(0xFF0F766E)),
            FlightOffer("BL618", "Pacific Airlines", "19:30", "21:35", "2g 05p", ((890_000L + baseSeed) * classMultiplier).toLong(), Color(0xFF1D4ED8)),
        )
    }

    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG

    fun executeFlightPay(pinToken: String, biometricToken: String?) {
        val offer = selectedOffer ?: return
        val totalVnd = offer.pricePerPax * paxCount
        scope.launch {
            isSubmitting = true
            pinError = null
            val targetWallet = resolvedWalletId.ifBlank {
                (walletRepository.getMyWallet() as? AppResult.Success)?.data?.id.orEmpty()
            }
            val res = billRepository.payBill(
                walletId = targetWallet,
                billId = "FLIGHT-${origin.code}-${dest.code}-${offer.code}",
                amount = BigDecimal.valueOf(totalVnd),
                pinToken = pinToken,
                biometricToken = biometricToken,
            )
            isSubmitting = false
            when (res) {
                is AppResult.Success -> {
                    showPinSheet = false
                    showQd2345Dialog = false
                    selectedOffer = null
                    pinValue = ""
                    verifiedPinToken = null
                    onBalanceChanged()
                    Toast.makeText(
                        context,
                        "Xuất vé ${offer.code} (${origin.code} → ${dest.code}) thành công!",
                        Toast.LENGTH_LONG,
                    ).show()
                }
                is AppResult.Failure -> {
                    pinValue = ""
                    pinError = res.error.message
                    Toast.makeText(context, res.error.message, Toast.LENGTH_LONG).show()
                }
            }
        }
    }

    fun onPinComplete(pin: String) {
        val offer = selectedOffer ?: return
        val totalBig = BigDecimal.valueOf(offer.pricePerPax * paxCount)
        scope.launch {
            isSubmitting = true
            pinError = null
            when (val verifyRes = transferRepository.verifyPin(pin)) {
                is AppResult.Failure -> {
                    isSubmitting = false
                    pinValue = ""
                    pinError = verifyRes.error.message
                }
                is AppResult.Success -> {
                    val token = verifyRes.data
                    val needsQd2345 = ekycAiRepository.isQd2345FaceScanRequired(totalBig.toLong())
                    if (needsQd2345) {
                        isSubmitting = false
                        verifiedPinToken = token
                        showPinSheet = false
                        showQd2345Dialog = true
                    } else {
                        executeFlightPay(pinToken = token, biometricToken = null)
                    }
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize().background(screenBg)) {
        LifestyleTopBar(
            title = "Đặt Vé Máy Bay",
            onBack = onBack,
            badge = {
                Icon(Icons.Rounded.Flight, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(20.dp))
            },
        )

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { VietnamDestinationCarouselStrip() }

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
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text("Điểm đi", fontSize = 11.5.sp, color = tokens.textSecondary)
                            Text("${origin.code} • ${origin.city}", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        }
                        IconButton(onClick = {
                            val tmp = originIdx
                            originIdx = destIdx
                            destIdx = tmp
                        }) {
                            Icon(Icons.Rounded.SwapHoriz, contentDescription = "Đổi chặng", tint = tokens.brandPrimary)
                        }
                        Column(modifier = Modifier.weight(1f), horizontalAlignment = Alignment.End) {
                            Text("Điểm đến", fontSize = 11.5.sp, color = tokens.textSecondary)
                            Text("${dest.code} • ${dest.city}", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        }
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(6.dp),
                    ) {
                        AIRPORTS.forEachIndexed { idx, ap ->
                            val active = idx == destIdx
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                    .clickable {
                                        if (idx == originIdx) originIdx = (idx + 1) % AIRPORTS.size
                                        destIdx = idx
                                    }
                                    .padding(horizontal = 10.dp, vertical = 6.dp),
                            ) {
                                Text("→ ${ap.code}", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else Color(0xFF334155))
                            }
                        }
                    }

                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        dateLabels.forEachIndexed { idx, lbl ->
                            val active = idx == dateIdx
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                    .clickable { dateIdx = idx }
                                    .padding(vertical = 8.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(lbl, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = if (active) tokens.chipSelectedFg else Color(0xFF334155))
                            }
                        }
                    }

                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Row(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalAlignment = Alignment.CenterVertically) {
                            Text("Hành khách:", fontSize = 12.5.sp, color = tokens.textSecondary)
                            listOf(1, 2, 3, 4).forEach { count ->
                                val active = paxCount == count
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                        .clickable { paxCount = count }
                                        .padding(horizontal = 10.dp, vertical = 5.dp),
                                ) {
                                    Text("$count", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else Color(0xFF1E293B))
                                }
                            }
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (businessClass) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                .clickable { businessClass = !businessClass }
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                        ) {
                            Text(
                                if (businessClass) "Thương gia" else "Phổ thông",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Bold,
                                color = if (businessClass) tokens.chipSelectedFg else Color(0xFF334155),
                            )
                        }
                    }
                }
            }

            item {
                Text(
                    "Chuyến bay khả dụng (${dateLabels[dateIdx]})",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            items(offers, key = { it.code }) { offer ->
                val totalPrice = offer.pricePerPax * paxCount
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                        .clickable { selectedOffer = offer }
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            Icon(Icons.Rounded.FlightTakeoff, contentDescription = null, tint = offer.badgeColor, modifier = Modifier.size(18.dp))
                            Text("${offer.airline} • ${offer.code}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        }
                        Text("${offer.departTime} → ${offer.arriveTime}", fontSize = 13.sp, fontWeight = FontWeight.SemiBold, color = tokens.textSecondary)
                    }
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                        Text("${origin.code} → ${dest.code} (${offer.duration}) • $paxCount khách", fontSize = 12.sp, color = tokens.textSecondary)
                        Text(
                            MoneyFormatter.formatVnd(BigDecimal.valueOf(totalPrice)),
                            style = MaterialTheme.typography.titleMedium.withTabularFigures().copy(fontWeight = FontWeight.ExtraBold),
                            color = tokens.brandPrimary,
                        )
                    }
                }
            }
        }
    }

    selectedOffer?.let { offer ->
        val total = offer.pricePerPax * paxCount
        if (!showPinSheet && !showQd2345Dialog) {
            ModalBottomSheet(onDismissRequest = { selectedOffer = null }) {
                Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    Text("XÁC NHẬN ĐẶT VÉ MÁY BAY", fontSize = 16.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                    SettingsKeyValueRow("Hãng bay", "${offer.airline} (${offer.code})")
                    SettingsKeyValueRow("Hành trình", "${origin.city} (${origin.code}) → ${dest.city} (${dest.code})")
                    SettingsKeyValueRow("Ngày bay", "${dateLabels[dateIdx]} • ${offer.departTime}")
                    SettingsKeyValueRow("Hạng vé", "${if (businessClass) "Thương gia" else "Phổ thông"} ($paxCount khách)")
                    HorizontalDivider(color = LIFESTYLE_CARD_BORDER)
                    SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(total)), showDivider = false)
                    SenActionButton(
                        text = "Xác thực PIN & Thanh toán",
                        onClick = {
                            pinValue = ""
                            pinError = null
                            showPinSheet = true
                        },
                    )
                    Spacer(Modifier.height(14.dp))
                }
            }
        }
    }

    selectedOffer?.takeIf { showPinSheet }?.let { offer ->
        val total = offer.pricePerPax * paxCount
        PinAuthBottomSheet(
            pin = pinValue,
            isSubmitting = isSubmitting,
            errorMessage = pinError,
            summaryText = "${MoneyFormatter.formatVnd(BigDecimal.valueOf(total))} → ${offer.code}",
            onPinDigit = { ch ->
                if (pinValue.length < 6 && !isSubmitting) {
                    val next = pinValue + ch
                    pinValue = next
                    if (next.length == 6) onPinComplete(next)
                }
            },
            onPinBackspace = {
                if (pinValue.isNotEmpty() && !isSubmitting) {
                    pinValue = pinValue.dropLast(1)
                    pinError = null
                }
            },
            onBiometricPressed = {
                Toast.makeText(context, "Vui lòng nhập mã PIN giao dịch 6 số", Toast.LENGTH_SHORT).show()
            },
            onForgotPin = {
                showPinSheet = false
                if (onForgotPin != null) {
                    onForgotPin()
                } else {
                    Toast.makeText(context, "Vào Hồ sơ -> Đổi mã PIN giao dịch để cấp lại PIN.", Toast.LENGTH_SHORT).show()
                }
            },
            onDismiss = { if (!isSubmitting) showPinSheet = false },
        )
    }

    val activePinToken = verifiedPinToken
    if (showQd2345Dialog && selectedOffer != null && activePinToken != null) {
        Qd2345FaceVerifyDialog(
            ekycAiRepository = ekycAiRepository,
            deviceId = deviceId,
            subtitle = "Vé >= 10 triệu cần xác thực khuôn mặt QĐ 2345",
            onVerified = { biometricToken ->
                showQd2345Dialog = false
                executeFlightPay(pinToken = activePinToken, biometricToken = biometricToken)
            },
            onDismiss = {
                showQd2345Dialog = false
                selectedOffer = null
            },
        )
    }
}
