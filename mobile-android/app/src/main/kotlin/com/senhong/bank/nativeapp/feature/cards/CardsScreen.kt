package com.senhong.bank.nativeapp.feature.cards

import android.widget.Toast
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.LocalAtm
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.data.api.CardDto
import com.senhong.bank.core.data.repository.CardRepository
import com.senhong.bank.core.data.repository.boolOrNull
import com.senhong.bank.core.data.repository.longOrNull
import com.senhong.bank.core.data.repository.strOrNull
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.SenActionButton
import com.senhong.bank.core.designsystem.kits.FilterChipStrip
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.kits.SettingsKeyValueRow
import com.senhong.bank.core.designsystem.kits.SettingsSectionCard
import com.senhong.bank.core.designsystem.kits.SettingsToggleRow
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import com.senhong.bank.core.model.MoneyFormatter
import kotlinx.coroutines.launch
import java.math.BigDecimal

@Composable
private fun CardsPagerDots(
    pagerState: PagerState,
    pageCount: Int,
    activeColor: Color,
) {
    val inactiveColor = remember(activeColor) { activeColor.copy(alpha = 0.22f) }
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val currentPage = pagerState.currentPage
        for (index in 0 until pageCount) {
            val active = currentPage == index
            Box(
                modifier = Modifier
                    .padding(horizontal = 3.dp)
                    .width(if (active) 18.dp else 6.dp)
                    .height(6.dp)
                    .clip(CircleShape)
                    .background(if (active) activeColor else inactiveColor),
            )
        }
    }
}

private data class ShowcaseCardModel(
    val id: String,
    val title: String,
    val subtitle: String,
    val fullNumber: String,
    val availableLimit: BigDecimal,
    val dailyLimit: BigDecimal,
    val holder: String,
    val expiry: String,
    val cvv: String,
    val status: String,
    val artworkPath: String,
    val isBackendCard: Boolean,
    val onlinePayment: Boolean = true,
    val intlPayment: Boolean = false,
    val contactless: Boolean = true,
    val atmWithdraw: Boolean = true,
)

private val CARD_ARTWORKS = listOf(
    "icons/card_master_hybrid.png",
    "icons/card_vetc_green.png",
    "icons/card_visa_signature.png",
)

/**
 * Tab Thẻ khớp 100% với `08_cards_tab.png` của bản Flutter (đồng thời fix lỗi overflow 3px ở hạn mức):
 * - Header SENBANK + Bee avatar + AI + Bell + Hamburger (tất cả đều bấm điều hướng thật).
 * - `Thẻ (N)` + `Danh sách thẻ` (mở Bottom Sheet danh sách thẻ & phát hành thẻ ảo).
 * - Carousel 2 cột split (`#EAE6DF` / trắng) + 4 nút tròn trắng + nút mũi tên mở rộng kiểm soát thẻ.
 * - Thẻ `Chi tiêu nhận thưởng` + Banner tím `Bộ sưu tập Thẻ & Stellar` + `Ưu đãi thẻ`.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun CardsScreen(
    cardRepository: CardRepository,
    onNavigateRoute: (String) -> Unit = {},
    onOpenPromotionsTab: () -> Unit = {},
    onOpenMoreTab: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var backendCards by remember { mutableStateOf<List<CardDto>>(emptyList()) }
    var isLoading by remember { mutableStateOf(false) }
    var message by remember { mutableStateOf<String?>(null) }
    var showCardDetails by rememberSaveable { mutableStateOf(false) }
    var showSecurityPanel by rememberSaveable { mutableStateOf(false) }
    var showCardListSheet by rememberSaveable { mutableStateOf(false) }
    var actionDialogTitle by rememberSaveable { mutableStateOf<String?>(null) }
    var actionDialogBody by rememberSaveable { mutableStateOf<String?>(null) }
    var onlineEnabled by rememberSaveable { mutableStateOf(true) }
    var intlEnabled by rememberSaveable { mutableStateOf(true) }
    var atmEnabled by rememberSaveable { mutableStateOf(true) }
    var showCardAuthSheet by rememberSaveable { mutableStateOf(false) }
    var authChannel by rememberSaveable { mutableStateOf("ECOM") }
    var authAmountInput by rememberSaveable { mutableStateOf("150000") }
    var authMerchantInput by rememberSaveable { mutableStateOf("SENSHOP-VN") }
    var authLoading by remember { mutableStateOf(false) }
    var authDecision by remember { mutableStateOf<kotlinx.serialization.json.JsonObject?>(null) }
    var authError by remember { mutableStateOf<String?>(null) }

    fun reload() {
        scope.launch {
            isLoading = true
            message = null
            when (val res = cardRepository.getCards()) {
                is AppResult.Success -> backendCards = res.data
                is AppResult.Failure -> message = res.error.message
            }
            isLoading = false
        }
    }

    LaunchedEffect(Unit) { reload() }

    val displayCards: List<ShowcaseCardModel> = remember(backendCards) {
        if (backendCards.isNotEmpty()) {
            backendCards.mapIndexed { idx, dto ->
                val artwork = CARD_ARTWORKS[idx % CARD_ARTWORKS.size]
                val resolvedNum = dto.resolvedNumber
                val resolvedTitle = dto.title?.takeIf { it.isNotBlank() } ?: dto.type.replace('_', ' ')
                val last4 = resolvedNum?.takeLast(4)?.takeIf { it.length == 4 }
                    ?: dto.maskedNumber?.filter(Char::isDigit)?.takeLast(4)?.takeIf { it.length == 4 }
                    ?: "••••"
                val schemeLabel = dto.scheme?.takeIf { it.isNotBlank() } ?: dto.type
                ShowcaseCardModel(
                    id = dto.id,
                    title = resolvedTitle,
                    subtitle = dto.maskedNumber?.takeIf { it.isNotBlank() } ?: "$schemeLabel | $last4",
                    fullNumber = resolvedNum ?: dto.maskedNumber ?: "•••• •••• •••• $last4",
                    availableLimit = BigDecimal.valueOf(dto.available ?: dto.resolvedLimitVnd),
                    dailyLimit = BigDecimal.valueOf(dto.resolvedLimitVnd),
                    holder = dto.resolvedHolder ?: "CHỦ THẺ",
                    expiry = dto.resolvedExpiry?.takeIf { it.isNotBlank() } ?: "••/••",
                    cvv = dto.cvv?.takeIf { it.isNotBlank() } ?: "•••",
                    status = dto.status,
                    artworkPath = artwork,
                    isBackendCard = true,
                    onlinePayment = dto.onlinePayment,
                    intlPayment = dto.intlPayment,
                    contactless = dto.contactless,
                    atmWithdraw = dto.atmWithdraw,
                )
            }
        } else emptyList()
    }

    fun applySettingUpdate(
        card: ShowcaseCardModel,
        onlinePayment: Boolean? = null,
        intlPayment: Boolean? = null,
        contactless: Boolean? = null,
        atmWithdraw: Boolean? = null,
    ) {
        if (!card.isBackendCard) {
            Toast.makeText(context, "Vui lòng phát hành thẻ SenBank thật để lưu cấu hình", Toast.LENGTH_SHORT).show()
            return
        }
        scope.launch {
            isLoading = true
            when (
                val res = cardRepository.updateCardSettings(
                    cardId = card.id,
                    onlinePayment = onlinePayment,
                    intlPayment = intlPayment,
                    contactless = contactless,
                    atmWithdraw = atmWithdraw,
                )
            ) {
                is AppResult.Success -> {
                    backendCards = backendCards.map { if (it.id == res.data.id) res.data else it }
                    Toast.makeText(context, "Đã cập nhật cài đặt thẻ", Toast.LENGTH_SHORT).show()
                }
                is AppResult.Failure -> Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
            }
            isLoading = false
        }
    }

    val pagerState = rememberPagerState(pageCount = { displayCards.size })

    LazyColumn(
        modifier = Modifier
            .fillMaxSize()
            .background(if (tokens.isDark) Color(0xFF080203) else Color(0xFFFAF9F6))
            .statusBarsPadding(),
        contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        // 1. SENBANK Header (full parity with 08_cards_tab.png)
        item(key = "cards_header", contentType = "header") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp, vertical = 10.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    SenAssetImage(
                        relativePath = SenMediaPaths.LOTUS_MARK,
                        contentDescription = "SENBANK",
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.size(34.dp),
                    )
                    Text(
                        text = "SENBANK",
                        fontSize = 22.sp,
                        fontWeight = FontWeight.Bold,
                        color = if (tokens.isDark) Color.White else tokens.brandPrimary,
                    )
                }

                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    SenAssetImage(
                        relativePath = "icons/card_mascot_bee.png",
                        contentDescription = "Trợ lý Ong",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .clickable { onNavigateRoute("ai_chat") },
                    )
                    Box(
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .border(1.3.dp, tokens.brandPrimary, CircleShape)
                            .clickable { onNavigateRoute("ai_chat") },
                        contentAlignment = Alignment.Center,
                    ) {
                        Text("AI", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = tokens.brandPrimary)
                    }
                    Icon(
                        Icons.Rounded.NotificationsNone,
                        contentDescription = "Thông báo",
                        tint = tokens.textPrimary,
                        modifier = Modifier
                            .size(24.dp)
                            .clickable { onNavigateRoute("notifications") },
                    )
                    Icon(
                        Icons.Rounded.Menu,
                        contentDescription = "Menu",
                        tint = tokens.textPrimary,
                        modifier = Modifier
                            .size(24.dp)
                            .clickable(onClick = onOpenMoreTab),
                    )
                }
            }
        }

        // 2. Title Row: `Thẻ (3)` + `Danh sách thẻ`
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    Text(
                        text = "Thẻ (${displayCards.size})",
                        fontSize = 24.sp,
                        fontWeight = FontWeight.Bold,
                        color = tokens.textPrimary,
                    )
                    Icon(
                        Icons.Rounded.Info,
                        contentDescription = "Thông tin hạn mức",
                        tint = tokens.textSecondary,
                        modifier = Modifier
                            .size(18.dp)
                            .clickable {
                                actionDialogTitle = "Thông tin quản lý thẻ"
                                actionDialogBody = "Bạn có thể phát hành thẻ ghi nợ ảo miễn phí, xem số thẻ/CVV bảo mật, tạm khóa hoặc tùy chỉnh hạn mức thanh toán quốc tế & trực tuyến ngay trên ứng dụng."
                            },
                    )
                }

                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(20.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                        .border(1.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                        .clickable { showCardListSheet = true }
                        .padding(horizontal = 14.dp, vertical = 7.dp),
                ) {
                    Text(
                        "Danh sách thẻ",
                        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                        color = tokens.textPrimary,
                    )
                }
            }
        }

        // 3. 2-Column Split Horizontal Card Carousel (zero overflow!)
        item(key = "cards_pager", contentType = "cards_pager") {
            if (displayCards.isEmpty()) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .clip(RoundedCornerShape(20.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                        .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                        .padding(22.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(10.dp),
                ) {
                    Text(
                        if (isLoading) "Đang tải thẻ của bạn…" else "Bạn chưa có thẻ đang hoạt động",
                        style = MaterialTheme.typography.titleMedium,
                        color = tokens.textPrimary,
                    )
                    if (!isLoading) {
                        Text("Phát hành thẻ để xem thông tin và cài đặt bảo mật tại đây.", style = MaterialTheme.typography.bodySmall, color = tokens.textSecondary)
                        SenActionButton(text = "Phát hành thẻ", onClick = { showCardListSheet = true })
                    }
                    message?.let { Text(it, style = MaterialTheme.typography.bodySmall, color = tokens.textSecondary) }
                }
            } else Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                HorizontalPager(
                    state = pagerState,
                    beyondViewportPageCount = 1,
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    pageSpacing = 12.dp,
                    modifier = Modifier.fillMaxWidth(),
                ) { page ->
                    val card = displayCards[page]
                    val shape = RoundedCornerShape(20.dp)
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(162.dp)
                            .shadow(
                                elevation = if (tokens.isDark) 0.dp else 4.dp,
                                shape = shape,
                                ambientColor = Color.Black.copy(alpha = 0.08f),
                            )
                            .clip(shape)
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                            .border(0.75.dp, tokens.surfaceHairlineBorder, shape),
                    ) {
                        // Left 44% warm beige panel (#EAE6DF) with miniature card art
                        Box(
                            modifier = Modifier
                                .weight(0.44f)
                                .fillMaxHeight()
                                .background(if (tokens.isDark) Color(0xFF261215) else Color(0xFFEAE6DF))
                                .padding(12.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            SenAssetImage(
                                relativePath = card.artworkPath,
                                contentDescription = card.title,
                                contentScale = ContentScale.Fit,
                                modifier = Modifier
                                    .fillMaxSize()
                                    .clip(RoundedCornerShape(12.dp)),
                                maxWidthPx = 512,
                                maxHeightPx = 360,
                            )
                        }

                        // Right 56% clean details panel (guaranteed no vertical overflow)
                        Column(
                            modifier = Modifier
                                .weight(0.56f)
                                .fillMaxHeight()
                                .padding(horizontal = 14.dp, vertical = 14.dp),
                            verticalArrangement = Arrangement.SpaceBetween,
                        ) {
                            Column(verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(
                                    text = card.title,
                                    fontSize = 16.5.sp,
                                    fontWeight = FontWeight.Bold,
                                    color = tokens.textPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                Text(
                                    text = if (showCardDetails) card.fullNumber else card.subtitle,
                                    style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                                    color = tokens.textSecondary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                                if (showCardDetails) {
                                    Text(
                                        text = "${card.holder} · EXP ${card.expiry} · CVV ${card.cvv}",
                                        style = MaterialTheme.typography.labelSmall.withTabularFigures(),
                                        color = tokens.brandPrimary,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
                                    )
                                }
                            }

                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Text(
                                    text = if (card.status.equals("ACTIVE", ignoreCase = true)) "Hạn mức khả dụng" else "Thẻ đang tạm khóa",
                                    fontSize = 10.5.sp,
                                    color = if (card.status.equals("ACTIVE", ignoreCase = true)) tokens.textSecondary else tokens.financialDebit,
                                )
                                Text(
                                    text = MoneyFormatter.formatVnd(card.availableLimit),
                                    style = MaterialTheme.typography.titleLarge.withTabularFigures().copy(
                                        fontSize = 18.5.sp,
                                        fontWeight = FontWeight.Bold,
                                    ),
                                    color = tokens.textPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }

                // Page Indicator Dots (tách scope để swipe không recompose toàn màn Cards)
                CardsPagerDots(
                    pagerState = pagerState,
                    pageCount = displayCards.size,
                    activeColor = tokens.brandPrimary,
                )
            }
        }

        // 4. 4-Column White Elevated Circular Action Row
        item(key = "cards_actions", contentType = "actions") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                CardCircleAction(
                    assetPath = "icons/action_card_installment.png",
                    label = "Trả góp 0%",
                    badge = "2,5 TRIỆU",
                    onClick = {
                        displayCards.getOrNull(pagerState.currentPage)?.let { activeCard ->
                            actionDialogTitle = "Chuyển đổi trả góp 0%"
                            actionDialogBody = "Áp dụng cho giao dịch thẻ ${activeCard.title} từ 3.000.000 đ với kỳ hạn 3/6/9/12 tháng, 0% lãi suất & ưu đãi hoàn tới 2,5 triệu đồng."
                        }
                    },
                    modifier = Modifier.weight(1f),
                )
                CardCircleAction(
                    assetPath = "icons/action_card_info.png",
                    label = if (showCardDetails) "Ẩn số thẻ" else "Thông tin thẻ",
                    onClick = { showCardDetails = !showCardDetails },
                    modifier = Modifier.weight(1f),
                )
                CardCircleAction(
                    assetPath = "icons/action_card_pay.png",
                    label = "Thanh toán thẻ",
                    onClick = { onNavigateRoute("bills") },
                    modifier = Modifier.weight(1f),
                )
                CardCircleAction(
                    assetPath = "icons/action_card_gpay.png",
                    label = "Google Pay",
                    onClick = {
                        displayCards.getOrNull(pagerState.currentPage)?.let { activeCard ->
                            actionDialogTitle = "Liên kết Google Pay NFC"
                            actionDialogBody = "Thẻ ${activeCard.title} (${activeCard.subtitle}) đã sẵn sàng thêm vào Google Wallet để chạm thanh toán không tiếp xúc."
                        }
                    },
                    modifier = Modifier.weight(1f),
                )
            }
        }

        // Centered Expand/Collapse Security Controls Chevron (matches 08_cards_tab.png)
        item(key = "cards_security_panel", contentType = "security_panel") {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(36.dp)
                        .shadow(if (tokens.isDark) 0.dp else 3.dp, CircleShape)
                        .clip(CircleShape)
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                        .border(0.75.dp, tokens.surfaceHairlineBorder, CircleShape)
                        .clickable { showSecurityPanel = !showSecurityPanel },
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = if (showSecurityPanel) Icons.Rounded.KeyboardArrowUp else Icons.Rounded.KeyboardArrowDown,
                        contentDescription = "Cài đặt bảo mật thẻ",
                        tint = tokens.textSecondary,
                        modifier = Modifier.size(22.dp),
                    )
                }

                AnimatedVisibility(visible = showSecurityPanel && displayCards.isNotEmpty()) {
                    val activeCard = displayCards[pagerState.currentPage.coerceIn(0, displayCards.lastIndex)]
                    val isActive = activeCard.status.equals("ACTIVE", ignoreCase = true)
                    Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                        SettingsSectionCard(title = "Kiểm soát & Bảo mật thẻ") {
                            SettingsToggleRow(
                                icon = Icons.Rounded.Lock,
                                title = "Tạm khóa thẻ",
                                checked = !isActive,
                                onCheckedChange = {
                                    if (activeCard.isBackendCard) {
                                        scope.launch {
                                            isLoading = true
                                            when (val res = cardRepository.toggleFreeze(activeCard.id, isActive)) {
                                                is AppResult.Success -> reload()
                                                is AppResult.Failure -> {
                                                    message = res.error.message
                                                    isLoading = false
                                                }
                                            }
                                        }
                                    } else {
                                        Toast.makeText(context, "Bấm Khám phá để phát hành thẻ thật trên Core Banking", Toast.LENGTH_SHORT).show()
                                    }
                                },
                            )
                            SettingsToggleRow(
                                icon = Icons.Rounded.ShoppingBag,
                                title = "Thanh toán trực tuyến",
                                checked = if (activeCard.isBackendCard) activeCard.onlinePayment else onlineEnabled,
                                onCheckedChange = { next -> applySettingUpdate(activeCard, onlinePayment = next) },
                            )
                            SettingsToggleRow(
                                icon = Icons.Rounded.Public,
                                title = "Thanh toán quốc tế",
                                checked = if (activeCard.isBackendCard) activeCard.intlPayment else intlEnabled,
                                onCheckedChange = { next -> applySettingUpdate(activeCard, intlPayment = next) },
                            )
                            SettingsToggleRow(
                                icon = Icons.Rounded.Contactless,
                                title = "Thanh toán chạm (Contactless)",
                                checked = if (activeCard.isBackendCard) activeCard.contactless else true,
                                onCheckedChange = { next -> applySettingUpdate(activeCard, contactless = next) },
                            )
                            SettingsToggleRow(
                                icon = Icons.Rounded.LocalAtm,
                                title = "Rút tiền ATM",
                                checked = if (activeCard.isBackendCard) activeCard.atmWithdraw else atmEnabled,
                                onCheckedChange = { next -> applySettingUpdate(activeCard, atmWithdraw = next) },
                            )
                            SenActionButton(
                                text = "Kiểm tra chuẩn chi thẻ (3DS / POS / ATM)",
                                secondary = true,
                                onClick = {
                                    if (!activeCard.isBackendCard) {
                                        Toast.makeText(
                                            context,
                                            "Vui lòng phát hành thẻ thật từ Core Banking để kiểm tra chuẩn chi",
                                            Toast.LENGTH_SHORT,
                                        ).show()
                                    } else {
                                        authDecision = null
                                        authError = null
                                        showCardAuthSheet = true
                                    }
                                },
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .padding(top = 8.dp),
                            )
                        }
                    }
                }
            }
        }

        // 5. Reward Card (`Chi tiêu nhận thưởng`)
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .clip(RoundedCornerShape(20.dp))
                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                    .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(20.dp))
                    .clickable(onClick = onOpenPromotionsTab)
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                SenAssetImage(
                    relativePath = "icons/card_reward_3d.png",
                    contentDescription = null,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.size(48.dp),
                )
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text(
                        text = "Chi tiêu nhận thưởng",
                        style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                        color = tokens.textPrimary,
                    )
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .border(0.75.dp, Color(0xFFD97706), RoundedCornerShape(10.dp))
                            .padding(horizontal = 8.dp, vertical = 2.dp),
                    ) {
                        Text("+ MIỄN PHÍ THƯỜNG NIÊN", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFFB45309))
                    }
                }
                Icon(Icons.Rounded.ChevronRight, contentDescription = null, tint = tokens.textSecondary)
            }
        }

        // 6. Purple `Bộ sưu tập Thẻ & Stellar` Banner with 3 tilted cards
        item(key = "cards_stellar_banner", contentType = "stellar_banner") {
            val stellarBrush = remember {
                Brush.horizontalGradient(listOf(Color(0xFF6366F1), Color(0xFF8B5CF6)))
            }
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp)
                    .clip(RoundedCornerShape(24.dp))
                    .background(stellarBrush)
                    .padding(18.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    Text("Bộ sưu tập", fontSize = 13.sp, color = Color.White.copy(alpha = 0.88f))
                    Text("Thẻ & Stellar", fontSize = 20.sp, fontWeight = FontWeight.Bold, color = Color.White)
                    Spacer(modifier = Modifier.height(2.dp))
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(14.dp))
                            .background(Color.White)
                            .clickable {
                                scope.launch {
                                    isLoading = true
                                    when (val res = cardRepository.issueVirtualCard()) {
                                        is AppResult.Success -> {
                                            message = "Phát hành thẻ ảo SenBank thành công!"
                                            reload()
                                        }
                                        is AppResult.Failure -> {
                                            message = res.error.message
                                            isLoading = false
                                        }
                                    }
                                }
                            }
                            .padding(horizontal = 14.dp, vertical = 7.dp),
                    ) {
                        Text("Khám phá >", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = Color(0xFF6366F1))
                    }
                }

                Row(horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.CenterVertically) {
                    listOf(
                        "images/banners/stellar_card_goddess.png" to -6f,
                        "images/banners/stellar_card_heart.png" to 0f,
                        "images/banners/stellar_card_heritage.png" to 6f,
                    ).forEach { (path, angle) ->
                        SenAssetImage(
                            relativePath = path,
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            modifier = Modifier
                                .width(44.dp)
                                .height(68.dp)
                                .rotate(angle)
                                .clip(RoundedCornerShape(8.dp)),
                        )
                    }
                }
            }
        }

        // 7. Bottom Section Header: `Ưu đãi thẻ` + `Tất cả`
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Ưu đãi thẻ",
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                    color = tokens.textPrimary,
                )
                Text(
                    text = "Tất cả",
                    style = MaterialTheme.typography.labelLarge,
                    color = tokens.brandPrimary,
                    modifier = Modifier.clickable(onClick = onOpenPromotionsTab),
                )
            }
        }

        message?.let { msg ->
            item {
                LiquidGlassSurface(modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp)) {
                    Text(msg, style = MaterialTheme.typography.bodyMedium, color = tokens.brandPrimaryText, modifier = Modifier.padding(14.dp))
                }
            }
        }
    }

    if (showCardListSheet) {
        ModalBottomSheet(onDismissRequest = { showCardListSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 10.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text("Danh sách thẻ (${displayCards.size})", style = MaterialTheme.typography.titleLarge, color = tokens.textPrimary)
                displayCards.forEach { card ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(16.dp))
                            .background(if (tokens.isDark) tokens.surfaceGlass else Color(0xFFF8FAFC))
                            .border(0.75.dp, tokens.surfaceHairlineBorder, RoundedCornerShape(16.dp))
                            .padding(12.dp),
                        horizontalArrangement = Arrangement.spacedBy(12.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        SenAssetImage(
                            relativePath = card.artworkPath,
                            contentDescription = card.title,
                            contentScale = ContentScale.Fit,
                            modifier = Modifier.size(56.dp, 36.dp).clip(RoundedCornerShape(6.dp)),
                        )
                        Column(modifier = Modifier.weight(1f)) {
                            Text(card.title, style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold), color = tokens.textPrimary)
                            Text(card.subtitle, style = MaterialTheme.typography.labelSmall, color = tokens.textSecondary)
                        }
                        Text(
                            text = MoneyFormatter.formatVnd(card.availableLimit),
                            style = MaterialTheme.typography.labelLarge.withTabularFigures(),
                            color = tokens.brandPrimary,
                        )
                    }
                }
                SenActionButton(
                    text = "Phát hành thẻ ghi nợ ảo mới",
                    loading = isLoading,
                    onClick = {
                        scope.launch {
                            isLoading = true
                            when (val res = cardRepository.issueVirtualCard()) {
                                is AppResult.Success -> {
                                    message = "Phát hành thẻ ảo thành công!"
                                    showCardListSheet = false
                                    reload()
                                }
                                is AppResult.Failure -> {
                                    message = res.error.message
                                    isLoading = false
                                }
                            }
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }

    if (actionDialogTitle != null) {
        AlertDialog(
            onDismissRequest = { actionDialogTitle = null },
            title = { Text(actionDialogTitle.orEmpty(), fontWeight = FontWeight.Bold) },
            text = { Text(actionDialogBody.orEmpty()) },
            confirmButton = {
                TextButton(onClick = { actionDialogTitle = null }) {
                    Text("Đã hiểu", fontWeight = FontWeight.Bold)
                }
            },
        )
    }

    if (showCardAuthSheet && displayCards.isNotEmpty()) {
        val activeCard = displayCards[pagerState.currentPage.coerceIn(0, displayCards.lastIndex)]
        ModalBottomSheet(onDismissRequest = { if (!authLoading) showCardAuthSheet = false }) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(horizontal = 20.dp, vertical = 12.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                Text(
                    text = "Kiểm tra chuẩn chi ISO 8583",
                    style = MaterialTheme.typography.titleLarge,
                    color = tokens.textPrimary,
                )
                Text(
                    text = "${activeCard.title} (${activeCard.subtitle})",
                    style = MaterialTheme.typography.bodySmall,
                    color = tokens.textSecondary,
                )
                FilterChipStrip(
                    options = listOf(
                        "ECOM" to "Online",
                        "POS" to "Quẹt POS",
                        "CONTACTLESS" to "Chạm NFC",
                        "ATM" to "Rút ATM",
                    ),
                    selectedId = authChannel,
                    onSelect = { authChannel = it },
                )
                OutlinedTextField(
                    value = authAmountInput,
                    onValueChange = { authAmountInput = it.filter(Char::isDigit).take(12) },
                    label = { Text("Số tiền giao dịch (VND)") },
                    singleLine = true,
                    keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number),
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = authMerchantInput,
                    onValueChange = { authMerchantInput = it },
                    label = { Text("Đơn vị chấp nhận thẻ (Merchant)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                if (authLoading) {
                    LinearProgressIndicator(modifier = Modifier.fillMaxWidth())
                }
                authError?.let {
                    Text(it, color = tokens.financialDebit, fontSize = 12.5.sp)
                }
                authDecision?.let { dec ->
                    val approved = dec.boolOrNull("approved") == true
                    val isoCode = dec.strOrNull("isoResponseCode") ?: "—"
                    val authCode = dec.strOrNull("authCode")
                    val reason = dec.strOrNull("declineReason")
                    val availAfter = dec.longOrNull("availableLimitAfterVnd")
                    SettingsKeyValueRow(
                        label = "Kết quả chuẩn chi",
                        value = if (approved) "CHẤP THUẬN (ISO $isoCode)" else "TỪ CHỐI (ISO $isoCode)",
                    )
                    if (!authCode.isNullOrBlank()) {
                        SettingsKeyValueRow("Mã chuẩn chi (AuthCode)", authCode)
                    }
                    if (!reason.isNullOrBlank()) {
                        SettingsKeyValueRow("Lý do từ chối", reason)
                    }
                    if (availAfter != null) {
                        SettingsKeyValueRow(
                            label = "Hạn mức khả dụng sau GD",
                            value = MoneyFormatter.formatVnd(BigDecimal.valueOf(availAfter)),
                            showDivider = false,
                        )
                    }
                }
                SenActionButton(
                    text = "Gửi kiểm tra chuẩn chi",
                    loading = authLoading,
                    onClick = {
                        val amt = authAmountInput.toLongOrNull() ?: 0L
                        if (amt <= 0L) {
                            authError = "Số tiền phải lớn hơn 0"
                            return@SenActionButton
                        }
                        scope.launch {
                            authLoading = true
                            authError = null
                            when (
                                val res = cardRepository.authorizeTransaction(
                                    cardId = activeCard.id,
                                    amountVnd = amt,
                                    channel = authChannel,
                                    merchantId = authMerchantInput.trim().ifBlank { "SENSHOP-VN" },
                                    pinBlockVerified = authChannel == "ATM",
                                    international = activeCard.intlPayment,
                                )
                            ) {
                                is AppResult.Success -> {
                                    authDecision = res.data
                                    reload()
                                }
                                is AppResult.Failure -> authError = res.error.message
                            }
                            authLoading = false
                        }
                    },
                    modifier = Modifier.fillMaxWidth(),
                )
                Spacer(modifier = Modifier.height(10.dp))
            }
        }
    }
}

@Composable
private fun CardCircleAction(
    assetPath: String,
    label: String,
    badge: String? = null,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Column(
        modifier = modifier.clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(contentAlignment = Alignment.TopCenter) {
            Box(
                modifier = Modifier
                    .padding(top = 6.dp)
                    .size(56.dp)
                    .shadow(
                        elevation = if (tokens.isDark) 0.dp else 4.dp,
                        shape = CircleShape,
                        ambientColor = Color.Black.copy(alpha = 0.08f),
                    )
                    .clip(CircleShape)
                    .background(if (tokens.isDark) tokens.surfaceGlass else Color.White)
                    .border(0.75.dp, tokens.surfaceHairlineBorder, CircleShape),
                contentAlignment = Alignment.Center,
            ) {
                SenAssetImage(
                    relativePath = assetPath,
                    contentDescription = label,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.size(30.dp),
                )
            }
            if (!badge.isNullOrBlank()) {
                Box(
                    modifier = Modifier
                        .offset(y = (-2).dp)
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color(0xFFDC2626))
                        .padding(horizontal = 6.dp, vertical = 1.dp),
                ) {
                    Text(badge, fontSize = 8.sp, fontWeight = FontWeight.Bold, color = Color.White)
                }
            }
        }
        Text(
            text = label,
            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
            color = tokens.textPrimary,
            textAlign = TextAlign.Center,
            maxLines = 2,
        )
    }
}
