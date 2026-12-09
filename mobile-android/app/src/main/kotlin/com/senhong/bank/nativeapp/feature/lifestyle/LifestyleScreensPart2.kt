package com.senhong.bank.nativeapp.feature.lifestyle

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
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
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AirplaneTicket
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Casino
import androidx.compose.material.icons.rounded.Clear
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Explore
import androidx.compose.material.icons.rounded.Flight
import androidx.compose.material.icons.rounded.FlightTakeoff
import androidx.compose.material.icons.rounded.HealthAndSafety
import androidx.compose.material.icons.rounded.LocalAtm
import androidx.compose.material.icons.rounded.Park
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.Savings
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.SportsEsports
import androidx.compose.material.icons.rounded.Stars
import androidx.compose.material.icons.rounded.Style
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.WaterDrop
import androidx.compose.material3.Checkbox
import androidx.compose.material3.CheckboxDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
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
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import java.math.BigDecimal
import kotlin.random.Random

// ============================================================================
// 5. VÉ MÁY BAY iMEDIA (imedia_flight_screen.dart)
// ============================================================================

private data class ImediaFlightDeal(
    val code: String,
    val airline: String,
    val route: String,
    val departTime: String,
    val duration: String,
    val basePrice: Long,
    val discountLabel: String,
    val badgeColor: Color,
)

private val IMEDIA_DEALS = listOf(
    ImediaFlightDeal(
        code = "VN-1823",
        airline = "Vietnam Airlines",
        route = "TP.HCM (SGN) ➔ Phú Quốc (PQC)",
        departTime = "08:30 • Bay thẳng",
        duration = "1g 05p",
        basePrice = 890_000L,
        discountLabel = "-15%",
        badgeColor = Color(0xFF0284C7),
    ),
    ImediaFlightDeal(
        code = "SQ-173",
        airline = "Singapore Airlines",
        route = "TP.HCM (SGN) ➔ Singapore (SIN)",
        departTime = "11:15 • Quốc tế",
        duration = "2g 05p",
        basePrice = 2_350_000L,
        discountLabel = "-10%",
        badgeColor = Color(0xFF0F766E),
    ),
    ImediaFlightDeal(
        code = "VJ-512",
        airline = "Vietjet Air",
        route = "Hà Nội (HAN) ➔ Đà Nẵng (DAD)",
        departTime = "14:20 • Bay thẳng",
        duration = "1g 20p",
        basePrice = 690_000L,
        discountLabel = "-20%",
        badgeColor = Color(0xFFDC2626),
    ),
    ImediaFlightDeal(
        code = "NH-898",
        airline = "ANA Airways",
        route = "Hà Nội (HAN) ➔ Tokyo (NRT)",
        departTime = "23:45 • Quốc tế",
        duration = "5g 10p",
        basePrice = 6_800_000L,
        discountLabel = "-5%",
        badgeColor = Color(0xFF1D4ED8),
    ),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImediaFlightScreen(
    walletId: String,
    lifestyleRepository: LifestyleRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current

    var addInsurance by rememberSaveable { mutableStateOf(true) }
    var addExtraBaggage by rememberSaveable { mutableStateOf(false) }
    var deals by remember { mutableStateOf(IMEDIA_DEALS) }
    var selectedDeal by remember { mutableStateOf<ImediaFlightDeal?>(null) }
    var isSubmitting by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        val res = lifestyleRepository.getFlightDeals()
        if (res is AppResult.Success && res.data.isNotEmpty()) {
            deals = res.data.mapIndexed { idx, dto ->
                val meta = dto.metadata
                ImediaFlightDeal(
                    code = dto.sku.ifBlank { "FLT-${idx + 1}" },
                    airline = meta.strOrNull("airline")
                        ?: dto.providerCode?.ifBlank { null }
                        ?: "Vietnam Airlines",
                    route = meta.strOrNull("route")
                        ?: dto.name.ifBlank { dto.sku },
                    departTime = meta.strOrNull("departTime") ?: "Bay thẳng",
                    duration = meta.strOrNull("duration") ?: "1g 30p",
                    basePrice = dto.priceVnd.takeIf { it > 0L } ?: 890_000L,
                    discountLabel = meta.strOrNull("discountLabel") ?: "Ưu đãi",
                    badgeColor = IMEDIA_DEALS.getOrNull(idx % IMEDIA_DEALS.size)?.badgeColor ?: Color(0xFF0284C7),
                )
            }
        }
    }

    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(screenBg),
    ) {
        LifestyleTopBar(
            title = "Vé máy bay",
            onBack = onBack,
            badge = {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF1F5F9))
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(999.dp))
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Text(
                        text = "iMedia Travel",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = if (tokens.isDark) tokens.textPrimary else Color(0xFF334155),
                    )
                }
            },
        )

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { VietnamDestinationCarouselStrip() }

            // Promo Banner Card
            item {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(
                            Brush.linearGradient(
                                listOf(tokens.brandPrimary, tokens.brandPrimaryDark),
                            ),
                        )
                        .padding(18.dp),
                ) {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(999.dp))
                                .background(Color.White.copy(alpha = 0.18f))
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                        ) {
                            Text(
                                text = "ƯU ĐÃI ĐỘC QUYỀN iMEDIA",
                                fontSize = 10.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                                letterSpacing = 0.6.sp,
                            )
                        }
                        Text(
                            text = "Giảm ngay tới 20% các chặng bay hot",
                            fontSize = 17.sp,
                            fontWeight = FontWeight.Bold,
                            color = Color.White,
                        )
                        Text(
                            text = "Xuất vé điện tử tức thì • Hỗ trợ hoàn đổi 24/7 qua hệ sinh thái iMedia Travel.",
                            fontSize = 12.5.sp,
                            color = Color.White.copy(alpha = 0.88f),
                        )
                    }
                }
            }

            // Add-ons Card
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .padding(14.dp),
                    verticalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Text(
                        text = "Tiện ích đi kèm chuyến bay",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        modifier = Modifier.padding(bottom = 4.dp),
                    )
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .clickable {
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                addInsurance = !addInsurance
                            }
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = addInsurance,
                            onCheckedChange = { addInsurance = it },
                            colors = CheckboxDefaults.colors(checkedColor = tokens.brandPrimary),
                        )
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Bảo hiểm trễ chuyến & hành lý",
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = tokens.textPrimary,
                            )
                            Text(
                                text = "Bồi thường tới 5.000.000 đ khi chậm hủy",
                                fontSize = 11.5.sp,
                                color = tokens.textSecondary,
                            )
                        }
                        Text(
                            text = "+55.000 đ",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimary,
                            style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                        )
                    }
                    HorizontalDivider(color = LIFESTYLE_CARD_BORDER)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .clickable {
                                haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                addExtraBaggage = !addExtraBaggage
                            }
                            .padding(vertical = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Checkbox(
                            checked = addExtraBaggage,
                            onCheckedChange = { addExtraBaggage = it },
                            colors = CheckboxDefaults.colors(checkedColor = tokens.brandPrimary),
                        )
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Mua thêm 20kg hành lý ký gửi",
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = tokens.textPrimary,
                            )
                            Text(
                                text = "Tiết kiệm 35% so với mua trực tiếp tại sân bay",
                                fontSize = 11.5.sp,
                                color = tokens.textSecondary,
                            )
                        }
                        Text(
                            text = "+180.000 đ",
                            fontSize = 13.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimary,
                            style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                        )
                    }
                }
            }

            item {
                Text(
                    text = "Chặng bay ưu đãi hôm nay",
                    fontSize = 15.sp,
                    fontWeight = FontWeight.Bold,
                    color = tokens.textPrimary,
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            items(
                items = deals,
                key = { it.code },
                contentType = { "imedia_deal" },
            ) { deal ->
                val totalEstimate = deal.basePrice +
                    (if (addInsurance) 55_000L else 0L) +
                    (if (addExtraBaggage) 180_000L else 0L)
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            errorMsg = null
                            selectedDeal = deal
                        }
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Row(
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(34.dp)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(deal.badgeColor.copy(alpha = 0.12f)),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.FlightTakeoff,
                                    contentDescription = null,
                                    tint = deal.badgeColor,
                                    modifier = Modifier.size(18.dp),
                                )
                            }
                            Column {
                                Text(
                                    text = "${deal.airline} • ${deal.code}",
                                    fontSize = 13.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.textPrimary,
                                )
                                Text(
                                    text = "${deal.departTime} • ${deal.duration}",
                                    fontSize = 11.5.sp,
                                    color = tokens.textSecondary,
                                )
                            }
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(Color(0xFFFEF2F2))
                                .border(0.5.dp, Color(0xFFFECACA), RoundedCornerShape(8.dp))
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                        ) {
                            Text(
                                text = deal.discountLabel,
                                fontSize = 11.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color(0xFFDC2626),
                            )
                        }
                    }

                    Text(
                        text = deal.route,
                        fontSize = 15.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                    )

                    HorizontalDivider(color = LIFESTYLE_CARD_BORDER)

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column {
                            Text(
                                text = "Giá vé cơ bản",
                                fontSize = 11.sp,
                                color = tokens.textSecondary,
                            )
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(deal.basePrice)),
                                fontSize = 16.sp,
                                fontWeight = FontWeight.ExtraBold,
                                color = tokens.brandPrimary,
                                style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                            )
                            if (totalEstimate != deal.basePrice) {
                                Text(
                                    text = "Gồm tiện ích: ${MoneyFormatter.formatVnd(BigDecimal.valueOf(totalEstimate))}",
                                    fontSize = 11.sp,
                                    color = tokens.textSecondary,
                                    style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                )
                            }
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(tokens.brandPrimary)
                                .padding(horizontal = 14.dp, vertical = 9.dp),
                        ) {
                            Text(
                                text = "Chọn vé",
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                            )
                        }
                    }
                }
            }
        }
    }

    selectedDeal?.let { deal ->
        val insFee = if (addInsurance) 55_000L else 0L
        val bagFee = if (addExtraBaggage) 180_000L else 0L
        val total = deal.basePrice + insFee + bagFee

        ModalBottomSheet(onDismissRequest = { if (!isSubmitting) selectedDeal = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "ĐẶT VÉ QUA iMEDIA",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = tokens.textPrimary,
                )
                SettingsKeyValueRow("Hãng bay", "${deal.airline} (${deal.code})")
                SettingsKeyValueRow("Hành trình", deal.route)
                SettingsKeyValueRow("Giá vé gốc", MoneyFormatter.formatVnd(BigDecimal.valueOf(deal.basePrice)))
                if (addInsurance) SettingsKeyValueRow("Bảo hiểm trễ chuyến", "+55.000 đ")
                if (addExtraBaggage) SettingsKeyValueRow("Hành lý 20kg", "+180.000 đ")
                HorizontalDivider(color = LIFESTYLE_CARD_BORDER)
                SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(total)))

                errorMsg?.let {
                    Text(it, color = Color(0xFFDC2626), fontSize = 12.5.sp)
                }

                SenActionButton(
                    text = if (isSubmitting) "Đang xuất vé iMedia..." else "Xác nhận thanh toán",
                    loading = isSubmitting,
                    onClick = {
                        scope.launch {
                            isSubmitting = true
                            errorMsg = null
                            val result = lifestyleRepository.bookFlightVas(
                                sku = deal.code,
                                addInsurance = addInsurance,
                                addExtraBaggage = addExtraBaggage,
                            )
                            isSubmitting = false
                            when (result) {
                                is AppResult.Success -> {
                                    selectedDeal = null
                                    onBalanceChanged()
                                    Toast.makeText(
                                        context,
                                        "Đặt vé ${deal.code} thành công qua iMedia Travel!",
                                        Toast.LENGTH_LONG,
                                    ).show()
                                }
                                is AppResult.Failure -> errorMsg = result.error.message
                            }
                        }
                    },
                )
                Spacer(Modifier.height(16.dp))
            }
        }
    }
}

// ============================================================================
// 6. DATA 4G / THẺ GAME (game_card_data_screen.dart)
// ============================================================================

private data class GamePublisher(
    val name: String,
    val apiCode: String,
    val discountPercent: Double,
    val accent: Color,
)

private data class GameDataPack(
    val title: String,
    val sku: String,
    val telco: String,
    val quota: String,
    val validity: String,
    val price: Long,
    val badge: String,
)

private data class StoredGameCard(
    val publisher: String,
    val denomination: Long,
    val pin: String,
    val serial: String,
    val boughtAt: String,
)

private val GAME_PUBLISHERS = listOf(
    GamePublisher("Garena", "GARENA", 3.5, Color(0xFFDC2626)),
    GamePublisher("Zing Xu", "ZING", 4.0, Color(0xFF0284C7)),
    GamePublisher("VTC Vcoin", "VTC", 5.0, Color(0xFF2563EB)),
    GamePublisher("Gate", "GATE", 4.5, Color(0xFFEA580C)),
    GamePublisher("Funcard", "FUNCARD", 4.0, Color(0xFF7C3AED)),
    GamePublisher("Steam VN", "STEAM", 3.0, Color(0xFF0F172A)),
)

private val GAME_DENOMINATIONS = listOf(20_000L, 50_000L, 100_000L, 200_000L, 500_000L, 1_000_000L)

private val GAME_DATA_PACKS = listOf(
    GameDataPack("Gói Liên Quân 4G Max", "ST70K", "VIETTEL", "Không giới hạn data chơi Liên Quân + 500MB/ngày", "30 ngày", 70_000L, "HOT"),
    GameDataPack("Gói Free Fire Ultra", "ST90N", "VIETTEL", "Miễn phí data Free Fire + 4GB/ngày tốc độ cao", "30 ngày", 90_000L, "PRO"),
    GameDataPack("Gói PUBG Mobile Pro", "MXH100", "VINAPHONE", "Ping thấp ưu tiên + 30GB toàn mạng", "30 ngày", 100_000L, "VIP"),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun GameCardDataScreen(
    walletId: String,
    lifestyleRepository: LifestyleRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
    defaultPhone: String = "",
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val haptic = LocalHapticFeedback.current

    var activeTab by rememberSaveable { mutableIntStateOf(0) }
    var selectedPubIdx by rememberSaveable { mutableIntStateOf(0) }
    var selectedDenom by rememberSaveable { mutableStateOf(100_000L) }
    var gamePhone by rememberSaveable { mutableStateOf(defaultPhone.ifBlank { "0912345678" }) }
    var showBuyCardSheet by remember { mutableStateOf(false) }
    var selectedDataPack by remember { mutableStateOf<GameDataPack?>(null) }
    var isSubmitting by remember { mutableStateOf(false) }
    var errorMsg by remember { mutableStateOf<String?>(null) }

    var inventory by remember {
        mutableStateOf(
            listOf(
                StoredGameCard(
                    publisher = "Garena",
                    denomination = 100_000L,
                    pin = "8492-1048-3920-5512",
                    serial = "GRN2026991042",
                    boughtAt = "Hôm nay • 09:15",
                ),
                StoredGameCard(
                    publisher = "Zing Xu",
                    denomination = 50_000L,
                    pin = "3391-8840-2175-9041",
                    serial = "ZNG2026883109",
                    boughtAt = "Hôm qua • 20:42",
                ),
            ),
        )
    }

    val pub = GAME_PUBLISHERS[selectedPubIdx]
    val discountedPrice = (selectedDenom * (100.0 - pub.discountPercent) / 100.0).toLong()
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG

    fun copyText(label: String, text: String) {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText(label, text))
        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
        Toast.makeText(context, "Đã sao chép $label", Toast.LENGTH_SHORT).show()
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(screenBg),
    ) {
        LifestyleTopBar(
            title = "Data 4G / Thẻ Game",
            onBack = onBack,
            badge = {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color(0xFFECFDF5))
                        .border(0.75.dp, Color(0xFF10B981), RoundedCornerShape(999.dp))
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Text(
                        text = "Chiết khấu tới 5%",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color(0xFF047857),
                    )
                }
            },
        )

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { VietnamDestinationCarouselStrip() }

            item {
                LifestyleSegmentedTrack(
                    tabs = listOf("Mua thẻ game", "Data Game", "Kho thẻ (${inventory.size})"),
                    selectedIndex = activeTab,
                    onSelect = { activeTab = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            when (activeTab) {
                0 -> {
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
                            Text(
                                text = "Chọn nhà phát hành",
                                fontSize = 14.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.textPrimary,
                            )
                            GAME_PUBLISHERS.chunked(3).forEachIndexed { rowIdx, rowItems ->
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    rowItems.forEachIndexed { colIdx, item ->
                                        val idx = rowIdx * 3 + colIdx
                                        val isSel = idx == selectedPubIdx
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(14.dp))
                                                .background(
                                                    if (isSel) tokens.brandPrimary.copy(alpha = 0.10f)
                                                    else if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF8FAFC),
                                                )
                                                .border(
                                                    width = if (isSel) 1.5.dp else 0.5.dp,
                                                    color = if (isSel) tokens.brandPrimary else LIFESTYLE_CARD_BORDER,
                                                    shape = RoundedCornerShape(14.dp),
                                                )
                                                .clickable {
                                                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                    selectedPubIdx = idx
                                                }
                                                .padding(vertical = 12.dp, horizontal = 6.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                            verticalArrangement = Arrangement.spacedBy(4.dp),
                                        ) {
                                            Text(
                                                text = item.name,
                                                fontSize = 13.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = if (isSel) tokens.brandPrimary else tokens.textPrimary,
                                                maxLines = 1,
                                                overflow = TextOverflow.Ellipsis,
                                            )
                                            Text(
                                                text = "-${item.discountPercent}%",
                                                fontSize = 11.sp,
                                                fontWeight = FontWeight.SemiBold,
                                                color = Color(0xFF047857),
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
                            verticalArrangement = Arrangement.spacedBy(12.dp),
                        ) {
                            Text(
                                text = "Chọn mệnh giá thẻ",
                                fontSize = 14.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.textPrimary,
                            )
                            GAME_DENOMINATIONS.chunked(3).forEach { rowItems ->
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                                ) {
                                    rowItems.forEach { denom ->
                                        val isSel = denom == selectedDenom
                                        val payAmt = (denom * (100.0 - pub.discountPercent) / 100.0).toLong()
                                        Column(
                                            modifier = Modifier
                                                .weight(1f)
                                                .clip(RoundedCornerShape(14.dp))
                                                .background(
                                                    if (isSel) tokens.brandPrimary.copy(alpha = 0.10f)
                                                    else if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF8FAFC),
                                                )
                                                .border(
                                                    width = if (isSel) 1.5.dp else 0.5.dp,
                                                    color = if (isSel) tokens.brandPrimary else LIFESTYLE_CARD_BORDER,
                                                    shape = RoundedCornerShape(14.dp),
                                                )
                                                .clickable {
                                                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                                    selectedDenom = denom
                                                }
                                                .padding(vertical = 11.dp, horizontal = 4.dp),
                                            horizontalAlignment = Alignment.CenterHorizontally,
                                        ) {
                                            Text(
                                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(denom)),
                                                fontSize = 13.sp,
                                                fontWeight = FontWeight.Bold,
                                                color = if (isSel) tokens.brandPrimary else tokens.textPrimary,
                                                style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                            )
                                            Text(
                                                text = "Trả ${MoneyFormatter.formatVnd(BigDecimal.valueOf(payAmt))}",
                                                fontSize = 10.5.sp,
                                                color = tokens.textSecondary,
                                                style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }

                    item {
                        Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                            SenActionButton(
                                text = "Mua ngay thẻ ${pub.name} — ${MoneyFormatter.formatVnd(BigDecimal.valueOf(discountedPrice))}",
                                onClick = {
                                    errorMsg = null
                                    showBuyCardSheet = true
                                },
                            )
                        }
                    }
                }

                1 -> {
                    items(
                        items = GAME_DATA_PACKS,
                        key = { it.title },
                        contentType = { "game_pack" },
                    ) { pack ->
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
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = pack.title,
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.textPrimary,
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(8.dp))
                                        .background(tokens.brandPrimary.copy(alpha = 0.12f))
                                        .padding(horizontal = 8.dp, vertical = 3.dp),
                                ) {
                                    Text(
                                        text = pack.badge,
                                        fontSize = 11.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = tokens.brandPrimary,
                                    )
                                }
                            }
                            Text(
                                text = pack.quota,
                                fontSize = 13.sp,
                                color = tokens.textSecondary,
                            )
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "${MoneyFormatter.formatVnd(BigDecimal.valueOf(pack.price))} / ${pack.validity}",
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.ExtraBold,
                                    color = tokens.brandPrimary,
                                    style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(tokens.brandPrimary)
                                        .clickable {
                                            errorMsg = null
                                            selectedDataPack = pack
                                        }
                                        .padding(horizontal = 16.dp, vertical = 8.dp),
                                ) {
                                    Text(
                                        text = "Đăng ký",
                                        fontSize = 13.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color.White,
                                    )
                                }
                            }
                        }
                    }
                }

                2 -> {
                    items(
                        items = inventory,
                        key = { "${it.publisher}_${it.serial}_${it.pin}" },
                        contentType = { "inventory_card" },
                    ) { card ->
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
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "${card.publisher} • ${MoneyFormatter.formatVnd(BigDecimal.valueOf(card.denomination))}",
                                    fontSize = 15.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.textPrimary,
                                    style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                )
                                Text(
                                    text = card.boughtAt,
                                    fontSize = 11.5.sp,
                                    color = tokens.textSecondary,
                                )
                            }
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(12.dp))
                                    .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF8FAFC))
                                    .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(12.dp))
                                    .padding(horizontal = 12.dp, vertical = 10.dp),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Column {
                                    Text(
                                        text = "MÃ THẺ (PIN)",
                                        fontSize = 10.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                        color = tokens.textSecondary,
                                    )
                                    Text(
                                        text = card.pin,
                                        fontSize = 15.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        color = tokens.brandPrimary,
                                        style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                    )
                                }
                                IconButton(onClick = { copyText("Mã thẻ PIN", card.pin) }) {
                                    Icon(
                                        imageVector = Icons.Rounded.ContentCopy,
                                        contentDescription = "Sao chép mã thẻ",
                                        tint = tokens.brandPrimary,
                                        modifier = Modifier.size(18.dp),
                                    )
                                }
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.SpaceBetween,
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Text(
                                    text = "Số Serial: ${card.serial}",
                                    fontSize = 12.5.sp,
                                    color = tokens.textSecondary,
                                    style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                )
                                Text(
                                    text = "Sao chép Serial",
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.brandPrimary,
                                    modifier = Modifier.clickable { copyText("Số Serial", card.serial) },
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    if (showBuyCardSheet) {
        ModalBottomSheet(onDismissRequest = { if (!isSubmitting) showBuyCardSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "XÁC NHẬN MUA MÃ THẺ GAME",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = tokens.textPrimary,
                )
                SettingsKeyValueRow("Nhà phát hành", pub.name)
                SettingsKeyValueRow("Mệnh giá", MoneyFormatter.formatVnd(BigDecimal.valueOf(selectedDenom)))
                SettingsKeyValueRow("Chiết khấu", "-${pub.discountPercent}%")
                HorizontalDivider(color = LIFESTYLE_CARD_BORDER)
                SettingsKeyValueRow("Thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(discountedPrice)))
                errorMsg?.let { Text(it, color = Color(0xFFDC2626), fontSize = 12.5.sp) }

                SenActionButton(
                    text = if (isSubmitting) "Đang xuất mã thẻ..." else "Xác nhận thanh toán",
                    loading = isSubmitting,
                    onClick = {
                        scope.launch {
                            isSubmitting = true
                            errorMsg = null
                            val result = lifestyleRepository.orderGameCardVas(
                                publisher = pub.apiCode,
                                sku = "${pub.apiCode}-${selectedDenom / 1000}K",
                                amountVnd = selectedDenom,
                                phoneNumber = gamePhone.takeIf { it.length >= 10 },
                            )
                            isSubmitting = false
                            when (result) {
                                is AppResult.Success -> {
                                    val payload = result.data
                                    val fulfillment = payload?.get("fulfillment") as? JsonObject ?: payload
                                    val pin = fulfillment.strOrNull("voucherPin")
                                        ?: fulfillment.strOrNull("pin")
                                        ?: payload.strOrNull("orderCode")
                                        ?: "Đã phát hành"
                                    val serial = fulfillment.strOrNull("serial")
                                        ?: payload.strOrNull("orderCode")
                                        ?: "${pub.apiCode}-${selectedDenom / 1000}K"
                                    inventory = listOf(
                                        StoredGameCard(pub.name, selectedDenom, pin, serial, "Vừa xong"),
                                    ) + inventory
                                    showBuyCardSheet = false
                                    activeTab = 2
                                    onBalanceChanged()
                                    Toast.makeText(context, "Mua thẻ ${pub.name} thành công!", Toast.LENGTH_SHORT).show()
                                }
                                is AppResult.Failure -> errorMsg = result.error.message
                            }
                        }
                    },
                )
                Spacer(Modifier.height(16.dp))
            }
        }
    }

    selectedDataPack?.let { pack ->
        ModalBottomSheet(onDismissRequest = { if (!isSubmitting) selectedDataPack = null }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 20.dp, vertical = 8.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "ĐĂNG KÝ DATA GAME",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.ExtraBold,
                    color = tokens.textPrimary,
                )
                SettingsKeyValueRow("Gói cước", "${pack.title} (${pack.sku})")
                SettingsKeyValueRow("Nhà mạng", pack.telco)
                SettingsKeyValueRow("Ưu đãi", pack.quota)
                SettingsKeyValueRow("Thời hạn", pack.validity)
                SettingsKeyValueRow("Giá cước", MoneyFormatter.formatVnd(BigDecimal.valueOf(pack.price)))
                OutlinedTextField(
                    value = gamePhone,
                    onValueChange = { gamePhone = it.filter { ch -> ch.isDigit() }.take(11) },
                    label = { Text("Số điện thoại nhận Data") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                    modifier = Modifier.fillMaxWidth(),
                )
                errorMsg?.let { Text(it, color = Color(0xFFDC2626), fontSize = 12.5.sp) }

                SenActionButton(
                    text = if (isSubmitting) "Đang kích hoạt..." else "Xác nhận đăng ký",
                    loading = isSubmitting,
                    onClick = {
                        if (gamePhone.length < 10) {
                            errorMsg = "Vui lòng nhập số điện thoại 10 chữ số"
                            return@SenActionButton
                        }
                        scope.launch {
                            isSubmitting = true
                            errorMsg = null
                            val result = lifestyleRepository.orderTelcoVas(
                                orderType = "DATA",
                                telco = pack.telco,
                                phoneNumber = gamePhone,
                                sku = pack.sku,
                                amountVnd = pack.price,
                            )
                            isSubmitting = false
                            when (result) {
                                is AppResult.Success -> {
                                    selectedDataPack = null
                                    onBalanceChanged()
                                    Toast.makeText(context, "Đăng ký ${pack.title} cho $gamePhone thành công!", Toast.LENGTH_SHORT).show()
                                }
                                is AppResult.Failure -> errorMsg = result.error.message
                            }
                        }
                    },
                )
                Spacer(Modifier.height(16.dp))
            }
        }
    }
}

// ============================================================================
// 7. VẬN SỐ & PHONG THỦY (van_so_screen.dart + widgets/van_so_games.dart)
// ============================================================================

private data class DestinyProfile(
    val year: Int,
    val canChi: String,
    val element: String,
    val luckyDigits: String,
    val luckyColors: String,
)

private val DESTINY_YEARS = listOf(
    DestinyProfile(1988, "Mậu Thìn", "Đại Lâm Mộc (Mộc)", "3 • 4 • 8", "Xanh lục, Xanh lam"),
    DestinyProfile(1990, "Canh Ngọ", "Lộ Bàng Thổ (Thổ)", "2 • 5 • 8", "Vàng đất, Cam ấm"),
    DestinyProfile(1992, "Nhâm Thân", "Kiếm Phong Kim (Kim)", "6 • 7 • 8", "Trắng ánh kim, Vàng"),
    DestinyProfile(1995, "Ất Hợi", "Sơn Đầu Hỏa (Hỏa)", "3 • 4 • 9", "Đỏ sen, Cam san hô"),
    DestinyProfile(1998, "Mậu Dần", "Thành Đầu Thổ (Thổ)", "2 • 5 • 9", "Nâu đất, Vàng đồng"),
    DestinyProfile(2000, "Canh Thìn", "Bạch Lạp Kim (Kim)", "6 • 7 • 9", "Bạc, Xám ngọc trai"),
)

private val VAN_SO_FILTERS = listOf(
    "Tất cả (8)", "Quẻ Dịch", "Vòng Quay", "Quay Số", "Xúc Xắc",
    "Xin Xăm", "Lì Xì", "Thẻ Bài", "Cây Lộc",
)

private val WHEEL_SLICES = listOf(
    "+39 Lộc" to 39,
    "+55 Lộc" to 55,
    "+68 Lộc" to 68,
    "+79 Lộc" to 79,
    "+88 Lộc" to 88,
    "+45 Lộc" to 45,
    "+66 Lộc" to 66,
    "+50 Lộc" to 50,
)

private val WHEEL_COLORS = listOf(
    Color(0xFFE11D48),
    Color(0xFFD97706),
    Color(0xFF059669),
    Color(0xFF2563EB),
    Color(0xFF9333EA),
    Color(0xFFEA580C),
    Color(0xFF0D9488),
    Color(0xFF4F46E5),
)

@Composable
fun VanSoScreen(
    onOpenLuckyAccount: () -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptic = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var compassTargetDeg by remember { mutableFloatStateOf(0f) }
    val compassAngleState = animateFloatAsState(
        targetValue = compassTargetDeg,
        animationSpec = tween(durationMillis = 850, easing = FastOutSlowInEasing),
        label = "compass",
    )

    var selectedYearIdx by rememberSaveable { mutableIntStateOf(3) } // 1995 default
    var luckPoints by rememberSaveable { mutableIntStateOf(20) }
    var gamesPlayed by rememberSaveable { mutableIntStateOf(0) }
    var selectedFilter by rememberSaveable { mutableIntStateOf(0) }

    // Game 1: Gieo Quẻ Tài Lộc
    var coinsResult by remember { mutableStateOf(listOf("Dương", "Âm", "Dương")) }
    var hexagramMsg by remember { mutableStateOf("Nhấn gieo 3 đồng xu để luận quẻ tài lộc hôm nay.") }

    // Game 2: Vòng Quay 8 Cung
    var wheelRotationTarget by remember { mutableFloatStateOf(0f) }
    val wheelRotationState = animateFloatAsState(
        targetValue = wheelRotationTarget,
        animationSpec = tween(durationMillis = 1600, easing = FastOutSlowInEasing),
        label = "wheel",
    )
    var wheelMsg by remember { mutableStateOf("Quay vòng 8 cung để nhận lộc +39 đến +88.") }
    var isWheelSpinning by remember { mutableStateOf(false) }

    // Game 3: Quay số 3 cuộn Slot
    var slotDigits by remember { mutableStateOf(listOf(6, 8, 9)) }
    var slotSpinning by remember { mutableStateOf(false) }
    var slotMsg by remember { mutableStateOf("Chạm để quay 3 cuộn số tài lộc.") }

    // Game 4: Xúc xắc ngũ hành
    var diceValues by remember { mutableStateOf(listOf(6, 6, 3)) }
    var diceMsg by remember { mutableStateOf("Tam Hoa +60 • Song Lộc +30 • Thường +15 Lộc.") }

    // Game 5: Xin xăm ống tre
    var xamResult by remember { mutableStateOf("Chưa rút xăm • Chạm để lắc ống tre xin quẻ.") }

    // Game 6: Mở bao lì xì
    var openedEnvelope by remember { mutableIntStateOf(-1) }
    var envelopeReward by remember { mutableIntStateOf(0) }

    // Game 7: Rút thẻ Tarot
    var pickedTarot by remember { mutableIntStateOf(-1) }
    var tarotText by remember { mutableStateOf("Chọn 1 trong 3 lá bài để nhận thông điệp tài chính.") }

    // Game 8: Rung cây mai kim tiền
    var treeShakeCount by remember { mutableIntStateOf(0) }
    var treeMsg by remember { mutableStateOf("Rung cây mai vàng để hứng lộc (+45 / +55 / +75 / +90).") }

    val rankTitle = when {
        luckPoints >= 250 -> "Chí Tôn Tài Lộc"
        luckPoints >= 140 -> "Đại Cát Hưng Thịnh"
        luckPoints >= 50 -> "Thần Tài Gõ Cửa"
        else -> "Khai Mở Vận Khí"
    }

    fun awardLuck(points: Int) {
        luckPoints += points
        gamesPlayed += 1
        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
    }

    val destiny = DESTINY_YEARS[selectedYearIdx]
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(screenBg),
    ) {
        LifestyleTopBar(
            title = "Vận Số & Phong Thủy",
            onBack = onBack,
            badge = {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(Color(0xFFFEF3C7))
                        .border(0.75.dp, Color(0xFFF59E0B), RoundedCornerShape(999.dp))
                        .clickable {
                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            compassTargetDeg += 360f
                        }
                        .padding(horizontal = 10.dp, vertical = 5.dp),
                ) {
                    Text(
                        text = "Hoàng Đạo",
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color(0xFF78350F),
                    )
                }
            },
        )

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            // 1. Lịch Vạn Niên Hôm Nay
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(22.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column(modifier = Modifier.weight(1f)) {
                            Text(
                                text = "Lịch Vạn Niên Hôm Nay",
                                fontSize = 12.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = tokens.brandPrimary,
                            )
                            Text(
                                text = "Ngày Bính Thìn • Tháng Mậu Tuất",
                                fontSize = 16.sp,
                                fontWeight = FontWeight.Bold,
                                color = tokens.textPrimary,
                            )
                        }
                        Box(
                            modifier = Modifier
                                .size(52.dp)
                                .clip(CircleShape)
                                .background(Color(0xFFFEF3C7))
                                .border(1.dp, Color(0xFFF59E0B), CircleShape)
                                .clickable {
                                    haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    compassTargetDeg += 360f
                                },
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Explore,
                                contentDescription = "La bàn phong thủy",
                                tint = Color(0xFFB45309),
                                modifier = Modifier
                                    .size(30.dp)
                                    .graphicsLayer { rotationZ = compassAngleState.value },
                            )
                        }
                    }

                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Text(
                                text = "Khí vận tài lộc",
                                fontSize = 12.5.sp,
                                color = tokens.textSecondary,
                            )
                            Text(
                                text = "88/100 • Đại Cát",
                                fontSize = 12.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color(0xFF047857),
                                style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                            )
                        }
                        LinearProgressIndicator(
                            progress = { 0.88f },
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(8.dp)
                                .clip(RoundedCornerShape(999.dp)),
                            color = Color(0xFF10B981),
                            trackColor = Color(0xFF10B981).copy(alpha = 0.16f),
                        )
                    }

                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        listOf("Trực Khai", "Giờ tốt: Tỵ • Thân", "Tài Thần: Chính Đông").forEach { tag ->
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF8FAFC))
                                    .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(10.dp))
                                    .padding(vertical = 7.dp, horizontal = 6.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(
                                    text = tag,
                                    fontSize = 10.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = tokens.textPrimary,
                                    textAlign = TextAlign.Center,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }
            }

            // 2. Bản Mệnh & Số Tài Lộc
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(22.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text(
                        text = "Bản Mệnh & Số Tài Lộc",
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                    )
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        DESTINY_YEARS.forEachIndexed { idx, item ->
                            val isSel = idx == selectedYearIdx
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(
                                        if (isSel) tokens.brandPrimary
                                        else if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF1F5F9),
                                    )
                                    .clickable {
                                        haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        selectedYearIdx = idx
                                    }
                                    .padding(horizontal = 14.dp, vertical = 7.dp),
                            ) {
                                Text(
                                    text = item.year.toString(),
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (isSel) Color.White else tokens.textPrimary,
                                    style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                )
                            }
                        }
                    }

                    SettingsKeyValueRow("Tuổi Can Chi", destiny.canChi)
                    SettingsKeyValueRow("Ngũ Hành", destiny.element)
                    SettingsKeyValueRow("Con số may mắn", destiny.luckyDigits)
                    SettingsKeyValueRow("Màu sắc hợp mệnh", destiny.luckyColors)

                    SenActionButton(
                        text = "Mở tài khoản số đẹp hợp mệnh",
                        onClick = onOpenLuckyAccount,
                    )
                }
            }

            // 3. Đấu Trường Trò Chơi May Mắn + Filter Chips
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(18.dp))
                            .background(
                                Brush.linearGradient(listOf(Color(0xFF78350F), Color(0xFFB45309))),
                            )
                            .padding(14.dp),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Column {
                            Text(
                                text = "Đấu Trường Trò Chơi May Mắn",
                                fontSize = 14.5.sp,
                                fontWeight = FontWeight.Bold,
                                color = Color.White,
                            )
                            Text(
                                text = "Danh hiệu: $rankTitle • $gamesPlayed lượt chơi",
                                fontSize = 12.sp,
                                color = Color(0xFFFEF3C7),
                            )
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(Color.White.copy(alpha = 0.2f))
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                        ) {
                            Text(
                                text = "$luckPoints Lộc",
                                fontSize = 14.sp,
                                fontWeight = FontWeight.ExtraBold,
                                color = Color.White,
                                style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                            )
                        }
                    }

                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState()),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        VAN_SO_FILTERS.forEachIndexed { idx, label ->
                            val isSel = idx == selectedFilter
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(999.dp))
                                    .background(
                                        if (isSel) tokens.brandPrimary
                                        else if (tokens.isDark) tokens.surfaceGlass else Color.White,
                                    )
                                    .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(999.dp))
                                    .clickable { selectedFilter = idx }
                                    .padding(horizontal = 13.dp, vertical = 7.dp),
                            ) {
                                Text(
                                    text = label,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    color = if (isSel) Color.White else tokens.textPrimary,
                                )
                            }
                        }
                    }
                }
            }

            // Game 1: Gieo Quẻ Tài Lộc
            if (selectedFilter == 0 || selectedFilter == 1) {
                item {
                    VanSoGameCard(
                        title = "1. Gieo Quẻ Tài Lộc (3 Đồng Xu)",
                        icon = Icons.Rounded.AutoAwesome,
                        cardBg = cardBg,
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceEvenly,
                        ) {
                            coinsResult.forEach { side ->
                                Box(
                                    modifier = Modifier
                                        .size(56.dp)
                                        .clip(CircleShape)
                                        .background(Color(0xFFFEF3C7))
                                        .border(2.dp, Color(0xFFD97706), CircleShape),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(
                                        text = side,
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color(0xFF78350F),
                                    )
                                }
                            }
                        }
                        Text(hexagramMsg, fontSize = 12.5.sp, color = tokens.textSecondary)
                        SenActionButton(
                            text = "Gieo quẻ ngay (+25 Lộc)",
                            onClick = {
                                val next = List(3) { if (Random.nextBoolean()) "Dương" else "Âm" }
                                coinsResult = next
                                val yangCount = next.count { it == "Dương" }
                                hexagramMsg = when (yangCount) {
                                    3 -> "Quẻ Thuần Càn (Đại Cát): Công danh hanh thông, tài lộc vượng phát!"
                                    2 -> "Quẻ Địa Thiên Thái: Quý nhân phù trợ, giao dịch thuận lợi."
                                    1 -> "Quẻ Thủy Lôi Truân: Kiên trì tích lũy sẽ hái quả ngọt."
                                    else -> "Quẻ Thuần Khôn: Bình an vững chắc, hợp gửi tiết kiệm tích sản."
                                }
                                awardLuck(25)
                            },
                        )
                    }
                }
            }

            // Game 2: Vòng Quay Tài Lộc 8 Cung
            if (selectedFilter == 0 || selectedFilter == 2) {
                item {
                    VanSoGameCard(
                        title = "2. Vòng Quay Tài Lộc 8 Cung",
                        icon = Icons.Rounded.Stars,
                        cardBg = cardBg,
                    ) {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .height(200.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Canvas(
                                modifier = Modifier
                                    .size(176.dp)
                                    .graphicsLayer { rotationZ = wheelRotationState.value },
                            ) {
                                val sweep = 360f / WHEEL_SLICES.size
                                WHEEL_SLICES.forEachIndexed { idx, _ ->
                                    drawArc(
                                        color = WHEEL_COLORS[idx % WHEEL_COLORS.size],
                                        startAngle = idx * sweep - 90f,
                                        sweepAngle = sweep,
                                        useCenter = true,
                                        size = Size(size.width, size.height),
                                    )
                                }
                                drawCircle(
                                    color = Color.White,
                                    radius = size.minDimension * 0.16f,
                                    center = Offset(size.width / 2f, size.height / 2f),
                                )
                            }
                            // Top pointer triangle — cache Path trong drawWithCache
                            Spacer(
                                modifier = Modifier
                                    .align(Alignment.TopCenter)
                                    .size(20.dp)
                                    .drawWithCache {
                                        val path = Path().apply {
                                            moveTo(size.width / 2f, size.height)
                                            lineTo(0f, 0f)
                                            lineTo(size.width, 0f)
                                            close()
                                        }
                                        val pointerColor = Color(0xFFF59E0B)
                                        onDrawBehind {
                                            drawPath(path, pointerColor)
                                        }
                                    },
                            )
                        }
                        Text(wheelMsg, fontSize = 12.5.sp, color = tokens.textSecondary)
                        SenActionButton(
                            text = if (isWheelSpinning) "Đang quay..." else "Quay Vòng Tài Lộc",
                            loading = isWheelSpinning,
                            onClick = {
                                if (isWheelSpinning) return@SenActionButton
                                scope.launch {
                                    isWheelSpinning = true
                                    val pickIdx = Random.nextInt(WHEEL_SLICES.size)
                                    val extraTurns = 360f * 4 + (360f - pickIdx * 45f - 22.5f)
                                    wheelRotationTarget += extraTurns
                                    delay(1650)
                                    val (label, pts) = WHEEL_SLICES[pickIdx]
                                    wheelMsg = "Chúc mừng! Vòng quay dừng tại cung $label!"
                                    awardLuck(pts)
                                    isWheelSpinning = false
                                }
                            },
                        )
                    }
                }
            }

            // Game 3: Quay số may mắn 3 cuộn Slot
            if (selectedFilter == 0 || selectedFilter == 3) {
                item {
                    VanSoGameCard(
                        title = "3. Quay Số May Mắn (3 Cuộn Slot)",
                        icon = Icons.Rounded.ConfirmationNumber,
                        cardBg = cardBg,
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            slotDigits.forEach { d ->
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(64.dp)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFFFF7ED))
                                        .border(1.dp, Color(0xFFFB923C), RoundedCornerShape(14.dp)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(
                                        text = d.toString(),
                                        fontSize = 28.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        color = Color(0xFFEA580C),
                                        style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                    )
                                }
                            }
                        }
                        Text(slotMsg, fontSize = 12.5.sp, color = tokens.textSecondary)
                        SenActionButton(
                            text = if (slotSpinning) "Đang quay số..." else "Kéo cần quay số",
                            loading = slotSpinning,
                            onClick = {
                                if (slotSpinning) return@SenActionButton
                                scope.launch {
                                    slotSpinning = true
                                    repeat(10) {
                                        slotDigits = List(3) { Random.nextInt(0, 10) }
                                        delay(65)
                                    }
                                    val final = List(3) { Random.nextInt(0, 10) }
                                    slotDigits = final
                                    val pts = when {
                                        final[0] == final[1] && final[1] == final[2] -> 88
                                        final[0] == final[1] || final[1] == final[2] || final[0] == final[2] -> 50
                                        else -> 20
                                    }
                                    slotMsg = "Bộ số ${final.joinToString("")} mang về +$pts Lộc!"
                                    awardLuck(pts)
                                    slotSpinning = false
                                }
                            },
                        )
                    }
                }
            }

            // Game 4: Xúc xắc ngũ hành
            if (selectedFilter == 0 || selectedFilter == 4) {
                item {
                    VanSoGameCard(
                        title = "4. Xúc Xắc Ngũ Hành (3 Viên)",
                        icon = Icons.Rounded.Casino,
                        cardBg = cardBg,
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceEvenly,
                        ) {
                            diceValues.forEach { v ->
                                Box(
                                    modifier = Modifier
                                        .size(56.dp)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(tokens.brandPrimary.copy(alpha = 0.12f))
                                        .border(1.dp, tokens.brandPrimary, RoundedCornerShape(14.dp)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(
                                        text = v.toString(),
                                        fontSize = 22.sp,
                                        fontWeight = FontWeight.ExtraBold,
                                        color = tokens.brandPrimary,
                                        style = androidx.compose.ui.text.TextStyle.Default.withTabularFigures(),
                                    )
                                }
                            }
                        }
                        Text(diceMsg, fontSize = 12.5.sp, color = tokens.textSecondary)
                        SenActionButton(
                            text = "Lắc xúc xắc ngũ hành",
                            onClick = {
                                val roll = List(3) { Random.nextInt(1, 7) }
                                diceValues = roll
                                val distinct = roll.toSet().size
                                val (label, pts) = when (distinct) {
                                    1 -> "Tam Hoa Đại Phát!" to 60
                                    2 -> "Song Lộc Hội Tụ!" to 30
                                    else -> "Ngũ Hành Cân Bằng" to 15
                                }
                                diceMsg = "$label (${roll.joinToString(" - ")}) • +$pts Lộc"
                                awardLuck(pts)
                            },
                        )
                    }
                }
            }

            // Game 5: Xin xăm ống tre tài lộc
            if (selectedFilter == 0 || selectedFilter == 5) {
                item {
                    VanSoGameCard(
                        title = "5. Xin Xăm Ống Tre Tài Lộc",
                        icon = Icons.Rounded.Style,
                        cardBg = cardBg,
                    ) {
                        Text(xamResult, fontSize = 13.sp, color = tokens.textPrimary, fontWeight = FontWeight.Medium)
                        SenActionButton(
                            text = "Lắc ống tre xin xăm (+30 Lộc)",
                            onClick = {
                                val pool = listOf(
                                    "Quẻ số 18 • Thượng Thượng Cát: Tài nguyên quảng tiến, đầu tư sinh lời.",
                                    "Quẻ số 36 • Đại Cát: Quý nhân phương Đông nâng đỡ, mọi việc hanh thông.",
                                    "Quẻ số 68 • Lộc Phát: Tiền vào như nước, thích hợp mở sổ tiết kiệm.",
                                    "Quẻ số 89 • Trung Cát: Giữ tâm an tĩnh, chi tiêu hợp lý sẽ dư dả.",
                                )
                                xamResult = pool.random()
                                awardLuck(30)
                            },
                        )
                    }
                }
            }

            // Game 6: Mở bao lì xì khai vận
            if (selectedFilter == 0 || selectedFilter == 6) {
                item {
                    VanSoGameCard(
                        title = "6. Mở Bao Lì Xì Khai Vận",
                        icon = Icons.Rounded.CardGiftcard,
                        cardBg = cardBg,
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            listOf("Lì Xì Phúc", "Lì Xì Lộc", "Lì Xì Thọ").forEachIndexed { idx, title ->
                                val isOpened = openedEnvelope == idx
                                Column(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(if (isOpened) Color(0xFFFEF3C7) else Color(0xFFDC2626))
                                        .border(1.dp, Color(0xFFF59E0B), RoundedCornerShape(14.dp))
                                        .clickable {
                                            openedEnvelope = idx
                                            val pts = listOf(28, 38, 68, 88).random()
                                            envelopeReward = pts
                                            awardLuck(pts)
                                        }
                                        .padding(vertical = 16.dp, horizontal = 6.dp),
                                    horizontalAlignment = Alignment.CenterHorizontally,
                                ) {
                                    Text(
                                        text = if (isOpened) "+$envelopeReward Lộc" else title,
                                        fontSize = 12.5.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = if (isOpened) Color(0xFF78350F) else Color.White,
                                        textAlign = TextAlign.Center,
                                    )
                                }
                            }
                        }
                    }
                }
            }

            // Game 7: Rút thẻ thông điệp Tarot
            if (selectedFilter == 0 || selectedFilter == 7) {
                item {
                    VanSoGameCard(
                        title = "7. Rút Thẻ Thông Điệp Tarot",
                        icon = Icons.Rounded.AutoAwesome,
                        cardBg = cardBg,
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                        ) {
                            val cards = listOf(
                                "The Sun" to "Ánh dương tài chính: Thời điểm vàng để mở rộng tích lũy.",
                                "Wheel of Fortune" to "Bánh xe vận mệnh xoay chiều tích cực, bất ngờ có lộc nhỏ.",
                                "Ace of Pentacles" to "Khởi đầu thịnh vượng: Cơ hội tăng thu nhập đang đến gần.",
                            )
                            cards.forEachIndexed { idx, (name, msg) ->
                                val flipped = pickedTarot == idx
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .height(82.dp)
                                        .clip(RoundedCornerShape(14.dp))
                                        .background(
                                            if (flipped) Color(0xFF312E81)
                                            else Color(0xFF1E1B4B),
                                        )
                                        .border(1.dp, Color(0xFFA78BFA), RoundedCornerShape(14.dp))
                                        .clickable {
                                            pickedTarot = idx
                                            tarotText = "$name: $msg"
                                            awardLuck(35)
                                        }
                                        .padding(8.dp),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(
                                        text = if (flipped) name else "Lá ${idx + 1}",
                                        fontSize = 12.sp,
                                        fontWeight = FontWeight.Bold,
                                        color = Color(0xFFEDE9FE),
                                        textAlign = TextAlign.Center,
                                    )
                                }
                            }
                        }
                        Text(tarotText, fontSize = 12.5.sp, color = tokens.textSecondary)
                    }
                }
            }

            // Game 8: Rung cây mai kim tiền
            if (selectedFilter == 0 || selectedFilter == 8) {
                item {
                    VanSoGameCard(
                        title = "8. Rung Cây Mai Kim Tiền",
                        icon = Icons.Rounded.Park,
                        cardBg = cardBg,
                    ) {
                        Text(
                            text = "$treeMsg (Đã rung $treeShakeCount lần)",
                            fontSize = 12.5.sp,
                            color = tokens.textSecondary,
                        )
                        SenActionButton(
                            text = "Rung cây hứng lộc vàng",
                            onClick = {
                                treeShakeCount += 1
                                val pts = listOf(45, 55, 75, 90).random()
                                treeMsg = "Cây mai rơi mưa đồng tiền vàng! Nhận ngay +$pts Lộc."
                                awardLuck(pts)
                            },
                        )
                    }
                }
            }

            item { VietnamDestinationCarouselStrip() }
        }
    }
}

@Composable
private fun VanSoGameCard(
    title: String,
    icon: ImageVector,
    cardBg: Color,
    content: @Composable () -> Unit,
) {
    val tokens = SenTheme.tokens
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
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(8.dp),
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = tokens.brandPrimary,
                modifier = Modifier.size(20.dp),
            )
            Text(
                text = title,
                fontSize = 14.5.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
            )
        }
        content()
    }
}

// ============================================================================
// 8. TẤT CẢ DỊCH VỤ (all_services_screen.dart)
// ============================================================================

private data class ServiceDirectoryItem(
    val title: String,
    val subtitle: String,
    val route: String,
    val icon: ImageVector,
)

private data class ServiceDirectoryGroup(
    val header: String,
    val items: List<ServiceDirectoryItem>,
)

private val ALL_SERVICE_GROUPS = listOf(
    ServiceDirectoryGroup(
        header = "Mua sắm - Giải trí - Đầu tư",
        items = listOf(
            ServiceDirectoryItem("Vua Xổ Số", "Kết quả 3 miền, dò vé & quay thử", "vua_xo_so", Icons.Rounded.ConfirmationNumber),
            ServiceDirectoryItem("Vé số Vietlott", "Power 6/55, Mega 6/45 & Keno", "vietlott", Icons.Rounded.Stars),
            ServiceDirectoryItem("Data 4G / Nạp tiền", "Hoàn tiền 3.5% mọi nhà mạng", "data_4g", Icons.Rounded.PhoneAndroid),
            ServiceDirectoryItem("Vé Máy Bay Số", "E-Ticket IATA & thẻ lên máy bay", "digital_flight", Icons.Rounded.AirplaneTicket),
            ServiceDirectoryItem("Vé máy bay iMedia", "Ưu đãi độc quyền giảm tới 20%", "flight", Icons.Rounded.Flight),
            ServiceDirectoryItem("Data 4G / Thẻ Game", "Garena, Zing, VTC chiết khấu tới 5%", "game_card", Icons.Rounded.SportsEsports),
            ServiceDirectoryItem("Vận Số Phong Thủy", "Lịch Vạn Niên & 8 trò chơi may mắn", "van_so", Icons.Rounded.AutoAwesome),
        ),
    ),
    ServiceDirectoryGroup(
        header = "Tài chính & Thẻ Ngân hàng",
        items = listOf(
            ServiceDirectoryItem("Chuyển tiền Napas 24/7", "Miễn phí liên ngân hàng tức thì", "transfer", Icons.Rounded.SwapHoriz),
            ServiceDirectoryItem("Rút tiền ATM không thẻ", "Rút tiền nhanh bằng mã QR/OTP", "withdraw", Icons.Rounded.LocalAtm),
            ServiceDirectoryItem("Mở tài khoản số đẹp", "Chọn số hợp phong thủy & năm sinh", "lucky_account", Icons.Rounded.AccountBalance),
            ServiceDirectoryItem("Chuyển tiền quốc tế", "Tỷ giá SWIFT ưu đãi đa ngoại tệ", "fx_swift", Icons.Rounded.Public),
            ServiceDirectoryItem("Quản lý thẻ ngân hàng", "Khóa thẻ, hạn mức & CVV bảo mật", "tab_cards", Icons.Rounded.CreditCard),
            ServiceDirectoryItem("Gửi tiết kiệm Phát Lộc", "Lãi suất ưu đãi online kỳ hạn linh hoạt", "savings", Icons.Rounded.Savings),
        ),
    ),
    ServiceDirectoryGroup(
        header = "Hóa đơn & Tiện ích sinh hoạt",
        items = listOf(
            ServiceDirectoryItem("Tiền điện EVN", "Thanh toán hóa đơn điện tự động", "bills", Icons.Rounded.Bolt),
            ServiceDirectoryItem("Tiền nước sinh hoạt", "Hỗ trợ nhà cung cấp toàn quốc", "bills", Icons.Rounded.WaterDrop),
            ServiceDirectoryItem("Bảo hiểm xã hội", "Đóng BHXH tự nguyện & BHYT gia đình", "insurance", Icons.Rounded.HealthAndSafety),
            ServiceDirectoryItem("Đơn hàng Tiện ích & VAS", "Tra cứu đơn nạp data, thẻ game, vé máy bay", "lifestyle_orders", Icons.Rounded.ShoppingBag),
        ),
    ),
)

@Composable
fun AllServicesScreen(
    onOpenRoute: (String) -> Unit,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptic = LocalHapticFeedback.current
    var query by rememberSaveable { mutableStateOf("") }

    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val screenBg = if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG
    val iconTint = if (tokens.isDark) tokens.textSecondary else Color(0xFF616161)

    val filteredGroups = remember(query) {
        val q = query.trim().lowercase()
        if (q.isEmpty()) {
            ALL_SERVICE_GROUPS
        } else {
            ALL_SERVICE_GROUPS.mapNotNull { group ->
                val matched = group.items.filter {
                    it.title.lowercase().contains(q) || it.subtitle.lowercase().contains(q)
                }
                if (matched.isEmpty()) null else group.copy(items = matched)
            }
        }
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(screenBg),
    ) {
        LifestyleTopBar(title = "Tất Cả Dịch Vụ", onBack = onBack)

        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { VietnamDestinationCarouselStrip() }

            item {
                OutlinedTextField(
                    value = query,
                    onValueChange = { query = it },
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp),
                    placeholder = { Text("Tìm kiếm nhanh dịch vụ, tiện ích...", fontSize = 13.5.sp) },
                    leadingIcon = {
                        Icon(
                            imageVector = Icons.Rounded.Search,
                            contentDescription = null,
                            tint = tokens.textSecondary,
                        )
                    },
                    trailingIcon = {
                        if (query.isNotEmpty()) {
                            IconButton(onClick = { query = "" }) {
                                Icon(
                                    imageVector = Icons.Rounded.Clear,
                                    contentDescription = "Xóa từ khóa",
                                    tint = tokens.textSecondary,
                                )
                            }
                        }
                    },
                    singleLine = true,
                    shape = RoundedCornerShape(16.dp),
                )
            }

            if (filteredGroups.isEmpty()) {
                item {
                    Text(
                        text = "Không tìm thấy dịch vụ phù hợp với \"$query\"",
                        fontSize = 13.5.sp,
                        color = tokens.textSecondary,
                        textAlign = TextAlign.Center,
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(24.dp),
                    )
                }
            } else {
                items(
                    items = filteredGroups,
                    key = { it.header },
                    contentType = { "service_group" },
                ) { group ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text(
                            text = group.header,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.textSecondary,
                            modifier = Modifier.padding(start = 4.dp),
                        )
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(20.dp))
                                .background(cardBg)
                                .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp)),
                        ) {
                            group.items.forEachIndexed { idx, item ->
                                Row(
                                    modifier = Modifier
                                        .fillMaxWidth()
                                        .clickable {
                                            haptic.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                            onOpenRoute(item.route)
                                        }
                                        .padding(horizontal = 16.dp, vertical = 14.dp),
                                    verticalAlignment = Alignment.CenterVertically,
                                    horizontalArrangement = Arrangement.spacedBy(14.dp),
                                ) {
                                    Icon(
                                        imageVector = item.icon,
                                        contentDescription = null,
                                        tint = iconTint,
                                        modifier = Modifier.size(22.dp),
                                    )
                                    Column(modifier = Modifier.weight(1f)) {
                                        Text(
                                            text = item.title,
                                            fontSize = 15.5.sp,
                                            fontWeight = FontWeight.SemiBold,
                                            color = tokens.textPrimary,
                                        )
                                        Text(
                                            text = item.subtitle,
                                            fontSize = 12.5.sp,
                                            color = Color(0xFF64748B),
                                            maxLines = 1,
                                            overflow = TextOverflow.Ellipsis,
                                        )
                                    }
                                    Icon(
                                        imageVector = Icons.AutoMirrored.Rounded.KeyboardArrowRight,
                                        contentDescription = null,
                                        tint = tokens.textSecondary.copy(alpha = 0.7f),
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                                if (idx < group.items.lastIndex) {
                                    HorizontalDivider(
                                        modifier = Modifier.padding(start = 52.dp),
                                        color = LIFESTYLE_CARD_BORDER,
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
