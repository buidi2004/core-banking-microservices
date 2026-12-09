package com.senhong.bank.nativeapp.feature.promotions

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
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
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.GenericShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.rounded.AccessTimeFilled
import androidx.compose.material.icons.rounded.AccountTree
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.BarChart
import androidx.compose.material.icons.rounded.Cancel
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Description
import androidx.compose.material.icons.rounded.DirectionsCar
import androidx.compose.material.icons.rounded.Flight
import androidx.compose.material.icons.rounded.Group
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.LocalOffer
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.ShoppingBag
import androidx.compose.material.icons.rounded.ShoppingCart
import androidx.compose.material.icons.rounded.Verified
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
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
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import com.senhong.bank.nativeapp.feature.home.BannerMediaImage
import com.senhong.bank.core.data.api.PromotionCampaignDto
import com.senhong.bank.core.data.api.PromotionDto
import com.senhong.bank.core.data.repository.PromotionRepository
import com.senhong.bank.core.designsystem.components.AnimatedServiceIcon
import com.senhong.bank.core.designsystem.components.LiquidGlassBottomBarClearance
import com.senhong.bank.core.designsystem.components.ServiceIconMotion
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.AppResult
import kotlinx.coroutines.async
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

private val PROMO_TABS = listOf("Ưu Đãi", "Trả Góp Nhà & Xe", "Sự Kiện", "Voucher")

private val PROMO_CATEGORIES = listOf(
    "Tất cả",
    "Ẩm thực & Cafe",
    "Di chuyển & Xe",
    "Trả góp & Vay",
    "Mua sắm",
    "Du lịch",
    "Hóa đơn",
    "Giải trí",
)

private val DEFAULT_HERO_BANNERS = listOf(
    PromoHeroBannerItem(
        title = "Chào Bạn Mới — Nạp Tiền Đầu Tiên",
        subtitle = "Nạp tiền lần đầu từ 500.000 VND nhận ngay ưu đãi 50.000 VND vào ví",
        tag = "CHÀO BẠN MỚI",
        route = "/deposit",
        imagePath = "images/banners/banner_smartphone_tech.jpg",
    ),
    PromoHeroBannerItem(
        title = "Gói Vay Mua Xe — Lãi Suất 5.9%/Năm",
        subtitle = "Sở hữu ô tô mơ ước dễ dàng, phê duyệt hồ sơ online nhanh chóng trong 15 phút",
        tag = "VAY MUA XE",
        route = "/cards",
        imagePath = "images/banners/banner_luxury_car.jpg",
    ),
    PromoHeroBannerItem(
        title = "Du Lịch Hè Rực Rỡ — Hoàn Tiền 15%",
        subtitle = "Đặt vé máy bay & resort Phú Quốc, Đà Nẵng, Thái Lan hoàn tới 500.000 VND",
        tag = "DU LỊCH 2026",
        route = "/imedia-flight",
        imagePath = "images/banners/banner_tropical_travel.jpg",
    ),
    PromoHeroBannerItem(
        title = "Cà Phê Sáng 0Đ & Ưu Đãi Đời Sống",
        subtitle = "Thanh toán hóa đơn điện nước tặng ngay voucher Highlands Coffee thơm ngon",
        tag = "ĐỜI SỐNG HẰNG NGÀY",
        route = "/bills",
        imagePath = "images/banners/highlands_drip.webp",
    ),
    PromoHeroBannerItem(
        title = "Giới Thiệu Bạn Bè — Nhận 100K Cả Hai",
        subtitle = "Mời bạn bè mở ví Sen Hồng thành công, rinh ngay 100.000 VND tiền mặt",
        tag = "MỜI BẠN NHẬN QUÀ",
        route = "/referral",
        imagePath = "images/banners/banner_car_loan_couple.webp",
    ),
)

private data class QuickPromoActionSpec(
    val key: String,
    val label: String,
    val imagePath: String,
    val fallbackIcon: ImageVector,
    val accent: Color,
    val motion: ServiceIconMotion,
)

private val PROMO_QUICK_ACTIONS = listOf(
    QuickPromoActionSpec("car", "Vay xe 0%", "images/service-icons/promo_3d_car.png", Icons.Rounded.DirectionsCar, Color(0xFF0878A5), ServiceIconMotion.TILT_RIGHT),
    QuickPromoActionSpec("home", "Mua nhà", "images/service-icons/promo_3d_house.png", Icons.Rounded.Home, Color(0xFF537A68), ServiceIconMotion.BOUNCE_LIFT),
    QuickPromoActionSpec("electronics", "Điện máy", "images/service-icons/promo_3d_phone.png", Icons.Rounded.PhoneAndroid, Color(0xFF1976A8), ServiceIconMotion.PULSE_POP),
    QuickPromoActionSpec("highlands", "Highlands", "images/service-icons/promo_3d_coffee.png", Icons.Rounded.ShoppingCart, Color(0xFF8A3F2D), ServiceIconMotion.BOUNCE_LIFT),
    QuickPromoActionSpec("travel", "Vé bay", "images/service-icons/promo_3d_airplane.png", Icons.Rounded.Flight, Color(0xFF087F8C), ServiceIconMotion.FLIGHT_TAKEOFF),
    QuickPromoActionSpec("shopee", "Shopee", "images/service-icons/promo_3d_bag.png", Icons.Rounded.ShoppingBag, Color(0xFFDA4B36), ServiceIconMotion.TILT_RIGHT),
    QuickPromoActionSpec("cashback", "Thẻ hoàn tiền", "images/service-icons/promo_3d_card.png", Icons.Rounded.CreditCard, Color(0xFF345C9B), ServiceIconMotion.TILT_RIGHT),
    QuickPromoActionSpec("wheel", "Vòng quay", "images/service-icons/promo_3d_gift.png", Icons.Rounded.CardGiftcard, Color(0xFFB97922), ServiceIconMotion.COIN_SPIN),
)

private data class PopularCodeItem(
    val code: String,
    val desc: String,
    val dotColor: Color,
)

/**
 * Tab Ưu đãi & Quà tặng đối chiếu 100% với Flutter `promotions_screen.dart`:
 * - AppBar (`Ưu Đãi & Quà Tặng`) + nút Gift badge `3` chuyển sang tab Voucher
 * - 4-tab capsule bar (`Ưu Đãi`, `Trả Góp Nhà & Xe`, `Sự Kiện`, `Voucher`) với AnimatedContent
 * - Tab 0: Search Bar + `Nhập mã`, Hero Mega Banners Carousel auto-scroll 4s, SenPoint Club Card,
 *   8 Quick Actions Grid mở `PromotionCategoryScreen`, Giờ Vàng Săn Deal đếm ngược, Trả góp preview strip,
 *   Category Filter Chips & Bank Tear-Off Ticket Cards (vết khuyết 2 bên + laser divider + Detail BottomSheet)
 * - Tab 1: Trả Góp Nhà & Xe
 * - Tab 2: Sự Kiện & Quà Tặng (LIVE badge + Campaign Event Cards từ backend)
 * - Tab 3: Voucher (Nhập mã áp dụng trực tiếp + Mã phổ biến hôm nay + Cách nhận mã ưu đãi).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PromotionsScreen(
    promotionRepository: PromotionRepository,
    onNavigateRoute: (String) -> Unit = {},
    onOpenCategory: (
        categoryKey: String,
        promotions: List<PromoVoucherItem>,
        flashDeals: List<PromoFlashDealItem>,
        installmentDeals: List<PromoInstallmentDealItem>,
        events: List<PromoEventItem>,
    ) -> Unit = { _, _, _, _, _ -> },
    autoScrollActive: Boolean = true,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()

    var selectedTab by rememberSaveable { mutableIntStateOf(0) }
    var selectedCategoryIndex by rememberSaveable { mutableIntStateOf(0) }
    var searchQuery by rememberSaveable { mutableStateOf("") }
    var voucherTabInput by rememberSaveable { mutableStateOf("") }
    var dialogVoucherInput by remember { mutableStateOf("") }
    var showRedeemDialog by remember { mutableStateOf(false) }
    var detailSheetVoucher by remember { mutableStateOf<PromoVoucherItem?>(null) }

    var isLoadingContent by remember { mutableStateOf(true) }
    var isApplyingVoucher by remember { mutableStateOf(false) }

    var heroBanners by remember { mutableStateOf(DEFAULT_HERO_BANNERS) }
    var apiVouchers by remember { mutableStateOf<List<PromotionDto>>(emptyList()) }
    var myVouchers by remember { mutableStateOf<List<PromotionDto>>(emptyList()) }
    var allPromotions by remember { mutableStateOf<List<PromoVoucherItem>>(emptyList()) }
    var events by remember { mutableStateOf<List<PromoEventItem>>(emptyList()) }
    val flashDeals = remember { emptyList<PromoFlashDealItem>() }
    val installmentDeals = remember { emptyList<PromoInstallmentDealItem>() }

    fun loadPromotionContent() {
        scope.launch {
            isLoadingContent = true
            val campaignsDeferred = async { promotionRepository.getCampaigns() }
            val promosDeferred = async { promotionRepository.getPromotions() }
            val myVouchersDeferred = async { promotionRepository.getMyVouchers() }
            val campaignsRes = campaignsDeferred.await()
            val promosRes = promosDeferred.await()
            val myVouchersRes = myVouchersDeferred.await()

            if (campaignsRes is AppResult.Success) {
                val filteredCampaigns = campaignsRes.data.filter {
                    val placement = (it.placement ?: "ALL").uppercase()
                    placement != "HOME_SLANTED"
                }
                val banners = filteredCampaigns.map(::mapCampaignToBanner)
                heroBanners = if (banners.isNotEmpty()) banners else DEFAULT_HERO_BANNERS
                events = filteredCampaigns.map(::mapCampaignToEvent)
            }
            if (promosRes is AppResult.Success) {
                apiVouchers = promosRes.data
                allPromotions = promosRes.data.map(::mapDtoToPromoVoucher)
            }
            if (myVouchersRes is AppResult.Success) {
                myVouchers = myVouchersRes.data
            }
            isLoadingContent = false
        }
    }

    LaunchedEffect(Unit) { loadPromotionContent() }

    fun copyVoucherCode(code: String) {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
        cm?.setPrimaryClip(ClipData.newPlainText("SenHongVoucher", code))
        haptics.performHapticFeedback(HapticFeedbackType.LongPress)
        Toast.makeText(
            context,
            "Đã lưu mã voucher \"$code\" vào bộ nhớ tạm! Dùng ngay khi thanh toán.",
            Toast.LENGTH_SHORT,
        ).show()
    }

    fun redeemCodeFromInput(rawCode: String, clearField: () -> Unit) {
        val clean = rawCode.trim().uppercase()
        if (clean.isEmpty() || isApplyingVoucher) return
        scope.launch {
            isApplyingVoucher = true
            when (val res = promotionRepository.redeemCode(clean)) {
                is AppResult.Success -> {
                    Toast.makeText(context, "Áp dụng thành công mã ưu đãi \"$clean\"!", Toast.LENGTH_SHORT).show()
                    clearField()
                    loadPromotionContent()
                }
                is AppResult.Failure -> {
                    Toast.makeText(context, res.error.message, Toast.LENGTH_SHORT).show()
                }
            }
            isApplyingVoucher = false
        }
    }

    fun openCategory(categoryKey: String) {
        val catPromos = when (categoryKey) {
            "car" -> allPromotions.filter { it.id == "promo_3" || it.id == "promo_9" }
            "home" -> allPromotions.filter { it.id == "promo_4" }
            "electronics" -> allPromotions.filter { it.id == "promo_5" }
            "highlands" -> allPromotions.filter { it.brand == "Highlands Coffee" }
            "travel" -> allPromotions.filter { it.category == "Du lịch" }
            "shopee" -> allPromotions.filter { it.brand.contains("Shopee", ignoreCase = true) }
            "cashback" -> allPromotions.filter { it.category == "Hoàn tiền" }
            else -> emptyList()
        }.filter { it.isCurrentlyActive }

        val catFlash = when (categoryKey) {
            "highlands" -> flashDeals.filter { it.brand == "Highlands Coffee" }
            "shopee" -> flashDeals.filter { it.brand == "Shopee Mall" }
            else -> emptyList()
        }

        val catInstallments = when (categoryKey) {
            "car" -> installmentDeals.filter { it.type == "car" || it.type == "bike" }
            "home" -> installmentDeals.filter { it.type == "house" }
            "electronics" -> installmentDeals.filter { it.type == "tech" }
            else -> emptyList()
        }

        val catEvents = if (categoryKey == "wheel") events else emptyList()
        onOpenCategory(categoryKey, catPromos, catFlash, catInstallments, catEvents)
    }

    val filteredPromotions = remember(allPromotions, selectedCategoryIndex, searchQuery) {
        val q = searchQuery.trim().lowercase()
        allPromotions.filter { p ->
            val matchCat = selectedCategoryIndex == 0 || p.category == PROMO_CATEGORIES[selectedCategoryIndex]
            val matchSearch = q.isEmpty() ||
                p.title.lowercase().contains(q) ||
                p.brand.lowercase().contains(q) ||
                p.code.lowercase().contains(q)
            matchCat && matchSearch
        }
    }

    val textMain = if (tokens.isDark) tokens.textPrimary else Color(0xFF0F172A)
    val textSub = if (tokens.isDark) tokens.textSecondary else Color(0xFF475569)

    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding(),
    ) {
        // 1. AppBar (`Ưu Đãi & Quà Tặng` + Gift Icon with badge 3)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 16.dp, vertical = 10.dp),
        ) {
            Text(
                text = "Ưu Đãi & Quà Tặng",
                fontFamily = BeVietnamProFontFamily,
                fontSize = 18.sp,
                fontWeight = FontWeight.Bold,
                color = textMain,
                modifier = Modifier.align(Alignment.Center),
            )
            Box(
                modifier = Modifier
                    .align(Alignment.CenterEnd)
                    .clip(CircleShape)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        selectedTab = 3
                    }
                    .padding(6.dp),
            ) {
                Icon(
                    imageVector = Icons.Rounded.CardGiftcard,
                    contentDescription = "Mã đã lưu",
                    tint = tokens.brandPrimaryText,
                    modifier = Modifier.size(24.dp),
                )
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 3.dp, y = (-3).dp)
                        .size(16.dp)
                        .clip(CircleShape)
                        .background(Color(0xFFE11D48)),
                    contentAlignment = Alignment.Center,
                ) {
                    val giftBadgeCount = (myVouchers.size + apiVouchers.size).let { if (it > 0) it else 3 }.coerceAtMost(99)
                    Text(
                        text = "$giftBadgeCount",
                        fontSize = 9.sp,
                        fontWeight = FontWeight.Bold,
                        color = Color.White,
                    )
                }
            }
        }

        // 2. Custom Pill Tab Bar (height 48.dp, horizontal scrollable)
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 16.dp, top = 4.dp, end = 16.dp, bottom = 8.dp)
                .height(48.dp)
                .shadow(
                    elevation = 4.dp,
                    shape = RoundedCornerShape(16.dp),
                    ambientColor = tokens.buttonShadow.copy(alpha = 0.08f),
                )
                .clip(RoundedCornerShape(16.dp))
                .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f))
                .border(
                    width = 1.dp,
                    color = if (tokens.isDark) tokens.surfaceHairlineBorder else tokens.brandPrimary.copy(alpha = 0.20f),
                    shape = RoundedCornerShape(16.dp),
                )
                .padding(4.dp),
        ) {
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .horizontalScroll(rememberScrollState()),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(6.dp),
            ) {
                PROMO_TABS.forEachIndexed { idx, label ->
                    val active = selectedTab == idx
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(if (active) tokens.buttonPrimaryBg else Color.Transparent)
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                selectedTab = idx
                            }
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        Text(
                            text = label,
                            maxLines = 1,
                            fontSize = 11.5.sp,
                            fontWeight = if (active) FontWeight.Bold else FontWeight.SemiBold,
                            letterSpacing = 0.2.sp,
                            color = if (active) tokens.buttonPrimaryFg else textSub,
                        )
                    }
                }
            }
        }

        // 3. Tab Body with AnimatedContent
        AnimatedContent(
            targetState = selectedTab,
            transitionSpec = { fadeIn(tween(240)) togetherWith fadeOut(tween(180)) },
            label = "promotions_tab_switch",
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth(),
        ) { tabIdx ->
            when (tabIdx) {
                0 -> PromoUuDaiTabContent(
                    textMain = textMain,
                    textSub = textSub,
                    searchQuery = searchQuery,
                    onSearchQueryChange = { searchQuery = it },
                    onOpenRedeemDialog = {
                        dialogVoucherInput = ""
                        showRedeemDialog = true
                    },
                    isLoadingContent = isLoadingContent,
                    heroBanners = heroBanners,
                    onBannerTap = { route -> onNavigateRoute(route) },
                    onSenPointRedeemTap = {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        Toast.makeText(context, "Đang tải danh mục đổi quà SenPoint...", Toast.LENGTH_SHORT).show()
                    },
                    onQuickActionTap = { openCategory(it) },
                    flashDeals = flashDeals,
                    onCopyCode = ::copyVoucherCode,
                    onViewAllInstallments = { selectedTab = 1 },
                    selectedCategoryIndex = selectedCategoryIndex,
                    onSelectCategoryIndex = { selectedCategoryIndex = it },
                    filteredPromotions = filteredPromotions,
                    onOpenDetail = { detailSheetVoucher = it },
                    onUseVoucher = { item -> onNavigateRoute(item.route) },
                    autoScrollActive = autoScrollActive,
                )

                1 -> PromoTraGopTabContent(
                    tokens = tokens,
                    textMain = textMain,
                    textSub = textSub,
                    installmentDeals = installmentDeals,
                    onExploreLoan = { onNavigateRoute("/bills/quick-loan") },
                )

                2 -> PromoSuKienTabContent(
                    tokens = tokens,
                    textMain = textMain,
                    textSub = textSub,
                    isLoading = isLoadingContent,
                    events = events,
                    onJoinEvent = { ev -> onNavigateRoute(ev.route) },
                )

                else -> PromoVoucherTabContent(
                    tokens = tokens,
                    textMain = textMain,
                    voucherInput = voucherTabInput,
                    onVoucherInputChange = { voucherTabInput = it },
                    isApplying = isApplyingVoucher,
                    onApplyCode = {
                        redeemCodeFromInput(voucherTabInput) { voucherTabInput = "" }
                    },
                    myVouchers = myVouchers,
                    apiVouchers = apiVouchers,
                    onCopyCode = ::copyVoucherCode,
                )
            }
        }
    }

    // Redeem Gift Code Dialog (_showRedeemDialog)
    if (showRedeemDialog) {
        val dialogBg = lerp(Color(0xFF0B1C32), tokens.balanceCardColors.firstOrNull() ?: Color(0xFF0052A3), 0.42f)
        val accentLight = lerp(tokens.accentGlow, Color.White, 0.25f)
        AlertDialog(
            onDismissRequest = { showRedeemDialog = false },
            containerColor = dialogBg.copy(alpha = 0.96f),
            shape = RoundedCornerShape(22.dp),
            title = {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = accentLight)
                    Spacer(modifier = Modifier.width(8.dp))
                    Text("Nhập Mã Quà Tặng", color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.Bold)
                }
            },
            text = {
                Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                    Text(
                        "Nhập mã voucher hoặc mã quà tặng từ SenBank và đối tác.",
                        color = Color.White.copy(alpha = 0.72f),
                        fontSize = 12.5.sp,
                    )
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color.Black.copy(alpha = 0.30f))
                            .padding(horizontal = 14.dp, vertical = 12.dp),
                    ) {
                        if (dialogVoucherInput.isEmpty()) {
                            Text("Ví dụ: VINFAST0, HOMELOAN52...", color = Color.White.copy(alpha = 0.35f), fontSize = 12.5.sp)
                        }
                        BasicTextField(
                            value = dialogVoucherInput,
                            onValueChange = { dialogVoucherInput = it.uppercase() },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters),
                            textStyle = TextStyle(
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                                letterSpacing = 1.sp,
                                fontSize = 14.sp,
                            ),
                            cursorBrush = SolidColor(accentLight),
                            modifier = Modifier.fillMaxWidth(),
                        )
                    }
                }
            },
            dismissButton = {
                TextButton(onClick = { showRedeemDialog = false }) {
                    Text("Hủy", color = Color.White.copy(alpha = 0.65f))
                }
            },
            confirmButton = {
                Button(
                    onClick = {
                        val code = dialogVoucherInput.trim()
                        showRedeemDialog = false
                        if (code.isNotEmpty()) {
                            redeemCodeFromInput(code) { dialogVoucherInput = "" }
                        }
                    },
                    colors = ButtonDefaults.buttonColors(
                        containerColor = Color.White,
                        contentColor = tokens.brandPrimaryText,
                    ),
                    shape = RoundedCornerShape(10.dp),
                ) {
                    Text("Áp dụng", fontWeight = FontWeight.Bold)
                }
            },
        )
    }

    // Voucher Detail Bottom Sheet (_buildDetailBottomSheet)
    detailSheetVoucher?.let { item ->
        val sheetBg = lerp(Color(0xFF0A192E), tokens.balanceCardColors.firstOrNull() ?: Color(0xFF0052A3), 0.42f)
        val accentLight = lerp(tokens.accentGlow, Color.White, 0.30f)
        val gradStart = tokens.balanceCardColors.firstOrNull() ?: tokens.brandPrimary
        val gradEnd = tokens.brandPrimary

        ModalBottomSheet(
            onDismissRequest = { detailSheetVoucher = null },
            containerColor = sheetBg.copy(alpha = 0.96f),
            shape = RoundedCornerShape(topStart = 28.dp, topEnd = 28.dp),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .navigationBarsPadding()
                    .padding(start = 20.dp, top = 4.dp, end = 20.dp, bottom = 26.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Box(
                        modifier = Modifier
                            .size(52.dp)
                            .clip(RoundedCornerShape(16.dp))
                            .background(Brush.linearGradient(listOf(gradStart, gradEnd))),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.ConfirmationNumber, contentDescription = null, tint = Color.White, modifier = Modifier.size(26.dp))
                    }
                    Spacer(modifier = Modifier.width(14.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(item.brand, color = accentLight, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(item.title, color = Color.White, fontSize = 15.sp, fontWeight = FontWeight.Bold)
                    }
                }

                if (item.desc.isNotBlank()) {
                    Spacer(modifier = Modifier.height(16.dp))
                    Text(item.desc, color = Color.White.copy(alpha = 0.72f), fontSize = 13.sp, lineHeight = 18.2.sp)
                }

                Spacer(modifier = Modifier.height(16.dp))
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(Color.Black.copy(alpha = 0.30f))
                        .border(0.9.dp, tokens.accentGlow.copy(alpha = 0.45f), RoundedCornerShape(14.dp))
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                    horizontalArrangement = Arrangement.SpaceBetween,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column {
                        Text("MÃ VOUCHER", color = Color.White.copy(alpha = 0.55f), fontSize = 10.sp)
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(item.code, color = accentLight, fontSize = 16.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.sp)
                    }
                    Button(
                        onClick = { copyVoucherCode(item.code) },
                        colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = tokens.brandPrimaryText),
                        shape = RoundedCornerShape(10.dp),
                        contentPadding = PaddingValues(horizontal = 12.dp, vertical = 8.dp),
                    ) {
                        Text("Sao chép", fontWeight = FontWeight.Bold, fontSize = 12.sp)
                    }
                }

                Spacer(modifier = Modifier.height(16.dp))
                Text("Điều kiện sử dụng:", color = Color.White, fontSize = 13.sp, fontWeight = FontWeight.Bold)
                Spacer(modifier = Modifier.height(6.dp))
                Text("• ${item.condition}", color = Color.White.copy(alpha = 0.72f), fontSize = 12.5.sp)
                Spacer(modifier = Modifier.height(4.dp))
                Text("• ${item.expiry}", color = Color.White.copy(alpha = 0.55f), fontSize = 12.sp)

                Spacer(modifier = Modifier.height(22.dp))
                Button(
                    onClick = {
                        val route = item.route
                        detailSheetVoucher = null
                        onNavigateRoute(route)
                    },
                    colors = ButtonDefaults.buttonColors(containerColor = Color.White, contentColor = tokens.brandPrimaryText),
                    shape = RoundedCornerShape(14.dp),
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(48.dp),
                ) {
                    Text("Sử Dụng Ưu Đãi Ngay", fontWeight = FontWeight.Bold, fontSize = 14.sp)
                }
            }
        }
    }
}

// =============================================================================
// TAB 0: ƯU ĐÃI (khớp 100% _buildUuDaiTab)
// =============================================================================
@Composable
private fun PromoUuDaiTabContent(
    textMain: Color,
    textSub: Color,
    searchQuery: String,
    onSearchQueryChange: (String) -> Unit,
    onOpenRedeemDialog: () -> Unit,
    isLoadingContent: Boolean,
    heroBanners: List<PromoHeroBannerItem>,
    onBannerTap: (String) -> Unit,
    onSenPointRedeemTap: () -> Unit,
    onQuickActionTap: (String) -> Unit,
    flashDeals: List<PromoFlashDealItem>,
    onCopyCode: (String) -> Unit,
    onViewAllInstallments: () -> Unit,
    selectedCategoryIndex: Int,
    onSelectCategoryIndex: (Int) -> Unit,
    filteredPromotions: List<PromoVoucherItem>,
    onOpenDetail: (PromoVoucherItem) -> Unit,
    onUseVoucher: (PromoVoucherItem) -> Unit,
    autoScrollActive: Boolean = true,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(bottom = LiquidGlassBottomBarClearance),
    ) {
        // Search Bar
        item(key = "promo_search_bar", contentType = "search_bar") {
            Box(modifier = Modifier.padding(start = 16.dp, top = 8.dp, end = 16.dp, bottom = 14.dp)) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .shadow(
                            elevation = 4.dp,
                            shape = RoundedCornerShape(16.dp),
                            ambientColor = tokens.buttonShadow.copy(alpha = 0.08f),
                        )
                        .clip(RoundedCornerShape(16.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f))
                        .border(1.dp, tokens.brandPrimary.copy(alpha = 0.20f), RoundedCornerShape(16.dp))
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.Search, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(20.dp))
                    Spacer(modifier = Modifier.width(10.dp))
                    Box(modifier = Modifier.weight(1f)) {
                        if (searchQuery.isEmpty()) {
                            Text("Tìm ưu đãi, mã giảm giá...", fontSize = 13.sp, color = Color(0xFF94A3B8))
                        }
                        BasicTextField(
                            value = searchQuery,
                            onValueChange = onSearchQueryChange,
                            singleLine = true,
                            textStyle = TextStyle(
                                fontFamily = BeVietnamProFontFamily,
                                fontSize = 13.5.sp,
                                color = if (tokens.isDark) tokens.textPrimary else Color(0xFF0F172A),
                            ),
                            cursorBrush = SolidColor(tokens.brandPrimary),
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 8.dp),
                        )
                    }
                    if (searchQuery.isNotEmpty()) {
                        IconButton(
                            onClick = { onSearchQueryChange("") },
                            modifier = Modifier.size(28.dp),
                        ) {
                            Icon(Icons.Rounded.Cancel, contentDescription = "Xóa", tint = Color(0xFF64748B), modifier = Modifier.size(18.dp))
                        }
                    }
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(12.dp))
                            .background(tokens.buttonSecondaryBg)
                            .border(1.dp, tokens.buttonOutlinedBorder, RoundedCornerShape(12.dp))
                            .clickable(onClick = onOpenRedeemDialog)
                            .padding(horizontal = 12.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = tokens.buttonSecondaryFg, modifier = Modifier.size(14.dp))
                        Spacer(modifier = Modifier.width(5.dp))
                        Text("Nhập mã", fontSize = 12.sp, fontWeight = FontWeight.Bold, color = tokens.buttonSecondaryFg)
                    }
                }
            }
        }

        // Hero Mega Banners Carousel (height 202.dp, auto-scroll 4s)
        item(key = "promo_hero_carousel", contentType = "hero_carousel") {
            if (isLoadingContent && heroBanners.isEmpty()) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 16.dp)
                        .height(202.dp)
                        .clip(RoundedCornerShape(22.dp))
                        .background(tokens.surfaceGlass),
                )
            } else if (heroBanners.isNotEmpty()) {
                val pagerState = rememberPagerState(pageCount = { heroBanners.size })
                val lifecycleOwner = LocalLifecycleOwner.current
                LaunchedEffect(heroBanners.size, lifecycleOwner, autoScrollActive) {
                    if (heroBanners.size < 2 || !autoScrollActive) return@LaunchedEffect
                    lifecycleOwner.lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
                        while (isActive) {
                            delay(4000)
                            if (!pagerState.isScrollInProgress) {
                                val next = (pagerState.currentPage + 1) % heroBanners.size
                                pagerState.animateScrollToPage(next, animationSpec = tween(600))
                            }
                        }
                    }
                }
                Column {
                    HorizontalPager(
                        state = pagerState,
                        beyondViewportPageCount = 1,
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(202.dp),
                    ) { idx ->
                        val banner = heroBanners[idx]
                        Box(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(horizontal = 16.dp)
                                .shadow(6.dp, RoundedCornerShape(22.dp), ambientColor = tokens.buttonShadow.copy(alpha = 0.12f))
                                .clip(RoundedCornerShape(22.dp))
                                .background(tokens.meshColors.firstOrNull() ?: Color(0xFFEEF2F6))
                                .border(0.7.dp, Color.Black.copy(alpha = 0.06f), RoundedCornerShape(22.dp))
                                .clickable { onBannerTap(banner.route) },
                        ) {
                            BannerMediaImage(
                                source = banner.imagePath,
                                fallbackAsset = banner.fallbackAsset,
                                contentDescription = banner.title,
                                contentScale = ContentScale.Crop,
                                modifier = Modifier.fillMaxSize(),
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(10.dp))
                    PromoHeroPagerDots(
                        pagerState = pagerState,
                        pageCount = heroBanners.size,
                        activeColor = tokens.brandPrimary,
                        inactiveColor = tokens.brandPrimaryDark.copy(alpha = 0.20f),
                    )
                }
            }
        }

        // SenPoint Club Card
        item(key = "promo_senpoint_card", contentType = "senpoint_card") {
            Box(modifier = Modifier.padding(start = 16.dp, top = 14.dp, end = 16.dp, bottom = 4.dp)) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .shadow(4.dp, RoundedCornerShape(18.dp), ambientColor = tokens.buttonShadow.copy(alpha = 0.10f))
                        .clip(RoundedCornerShape(18.dp))
                        .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.90f))
                        .border(1.dp, tokens.brandPrimary.copy(alpha = 0.20f), RoundedCornerShape(18.dp))
                        .padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(46.dp)
                            .clip(RoundedCornerShape(14.dp))
                            .background(Brush.linearGradient(listOf(tokens.meshColors.firstOrNull() ?: Color(0xFFFFF8E7), Color.White)))
                            .border(1.2.dp, Color(0xFFE5B54F).copy(alpha = 0.45f), RoundedCornerShape(14.dp))
                            .padding(4.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        SenAssetImage(
                            relativePath = SenMediaPaths.LOTUS_MARK,
                            contentDescription = "SenPoint",
                            contentScale = ContentScale.Fit,
                            modifier = Modifier.fillMaxSize(),
                        )
                    }
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = "SenPoint Club",
                                color = tokens.brandPrimaryText,
                                fontSize = 13.sp,
                                fontWeight = FontWeight.Bold,
                            )
                            Spacer(modifier = Modifier.width(6.dp))
                            Row(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(10.dp))
                                    .background(Color(0xFFFFF8E7))
                                    .border(0.8.dp, Color(0xFFE5B54F).copy(alpha = 0.40f), RoundedCornerShape(10.dp))
                                    .padding(horizontal = 8.dp, vertical = 3.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = Color(0xFFB78103), modifier = Modifier.size(10.dp))
                                Spacer(modifier = Modifier.width(3.dp))
                                Text("Hạng Vàng", fontSize = 10.sp, fontWeight = FontWeight.Bold, color = Color(0xFFB78103))
                            }
                        }
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(
                            text = "Bạn đang có 2.450 điểm thưởng tích lũy",
                            fontSize = 11.5.sp,
                            fontWeight = FontWeight.Medium,
                            style = TextStyle(fontFeatureSettings = "tnum"),
                            color = if (tokens.isDark) tokens.textSecondary else Color(0xFF475569),
                        )
                    }
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(tokens.buttonPrimaryBg)
                            .clickable(onClick = onSenPointRedeemTap)
                            .padding(horizontal = 12.dp, vertical = 6.dp),
                    ) {
                        Text("Đổi quà", fontSize = 11.5.sp, fontWeight = FontWeight.Bold, color = tokens.buttonPrimaryFg)
                    }
                }
            }
        }

        // 8 Quick Category Icons Grid (2 rows x 4 cols)
        item {
            Column(
                modifier = Modifier.padding(start = 16.dp, top = 14.dp, end = 16.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                PROMO_QUICK_ACTIONS.chunked(4).forEachIndexed { rowIdx, rowItems ->
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                    ) {
                        rowItems.forEachIndexed { colIdx, item ->
                            val index = rowIdx * 4 + colIdx
                            Column(
                                modifier = Modifier
                                    .weight(1f)
                                    .softPressScale()
                                    .clip(RoundedCornerShape(14.dp))
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        onQuickActionTap(item.key)
                                    }
                                    .padding(vertical = 4.dp),
                                horizontalAlignment = Alignment.CenterHorizontally,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(56.dp)
                                        .clip(RoundedCornerShape(18.dp))
                                        .background(item.accent.copy(alpha = 0.07f))
                                        .border(0.8.dp, item.accent.copy(alpha = 0.20f), RoundedCornerShape(18.dp))
                                        .padding(4.dp),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    AnimatedServiceIcon(
                                        motion = item.motion,
                                        entranceGleam = true,
                                        entranceGleamDelayMs = (index % 4) * 60,
                                    ) {
                                        SenAssetImage(
                                            relativePath = item.imagePath,
                                            contentDescription = item.label,
                                            contentScale = ContentScale.Fit,
                                            modifier = Modifier
                                                .size(48.dp)
                                                .clip(RoundedCornerShape(14.dp)),
                                        )
                                    }
                                }
                                Spacer(modifier = Modifier.height(8.dp))
                                Text(
                                    text = item.label,
                                    color = textMain,
                                    fontSize = 11.5.sp,
                                    fontWeight = FontWeight.SemiBold,
                                    textAlign = TextAlign.Center,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis,
                                )
                            }
                        }
                    }
                }
            }
        }

        // Flash Sale Giờ Vàng Header + List
        item(key = "promo_flash_deals", contentType = "flash_deals") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, top = 18.dp, end = 16.dp, bottom = 10.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(tokens.brandPrimary.copy(alpha = 0.14f))
                        .border(1.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(10.dp))
                        .padding(6.dp),
                ) {
                    Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
                }
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "Giờ Vàng Săn Deal",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = textMain,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                Spacer(modifier = Modifier.width(8.dp))
                FlashDealCountdownPill(
                    bgColor = tokens.buttonPrimaryBg,
                    textColor = tokens.buttonPrimaryFg,
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text("Cập nhật liên tục", fontSize = 11.sp, color = textSub)
            }

            if (flashDeals.isEmpty()) {
                Box(modifier = Modifier.padding(horizontal = 16.dp)) {
                    PromoEmptyContentHint(
                        tokens = tokens,
                        icon = Icons.Rounded.AccessTimeFilled,
                        message = "Chưa có deal nào trong giờ vàng.\nTheo dõi để không bỏ lỡ chương trình tiếp theo.",
                    )
                }
            } else {
                val dealCardBrush = remember(tokens.balanceCardColors, tokens.brandPrimaryDark, tokens.brandPrimary) {
                    Brush.linearGradient(
                        listOf(tokens.balanceCardColors.firstOrNull() ?: tokens.brandPrimaryDark, tokens.brandPrimary),
                    )
                }
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 16.dp),
                    horizontalArrangement = Arrangement.spacedBy(12.dp),
                ) {
                    items(
                        items = flashDeals,
                        key = { it.id },
                        contentType = { "flash_deal" },
                    ) { deal ->
                        Box(
                            modifier = Modifier
                                .width(155.dp)
                                .height(148.dp)
                                .clip(RoundedCornerShape(18.dp))
                                .background(dealCardBrush)
                                .border(1.dp, Color.White.copy(alpha = 0.20f), RoundedCornerShape(18.dp))
                                .clickable { onCopyCode(deal.code) }
                                .padding(12.dp),
                        ) {
                            Column(
                                modifier = Modifier.fillMaxSize(),
                                verticalArrangement = Arrangement.SpaceBetween,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(Color.Black.copy(alpha = 0.35f))
                                        .padding(horizontal = 8.dp, vertical = 3.dp),
                                ) {
                                    Text(deal.discount, color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                                }
                                Column {
                                    Text(deal.brand, color = Color.White, fontSize = 10.sp, fontWeight = FontWeight.SemiBold)
                                    Text(deal.title, color = Color.White, fontSize = 11.5.sp, fontWeight = FontWeight.Bold, maxLines = 2)
                                }
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                ) {
                                    Text(deal.left, color = Color.White, fontSize = 11.sp)
                                    Icon(Icons.Rounded.ContentCopy, contentDescription = null, tint = Color.White, modifier = Modifier.size(14.dp))
                                }
                            }
                        }
                    }
                }
            }
        }

        // Tiêu Điểm: Ưu Đãi Trả Góp Xe & Nhà Hot
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, top = 20.dp, end = 16.dp, bottom = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(Icons.Rounded.Home, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(20.dp))
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "Ưu Đãi Trả Góp Xe & Nhà Hot",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = textMain,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f),
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "Xem tất cả →",
                    fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = tokens.brandPrimaryText,
                    modifier = Modifier.clickable(onClick = onViewAllInstallments),
                )
            }
        }

        // Category Filter Chips
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 8.dp, bottom = 10.dp)
                    .horizontalScroll(rememberScrollState())
                    .padding(horizontal = 16.dp),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                PROMO_CATEGORIES.forEachIndexed { idx, cat ->
                    val isSelected = selectedCategoryIndex == idx
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(14.dp))
                            .background(if (isSelected) tokens.chipSelectedBg else if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.85f))
                            .border(1.dp, if (isSelected) tokens.chipSelectedBorder else tokens.surfaceHairlineBorder, RoundedCornerShape(14.dp))
                            .clickable { onSelectCategoryIndex(idx) }
                            .padding(horizontal = 14.dp, vertical = 8.dp),
                    ) {
                        Text(
                            text = cat,
                            fontSize = 12.sp,
                            fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
                            color = if (isSelected) tokens.chipSelectedFg else textSub,
                        )
                    }
                }
            }
        }

        // Section Label: Ưu đãi hấp dẫn (N) + Mới nhất
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(start = 16.dp, top = 4.dp, end = 16.dp, bottom = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "Ưu đãi hấp dẫn (${filteredPromotions.size})",
                    fontSize = 16.sp,
                    fontWeight = FontWeight.Bold,
                    color = textMain,
                    modifier = Modifier.weight(1f),
                )
                Text(
                    text = "Mới nhất",
                    fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold,
                    color = tokens.brandPrimaryText,
                )
            }
        }

        if (filteredPromotions.isEmpty()) {
            item {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(40.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                ) {
                    Icon(Icons.Rounded.LocalOffer, contentDescription = null, tint = textSub.copy(alpha = 0.55f), modifier = Modifier.size(64.dp))
                    Spacer(modifier = Modifier.height(12.dp))
                    Text("Không tìm thấy ưu đãi phù hợp", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = textMain)
                    Spacer(modifier = Modifier.height(6.dp))
                    Text("Hãy thử tìm từ khóa khác hoặc đổi danh mục", fontSize = 13.sp, color = textSub)
                }
            }
        } else {
            items(
                items = filteredPromotions,
                key = { it.id },
                contentType = { "promo_ticket" },
            ) { item ->
                Box(modifier = Modifier.padding(start = 16.dp, end = 16.dp, bottom = 14.dp)) {
                    PromoTearOffTicketCard(
                        item = item,
                        tokens = tokens,
                        onOpenDetail = { onOpenDetail(item) },
                        onSaveCode = { onCopyCode(item.code) },
                        onUseNow = { onUseVoucher(item) },
                    )
                }
            }
        }
    }
}

// =============================================================================
// BANK TEAR-OFF TICKET CARD (TicketCardClipper + Dashed Laser Divider)
// =============================================================================
@Composable
private fun PromoTearOffTicketCard(
    item: PromoVoucherItem,
    tokens: SenThemeTokens,
    onOpenDetail: () -> Unit,
    onSaveCode: () -> Unit,
    onUseNow: () -> Unit,
) {
    val density = LocalDensity.current
    val notchRadiusPx = with(density) { 9.dp.toPx() }
    val bottomBarHeightPx = with(density) { 54.dp.toPx() }
    val cornerRadiusPx = with(density) { 18.dp.toPx() }

    val ticketShape = remember(notchRadiusPx, bottomBarHeightPx, cornerRadiusPx) {
        GenericShape { size, _ ->
            val w = size.width
            val h = size.height
            val notchY = (h - bottomBarHeightPx).coerceIn(cornerRadiusPx + notchRadiusPx, h - cornerRadiusPx - notchRadiusPx)
            val r = notchRadiusPx
            val cr = cornerRadiusPx

            moveTo(0f, cr)
            arcTo(Rect(0f, 0f, cr * 2, cr * 2), 180f, 90f, false)
            lineTo(w - cr, 0f)
            arcTo(Rect(w - cr * 2, 0f, w, cr * 2), 270f, 90f, false)
            lineTo(w, notchY - r)
            arcTo(Rect(w - r, notchY - r, w + r, notchY + r), 270f, -180f, false)
            lineTo(w, h - cr)
            arcTo(Rect(w - cr * 2, h - cr * 2, w, h), 0f, 90f, false)
            lineTo(cr, h)
            arcTo(Rect(0f, h - cr * 2, cr * 2, h), 90f, 90f, false)
            lineTo(0f, notchY + r)
            arcTo(Rect(-r, notchY - r, r, notchY + r), 90f, -180f, false)
            lineTo(0f, cr)
            close()
        }
    }

    val gradStart = tokens.balanceCardColors.firstOrNull() ?: tokens.brandPrimaryDark
    val gradEnd = tokens.brandPrimary
    val accentLight = lerp(tokens.accentGlow, Color.White, 0.30f)
    val iconGradBrush = remember(gradStart, gradEnd) { Brush.linearGradient(listOf(gradStart, gradEnd)) }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .shadow(4.dp, ticketShape, ambientColor = tokens.brandPrimary.copy(alpha = 0.16f))
            .clip(ticketShape)
            .background(Color(0xF20C1E36))
            .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), ticketShape)
            .clickable(onClick = onOpenDetail)
            .padding(start = 16.dp, top = 16.dp, end = 16.dp, bottom = 12.dp),
    ) {
        Column(modifier = Modifier.fillMaxWidth()) {
            Row(verticalAlignment = Alignment.Top) {
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(iconGradBrush)
                        .border(0.8.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(14.dp)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.ConfirmationNumber, contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
                }
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = item.brand,
                            color = accentLight,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Bold,
                            letterSpacing = 0.3.sp,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f),
                        )
                        Spacer(modifier = Modifier.width(6.dp))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(if (item.isHot) Color(0xFFE11D48) else tokens.brandPrimary)
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                        ) {
                            Text(item.discount, color = Color.White, fontSize = 10.5.sp, fontWeight = FontWeight.ExtraBold)
                        }
                    }
                    Spacer(modifier = Modifier.height(5.dp))
                    Text(
                        text = item.title,
                        color = Color.White,
                        fontSize = 13.5.sp,
                        fontWeight = FontWeight.Bold,
                        lineHeight = 16.8.sp,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }

            if (item.desc.isNotBlank()) {
                Spacer(modifier = Modifier.height(10.dp))
                Text(
                    text = item.desc,
                    color = Color.White.copy(alpha = 0.72f),
                    fontSize = 12.sp,
                    lineHeight = 16.2.sp,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }

            Spacer(modifier = Modifier.height(14.dp))
            Spacer(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(1.dp)
                    .drawBehind {
                        val segments = 20
                        val gap = 4.dp.toPx()
                        val slotW = ((size.width - gap * (segments - 1)) / segments).coerceAtLeast(1f)
                        val step = slotW + gap
                        val y = size.height * 0.5f
                        val dashColor = Color.White.copy(alpha = 0.22f)
                        for (idx in 0 until segments step 2) {
                            val startX = idx * step
                            drawLine(
                                color = dashColor,
                                start = Offset(startX, y),
                                end = Offset(startX + slotW, y),
                                strokeWidth = size.height,
                            )
                        }
                    },
            )

            Spacer(modifier = Modifier.height(12.dp))
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    modifier = Modifier.weight(1f),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.AccessTimeFilled, contentDescription = null, tint = Color.White.copy(alpha = 0.65f), modifier = Modifier.size(14.dp))
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = item.expiry,
                        color = Color.White.copy(alpha = 0.65f),
                        fontSize = 11.5.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                Spacer(modifier = Modifier.width(8.dp))
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .border(1.dp, Color.White.copy(alpha = 0.25f), RoundedCornerShape(10.dp))
                            .clickable(onClick = onSaveCode)
                            .padding(horizontal = 11.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.ContentCopy, contentDescription = null, tint = Color.White.copy(alpha = 0.72f), modifier = Modifier.size(14.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text("Lưu mã", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(Color.White)
                            .clickable(onClick = onUseNow)
                            .padding(horizontal = 12.dp, vertical = 7.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text("Dùng ngay", color = tokens.brandPrimaryText, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        Spacer(modifier = Modifier.width(3.dp))
                        Icon(Icons.AutoMirrored.Rounded.KeyboardArrowRight, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(14.dp))
                    }
                }
            }
        }
    }
}

// =============================================================================
// TAB 1: TRẢ GÓP NHÀ & XE (khớp 100% _buildTraGopTab)
// =============================================================================
@Composable
private fun PromoTraGopTabContent(
    tokens: SenThemeTokens,
    textMain: Color,
    textSub: Color,
    installmentDeals: List<PromoInstallmentDealItem>,
    onExploreLoan: () -> Unit,
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 16.dp, top = 12.dp, end = 16.dp, bottom = LiquidGlassBottomBarClearance),
        verticalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .shadow(6.dp, RoundedCornerShape(20.dp), ambientColor = tokens.buttonShadow.copy(alpha = 0.08f))
                    .clip(RoundedCornerShape(20.dp))
                    .background(
                        Brush.linearGradient(
                            listOf(
                                if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.96f),
                                tokens.buttonSecondaryBg,
                            ),
                        ),
                    )
                    .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.35f), RoundedCornerShape(20.dp))
                    .padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .size(54.dp)
                        .clip(RoundedCornerShape(16.dp))
                        .background(tokens.brandPrimary.copy(alpha = 0.10f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(Icons.Rounded.BarChart, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(28.dp))
                }
                Spacer(modifier = Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(
                        text = "Chương Trình Tài Chính Sen Hồng",
                        color = textMain,
                        fontWeight = FontWeight.Bold,
                        fontSize = 16.sp,
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = "Các chương trình trả góp & tín dụng sẽ được cập nhật tại đây khi có thông báo chính thức.",
                        color = textSub,
                        fontSize = 12.sp,
                        lineHeight = 16.5.sp,
                    )
                }
            }
        }

        item {
            Text(
                text = "Chương Trình Đang Áp Dụng",
                color = textMain,
                fontSize = 17.sp,
                fontWeight = FontWeight.Bold,
            )
        }

        if (installmentDeals.isEmpty()) {
            item {
                PromoEmptyContentHint(
                    tokens = tokens,
                    icon = Icons.Rounded.Description,
                    message = "Chưa có chương trình trả góp nào đang diễn ra.\nVui lòng quay lại sau.",
                )
            }
        } else {
            items(
                items = installmentDeals,
                key = { it.id },
                contentType = { "installment_deal" },
            ) { deal ->
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(20.dp))
                        .background(Color(0xFF0C1E36))
                        .clickable(onClick = onExploreLoan)
                        .padding(16.dp),
                ) {
                    Column {
                        Text(deal.title, color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                        Spacer(modifier = Modifier.height(4.dp))
                        Text(deal.partner, color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp)
                    }
                }
            }
        }
    }
}

// =============================================================================
// TAB 2: SỰ KIỆN & QUÀ TẶNG (khớp 100% _buildSuKienTab)
// =============================================================================
@Composable
private fun PromoSuKienTabContent(
    tokens: SenThemeTokens,
    textMain: Color,
    textSub: Color,
    isLoading: Boolean,
    events: List<PromoEventItem>,
    onJoinEvent: (PromoEventItem) -> Unit,
) {
    val accentLight = lerp(tokens.accentGlow, Color.White, 0.30f)
    val cardSurface = lerp(Color(0xFF0C1E36), tokens.balanceCardColors.firstOrNull() ?: Color(0xFF0052A3), 0.45f).copy(alpha = 0.95f)
    val gradStart = tokens.balanceCardColors.firstOrNull() ?: tokens.brandPrimaryDark

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 16.dp, top = 16.dp, end = 16.dp, bottom = LiquidGlassBottomBarClearance),
        verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        item {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(
                        Brush.linearGradient(
                            listOf(
                                if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.96f),
                                tokens.buttonSecondaryBg,
                            ),
                        ),
                    )
                    .border(1.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.28f), RoundedCornerShape(20.dp))
                    .padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .size(48.dp)
                        .clip(RoundedCornerShape(14.dp))
                        .background(Color.White)
                        .border(0.8.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.28f), RoundedCornerShape(14.dp))
                        .padding(4.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    SenAssetImage(
                        relativePath = "images/service-icons/promo_3d_gift.png",
                        contentDescription = null,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize(),
                    )
                }
                Spacer(modifier = Modifier.width(14.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text("Chương Trình Sen Hồng Bank", color = textMain, fontWeight = FontWeight.Bold, fontSize = 16.sp)
                    Spacer(modifier = Modifier.height(2.dp))
                    Text("Các sự kiện & ưu đãi đang diễn ra từ ngân hàng", color = textSub, fontSize = 12.sp)
                }
            }
        }

        item {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(10.dp))
                        .background(tokens.brandPrimary.copy(alpha = 0.14f))
                        .border(1.dp, tokens.brandPrimary.copy(alpha = 0.25f), RoundedCornerShape(10.dp))
                        .padding(6.dp),
                ) {
                    Icon(Icons.Rounded.AutoAwesome, contentDescription = null, tint = tokens.brandPrimaryText, modifier = Modifier.size(18.dp))
                }
                Spacer(modifier = Modifier.width(8.dp))
                Text("Sự kiện đang diễn ra", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = textMain, modifier = Modifier.weight(1f))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color(0xFF10B981))
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                ) {
                    Text("LIVE", fontSize = 11.sp, fontWeight = FontWeight.Bold, color = Color.White)
                }
            }
        }

        if (isLoading && events.isEmpty()) {
            item {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 32.dp),
                    contentAlignment = Alignment.Center,
                ) {
                    CircularProgressIndicator(color = tokens.brandPrimary)
                }
            }
        } else if (events.isEmpty()) {
            item {
                PromoEmptyContentHint(
                    tokens = tokens,
                    icon = Icons.Rounded.AutoAwesome,
                    message = "Chưa có sự kiện nào đang diễn ra.\nCác chương trình mới sẽ xuất hiện tại đây.",
                )
            }
        } else {
            items(
                items = events,
                key = { it.id },
                contentType = { "promo_event" },
            ) { ev ->
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .shadow(4.dp, RoundedCornerShape(20.dp), ambientColor = tokens.brandPrimary.copy(alpha = 0.22f))
                        .clip(RoundedCornerShape(20.dp))
                        .background(cardSurface)
                        .border(1.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(20.dp))
                        .padding(16.dp),
                ) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .size(44.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(Brush.linearGradient(listOf(gradStart, tokens.brandPrimary))),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = Color.White, modifier = Modifier.size(22.dp))
                        }
                        Spacer(modifier = Modifier.width(12.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Text(ev.title, color = Color.White, fontSize = 14.sp, fontWeight = FontWeight.Bold)
                            Spacer(modifier = Modifier.height(2.dp))
                            Text(ev.date, color = Color.White.copy(alpha = 0.62f), fontSize = 11.5.sp)
                        }
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(accentLight.copy(alpha = 0.20f))
                                .border(1.dp, accentLight, RoundedCornerShape(8.dp))
                                .padding(horizontal = 8.dp, vertical = 3.dp),
                        ) {
                            Text(ev.badge, color = accentLight, fontSize = 10.sp, fontWeight = FontWeight.Bold)
                        }
                    }

                    Spacer(modifier = Modifier.height(12.dp))
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(Color.Black.copy(alpha = 0.25f))
                            .padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = accentLight, modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(8.dp))
                        Text(
                            text = "Phần thưởng: ${ev.reward}",
                            color = accentLight,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.SemiBold,
                        )
                    }

                    Spacer(modifier = Modifier.height(12.dp))
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        horizontalArrangement = Arrangement.SpaceBetween,
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(ev.participants, color = Color.White.copy(alpha = 0.55f), fontSize = 11.sp)
                        Button(
                            onClick = { onJoinEvent(ev) },
                            colors = ButtonDefaults.buttonColors(
                                containerColor = Color.White,
                                contentColor = tokens.brandPrimaryText,
                            ),
                            shape = RoundedCornerShape(8.dp),
                            contentPadding = PaddingValues(horizontal = 14.dp, vertical = 6.dp),
                        ) {
                            Text("Tham gia ngay", fontSize = 11.5.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                }
            }
        }
    }
}

// =============================================================================
// TAB 3: VOUCHER & MÃ ĐÃ LƯU (khớp 100% _buildVoucherTab)
// =============================================================================
@Composable
private fun PromoVoucherTabContent(
    tokens: SenThemeTokens,
    textMain: Color,
    voucherInput: String,
    onVoucherInputChange: (String) -> Unit,
    isApplying: Boolean,
    onApplyCode: () -> Unit,
    myVouchers: List<PromotionDto>,
    apiVouchers: List<PromotionDto>,
    onCopyCode: (String) -> Unit,
) {
    val glowColor = lerp(tokens.accentGlow, Color.White, 0.25f)
    val accentLight = lerp(tokens.accentGlow, Color.White, 0.30f)
    val cardSurface = lerp(Color(0xFF0C1E36), tokens.balanceCardColors.firstOrNull() ?: Color(0xFF0052A3), 0.45f).copy(alpha = 0.95f)

    val popularCodes = remember(apiVouchers, tokens) {
        buildList {
            apiVouchers.forEach { v ->
                add(
                    PopularCodeItem(
                        code = v.code ?: "SENBANK",
                        desc = v.title ?: v.description ?: "Ưu đãi tài khoản",
                        dotColor = tokens.brandPrimary,
                    ),
                )
            }
            addAll(
                listOf(
                    PopularCodeItem("WELCOME100K", "Tặng 100.000đ cho tài khoản mới", tokens.accentGlow),
                    PopularCodeItem("VAYXE0PERCENT", "Gói vay ô tô điện VinFast - Lãi suất 0%", tokens.brandPrimary),
                    PopularCodeItem("NHAPHO52", "Vay mua nhà phố & căn hộ - Lãi suất 5.2%", tokens.brandPrimaryLight),
                    PopularCodeItem("SENBANK9", "Ưu đãi tháng 9 - Giảm 5% mọi giao dịch", tokens.brandPrimary),
                    PopularCodeItem("FRIEND50K", "Giới thiệu bạn bè - Nhận 50.000đ", tokens.accentGlow),
                ),
            )
        }
    }

    val howToSteps = remember {
        listOf(
            Triple(Icons.Rounded.CreditCard, "Mở thẻ tín dụng SenBank", "Nhận ngay gói voucher 2.000.000đ"),
            Triple(Icons.Rounded.DirectionsCar, "Đăng ký vay xe & mua nhà", "Tặng bảo hiểm và phí trước bạ"),
            Triple(Icons.Rounded.Group, "Giới thiệu bạn bè", "Mỗi lượt đăng ký nhận 50.000đ tiền mặt"),
            Triple(Icons.Rounded.AccountTree, "Tham gia vòng quay may mắn", "Cơ hội trúng iPhone 16 Pro"),
        )
    }

    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(start = 16.dp, top = 16.dp, end = 16.dp, bottom = LiquidGlassBottomBarClearance),
    ) {
        // Redeem Gift Code Box
        item {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .shadow(4.dp, RoundedCornerShape(20.dp), ambientColor = tokens.brandPrimary.copy(alpha = 0.18f))
                    .clip(RoundedCornerShape(20.dp))
                    .background(cardSurface)
                    .border(1.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(20.dp))
                    .padding(18.dp),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Rounded.CardGiftcard, contentDescription = null, tint = glowColor, modifier = Modifier.size(24.dp))
                    Spacer(modifier = Modifier.width(10.dp))
                    Text("Nhập Mã Ưu Đãi Độc Quyền", color = Color.White, fontSize = 16.sp, fontWeight = FontWeight.Bold)
                }
                Spacer(modifier = Modifier.height(6.dp))
                Text("Bạn có mã quà tặng từ đối tác hoặc chương trình tri ân?", color = Color.White.copy(alpha = 0.72f), fontSize = 12.sp)
                Spacer(modifier = Modifier.height(14.dp))

                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(Color.Black.copy(alpha = 0.30f))
                        .border(1.dp, Color.White.copy(alpha = 0.20f), RoundedCornerShape(14.dp))
                        .padding(horizontal = 14.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.ConfirmationNumber, contentDescription = null, tint = glowColor, modifier = Modifier.size(20.dp))
                    Spacer(modifier = Modifier.width(10.dp))
                    Box(modifier = Modifier.weight(1f)) {
                        if (voucherInput.isEmpty()) {
                            Text("Nhập mã: SENBANK2026...", color = Color.White.copy(alpha = 0.38f), fontSize = 13.sp)
                        }
                        BasicTextField(
                            value = voucherInput,
                            onValueChange = { onVoucherInputChange(it.uppercase()) },
                            singleLine = true,
                            keyboardOptions = KeyboardOptions(capitalization = KeyboardCapitalization.Characters),
                            textStyle = TextStyle(
                                color = Color.White,
                                fontWeight = FontWeight.Bold,
                                letterSpacing = 1.sp,
                                fontSize = 14.sp,
                            ),
                            cursorBrush = SolidColor(glowColor),
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(vertical = 8.dp),
                        )
                    }
                    Button(
                        onClick = onApplyCode,
                        enabled = !isApplying && voucherInput.isNotBlank(),
                        colors = ButtonDefaults.buttonColors(
                            containerColor = Color.White,
                            contentColor = tokens.brandPrimaryText,
                        ),
                        shape = RoundedCornerShape(10.dp),
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 8.dp),
                    ) {
                        if (isApplying) {
                            CircularProgressIndicator(modifier = Modifier.size(14.dp), strokeWidth = 2.dp, color = tokens.brandPrimaryText)
                        } else {
                            Text("Áp dụng", fontWeight = FontWeight.Bold, fontSize = 13.sp)
                        }
                    }
                }
            }
            Spacer(modifier = Modifier.height(24.dp))
            Text("Voucher của tôi (${myVouchers.size})", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = textMain)
            Spacer(modifier = Modifier.height(10.dp))
            if (myVouchers.isEmpty()) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(cardSurface)
                        .border(1.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(16.dp))
                        .padding(14.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(Icons.Rounded.ConfirmationNumber, contentDescription = null, tint = accentLight, modifier = Modifier.size(18.dp))
                    Spacer(modifier = Modifier.width(10.dp))
                    Text(
                        "Bạn chưa có voucher cá nhân nào. Nhập mã hoặc nhận ưu đãi từ chương trình Sen Hồng.",
                        color = Color.White.copy(alpha = 0.70f),
                        fontSize = 12.sp,
                    )
                }
            }
        }

        if (myVouchers.isNotEmpty()) {
            itemsIndexed(
                items = myVouchers,
                key = { i, v -> "my_voucher_${v.id}_$i" },
                contentType = { _, _ -> "my_voucher" },
            ) { _, v ->
                val vCode = v.code?.takeIf { it.isNotBlank() } ?: v.id.take(10).uppercase()
                val vTitle = v.title ?: v.name ?: "Voucher Sen Hồng"
                val vDesc = buildString {
                    append(v.description ?: "Áp dụng cho giao dịch hợp lệ")
                    val exp = v.validUntil ?: v.expiryDate
                    if (!exp.isNullOrBlank()) append(" · HSD: ${exp.take(10)}")
                }
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(bottom = 10.dp)
                        .shadow(3.dp, RoundedCornerShape(16.dp), ambientColor = tokens.brandPrimary.copy(alpha = 0.16f))
                        .clip(RoundedCornerShape(16.dp))
                        .background(cardSurface)
                        .border(1.dp, glowColor.copy(alpha = 0.30f), RoundedCornerShape(16.dp))
                        .padding(horizontal = 16.dp, vertical = 12.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = Modifier
                            .size(36.dp)
                            .clip(RoundedCornerShape(10.dp))
                            .background(glowColor.copy(alpha = 0.18f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(Icons.Rounded.ConfirmationNumber, contentDescription = null, tint = accentLight, modifier = Modifier.size(18.dp))
                    }
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(vTitle, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.5.sp)
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(vCode, color = accentLight, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, fontSize = 12.sp)
                        Spacer(modifier = Modifier.height(2.dp))
                        Text(vDesc, color = Color.White.copy(alpha = 0.68f), fontSize = 11.sp)
                    }
                    TextButton(onClick = {
                        onVoucherInputChange(vCode)
                        onCopyCode(vCode)
                    }) {
                        Text("Dùng", color = accentLight, fontWeight = FontWeight.Bold, fontSize = 12.5.sp)
                    }
                }
            }
        }

        item {
            Spacer(modifier = Modifier.height(14.dp))
            Text("Mã phổ biến hôm nay", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = textMain)
            Spacer(modifier = Modifier.height(12.dp))
        }

        // Popular voucher codes
        itemsIndexed(
            items = popularCodes,
            key = { i, c -> "${c.code}_$i" },
            contentType = { _, _ -> "popular_code" },
        ) { _, c ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 10.dp)
                    .shadow(3.dp, RoundedCornerShape(16.dp), ambientColor = tokens.brandPrimary.copy(alpha = 0.16f))
                    .clip(RoundedCornerShape(16.dp))
                    .background(cardSurface)
                    .border(1.dp, Color.White.copy(alpha = 0.18f), RoundedCornerShape(16.dp))
                    .padding(horizontal = 16.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .size(8.dp)
                        .clip(CircleShape)
                        .background(c.dotColor),
                )
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(c.code, color = accentLight, fontWeight = FontWeight.Bold, letterSpacing = 1.sp, fontSize = 13.5.sp)
                    Spacer(modifier = Modifier.height(2.dp))
                    Text(c.desc, color = Color.White.copy(alpha = 0.72f), fontSize = 11.5.sp)
                }
                IconButton(onClick = { onCopyCode(c.code) }) {
                    Icon(Icons.Rounded.ContentCopy, contentDescription = "Sao chép", tint = accentLight, modifier = Modifier.size(18.dp))
                }
            }
        }

        // Cách nhận mã ưu đãi
        item {
            Spacer(modifier = Modifier.height(14.dp))
            Text("Cách nhận mã ưu đãi", fontSize = 16.sp, fontWeight = FontWeight.Bold, color = textMain)
            Spacer(modifier = Modifier.height(12.dp))
        }

        items(
            items = howToSteps,
            key = { (_, title, _) -> title },
            contentType = { "how_to_step" },
        ) { (icon, title, desc) ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(bottom = 10.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(cardSurface)
                    .border(1.dp, Color.White.copy(alpha = 0.14f), RoundedCornerShape(16.dp))
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .size(40.dp)
                        .clip(RoundedCornerShape(12.dp))
                        .background(tokens.accentGlow.copy(alpha = 0.18f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(icon, contentDescription = null, tint = accentLight, modifier = Modifier.size(20.dp))
                }
                Spacer(modifier = Modifier.width(12.dp))
                Column(modifier = Modifier.weight(1f)) {
                    Text(title, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 13.sp)
                    Spacer(modifier = Modifier.height(2.dp))
                    Text(desc, color = Color.White.copy(alpha = 0.62f), fontSize = 11.5.sp)
                }
            }
        }
    }
}

@Composable
private fun FlashDealCountdownPill(
    bgColor: Color,
    textColor: Color,
) {
    // Tách ticker 1s thành composable nhỏ riêng để đếm ngược không làm recompose cả màn hình Promotions.
    var remainingSeconds by remember { mutableIntStateOf(2 * 3600 + 45 * 60 + 18) }
    LaunchedEffect(Unit) {
        while (remainingSeconds > 0) {
            delay(1000L)
            remainingSeconds--
        }
    }
    val hrs = remainingSeconds / 3600
    val mins = (remainingSeconds % 3600) / 60
    val secs = remainingSeconds % 60
    val countdownText = "%02d:%02d:%02d".format(hrs, mins, secs)

    Box(
        modifier = Modifier
            .clip(RoundedCornerShape(8.dp))
            .background(bgColor)
            .padding(horizontal = 9.dp, vertical = 4.dp),
    ) {
        Text(
            text = countdownText,
            fontSize = 11.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 0.5.sp,
            style = TextStyle(fontFeatureSettings = "tnum"),
            color = textColor,
        )
    }
}

@Composable
private fun PromoHeroPagerDots(
    pagerState: PagerState,
    pageCount: Int,
    activeColor: Color,
    inactiveColor: Color,
) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.Center,
    ) {
        val currentPage = pagerState.currentPage
        for (idx in 0 until pageCount) {
            val active = idx == currentPage
            val width by animateDpAsState(
                targetValue = if (active) 22.dp else 6.dp,
                animationSpec = tween(300),
                label = "hero_dot_$idx",
            )
            Box(
                modifier = Modifier
                    .padding(horizontal = 3.dp)
                    .width(width)
                    .height(4.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(if (active) activeColor else inactiveColor),
            )
        }
    }
}

@Composable
private fun PromoEmptyContentHint(
    tokens: SenThemeTokens,
    icon: ImageVector,
    message: String,
) {
    val bg = lerp(Color(0xFF0C1E36), tokens.balanceCardColors.firstOrNull() ?: Color(0xFF0052A3), 0.45f).copy(alpha = 0.95f)
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(20.dp))
            .background(bg)
            .border(1.dp, Color.White.copy(alpha = 0.12f), RoundedCornerShape(20.dp))
            .padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(icon, contentDescription = null, tint = Color.White.copy(alpha = 0.24f), modifier = Modifier.size(40.dp))
        Spacer(modifier = Modifier.height(10.dp))
        Text(
            text = message,
            textAlign = TextAlign.Center,
            color = Color.White.copy(alpha = 0.55f),
            fontSize = 13.sp,
            lineHeight = 19.5.sp,
        )
    }
}
