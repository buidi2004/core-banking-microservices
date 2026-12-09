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
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.ContactPhone
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.QrCode2
import androidx.compose.material.icons.rounded.SwapHoriz
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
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
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.LotteryResultDto
import com.senhong.bank.core.data.api.LotteryTicketDto
import com.senhong.bank.core.data.repository.BeneficiaryItem
import com.senhong.bank.core.data.repository.LifestyleRepository
import com.senhong.bank.core.data.repository.TransferRepository
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.transfer.PinAuthBottomSheet
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.math.BigDecimal
import kotlin.random.Random

internal val LIFESTYLE_LIGHT_BG = Color(0xFFFFFDF9)
internal val LIFESTYLE_CARD_BORDER = Color(0x0F000000)

@Composable
internal fun LifestyleTopBar(
    title: String,
    onBack: () -> Unit,
    badge: (@Composable () -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .statusBarsPadding()
            .padding(horizontal = 8.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            IconButton(onClick = onBack) {
                Icon(Icons.AutoMirrored.Rounded.ArrowBack, contentDescription = "Quay lại", tint = tokens.textPrimary)
            }
            Text(
                text = title,
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
                color = tokens.textPrimary,
            )
        }
        if (badge != null) {
            Box(modifier = Modifier.padding(end = 8.dp)) { badge() }
        }
    }
}

@Composable
internal fun VietnamDestinationCarouselStrip() {
    val scrimBrush = remember {
        Brush.verticalGradient(listOf(Color.Transparent, Color.Black.copy(alpha = 0.62f)))
    }
    LazyRow(
        contentPadding = PaddingValues(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        items(
            items = SenMediaPaths.vietnamDestinations,
            key = { (_, path) -> path },
            contentType = { "destination_card" },
        ) { (caption, path) ->
            Box(
                modifier = Modifier
                    .width(240.dp)
                    .height(112.dp)
                    .clip(RoundedCornerShape(18.dp))
                    .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp)),
            ) {
                SenAssetImage(
                    relativePath = path,
                    contentDescription = caption,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(scrimBrush),
                )
                Text(
                    text = caption,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = Color.White,
                    modifier = Modifier.align(Alignment.BottomStart).padding(10.dp),
                )
            }
        }
    }
}

@Composable
internal fun LifestyleSegmentedTrack(
    tabs: List<String>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(14.dp))
            .background(if (tokens.isDark) Color(0xFF1F1114) else Color(0xFFF1F5F9))
            .padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        tabs.forEachIndexed { index, label ->
            val active = index == selectedIndex
            Box(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(10.dp))
                    .background(if (active) (if (tokens.isDark) tokens.brandPrimary else Color.White) else Color.Transparent)
                    .clickable { onSelect(index) }
                    .padding(vertical = 9.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = label,
                    fontSize = 12.5.sp,
                    fontWeight = if (active) FontWeight.Bold else FontWeight.Medium,
                    color = if (active) (if (tokens.isDark) Color.White else Color(0xFF1E293B)) else Color(0xFF64748B),
                    maxLines = 1,
                )
            }
        }
    }
}

// ============================================================================
// 1. VUA XỔ SỐ (khớp 1-1 vua_xo_so_screen.dart)
// ============================================================================
private data class RegionLotteryResult(
    val tabLabel: String,
    val station: String,
    val dateLabel: String,
    val special: String,
    val first: String,
    val second: String,
    val third: String,
    val fourth: String,
    val fifth: String,
)

private val VUA_XO_SO_REGIONS = listOf(
    RegionLotteryResult("Miền Bắc", "Hà Nội (XSMB)", "Hôm nay - Kỳ #304", "682914", "39512", "81943 - 20491", "11402 - 58291 - 74018\n39284 - 61029 - 85190", "4812 - 9201 - 3745 - 6182", "2910 - 8472 - 5192\n3049 - 7812 - 6401"),
    RegionLotteryResult("Miền Nam", "TP. Hồ Chí Minh (XSMN)", "Hôm nay - Kỳ #412", "829401", "49120", "39102", "84910 - 20394", "19204 - 58192 - 73019 - 48201\n91028 - 37491 - 65012", "3921"),
    RegionLotteryResult("Miền Trung", "Đà Nẵng (XSMT)", "Hôm nay - Kỳ #198", "719385", "58219", "49201", "39104 - 72819", "40192 - 81920 - 59201 - 37182\n64019 - 28491 - 71029", "8392"),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VuaXoSoScreen(onBack: () -> Unit) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var regionIndex by rememberSaveable { mutableIntStateOf(0) }
    var ticketInput by rememberSaveable { mutableStateOf("") }
    var checkSheetResult by remember { mutableStateOf<Pair<Boolean, String>?>(null) }
    var simulatedNumber by rememberSaveable { mutableStateOf("------") }
    var isSpinning by remember { mutableStateOf(false) }

    val region = VUA_XO_SO_REGIONS[regionIndex]
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG)
            .imePadding(),
    ) {
        LifestyleTopBar(
            title = "Vua Xổ Số",
            onBack = onBack,
            badge = {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (tokens.isDark) Color(0xFF3A0C12) else Color(0xFFFEE2E2))
                        .border(0.5.dp, Color(0xFFEF4444), RoundedCornerShape(12.dp))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(5.dp),
                ) {
                    Box(modifier = Modifier.size(6.dp).clip(CircleShape).background(Color(0xFFDC2626)))
                    Text("18:15 Trực tiếp", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = if (tokens.isDark) Color(0xFFFF858C) else Color(0xFFDC2626))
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
                    tabs = VUA_XO_SO_REGIONS.map { it.tabLabel },
                    selectedIndex = regionIndex,
                    onSelect = { regionIndex = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            // Special Prize Card
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                        .padding(18.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Text(region.station, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Text(region.dateLabel, fontSize = 12.sp, color = tokens.textSecondary)
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(if (tokens.isDark) Color(0xFF3A0C12) else Color(0xFFFFF1F2))
                            .border(0.75.dp, Color(0xFFFDA4AF), RoundedCornerShape(10.dp))
                            .padding(horizontal = 12.dp, vertical = 4.dp),
                    ) {
                        Text("GIẢI ĐẶC BIỆT", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = if (tokens.isDark) Color(0xFFFF858C) else Color(0xFFE11D48))
                    }
                    Text(
                        text = region.special,
                        style = MaterialTheme.typography.displaySmall.withTabularFigures().copy(
                            fontSize = 38.sp,
                            fontWeight = FontWeight.ExtraBold,
                            letterSpacing = 6.sp,
                        ),
                        color = if (tokens.isDark) Color(0xFFFF6B73) else Color(0xFFDC2626),
                    )
                    Text("Trị giá giải thưởng: 2.000.000.000 đ", fontSize = 12.sp, color = tokens.textSecondary)
                }
            }

            // Quick Ticket Checker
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
                    Text("Dò vé số thần tốc", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    OutlinedTextField(
                        value = ticketInput,
                        onValueChange = { ticketInput = it.filter { c -> c.isDigit() }.take(6) },
                        placeholder = { Text("Nhập 5 hoặc 6 chữ số vé") },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    SenActionButton(
                        text = "Dò kết quả",
                        onClick = {
                            if (ticketInput.length < 5) {
                                Toast.makeText(context, "Vui lòng nhập ít nhất 5 chữ số vé", Toast.LENGTH_SHORT).show()
                            } else {
                                val won = region.special.endsWith(ticketInput.takeLast(5))
                                checkSheetResult = won to ticketInput
                            }
                        },
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
            }

            // Lucky Draw Simulator (26 ticks × 70ms)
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
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text("Quay thử lồng cầu may mắn", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(12.dp))
                                .background(tokens.buttonSecondaryBg)
                                .clickable(enabled = !isSpinning) {
                                    scope.launch {
                                        isSpinning = true
                                        repeat(26) {
                                            simulatedNumber = (0..5).joinToString("") { Random.nextInt(0, 10).toString() }
                                            delay(70L)
                                        }
                                        isSpinning = false
                                    }
                                }
                                .padding(horizontal = 12.dp, vertical = 6.dp),
                        ) {
                            Text(if (isSpinning) "Đang quay..." else "Quay thử", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.buttonSecondaryFg)
                        }
                    }
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (tokens.isDark) Color(0xFF1F1114) else Color(0xFFF8FAFC))
                            .padding(vertical = 14.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = simulatedNumber,
                            style = MaterialTheme.typography.headlineSmall.withTabularFigures().copy(
                                fontSize = 32.sp,
                                fontWeight = FontWeight.ExtraBold,
                                letterSpacing = 8.sp,
                            ),
                            color = tokens.brandPrimary,
                        )
                    }
                }
            }

            // Prize Table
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
                    Text("Bảng chi tiết các giải thưởng", fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    listOf(
                        Triple("Giải Nhất", "30 Triệu", region.first),
                        Triple("Giải Nhì", "15 Triệu", region.second),
                        Triple("Giải Ba", "10 Triệu", region.third),
                        Triple("Giải Tư", "3 Triệu", region.fourth),
                        Triple("Giải Năm", "1 Triệu", region.fifth),
                    ).forEachIndexed { idx, (name, prize, nums) ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(10.dp))
                                .background(if (idx % 2 == 1 && !tokens.isDark) Color(0xFFF8FAFC) else Color.Transparent)
                                .padding(horizontal = 10.dp, vertical = 8.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column {
                                Text(name, fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                Text(prize, fontSize = 11.sp, color = tokens.textSecondary)
                            }
                            Text(
                                text = nums,
                                style = MaterialTheme.typography.bodyMedium.withTabularFigures().copy(fontWeight = FontWeight.SemiBold),
                                color = tokens.textPrimary,
                                textAlign = TextAlign.End,
                            )
                        }
                    }
                }
            }
        }
    }

    checkSheetResult?.let { (won, num) ->
        ModalBottomSheet(onDismissRequest = { checkSheetResult = null }) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = if (won) "CHÚC MỪNG TRÚNG THƯỞNG!" else "KẾT QUẢ DÒ VÉ",
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (won) Color(0xFFD97706) else tokens.textPrimary,
                )
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(if (won) Color(0xFFFEF3C7) else Color(0xFFF1F5F9))
                        .padding(16.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    Text(
                        text = if (won) "🎉 Vé $num trúng giải Đặc biệt: 2.000.000.000 đ" else "Vé $num chưa trùng giải Đặc biệt (${region.special}). Chúc bạn may mắn lần sau!",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = Color(0xFF1E293B),
                        textAlign = TextAlign.Center,
                    )
                }
                SenActionButton(text = "Đóng", onClick = { checkSheetResult = null }, modifier = Modifier.fillMaxWidth())
            }
        }
    }
}

// ============================================================================
// 2. VÉ SỐ VIETLOTT (khớp 1-1 vietlott_screen.dart)
// ============================================================================
private data class VietlottGame(
    val name: String,
    val maxBall: Int,
    val pickCount: Int,
    val accent: Color,
    val jackpot1: String,
    val jackpot2: String?,
    val drawTime: String,
)

private val VIETLOTT_GAMES = listOf(
    VietlottGame("Power 6/55", 55, 6, Color(0xFFDC2626), "168.200.000.000 đ", "4.850.000.000 đ", "18:00 Thứ 3, 5, 7"),
    VietlottGame("Mega 6/45", 45, 6, Color(0xFFEA580C), "19.450.000.000 đ", null, "18:00 Thứ 4, 6, CN"),
    VietlottGame("Keno", 80, 10, Color(0xFF0284C7), "Trúng tới 10 Tỷ", null, "10 phút / kỳ quay"),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun VietlottScreen(
    onBack: () -> Unit,
    lifestyleRepository: LifestyleRepository? = null,
    transferRepository: TransferRepository? = null,
    onForgotPin: (() -> Unit)? = null,
    onBalanceChanged: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var activeTab by rememberSaveable { mutableIntStateOf(0) }
    var gameIdx by rememberSaveable { mutableIntStateOf(0) }
    var selectedBalls by remember { mutableStateOf(listOf(8, 15, 24, 32, 45, 52)) }
    var drawCount by rememberSaveable { mutableIntStateOf(1) }
    var showConfirm by remember { mutableStateOf(false) }

    var lotteryResults by remember { mutableStateOf<List<LotteryResultDto>>(emptyList()) }
    var myTickets by remember { mutableStateOf<List<LotteryTicketDto>>(emptyList()) }
    var isLoadingData by remember { mutableStateOf(false) }

    var showPinSheet by remember { mutableStateOf(false) }
    var pinValue by remember { mutableStateOf("") }
    var pinError by remember { mutableStateOf<String?>(null) }
    var isSubmitting by remember { mutableStateOf(false) }

    val game = VIETLOTT_GAMES[gameIdx]
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.94f)
    val liveResult = remember(lotteryResults, game.name) {
        val prefix = game.name.substringBefore(" ")
        lotteryResults.firstOrNull { it.resolvedGameName.contains(prefix, ignoreCase = true) }
    }

    fun quickPick(target: VietlottGame) {
        selectedBalls = (1..target.maxBall).shuffled().take(target.pickCount).sorted()
    }

    fun reloadLotteryData() {
        val repo = lifestyleRepository ?: return
        scope.launch {
            isLoadingData = true
            val resDeferred = async { repo.getLotteryResults() }
            val ticketsDeferred = async { repo.getMyLotteryTickets() }
            val rRes = resDeferred.await()
            val tRes = ticketsDeferred.await()
            if (rRes is AppResult.Success) lotteryResults = rRes.data
            if (tRes is AppResult.Success) myTickets = tRes.data
            isLoadingData = false
        }
    }

    LaunchedEffect(lifestyleRepository) { reloadLotteryData() }

    fun submitTicketWithPin(pin: String) {
        val lifeRepo = lifestyleRepository ?: return
        val xferRepo = transferRepository ?: return
        scope.launch {
            isSubmitting = true
            pinError = null
            when (val verifyRes = xferRepo.verifyPin(pin)) {
                is AppResult.Failure -> {
                    isSubmitting = false
                    pinValue = ""
                    pinError = verifyRes.error.message
                }
                is AppResult.Success -> {
                    val buyRes = lifeRepo.buyLotteryTicket(
                        gameName = game.name,
                        numbers = selectedBalls,
                        quantity = drawCount,
                        drawPeriod = liveResult?.resolvedDrawPeriod
                            ?.substringBefore(" •")
                            ?.trim()
                            ?.takeIf { it.isNotBlank() },
                        pinToken = verifyRes.data,
                    )
                    isSubmitting = false
                    when (buyRes) {
                        is AppResult.Success -> {
                            showPinSheet = false
                            pinValue = ""
                            onBalanceChanged()
                            reloadLotteryData()
                            activeTab = 1
                            Toast.makeText(context, "Đặt mua vé ${game.name} thành công!", Toast.LENGTH_LONG).show()
                        }
                        is AppResult.Failure -> {
                            pinValue = ""
                            pinError = buyRes.error.message
                        }
                    }
                }
            }
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        LifestyleTopBar(
            title = "Vé Số Vietlott",
            onBack = onBack,
            badge = {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFFF1F5F9))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Icon(Icons.Rounded.Verified, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(14.dp))
                    Text("Vietlott SMS", fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF334155))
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
                    tabs = listOf("Mua vé", "Vé của tôi (${myTickets.size})", "Kết quả"),
                    selectedIndex = activeTab,
                    onSelect = { activeTab = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            if (activeTab == 0) {
                // Game Selector Chips
                item {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .horizontalScroll(rememberScrollState())
                            .padding(horizontal = 16.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        VIETLOTT_GAMES.forEachIndexed { idx, g ->
                            val active = idx == gameIdx
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (active) tokens.chipSelectedBg else cardBg)
                                    .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(14.dp))
                                    .clickable {
                                        gameIdx = idx
                                        quickPick(g)
                                    }
                                    .padding(horizontal = 16.dp, vertical = 9.dp),
                            ) {
                                Text(
                                    text = g.name,
                                    fontSize = 13.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = if (active) tokens.chipSelectedFg else tokens.textPrimary,
                                )
                            }
                        }
                    }
                }

                // Jackpot Card
                item {
                    val jackpotDisplay = liveResult?.jackpot1?.takeIf { it.isNotBlank() }
                        ?: liveResult?.jackpotAmount?.takeIf { it > 0L }?.let {
                            MoneyFormatter.formatVnd(BigDecimal.valueOf(it))
                        }
                        ?: game.jackpot1
                    val drawInfo = liveResult?.resolvedDrawPeriod?.takeIf { it.isNotBlank() }?.let { periodLabel ->
                        if (liveResult.drawDate.isNotBlank() && !periodLabel.contains(liveResult.drawDate.take(10))) {
                            "$periodLabel • ${liveResult.drawDate.take(10)}"
                        } else {
                            periodLabel
                        }
                    } ?: game.drawTime
                    val jackpot2Display = liveResult?.jackpot2?.takeIf { it.isNotBlank() } ?: game.jackpot2
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(20.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(20.dp))
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("JACKPOT TÍCH LŨY", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.textSecondary)
                            Text(drawInfo, fontSize = 11.sp, color = tokens.textSecondary)
                        }
                        Text(
                            text = jackpotDisplay,
                            style = MaterialTheme.typography.headlineSmall.withTabularFigures().copy(fontSize = 26.sp, fontWeight = FontWeight.ExtraBold),
                            color = Color(0xFFDC2626),
                        )
                        jackpot2Display?.let {
                            Text("Jackpot 2: $it", style = MaterialTheme.typography.bodyMedium.withTabularFigures(), color = Color(0xFFEA580C))
                        }
                    }
                }

                // Selected Balls Strip
                item {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Row(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text("Bộ số của bạn (${selectedBalls.size}/${game.pickCount})", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                            Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                                Text("Tự chọn", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary, modifier = Modifier.clickable { quickPick(game) })
                                Text("Xóa", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = Color(0xFFDC2626), modifier = Modifier.clickable { selectedBalls = emptyList() })
                            }
                        }
                        Row(
                            modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                            horizontalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            repeat(game.pickCount) { slot ->
                                val value = selectedBalls.getOrNull(slot)
                                Box(
                                    modifier = Modifier
                                        .size(42.dp)
                                        .clip(CircleShape)
                                        .background(if (value != null) Color(0xFFDC2626) else Color(0xFFF1F5F9)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text(
                                        text = value?.toString()?.padStart(2, '0') ?: "?",
                                        style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                                        color = if (value != null) Color.White else Color(0xFF94A3B8),
                                    )
                                }
                            }
                        }
                    }
                }

                // 7-Column Number Matrix (01..maxBall)
                item {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                            .padding(14.dp),
                        verticalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        Text("Chạm để chọn các số từ 01 đến ${game.maxBall}", fontSize = 12.sp, color = tokens.textSecondary)
                        (1..game.maxBall).chunked(7).forEach { rowNums ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                rowNums.forEach { num ->
                                    val picked = num in selectedBalls
                                    Box(
                                        modifier = Modifier
                                            .weight(1f)
                                            .height(38.dp)
                                            .clip(CircleShape)
                                            .background(if (picked) Color(0xFFDC2626) else Color(0xFFF1F5F9))
                                            .clickable {
                                                selectedBalls = if (picked) {
                                                    selectedBalls - num
                                                } else if (selectedBalls.size < game.pickCount) {
                                                    (selectedBalls + num).sorted()
                                                } else {
                                                    Toast.makeText(context, "Đã chọn đủ ${game.pickCount} số!", Toast.LENGTH_SHORT).show()
                                                    selectedBalls
                                                }
                                            },
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(
                                            text = num.toString().padStart(2, '0'),
                                            style = MaterialTheme.typography.labelSmall.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                                            color = if (picked) Color.White else Color(0xFF1E293B),
                                        )
                                    }
                                }
                                repeat(7 - rowNums.size) { Spacer(modifier = Modifier.weight(1f)) }
                            }
                        }
                    }
                }

                // Draws Selector & Checkout CTA
                item {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Text("Số kỳ mua", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                            listOf(1, 2, 3, 5).forEach { d ->
                                val active = drawCount == d
                                Box(
                                    modifier = Modifier
                                        .weight(1f)
                                        .clip(RoundedCornerShape(12.dp))
                                        .background(if (active) tokens.chipSelectedBg else cardBg)
                                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(12.dp))
                                        .clickable { drawCount = d }
                                        .padding(vertical = 10.dp),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Text("$d kỳ", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else tokens.textPrimary)
                                }
                            }
                        }
                        val total = BigDecimal.valueOf(10_000L * drawCount)
                        SenActionButton(
                            text = "Đặt mua vé — ${MoneyFormatter.formatVnd(total)}",
                            enabled = selectedBalls.size == game.pickCount,
                            onClick = { showConfirm = true },
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            } else if (activeTab == 1) {
                if (myTickets.isEmpty()) {
                    item {
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(cardBg)
                                .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                                .padding(20.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Text(
                                if (isLoadingData) "Đang tải vé của bạn..." else "Bạn chưa có vé Vietlott nào.",
                                fontSize = 14.sp,
                                fontWeight = FontWeight.SemiBold,
                                color = tokens.textSecondary,
                            )
                            TextButton(onClick = ::reloadLotteryData) {
                                Text("Làm mới", color = tokens.brandPrimary, fontWeight = FontWeight.Bold)
                            }
                        }
                    }
                } else {
                    itemsIndexed(
                        items = myTickets,
                        key = { idx, t -> "${t.resolvedCode}_${t.id}_$idx" },
                        contentType = { _, _ -> "vietlott_ticket" },
                    ) { _, ticket ->
                        val amt = ticket.totalAmount.takeIf { it > 0.0 } ?: ticket.amount
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(cardBg)
                                .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                                .padding(14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text("${ticket.resolvedGameName} • ${ticket.resolvedCode}", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                Text(ticket.status, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                ticket.numbers.forEach { n ->
                                    Box(
                                        modifier = Modifier.size(32.dp).clip(CircleShape).background(Color(0xFFDC2626)),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(n.toString().padStart(2, '0'), color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelSmall.withTabularFigures())
                                    }
                                }
                                ticket.specialNum?.let { sp ->
                                    Box(
                                        modifier = Modifier.size(32.dp).clip(CircleShape).background(Color(0xFFD97706)),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(sp.toString().padStart(2, '0'), color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelSmall.withTabularFigures())
                                    }
                                }
                            }
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                val metaTime = ticket.drawPeriod.ifBlank { ticket.drawDate ?: ticket.createdAt.take(10) }
                                Text("${ticket.quantity} kỳ • $metaTime", fontSize = 11.5.sp, color = tokens.textSecondary)
                                Text(MoneyFormatter.formatVnd(BigDecimal.valueOf(amt)), style = MaterialTheme.typography.labelLarge.withTabularFigures(), color = tokens.brandPrimary)
                            }
                        }
                    }
                }
            } else {
                if (lotteryResults.isEmpty()) {
                    item {
                        Box(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(cardBg)
                                .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                                .padding(20.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            Text(if (isLoadingData) "Đang tải kết quả mở thưởng..." else "Chưa có dữ liệu kỳ quay.", color = tokens.textSecondary, fontSize = 13.5.sp)
                        }
                    }
                } else {
                    itemsIndexed(
                        items = lotteryResults,
                        key = { idx, r -> "${r.id ?: r.resolvedDrawPeriod}_$idx" },
                        contentType = { _, _ -> "vietlott_result" },
                    ) { _, res ->
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(horizontal = 16.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(cardBg)
                                .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                                .padding(14.dp),
                            verticalArrangement = Arrangement.spacedBy(8.dp),
                        ) {
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                                Text(res.resolvedGameName, fontSize = 14.5.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                val periodInfo = res.resolvedDrawPeriod.let { p ->
                                    if (res.drawDate.isNotBlank() && !p.contains(res.drawDate.take(10))) {
                                        "$p • ${res.drawDate.take(10)}"
                                    } else {
                                        p
                                    }
                                }
                                Text(periodInfo, fontSize = 11.5.sp, color = tokens.textSecondary)
                            }
                            Row(
                                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                                horizontalArrangement = Arrangement.spacedBy(6.dp),
                            ) {
                                res.resolvedNumbers.forEach { n ->
                                    Box(
                                        modifier = Modifier.size(34.dp).clip(CircleShape).background(tokens.brandPrimary),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(n.toString().padStart(2, '0'), color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelSmall.withTabularFigures())
                                    }
                                }
                                res.special?.let { sp ->
                                    Box(
                                        modifier = Modifier.size(34.dp).clip(CircleShape).background(Color(0xFFD97706)),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        Text(sp.toString().padStart(2, '0'), color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold, style = MaterialTheme.typography.labelSmall.withTabularFigures())
                                    }
                                }
                            }
                            val jackpotText = res.jackpot1?.takeIf { it.isNotBlank() }
                                ?: res.jackpotAmount.takeIf { it > 0L }?.let { MoneyFormatter.formatVnd(BigDecimal.valueOf(it)) }
                            if (!jackpotText.isNullOrBlank()) {
                                Text(
                                    "Jackpot 1: $jackpotText",
                                    style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                                    color = Color(0xFFDC2626),
                                )
                            }
                            res.jackpot2?.takeIf { it.isNotBlank() }?.let { j2 ->
                                Text(
                                    "Jackpot 2: $j2",
                                    style = MaterialTheme.typography.bodySmall.withTabularFigures(),
                                    color = Color(0xFFEA580C),
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    if (showConfirm) {
        val total = BigDecimal.valueOf(10_000L * drawCount)
        ModalBottomSheet(onDismissRequest = { showConfirm = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("XÁC NHẬN MUA VÉ VIETLOTT", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                SettingsKeyValueRow("Sản phẩm", game.name)
                SettingsKeyValueRow("Bộ số đã chọn", selectedBalls.joinToString(" - ") { it.toString().padStart(2, '0') })
                SettingsKeyValueRow("Số kỳ mở thưởng", "$drawCount kỳ")
                SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(total), showDivider = false)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    SenActionButton("Hủy", secondary = true, onClick = { showConfirm = false }, modifier = Modifier.weight(1f))
                    SenActionButton("Thanh toán ngay", onClick = {
                        showConfirm = false
                        if (lifestyleRepository == null || transferRepository == null) {
                            Toast.makeText(context, "Chức năng cần kết nối ví để thanh toán.", Toast.LENGTH_SHORT).show()
                        } else {
                            pinValue = ""
                            pinError = null
                            showPinSheet = true
                        }
                    }, modifier = Modifier.weight(1f))
                }
            }
        }
    }

    if (showPinSheet) {
        val total = BigDecimal.valueOf(10_000L * drawCount)
        PinAuthBottomSheet(
            pin = pinValue,
            isSubmitting = isSubmitting,
            errorMessage = pinError,
            summaryText = "${MoneyFormatter.formatVnd(total)} → ${game.name}",
            onPinDigit = { digit ->
                if (pinValue.length < 6 && !isSubmitting) {
                    val next = pinValue + digit
                    pinValue = next
                    if (next.length == 6) {
                        submitTicketWithPin(next)
                    }
                }
            },
            onPinBackspace = {
                if (pinValue.isNotEmpty() && !isSubmitting) {
                    pinValue = pinValue.dropLast(1)
                    pinError = null
                }
            },
            onBiometricPressed = {
                Toast.makeText(context, "Vui lòng nhập mã PIN 6 số để xác thực mua vé", Toast.LENGTH_SHORT).show()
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
}

// ============================================================================
// 3. DATA 4G NẠP TIỀN (khớp 1-1 data_topup_screen.dart)
// ============================================================================
private data class DataPackItem(
    val code: String,
    val dataVolume: String,
    val subtitle: String,
    val duration: String,
    val priceVnd: Long,
    val isHot: Boolean = false,
    val providerCode: String? = null,
)

private val DATA_PACKAGES = listOf(
    DataPackItem("ST70K", "15 GB", "500 MB/ngày", "30 Ngày", 70_000L),
    DataPackItem("ST90N", "120 GB", "4 GB/ngày tốc độ cao", "30 Ngày", 90_000L, isHot = true),
    DataPackItem("MXH100", "30 GB", "Free data Youtube/TikTok/FB", "30 Ngày", 100_000L, isHot = true),
    DataPackItem("ST15K", "3 GB", "Tốc độ cao 5G", "3 Ngày", 15_000L),
    DataPackItem("12HD70", "60 GB", "5GB/tháng x 12 tháng", "12 Tháng", 500_000L),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DataTopupScreen(
    walletId: String,
    defaultPhone: String,
    lifestyleRepository: LifestyleRepository,
    onBack: () -> Unit,
    onBalanceChanged: () -> Unit,
    transferRepository: TransferRepository? = null,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var modeTab by rememberSaveable { mutableIntStateOf(0) }
    var phone by rememberSaveable { mutableStateOf(defaultPhone.ifBlank { "0912345678" }) }
    var carrier by rememberSaveable { mutableStateOf("Viettel") }
    var selectedPackIdx by rememberSaveable { mutableIntStateOf(1) }
    var selectedTopup by rememberSaveable { mutableIntStateOf(100_000) }
    var packages by remember { mutableStateOf(DATA_PACKAGES) }
    var beneficiaries by remember { mutableStateOf<List<BeneficiaryItem>>(emptyList()) }
    var showBeneficiarySheet by remember { mutableStateOf(false) }
    var showConfirm by remember { mutableStateOf(false) }
    var isSubmitting by remember { mutableStateOf(false) }
    var confirmError by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(Unit) {
        val pkgDeferred = async { lifestyleRepository.getTelcoPackages() }
        val beneDeferred = transferRepository?.let { repo -> async { repo.getBeneficiaries() } }
        val pkgRes = pkgDeferred.await()
        if (pkgRes is AppResult.Success && pkgRes.data.isNotEmpty()) {
            packages = pkgRes.data.map { dto ->
                DataPackItem(
                    code = dto.sku,
                    dataVolume = dto.metadata.strOrNull("dataVolume")
                        ?: dto.metadata.strOrNull("quota")
                        ?: dto.sku,
                    subtitle = dto.name.ifBlank { "Gói Data 4G/5G" },
                    duration = dto.metadata.strOrNull("duration")
                        ?: dto.metadata.strOrNull("validity")
                        ?: "30 Ngày",
                    priceVnd = dto.priceVnd,
                    isHot = dto.sku.contains("ST90", true) || dto.sku.contains("MXH", true),
                    providerCode = dto.providerCode,
                )
            }
            if (selectedPackIdx >= packages.size) selectedPackIdx = 0
        }
        val bRes = beneDeferred?.await()
        if (bRes is AppResult.Success) {
            beneficiaries = bRes.data
        }
    }

    val visiblePackages = remember(packages, carrier) {
        val filtered = packages.filter {
            it.providerCode.isNullOrBlank() ||
                it.providerCode.equals(carrier, ignoreCase = true) ||
                it.providerCode.equals("ALL", ignoreCase = true)
        }
        filtered.ifEmpty { packages }
    }
    val safePackIdx = selectedPackIdx.coerceIn(0, (visiblePackages.size - 1).coerceAtLeast(0))

    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White
    val chosenPack = visiblePackages.getOrElse(safePackIdx) { DATA_PACKAGES.first() }
    val payAmount = if (modeTab == 0) chosenPack.priceVnd else selectedTopup.toLong()

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG)
            .imePadding(),
    ) {
        LifestyleTopBar(
            title = "Data 4G / Nạp tiền",
            onBack = onBack,
            badge = {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(Color(0xFFECFDF5))
                        .border(0.5.dp, Color(0xFF10B981), RoundedCornerShape(12.dp))
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                ) {
                    Text("Hoàn tiền 3.5%", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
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
                    tabs = listOf("Gói cước Data 4G/5G", "Nạp tiền điện thoại"),
                    selectedIndex = modeTab,
                    onSelect = { modeTab = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            // Phone & Carrier Card
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(18.dp))
                        .background(cardBg)
                        .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                        .padding(16.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text("Số điện thoại nhận", fontSize = 13.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                    OutlinedTextField(
                        value = phone,
                        onValueChange = { phone = it.filter { c -> c.isDigit() }.take(11) },
                        leadingIcon = { Icon(Icons.Rounded.Phone, contentDescription = null) },
                        trailingIcon = {
                            IconButton(onClick = { showBeneficiarySheet = true }) {
                                Icon(Icons.Rounded.ContactPhone, contentDescription = "Danh bạ")
                            }
                        },
                        singleLine = true,
                        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
                        shape = RoundedCornerShape(14.dp),
                        modifier = Modifier.fillMaxWidth(),
                    )
                    Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                        listOf("Viettel", "Vinaphone", "Mobifone", "Wintel").forEach { c ->
                            val active = carrier == c
                            Box(
                                modifier = Modifier
                                    .weight(1f)
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(if (active) tokens.chipSelectedBg else Color(0xFFF1F5F9))
                                    .clickable { carrier = c }
                                    .padding(vertical = 8.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(c, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = if (active) tokens.chipSelectedFg else Color(0xFF334155), maxLines = 1)
                            }
                        }
                    }
                }
            }

            if (modeTab == 0) {
                item {
                    Text(
                        text = "Chọn gói cước Data 4G tốc độ cao",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                }
                itemsIndexed(
                    items = visiblePackages,
                    key = { idx, p -> "data_pkg_${p.code}_$idx" },
                    contentType = { _, _ -> "data_pkg" },
                ) { idx, p ->
                    val active = idx == safePackIdx
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(cardBg)
                            .border(
                                width = if (active) 1.5.dp else 0.5.dp,
                                color = if (active) tokens.brandPrimary else LIFESTYLE_CARD_BORDER,
                                shape = RoundedCornerShape(18.dp),
                            )
                            .clickable { selectedPackIdx = idx }
                            .padding(14.dp),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Box(
                            modifier = Modifier
                                .size(42.dp)
                                .clip(RoundedCornerShape(12.dp))
                                .background(tokens.buttonSecondaryBg),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.Wifi, contentDescription = null, tint = tokens.brandPrimary)
                        }
                        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text(p.code, fontSize = 15.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                Box(
                                    modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(Color(0xFFE0F2FE)).padding(horizontal = 6.dp, vertical = 2.dp),
                                ) {
                                    Text(p.dataVolume, fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFF0369A1))
                                }
                                if (p.isHot) {
                                    Box(
                                        modifier = Modifier.clip(RoundedCornerShape(6.dp)).background(Color(0xFFFEE2E2)).padding(horizontal = 6.dp, vertical = 2.dp),
                                    ) {
                                        Text("HOT", fontSize = 9.sp, fontWeight = FontWeight.Bold, color = Color(0xFFDC2626))
                                    }
                                }
                            }
                            Text("${p.subtitle} • Chu kỳ ${p.duration}", fontSize = 12.sp, color = tokens.textSecondary)
                        }
                        Text(
                            text = MoneyFormatter.formatVnd(BigDecimal.valueOf(p.priceVnd)),
                            style = MaterialTheme.typography.titleMedium.withTabularFigures(),
                            color = tokens.brandPrimary,
                        )
                    }
                }
            } else {
                item {
                    Column(
                        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Text("Chọn mệnh giá nạp", fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                        listOf(20_000, 50_000, 100_000, 200_000, 500_000).chunked(3).forEach { rowAmounts ->
                            Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                rowAmounts.forEach { amt ->
                                    val active = selectedTopup == amt
                                    Column(
                                        modifier = Modifier
                                            .weight(1f)
                                            .clip(RoundedCornerShape(14.dp))
                                            .background(cardBg)
                                            .border(
                                                width = if (active) 1.5.dp else 0.5.dp,
                                                color = if (active) tokens.brandPrimary else LIFESTYLE_CARD_BORDER,
                                                shape = RoundedCornerShape(14.dp),
                                            )
                                            .clickable { selectedTopup = amt }
                                            .padding(vertical = 12.dp, horizontal = 6.dp),
                                        horizontalAlignment = Alignment.CenterHorizontally,
                                        verticalArrangement = Arrangement.spacedBy(3.dp),
                                    ) {
                                        Text(
                                            text = MoneyFormatter.formatVnd(BigDecimal.valueOf(amt.toLong())),
                                            style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                                            color = tokens.textPrimary,
                                        )
                                        Text("Chiết khấu 3.5%", fontSize = 10.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF10B981))
                                    }
                                }
                                repeat(3 - rowAmounts.size) { Spacer(modifier = Modifier.weight(1f)) }
                            }
                        }
                    }
                }
            }

            item {
                SenActionButton(
                    text = if (modeTab == 0) {
                        "Đăng ký ngay — ${MoneyFormatter.formatVnd(BigDecimal.valueOf(payAmount))}"
                    } else {
                        "Nạp ngay — ${MoneyFormatter.formatVnd(BigDecimal.valueOf(payAmount))}"
                    },
                    onClick = {
                        if (phone.length < 10) {
                            Toast.makeText(context, "Số điện thoại phải đủ 10 chữ số", Toast.LENGTH_SHORT).show()
                        } else {
                            confirmError = null
                            showConfirm = true
                        }
                    },
                    modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp),
                )
            }
        }
    }

    if (showConfirm) {
        ModalBottomSheet(onDismissRequest = { if (!isSubmitting) showConfirm = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("XÁC NHẬN GIAO DỊCH", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                SettingsKeyValueRow("Dịch vụ", if (modeTab == 0) "Data 4G ${chosenPack.code}" else "Nạp tiền điện thoại")
                SettingsKeyValueRow("Số thuê bao", phone)
                SettingsKeyValueRow("Nhà mạng", carrier)
                SettingsKeyValueRow("Số tiền thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(payAmount)), showDivider = false)
                confirmError?.let { Text(it, fontSize = 13.sp, color = Color(0xFFDC2626)) }
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    SenActionButton("Hủy", secondary = true, enabled = !isSubmitting, onClick = { showConfirm = false }, modifier = Modifier.weight(1f))
                    SenActionButton(
                        text = if (isSubmitting) "Đang xử lý..." else "Thanh toán ngay",
                        loading = isSubmitting,
                        onClick = {
                            scope.launch {
                                isSubmitting = true
                                confirmError = null
                                val res = lifestyleRepository.orderTelcoVas(
                                    orderType = if (modeTab == 0) "DATA" else "TOPUP",
                                    telco = carrier.uppercase(),
                                    phoneNumber = phone,
                                    sku = if (modeTab == 0) chosenPack.code else "",
                                    amountVnd = payAmount,
                                )
                                isSubmitting = false
                                when (res) {
                                    is AppResult.Success -> {
                                        showConfirm = false
                                        onBalanceChanged()
                                        Toast.makeText(context, "Giao dịch thành công cho $phone!", Toast.LENGTH_LONG).show()
                                    }
                                    is AppResult.Failure -> confirmError = res.error.message
                                }
                            }
                        },
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }
    }

    if (showBeneficiarySheet) {
        ModalBottomSheet(onDismissRequest = { showBeneficiarySheet = false }) {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("Chọn từ danh bạ thụ hưởng", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                if (beneficiaries.isEmpty()) {
                    Text(
                        "Chưa có số điện thoại trong danh bạ thụ hưởng.",
                        fontSize = 13.sp,
                        color = tokens.textSecondary,
                    )
                } else {
                    beneficiaries.take(8).forEach { item ->
                        Row(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(12.dp))
                                .clickable {
                                    phone = item.accountNumber.filter { it.isDigit() }.take(11)
                                    showBeneficiarySheet = false
                                }
                                .padding(horizontal = 12.dp, vertical = 10.dp),
                            horizontalArrangement = Arrangement.SpaceBetween,
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Column {
                                Text(item.name, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                                Text(item.accountNumber, fontSize = 12.sp, color = tokens.textSecondary)
                            }
                            Text(item.bankCode, fontSize = 11.5.sp, fontWeight = FontWeight.SemiBold, color = tokens.brandPrimary)
                        }
                    }
                }
            }
        }
    }
}

// ============================================================================
// 4. VÉ MÁY BAY SỐ (khớp 1-1 digital_flight_ticket_screen.dart)
// ============================================================================
private data class DigitalFlightItem(
    val airline: String,
    val flightNo: String,
    val depart: String,
    val arrive: String,
    val duration: String,
    val priceVnd: Long,
    val milesText: String,
)

private val DIGITAL_FLIGHTS = listOf(
    DigitalFlightItem("Vietnam Airlines", "VN-242", "06:30", "08:45", "2h 15m", 1_450_000L, "+1.450 dặm Lotusmiles"),
    DigitalFlightItem("Bamboo Airways", "QH-204", "09:15", "11:25", "2h 10m", 1_320_000L, "+1.320 dặm Club"),
    DigitalFlightItem("Vietjet Air", "VJ-182", "13:00", "15:10", "2h 10m", 980_000L, "+980 dặm SkyJoy"),
)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun DigitalFlightTicketScreen(
    passengerName: String,
    onBack: () -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    var modeTab by rememberSaveable { mutableIntStateOf(0) }
    var swapped by rememberSaveable { mutableStateOf(false) }
    var bookingFlight by remember { mutableStateOf<DigitalFlightItem?>(null) }
    var bookedFlight by remember { mutableStateOf(DIGITAL_FLIGHTS.first()) }

    val fromCode = if (swapped) "HAN" else "SGN"
    val fromCity = if (swapped) "Hà Nội" else "TP. Hồ Chí Minh"
    val toCode = if (swapped) "SGN" else "HAN"
    val toCity = if (swapped) "TP. Hồ Chí Minh" else "Hà Nội"
    val cardBg = if (tokens.isDark) tokens.surfaceGlass else Color.White

    Column(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color.Transparent else LIFESTYLE_LIGHT_BG),
    ) {
        LifestyleTopBar(
            title = "Vé Máy Bay Số",
            onBack = onBack,
            badge = {
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(tokens.buttonSecondaryBg)
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(4.dp),
                ) {
                    Icon(Icons.Rounded.QrCode2, contentDescription = null, tint = tokens.brandPrimary, modifier = Modifier.size(14.dp))
                    Text("E-Ticket IATA", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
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
                    tabs = listOf("Săn vé số điện tử", "Vé của tôi (E-Ticket)"),
                    selectedIndex = modeTab,
                    onSelect = { modeTab = it },
                    modifier = Modifier.padding(horizontal = 16.dp),
                )
            }

            if (modeTab == 0) {
                // Route Swap Card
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
                            verticalAlignment = Alignment.CenterVertically,
                            horizontalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Column {
                                Text("Nơi đi", fontSize = 11.sp, color = tokens.textSecondary)
                                Text(fromCode, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                                Text(fromCity, fontSize = 12.sp, color = tokens.textSecondary)
                            }
                            Box(
                                modifier = Modifier
                                    .size(40.dp)
                                    .clip(CircleShape)
                                    .background(tokens.buttonSecondaryBg)
                                    .clickable { swapped = !swapped },
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.SwapHoriz, contentDescription = "Đổi chiều", tint = tokens.brandPrimary)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text("Nơi đến", fontSize = 11.sp, color = tokens.textSecondary)
                                Text(toCode, fontSize = 24.sp, fontWeight = FontWeight.ExtraBold, color = tokens.textPrimary)
                                Text(toCity, fontSize = 12.sp, color = tokens.textSecondary)
                            }
                        }
                        HorizontalDivider(thickness = 0.5.dp, color = LIFESTYLE_CARD_BORDER)
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("Khởi hành: Hôm nay", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = tokens.textSecondary)
                            Text("1 Hành khách", fontSize = 12.sp, fontWeight = FontWeight.Medium, color = tokens.textSecondary)
                        }
                    }
                }

                item {
                    Text(
                        text = "Các chuyến bay số trực tuyến trong ngày",
                        fontSize = 14.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                        modifier = Modifier.padding(horizontal = 16.dp),
                    )
                }

                items(
                    items = DIGITAL_FLIGHTS,
                    key = { it.flightNo },
                    contentType = { "digital_flight" },
                ) { f ->
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(18.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(18.dp))
                            .padding(16.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
                                Box(modifier = Modifier.clip(RoundedCornerShape(8.dp)).background(tokens.buttonSecondaryBg).padding(horizontal = 8.dp, vertical = 3.dp)) {
                                    Text(f.flightNo, fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimaryText)
                                }
                                Text(f.airline, fontSize = 14.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                            }
                            Text(f.milesText, fontSize = 11.sp, fontWeight = FontWeight.SemiBold, color = Color(0xFF059669))
                        }
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Column {
                                Text(f.depart, style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(fontSize = 20.sp, fontWeight = FontWeight.ExtraBold), color = tokens.textPrimary)
                                Text(fromCode, fontSize = 11.sp, color = tokens.textSecondary)
                            }
                            Column(horizontalAlignment = Alignment.CenterHorizontally) {
                                Text(f.duration, fontSize = 11.sp, color = tokens.textSecondary)
                                Text("──── Bay thẳng ────", fontSize = 10.sp, color = tokens.brandPrimary)
                            }
                            Column(horizontalAlignment = Alignment.End) {
                                Text(f.arrive, style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(fontSize = 20.sp, fontWeight = FontWeight.ExtraBold), color = tokens.textPrimary)
                                Text(toCode, fontSize = 11.sp, color = tokens.textSecondary)
                            }
                        }
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = MoneyFormatter.formatVnd(BigDecimal.valueOf(f.priceVnd)),
                                style = MaterialTheme.typography.titleMedium.withTabularFigures().copy(fontSize = 17.sp, fontWeight = FontWeight.ExtraBold),
                                color = Color(0xFFDC2626),
                            )
                            SenActionButton(text = "Chọn vé", onClick = { bookingFlight = f })
                        }
                    }
                }
            } else {
                // Tab 1: Boarding Pass E-Ticket
                item {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(22.dp))
                            .background(cardBg)
                            .border(0.5.dp, LIFESTYLE_CARD_BORDER, RoundedCornerShape(22.dp))
                            .padding(20.dp),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween, verticalAlignment = Alignment.CenterVertically) {
                            Text("BOARDING PASS", fontSize = 14.sp, fontWeight = FontWeight.ExtraBold, color = tokens.brandPrimary)
                            Box(modifier = Modifier.clip(RoundedCornerShape(10.dp)).background(Color(0xFFECFDF5)).padding(horizontal = 10.dp, vertical = 4.dp)) {
                                Text("ĐÃ XÁC NHẬN", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFF047857))
                            }
                        }
                        SettingsKeyValueRow("HÀNH KHÁCH", passengerName.uppercase())
                        SettingsKeyValueRow("CHẶNG BAY", "$fromCode ➔ $toCode (${bookedFlight.depart})")
                        SettingsKeyValueRow("CHUYẾN BAY / GHẾ", "${bookedFlight.flightNo} • Ghế 14A")
                        SettingsKeyValueRow("CỬA RA MÁY BAY", "Gate 12 • Ga T1", showDivider = false)
                        Box(
                            modifier = Modifier
                                .size(140.dp)
                                .clip(RoundedCornerShape(16.dp))
                                .background(Color(0xFFF8FAFC)),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.QrCode2, contentDescription = "Boarding QR", tint = Color(0xFF0F172A), modifier = Modifier.size(116.dp))
                        }
                        Text("Quét mã QR tại cửa kiểm soát an ninh sân bay", fontSize = 12.sp, color = tokens.textSecondary, textAlign = TextAlign.Center)
                    }
                }
            }
        }
    }

    bookingFlight?.let { f ->
        ModalBottomSheet(onDismissRequest = { bookingFlight = null }) {
            Column(modifier = Modifier.fillMaxWidth().padding(20.dp), verticalArrangement = Arrangement.spacedBy(10.dp)) {
                Text("XÁC NHẬN VÉ MÁY BAY SỐ", fontSize = 17.sp, fontWeight = FontWeight.Bold, color = tokens.textPrimary)
                SettingsKeyValueRow("Chặng bay", "$fromCode ➔ $toCode")
                SettingsKeyValueRow("Hãng hàng không", f.airline)
                SettingsKeyValueRow("Chuyến bay", "${f.flightNo} (${f.depart} - ${f.arrive})")
                SettingsKeyValueRow("Hành khách", passengerName.uppercase())
                SettingsKeyValueRow("Tổng thanh toán", MoneyFormatter.formatVnd(BigDecimal.valueOf(f.priceVnd)), showDivider = false)
                Row(modifier = Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    SenActionButton("Hủy", secondary = true, onClick = { bookingFlight = null }, modifier = Modifier.weight(1f))
                    SenActionButton("Xác nhận & Xuất vé", onClick = {
                        bookedFlight = f
                        bookingFlight = null
                        modeTab = 1
                        Toast.makeText(context, "Xuất vé điện tử ${f.flightNo} thành công!", Toast.LENGTH_LONG).show()
                    }, modifier = Modifier.weight(1f))
                }
            }
        }
    }
}
