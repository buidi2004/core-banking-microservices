package com.senhong.bank.nativeapp.feature.home

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.PullToRefreshDefaults
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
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
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.util.packInts
import androidx.compose.ui.util.unpackInt1
import androidx.compose.ui.util.unpackInt2
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.airbnb.lottie.compose.LottieAnimation
import com.airbnb.lottie.compose.LottieCompositionSpec
import com.airbnb.lottie.compose.rememberLottieComposition
import com.senhong.bank.core.data.repository.UserSession
import com.senhong.bank.core.designsystem.components.AnimatedServiceIcon
import com.senhong.bank.core.designsystem.components.AppMotionTokens
import com.senhong.bank.core.designsystem.components.LiquidGlassSurface
import com.senhong.bank.core.designsystem.components.ServiceIconMotion
import com.senhong.bank.core.designsystem.components.SoftStaggerEntrance
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.core.model.TransactionEntity
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import java.math.BigDecimal
import java.time.ZoneId
import java.time.format.DateTimeFormatter

private val TX_DATE_FORMATTER = DateTimeFormatter.ofPattern("dd/MM · HH:mm")
    .withZone(ZoneId.systemDefault())

private data class HomeServiceSpec(
    val label: String,
    val route: String,
    val surface: Color,
    val artPath: String,
    val motion: ServiceIconMotion,
)

private val QUICK_SERVICES = listOf(
    HomeServiceSpec("Chuyển tiền", "/transfer", Color(0xFFDDF7FB), SenMediaPaths.ICON_TRANSFER, ServiceIconMotion.TILT_RIGHT),
    HomeServiceSpec("Nạp ĐT", "/bills/phone-recharge", Color(0xFFE0FAF5), SenMediaPaths.ICON_PHONE_TOPUP, ServiceIconMotion.PULSE_POP),
    HomeServiceSpec("Điện nước", "/bills", Color(0xFFDDF8F8), SenMediaPaths.ICON_BILL_PAYMENT, ServiceIconMotion.BOUNCE_LIFT),
    HomeServiceSpec("Tiết kiệm", "/bills/savings", Color(0xFFE9F1FF), SenMediaPaths.ICON_SAVINGS, ServiceIconMotion.COIN_SPIN),
    HomeServiceSpec("Vay nhanh", "/bills/quick-loan", Color(0xFFE0F9EE), SenMediaPaths.ICON_QUICK_LOAN, ServiceIconMotion.FLIGHT_TAKEOFF),
    HomeServiceSpec("Vietlott", "/bills/lottery", Color(0xFFEAF2FF), SenMediaPaths.ICON_VIETLOTT, ServiceIconMotion.COIN_SPIN),
)

private val LIFESTYLE_SERVICES = listOf(
    HomeServiceSpec("Vua xổ số", "/vua-xo-so", Color.White, SenMediaPaths.ICON_VUA_XO_SO, ServiceIconMotion.COIN_SPIN),
    HomeServiceSpec("Vé số\nVietlott", "/vietlott", Color.White, SenMediaPaths.ICON_VIETLOTT_TILE, ServiceIconMotion.COIN_SPIN),
    HomeServiceSpec("Data 4G\nNạp tiền", "/data-topup", Color.White, SenMediaPaths.ICON_DATA_4G, ServiceIconMotion.PULSE_POP),
    HomeServiceSpec("Vé máy bay\nSố", "/digital-flight", Color.White, SenMediaPaths.ICON_DIGITAL_FLIGHT, ServiceIconMotion.FLIGHT_TAKEOFF),
    HomeServiceSpec("Vé máy bay", "/imedia-flight", Color.White, SenMediaPaths.ICON_FLIGHT, ServiceIconMotion.FLIGHT_TAKEOFF),
    HomeServiceSpec("Data 4G/Thẻ\ngame", "/game-cards", Color.White, SenMediaPaths.ICON_GAME_CARD, ServiceIconMotion.TILT_RIGHT),
    HomeServiceSpec("Vận số", "/van-so", Color.White, SenMediaPaths.ICON_VAN_SO, ServiceIconMotion.COIN_SPIN),
    HomeServiceSpec("Xem thêm\ndịch vụ", "/all-services", Color.White, SenMediaPaths.ICON_MORE_SERVICES, ServiceIconMotion.BOUNCE_LIFT),
)

private fun resolveQuickServiceSurface(base: Color, tokens: SenThemeTokens): Color {
    if (tokens.isDark) {
        return lerp(Color(0xE0140E11), tokens.buttonSecondaryBg, 0.35f)
    }
    if (tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID) return base
    return lerp(base, tokens.buttonSecondaryBg, 0.82f)
}

/**
 * Trang chủ Android Native đồng bộ 1-1 với `mobile/lib/presentation/screens/home/home_screen.dart`:
 * 1. `VietnamHeroHeader` (300dp + statusBar) với ảnh mờ dần đáy (`DstIn`) + Bento Quick Services
 *    gối -24dp lên đáy hero (2 thẻ lớn + 4 ô vuông bo tròn 28dp có hiệu ứng stagger, press spring, semantic micro-motion & specular gleam).
 * 2. `CurvedPromoCarousel` tải campaign thực từ Backend `/promotions/campaigns` (auto-play, enlarge 0.28, overlay dots).
 * 3. Section `Mua sắm - Giải trí - Đầu tư` + `Xem tất cả >` + lưới 4×2 8 icon 3D có nền plate & animation.
 * 4. `DiagonalSlantedPromoBanner` ghép ảnh chéo + sóng nền + CTA.
 * 5. Thanh công cụ thông minh `SenHongSmartHeaderBar` (`BorderBeamBox` + `AnimatedHintTicker`) tự trượt xuống khi cuộn xuống >80dp và tự ẩn khi cuộn lên.
 * 6. Nút cuộn về đầu trang + `ChatbotLottieAvatar` nổi góc phải + `HomePromoPopupDialog` khi mới vào + `SmartSearchBottomSheet`.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun HomeScreen(
    session: UserSession,
    state: HomeUiState,
    localAvatarDataUri: String = "",
    hideBalance: Boolean,
    heroBannerId: String = "tropical_beach",
    customHeroBannerPath: String? = null,
    onToggleHideBalance: () -> Unit,
    onRefresh: () -> Unit,
    onNavigateRoute: (String) -> Unit,
    onOpenMoreTab: () -> Unit,
    onMarkPromoPopupShown: () -> Unit,
    onSelectTransaction: (TransactionEntity) -> Unit = {},
    @Suppress("UNUSED_PARAMETER") onDismissBanner: () -> Unit = {},
    autoScrollActive: Boolean = true,
) {
    val tokens = SenTheme.tokens
    val density = LocalDensity.current
    val haptics = LocalHapticFeedback.current
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    val pullState = rememberPullToRefreshState()

    var showSearchSheet by rememberSaveable { mutableStateOf(false) }
    var showPromoPopup by remember { mutableStateOf(false) }
    var isFloatingBarVisible by remember { mutableStateOf(false) }

    val heroHeight = rememberHeroHeaderHeight()
    val bottomInset = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding()
    val hideThresholdPx = with(density) { 80.dp.toPx() }
    val scrollTopThresholdPx = with(density) { 300.dp.toPx() }

    // Theo dõi chính xác quy tắc cuộn của Flutter HomeScreen:
    // - offset <= 80dp -> ẩn floating bar
    // - vuốt ngón tay để cuộn xuống (delta > 0) -> hiện floating bar
    // - vuốt ngược về đỉnh (delta < 0) -> ẩn floating bar
    var prevScrollEstimate by remember { mutableIntStateOf(0) }
    LaunchedEffect(listState) {
        snapshotFlow {
            // Đóng gói 2 Int thành primitive Long (packInts) để tránh cấp phát Pair trên mỗi frame cuộn.
            packInts(listState.firstVisibleItemIndex, listState.firstVisibleItemScrollOffset)
        }.collect { packed ->
            val index = unpackInt1(packed)
            val offset = unpackInt2(packed)
            val estimate = if (index == 0) offset else (offset + index * 900)
            val delta = estimate - prevScrollEstimate
            prevScrollEstimate = estimate
            if (index == 0 && offset <= hideThresholdPx) {
                isFloatingBarVisible = false
            } else if (delta > 6) {
                isFloatingBarVisible = true
            } else if (delta < -6) {
                isFloatingBarVisible = false
            }
        }
    }

    val showScrollToTop by remember {
        derivedStateOf {
            listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > scrollTopThresholdPx
        }
    }

    // Tự bật popup Du lịch Việt Nam sau 350ms ở lần đầu vào Trang chủ (khớp _schedulePromoPopupIfNeeded)
    LaunchedEffect(state.hasShownPromoPopup) {
        if (!state.hasShownPromoPopup) {
            delay(350L)
            onMarkPromoPopupShown()
            showPromoPopup = true
        }
    }

    val chatbotComposition by rememberLottieComposition(
        LottieCompositionSpec.Asset("senhong/icons/chatbot_hello.json"),
    )

    Box(modifier = Modifier.fillMaxSize()) {
        PullToRefreshBox(
            isRefreshing = state.isRefreshing,
            onRefresh = onRefresh,
            state = pullState,
            indicator = {
                PullToRefreshDefaults.Indicator(
                    state = pullState,
                    isRefreshing = state.isRefreshing,
                    color = tokens.brandPrimary,
                    modifier = Modifier.align(Alignment.TopCenter),
                )
            },
            modifier = Modifier.fillMaxSize(),
        ) {
            LazyColumn(
                state = listState,
                modifier = Modifier.fillMaxSize(),
            ) {
                // 1+2. VietnamHeroHeader + Bento Dịch vụ nổi bật gối -24dp lên đáy hero (khớp 1-1 SliverToBoxAdapter Stack)
                item(key = "hero_and_quick_services", contentType = "hero_and_services") {
                    val wallet = state.wallet
                    val displayName = state.displayName.ifBlank { session.fullName }
                    val accountNumber = state.accountNumber.ifBlank {
                        wallet?.accountNumber ?: session.phoneNumber
                    }

                    Box(modifier = Modifier.fillMaxWidth()) {
                        VietnamHeroHeader(
                            balance = wallet?.availableBalance ?: BigDecimal.ZERO,
                            overdraftLimit = wallet?.overdraftLimit ?: BigDecimal.ZERO,
                            isHidden = hideBalance,
                            isBalanceLoading = state.isLoading && wallet == null,
                            displayName = displayName,
                            accountNumber = accountNumber,
                            avatarUrl = localAvatarDataUri.takeIf { it.isNotBlank() } ?: state.avatarUrl,
                            unreadCount = state.unreadNotifCount,
                            onToggleVisibility = onToggleHideBalance,
                            onNotificationTap = { onNavigateRoute("/notifications") },
                            onSearchTap = { showSearchSheet = true },
                            onProfileTap = { onNavigateRoute("/profile") },
                            onPremierTap = { onNavigateRoute("my_qr") },
                            heroBannerId = heroBannerId,
                            customHeroBannerPath = customHeroBannerPath,
                        )

                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(
                                    start = 16.dp,
                                    top = (heroHeight - 24.dp).coerceAtLeast(0.dp),
                                    end = 16.dp,
                                    bottom = 10.dp,
                                ),
                        ) {
                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(10.dp),
                            ) {
                                FeaturedServiceCard(
                                    spec = QUICK_SERVICES[0],
                                    index = 0,
                                    onClick = { onNavigateRoute(QUICK_SERVICES[0].route) },
                                    modifier = Modifier.weight(1f),
                                )
                                FeaturedServiceCard(
                                    spec = QUICK_SERVICES[1],
                                    index = 1,
                                    onClick = { onNavigateRoute(QUICK_SERVICES[1].route) },
                                    modifier = Modifier.weight(1f),
                                )
                            }

                            Spacer(modifier = Modifier.height(10.dp))

                            Row(
                                modifier = Modifier.fillMaxWidth(),
                                horizontalArrangement = Arrangement.spacedBy(10.dp),
                            ) {
                                QUICK_SERVICES.drop(2).forEachIndexed { idx, item ->
                                    QuickServiceTile(
                                        spec = item,
                                        index = idx,
                                        onClick = { onNavigateRoute(item.route) },
                                        modifier = Modifier.weight(1f),
                                    )
                                }
                            }
                        }
                    }
                }

                // 3. Banner Promotion đầu tiên (CurvedPromoBanner Carousel từ /promotions/campaigns)
                item(key = "promo_carousel", contentType = "promo_carousel") {
                    CurvedPromoCarousel(
                        promos = state.carouselPromos,
                        isLoading = state.isLoadingCampaigns,
                        onPromoTap = { promo -> onNavigateRoute(promo.route) },
                        modifier = Modifier.padding(top = 8.dp, bottom = 2.dp),
                        autoScrollActive = autoScrollActive,
                    )
                }

                // 4. Cụm 8 biểu tượng dịch vụ "Mua sắm - Giải trí - Đầu tư"
                item(key = "lifestyle_services", contentType = "lifestyle_services") {
                    LifestyleServicesSection(
                        onSeeAllClick = { onNavigateRoute("/all-services") },
                        onItemClick = { item -> onNavigateRoute(item.route) },
                    )
                }

                // 5. Bottom Diagonal Slanted Promo Banner thứ hai
                item(key = "diagonal_slanted_banner", contentType = "slanted_banner") {
                    DiagonalSlantedPromoBanner(
                        slantedPromo = state.slantedPromo,
                        onTap = {
                            onNavigateRoute(state.slantedPromo?.route ?: "/promotions")
                        },
                        modifier = Modifier.padding(start = 20.dp, top = 8.dp, end = 20.dp, bottom = 16.dp),
                    )
                }

                // 6. Đệm khoảng trống đáy bảo toàn không bị che khuất bởi Floating Liquid Glass Bottom Bar
                item(key = "bottom_bar_clearance", contentType = "spacer") {
                    Spacer(modifier = Modifier.height(110.dp + bottomInset))
                }
            }
        }

        // Thanh công cụ thông minh tự động trượt xuống khi vuốt xuống & trượt lên ẩn đi khi cuộn ngược
        AnimatedVisibility(
            visible = isFloatingBarVisible,
            enter = slideInVertically(
                animationSpec = tween(durationMillis = 260, easing = AppMotionTokens.SilkCubic),
                initialOffsetY = { -it },
            ) + fadeIn(tween(180)),
            exit = slideOutVertically(
                animationSpec = tween(durationMillis = 240, easing = AppMotionTokens.ExitCubic),
                targetOffsetY = { -it },
            ) + fadeOut(tween(150)),
            modifier = Modifier.align(Alignment.TopCenter),
        ) {
            SenHongSmartHeaderBar(
                hasUnreadNotification = state.unreadNotifCount > 0,
                visible = isFloatingBarVisible,
                onSearchTap = { showSearchSheet = true },
                onNotificationTap = { onNavigateRoute("/notifications") },
                onMenuTap = onOpenMoreTab,
            )
        }

        // Nút scroll-to-top + Floating AI Assistant Lottie Widget (khớp 1-1 vị trí & kích thước 86dp + chấm xanh online)
        Column(
            modifier = Modifier
                .align(Alignment.BottomEnd)
                .padding(end = 16.dp, bottom = 110.dp + bottomInset),
            horizontalAlignment = Alignment.End,
        ) {
            AnimatedVisibility(
                visible = showScrollToTop,
                enter = fadeIn(tween(150, easing = AppMotionTokens.SilkCubic)) +
                    scaleIn(initialScale = 0.85f, animationSpec = tween(150, easing = AppMotionTokens.SilkCubic)),
                exit = fadeOut(tween(150, easing = AppMotionTokens.ExitCubic)) +
                    scaleOut(targetScale = 0.85f, animationSpec = tween(150, easing = AppMotionTokens.ExitCubic)),
            ) {
                Column(horizontalAlignment = Alignment.End) {
                    Box(
                        modifier = Modifier
                            .size(40.dp)
                            .shadow(6.dp, RoundedCornerShape(16.dp))
                            .clip(RoundedCornerShape(16.dp))
                            .background(tokens.buttonPrimaryBg.copy(alpha = 0.92f))
                            .clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                                scope.launch { listState.animateScrollToItem(0) }
                            },
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.KeyboardArrowUp,
                            contentDescription = "Lên đầu trang",
                            tint = tokens.buttonPrimaryFg,
                            modifier = Modifier.size(22.dp),
                        )
                    }
                    Spacer(modifier = Modifier.height(10.dp))
                }
            }

            Box(
                modifier = Modifier
                    .size(86.dp)
                    .softPressScale(pressedScale = 0.92f, springSpec = AppMotionTokens.BouncySpring)
                    .clip(CircleShape)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onNavigateRoute("/support/live-chat")
                    },
                contentAlignment = Alignment.Center,
            ) {
                if (chatbotComposition != null) {
                    LottieAnimation(
                        composition = chatbotComposition,
                        iterations = 1,
                        modifier = Modifier.size(84.dp),
                    )
                } else {
                    SenAssetImage(
                        relativePath = "icons/ai_assistant_ghost.png",
                        contentDescription = "Trợ lý AI Sen Hồng 24/7",
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.size(66.dp),
                    )
                }

                // Online green indicator dot (top: 8, right: 12) matching Flutter
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = (-12).dp, y = 8.dp)
                        .size(14.dp)
                        .shadow(4.dp, CircleShape)
                        .clip(CircleShape)
                        .background(Color(0xFF10B981))
                        .border(2.2.dp, Color.White, CircleShape),
                )
            }
        }
    }

    if (showPromoPopup) {
        HomePromoPopupDialog(
            onDismiss = { showPromoPopup = false },
            onActionTap = {
                showPromoPopup = false
                onNavigateRoute("/imedia-flight")
            },
        )
    }

    if (showSearchSheet) {
        SmartSearchBottomSheet(
            onDismiss = { showSearchSheet = false },
            onNavigateRoute = onNavigateRoute,
        )
    }
}

@Composable
private fun QuickServiceCardShell(
    spec: HomeServiceSpec,
    entranceIndex: Int,
    pressedScale: Float,
    shadowElevationDp: Float,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    heightDp: Float? = null,
    content: @Composable () -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val isDefaultTheme = !tokens.isDark && tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID
    val surfaceColor = resolveQuickServiceSurface(spec.surface, tokens)
    val borderColor = when {
        tokens.isDark -> Color.White.copy(alpha = 0.16f)
        isDefaultTheme -> Color.White.copy(alpha = 0.95f)
        else -> lerp(Color.White, tokens.buttonOutlinedBorder, 0.25f)
    }
    val shadowColor = when {
        tokens.isDark -> tokens.brandPrimary.copy(alpha = 0.22f)
        isDefaultTheme -> Color(0xFF17324D).copy(alpha = 0.10f)
        else -> tokens.brandPrimaryDark.copy(alpha = 0.12f)
    }
    val shape = RoundedCornerShape(28.dp)

    SoftStaggerEntrance(
        index = entranceIndex,
        slideOffset = 10.dp,
        modifier = modifier,
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .then(if (heightDp != null) Modifier.height(heightDp.dp) else Modifier)
                .softPressScale(pressedScale = pressedScale)
                .shadow(
                    elevation = shadowElevationDp.dp,
                    shape = shape,
                    ambientColor = shadowColor,
                    spotColor = shadowColor,
                )
                .clip(shape)
                .background(surfaceColor)
                .border(1.2.dp, borderColor, shape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onClick()
                },
        ) {
            content()
        }
    }
}

@Composable
private fun FeaturedServiceCard(
    spec: HomeServiceSpec,
    index: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    QuickServiceCardShell(
        spec = spec,
        entranceIndex = index,
        pressedScale = 0.965f,
        shadowElevationDp = 10f,
        heightDp = 116f,
        onClick = onClick,
        modifier = modifier,
    ) {
        Box(modifier = Modifier.fillMaxSize()) {
            Text(
                text = spec.label,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                fontFamily = BeVietnamProFontFamily,
                fontSize = 15.sp,
                fontWeight = FontWeight.SemiBold,
                color = tokens.textPrimary,
                modifier = Modifier
                    .align(Alignment.TopStart)
                    .padding(start = 14.dp, top = 14.dp, end = 68.dp),
            )
            AnimatedServiceIcon(
                motion = spec.motion,
                entranceGleam = true,
                entranceGleamDelayMs = index * 110,
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(end = 6.dp, bottom = 1.dp)
                    .size(88.dp),
            ) {
                SenAssetImage(
                    relativePath = spec.artPath,
                    contentDescription = spec.label,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.size(88.dp),
                    maxWidthPx = 256,
                    maxHeightPx = 256,
                )
            }
        }
    }
}

@Composable
private fun QuickServiceTile(
    spec: HomeServiceSpec,
    index: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    QuickServiceCardShell(
        spec = spec,
        entranceIndex = index + 2,
        pressedScale = 0.955f,
        shadowElevationDp = 8f,
        heightDp = 104f,
        onClick = onClick,
        modifier = modifier,
    ) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .padding(horizontal = 4.dp, vertical = 6.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Center,
        ) {
            AnimatedServiceIcon(
                motion = spec.motion,
                modifier = Modifier.size(48.dp),
            ) {
                SenAssetImage(
                    relativePath = spec.artPath,
                    contentDescription = spec.label,
                    contentScale = ContentScale.Fit,
                    modifier = Modifier.size(48.dp),
                    maxWidthPx = 256,
                    maxHeightPx = 256,
                )
            }
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = spec.label,
                textAlign = TextAlign.Center,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                fontFamily = BeVietnamProFontFamily,
                fontSize = 12.sp,
                fontWeight = FontWeight.SemiBold,
                color = if (tokens.isDark) Color.White else Color(0xFF061F42),
            )
        }
    }
}

@Composable
private fun LifestyleServicesSection(
    onSeeAllClick: () -> Unit,
    onItemClick: (HomeServiceSpec) -> Unit,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(start = 20.dp, top = 6.dp, end = 20.dp, bottom = 14.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = "Mua sắm - Giải trí - Đầu tư",
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                fontFamily = BeVietnamProFontFamily,
                fontWeight = FontWeight.Bold,
                fontSize = 16.sp,
                letterSpacing = (-0.2).sp,
                color = if (tokens.isDark) Color.White else Color(0xFF1E293B),
                modifier = Modifier.weight(1f),
            )
            Spacer(modifier = Modifier.width(8.dp))
            Row(
                modifier = Modifier
                    .defaultMinSize(minWidth = 44.dp, minHeight = 44.dp)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onSeeAllClick()
                    },
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.End,
            ) {
                Text(
                    text = "Xem tất cả",
                    fontFamily = BeVietnamProFontFamily,
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 12.sp,
                    color = tokens.brandPrimaryText,
                )
                Spacer(modifier = Modifier.width(2.dp))
                Icon(
                    imageVector = Icons.Rounded.ChevronRight,
                    contentDescription = null,
                    tint = tokens.brandPrimaryText,
                    modifier = Modifier.size(14.dp),
                )
            }
        }

        Spacer(modifier = Modifier.height(10.dp))

        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            LIFESTYLE_SERVICES.chunked(4).forEach { rowItems ->
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    rowItems.forEachIndexed { idx, item ->
                        LifestyleServiceItem(
                            spec = item,
                            index = idx,
                            onClick = { onItemClick(item) },
                            modifier = Modifier.weight(1f),
                        )
                    }
                }
            }
        }
    }
}

@Composable
private fun LifestyleServiceItem(
    spec: HomeServiceSpec,
    index: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val isDefaultTheme = tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID
    val haptics = LocalHapticFeedback.current
    val plateColor = when {
        tokens.isDark -> tokens.tileIconPlate
        isDefaultTheme -> Color(0xFFF7F9FC)
        else -> lerp(Color(0xFFF7F9FC), tokens.buttonSecondaryBg, 0.50f)
    }
    val plateBorder = when {
        tokens.isDark -> tokens.tileIconBorder
        isDefaultTheme -> Color(0xFFE8EDF3)
        else -> lerp(Color(0xFFE8EDF3), tokens.buttonOutlinedBorder, 0.24f)
    }

    SoftStaggerEntrance(
        index = index % 4,
        slideOffset = 8.dp,
        modifier = modifier,
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .height(98.dp)
                .softPressScale(pressedScale = 0.93f, springSpec = AppMotionTokens.BouncySpring)
                .clip(RoundedCornerShape(18.dp))
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onClick()
                }
                .padding(horizontal = 1.dp, vertical = 2.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.Top,
        ) {
            Box(
                modifier = Modifier
                    .size(54.dp)
                    .clip(RoundedCornerShape(17.dp))
                    .background(plateColor)
                    .border(1.dp, plateBorder, RoundedCornerShape(17.dp))
                    .padding(5.dp),
                contentAlignment = Alignment.Center,
            ) {
                AnimatedServiceIcon(
                    motion = spec.motion,
                    entranceGleam = false,
                    modifier = Modifier.fillMaxSize(),
                ) {
                    SenAssetImage(
                        relativePath = spec.artPath,
                        contentDescription = spec.label,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.fillMaxSize(),
                        maxWidthPx = 256,
                        maxHeightPx = 256,
                    )
                }
            }

            Spacer(modifier = Modifier.height(5.dp))

            Box(
                modifier = Modifier.height(28.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = spec.label,
                    textAlign = TextAlign.Center,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 11.5.sp,
                    fontWeight = FontWeight.SemiBold,
                    lineHeight = 13.3.sp,
                    color = if (tokens.isDark) Color.White else Color(0xFF1E293B),
                )
            }
        }
    }
}

/**
 * Thẻ dòng giao dịch dùng chung cho `TransactionHistoryScreen`.
 */
@Composable
fun TransactionRowCard(
    tx: TransactionEntity,
    modifier: Modifier = Modifier,
    onClick: () -> Unit = {},
) {
    val tokens = SenTheme.tokens
    val isCredit = tx.type.contains("IN", ignoreCase = true) ||
        tx.type.contains("CREDIT", ignoreCase = true) ||
        tx.type.contains("DEPOSIT", ignoreCase = true)

    LiquidGlassSurface(
        modifier = modifier
            .fillMaxWidth()
            .clickable(onClick = onClick),
        shape = RoundedCornerShape(20.dp),
    ) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 14.dp, vertical = 12.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                modifier = Modifier
                    .size(44.dp)
                    .clip(RoundedCornerShape(12.dp))
                    .background(
                        if (isCredit) Color(0xFFD1FAE5) else tokens.buttonSecondaryBg,
                    ),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = if (isCredit) "↓" else "↑",
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold,
                    color = if (isCredit) Color(0xFF059669) else tokens.brandPrimary,
                )
            }
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                Text(
                    text = tx.counterpartyName
                        ?: tx.description?.takeIf { it.isNotBlank() }
                        ?: if (isCredit) "Nhận tiền" else "Chuyển tiền",
                    style = MaterialTheme.typography.bodyMedium.copy(fontWeight = FontWeight.Bold),
                    color = tokens.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                if (!tx.description.isNullOrBlank()) {
                    Text(
                        text = tx.description.orEmpty(),
                        style = MaterialTheme.typography.labelSmall,
                        color = tokens.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                Text(
                    text = TX_DATE_FORMATTER.format(tx.createdAt),
                    style = MaterialTheme.typography.labelSmall,
                    color = tokens.textSecondary.copy(alpha = 0.8f),
                )
            }
            Column(horizontalAlignment = Alignment.End, verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    text = MoneyFormatter.formatSignedVnd(tx.amount, isCredit = isCredit),
                    style = MaterialTheme.typography.titleMedium.withTabularFigures().copy(fontWeight = FontWeight.Bold),
                    color = if (isCredit) tokens.financialCredit else tokens.textPrimary,
                    maxLines = 1,
                )
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(
                            if (tx.status.equals("FAILED", ignoreCase = true)) Color(0xFFFEE2E2) else Color(0xFFD1FAE5),
                        )
                        .padding(horizontal = 7.dp, vertical = 2.dp),
                ) {
                    Text(
                        text = if (tx.status.equals("FAILED", ignoreCase = true)) "Thất bại" else "Thành công",
                        fontSize = 10.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = if (tx.status.equals("FAILED", ignoreCase = true)) Color(0xFFDC2626) else Color(0xFF059669),
                    )
                }
            }
        }
    }
}
