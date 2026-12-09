package com.senhong.bank.nativeapp.feature.home

import android.content.ClipboardManager
import android.provider.Settings
import android.widget.Toast
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.EaseInOutCubic
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.PageSize
import androidx.compose.foundation.pager.PagerState
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.AccountBalance
import androidx.compose.material.icons.rounded.AirplanemodeActive
import androidx.compose.material.icons.rounded.AutoAwesome
import androidx.compose.material.icons.rounded.Bolt
import androidx.compose.material.icons.rounded.CameraAlt
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.ConfirmationNumber
import androidx.compose.material.icons.rounded.ContentPaste
import androidx.compose.material.icons.rounded.Flight
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Image
import androidx.compose.material.icons.rounded.LocalAtm
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.NotificationsNone
import androidx.compose.material.icons.rounded.PhoneAndroid
import androidx.compose.material.icons.rounded.Public
import androidx.compose.material.icons.rounded.SportsEsports
import androidx.compose.material.icons.rounded.VerifiedUser
import androidx.compose.material.icons.rounded.WaterDrop
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material.icons.rounded.Wifi
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Text
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import coil.compose.AsyncImage
import coil.request.ImageRequest
import coil.size.Precision
import com.senhong.bank.core.designsystem.components.AnimatedHintTicker
import com.senhong.bank.core.designsystem.components.AppMotionTokens
import com.senhong.bank.core.designsystem.components.BorderBeamBox
import com.senhong.bank.core.designsystem.components.SenSkeletonBox
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.resolveExistingSenAssetPath
import com.senhong.bank.core.designsystem.theme.AppButtonFinish
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import com.senhong.bank.nativeapp.BuildConfig
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.isActive
import kotlin.math.abs

/**
 * Resolve ảnh banner an toàn (khớp 1-1 `banner_image_helper.dart`):
 * - `assets/...` -> `file:///android_asset/senhong/...`
 * - `/promotions/media/...` hoặc `/api/v1/promotions/media/...` -> ghép baseUrl từ BuildConfig
 * - `http(s)://...` -> giữ nguyên
 */
@Composable
fun BannerMediaImage(
    source: String?,
    fallbackAsset: String,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    contentScale: ContentScale = ContentScale.Crop,
) {
    val context = LocalContext.current
    val effectiveSource = source?.trim()?.takeIf { it.isNotEmpty() } ?: fallbackAsset
    val networkUrl = remember(effectiveSource) { resolveBannerNetworkUrl(effectiveSource) }

    if (networkUrl != null) {
        var networkLoaded by remember(networkUrl) { mutableStateOf(false) }
        var networkFailed by remember(networkUrl) { mutableStateOf(false) }
        val req = remember(networkUrl, context) {
            ImageRequest.Builder(context)
                .data(networkUrl)
                .size(900, 450)
                .precision(Precision.INEXACT)
                .addHeader("ngrok-skip-browser-warning", "true")
                .addHeader("X-Tunnel-Skip-AntiPhishing-Page", "true")
                .crossfade(true)
                .build()
        }
        Box(modifier = modifier) {
            if (!networkLoaded || networkFailed) {
                SenAssetImage(
                    relativePath = fallbackAsset.removePrefix("assets/"),
                    contentDescription = contentDescription,
                    contentScale = contentScale,
                    modifier = Modifier.fillMaxSize(),
                    maxWidthPx = 900,
                    maxHeightPx = 450,
                )
            }
            if (!networkFailed) {
                AsyncImage(
                    model = req,
                    contentDescription = contentDescription,
                    contentScale = contentScale,
                    onSuccess = { networkLoaded = true },
                    onError = { networkFailed = true },
                    modifier = Modifier.fillMaxSize(),
                )
            }
        }
    } else {
        val localAssetPath = remember(effectiveSource) {
            resolveExistingSenAssetPath(context, effectiveSource)
        }
        var localFailed by remember(localAssetPath) { mutableStateOf(false) }
        if (!localFailed) {
            val req = remember(localAssetPath, context) {
                ImageRequest.Builder(context)
                    .data("file:///android_asset/senhong/$localAssetPath")
                    .size(900, 450)
                    .precision(Precision.INEXACT)
                    .crossfade(false)
                    .build()
            }
            AsyncImage(
                model = req,
                contentDescription = contentDescription,
                contentScale = contentScale,
                onError = { localFailed = true },
                modifier = modifier,
            )
        } else {
            SenAssetImage(
                relativePath = fallbackAsset,
                contentDescription = contentDescription,
                contentScale = contentScale,
                modifier = modifier,
                maxWidthPx = 900,
                maxHeightPx = 450,
            )
        }
    }
}

fun resolveBannerNetworkUrl(raw: String): String? {
    val trimmed = raw.trim()
    if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
        return trimmed
    }
    if (trimmed.startsWith("/promotions/media/") || trimmed.startsWith("/api/v1/promotions/media/")) {
        var base = BuildConfig.API_BASE_URL.trim().trimEnd('/')
        if (trimmed.startsWith("/api/v1/") && base.endsWith("/api/v1")) {
            base = base.removeSuffix("/api/v1")
        }
        return "$base$trimmed"
    }
    return null
}

/**
 * Carousel banner khuyến mãi khớp 1-1 `CurvedPromoBanner` (`isDiagonalSlanted = false`) bên Flutter:
 * - Chiều cao 152dp, card 136dp, viewportFraction 0.62 khi có nhiều item (hoặc 0.78 khi 1 item),
 *   hiệu ứng phóng to tâm `enlarge(factor: 0.28)`, autoPlay 4s, và overlay indicator chấm tròn ở đáy.
 */
@Composable
fun CurvedPromoCarousel(
    promos: List<HomePromoItem>,
    isLoading: Boolean,
    onPromoTap: (HomePromoItem) -> Unit,
    modifier: Modifier = Modifier,
    autoScrollActive: Boolean = true,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    if (isLoading) {
        SenSkeletonBox(
            height = 152.dp,
            shape = RoundedCornerShape(20.dp),
            modifier = modifier.padding(start = 16.dp, top = 4.dp, end = 16.dp, bottom = 12.dp),
        )
        return
    }
    if (promos.isEmpty()) return

    val hasMultiple = promos.size > 1
    val context = LocalContext.current
    val lifecycleOwner = LocalLifecycleOwner.current
    val reduceMotion = remember(context) {
        runCatching {
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        }.getOrDefault(false)
    }
    val virtualCount = if (hasMultiple) promos.size * 2000 else 1
    val startPage = if (hasMultiple) promos.size * 1000 else 0
    val pagerState = key(promos.size) {
        rememberPagerState(initialPage = startPage, pageCount = { virtualCount })
    }

    LaunchedEffect(promos.size, lifecycleOwner, reduceMotion, autoScrollActive) {
        if (!hasMultiple || reduceMotion || !autoScrollActive) return@LaunchedEffect
        lifecycleOwner.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            while (isActive) {
                delay(3500L)
                if (pagerState.isScrollInProgress) {
                    snapshotFlow { pagerState.isScrollInProgress }.first { !it }
                    delay(2000L)
                }
                if (!lifecycleOwner.lifecycle.currentState.isAtLeast(Lifecycle.State.RESUMED)) {
                    continue
                }
                val nextPage = pagerState.currentPage + 1
                if (nextPage >= virtualCount - promos.size) {
                    pagerState.scrollToPage(startPage + (nextPage % promos.size))
                } else {
                    pagerState.animateScrollToPage(
                        page = nextPage,
                        animationSpec = tween(durationMillis = 650, easing = EaseInOutCubic),
                    )
                }
            }
        }
    }

    val screenWidth = LocalConfiguration.current.screenWidthDp.dp
    val fraction = if (hasMultiple) 0.62f else 0.78f
    val pageWidth = screenWidth * fraction
    val sidePadding = ((screenWidth - pageWidth) / 2f).coerceAtLeast(16.dp)
    val cardShadowColor = remember(tokens.buttonShadow) { tokens.buttonShadow.copy(alpha = 0.14f) }

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(152.dp),
    ) {
        HorizontalPager(
            state = pagerState,
            pageSize = PageSize.Fixed(pageWidth),
            contentPadding = PaddingValues(horizontal = sidePadding),
            pageSpacing = 8.dp,
            beyondViewportPageCount = 1,
            modifier = Modifier.fillMaxSize(),
        ) { virtualPage ->
            val realIndex = virtualPage % promos.size
            val promo = promos[realIndex]

            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 4.dp, bottom = 12.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .height(136.dp)
                        // Đọc pagerState offset bên trong graphicsLayer để lướt carousel không trigger recompose item.
                        .graphicsLayer {
                            val pageOffset = ((pagerState.currentPage - virtualPage) + pagerState.currentPageOffsetFraction)
                                .let { abs(it).coerceIn(0f, 1f) }
                            // CarouselEffect.enlarge(factor: 0.28)
                            this.scaleX = 1f - (0.04f * pageOffset)
                            this.scaleY = 1f - (0.28f * pageOffset)
                        }
                        .shadow(
                            elevation = 6.dp,
                            shape = RoundedCornerShape(20.dp),
                            ambientColor = cardShadowColor,
                            spotColor = cardShadowColor,
                        )
                        .clip(RoundedCornerShape(20.dp))
                        .background(tokens.meshColors[1])
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onPromoTap(promo)
                        },
                ) {
                    BannerMediaImage(
                        source = promo.imageAsset,
                        fallbackAsset = promo.fallbackAsset,
                        contentDescription = promo.title.ifBlank { "Banner khuyến mãi" },
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                    )
                }
            }
        }

        // Overlay circular slide indicator (exact Flutter placement: bottomCenter, margin bottom 18.dp)
        if (hasMultiple) {
            PromoCarouselDots(
                pagerState = pagerState,
                count = promos.size,
                activeColor = tokens.brandPrimary,
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .padding(bottom = 18.dp),
            )
        }
    }
}

@Composable
private fun PromoCarouselDots(
    pagerState: PagerState,
    count: Int,
    activeColor: Color,
    modifier: Modifier = Modifier,
) {
    val activeDot = pagerState.currentPage % count
    Row(
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        repeat(count) { index ->
            val selected = index == activeDot
            val dotColor by animateColorAsState(
                targetValue = if (selected) activeColor else Color(0xCCFFFFFF),
                animationSpec = tween(220),
                label = "carousel_dot_$index",
            )
            val dotSize by animateDpAsState(
                targetValue = if (selected) 7.dp else 6.dp,
                animationSpec = tween(220),
                label = "carousel_dot_size_$index",
            )
            Box(
                modifier = Modifier
                    .size(dotSize)
                    .clip(CircleShape)
                    .background(dotColor),
            )
        }
    }
}

/**
 * Bố cục Ghép ảnh chéo khớp 1-1 `_buildDiagonalSlantedBanner` trong `curved_promo_banner.dart`.
 */
@Composable
fun DiagonalSlantedPromoBanner(
    slantedPromo: HomePromoItem?,
    onTap: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val badgeLabel = slantedPromo?.badgeText ?: "ƯU ĐÃI ĐẶC QUYỀN"
    val titleLabel = slantedPromo?.title?.takeIf { it.isNotBlank() } ?: "GÓI TIẾT KIỆM"
    val highlightPill = slantedPromo?.highlightValue?.removePrefix("THƯỞNG ") ?: "100K"
    val ctaLabel = slantedPromo?.buttonText ?: "ĐĂNG KÝ NGAY"
    val imageSrc = slantedPromo?.imageAsset ?: "assets/images/banners/slanted_travel_photo.jpg"

    val primaryButtonBg = remember(tokens.buttonFinish, tokens.buttonPrimaryBg, tokens.buttonGradientStart, tokens.buttonGradientEnd) {
        when (tokens.buttonFinish) {
            AppButtonFinish.SOLID -> Brush.linearGradient(listOf(tokens.buttonPrimaryBg, tokens.buttonPrimaryBg))
            AppButtonFinish.GRADIENT -> Brush.linearGradient(listOf(tokens.buttonGradientStart, tokens.buttonGradientEnd))
            AppButtonFinish.TINTED_GLASS -> {
                val tinted = lerp(Color.White, tokens.buttonPrimaryBg, 0.14f).copy(alpha = 0.94f)
                Brush.linearGradient(listOf(tinted, tinted))
            }
        }
    }
    val cardBgBrush = remember(tokens.meshColors, tokens.brandPrimaryLight, tokens.accentGlow) {
        Brush.linearGradient(
            colors = listOf(
                tokens.meshColors[0],
                tokens.meshColors[1],
                lerp(tokens.meshColors[2], tokens.brandPrimaryLight, 0.14f),
                lerp(tokens.meshColors[2], tokens.accentGlow, 0.28f),
            ),
        )
    }
    val cardBorderColor = remember(tokens.buttonOutlinedBorder) { tokens.buttonOutlinedBorder.copy(alpha = 0.28f) }
    val cardShadowColor = remember(tokens.buttonShadow) { tokens.buttonShadow.copy(alpha = 0.16f) }
    val circleColor1 = remember(tokens.brandPrimary) { tokens.brandPrimary.copy(alpha = 0.09f) }
    val circleColor2 = remember(tokens.accentGlow) { tokens.accentGlow.copy(alpha = 0.10f) }
    val photoFadeBrush = remember {
        Brush.verticalGradient(listOf(Color.Transparent, Color.White.copy(alpha = 0.82f)))
    }
    val primaryButtonFg = if (tokens.buttonFinish == AppButtonFinish.TINTED_GLASS) {
        tokens.brandPrimaryText
    } else {
        tokens.buttonPrimaryFg
    }

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(136.dp)
            .shadow(
                elevation = 8.dp,
                shape = RoundedCornerShape(22.dp),
                ambientColor = cardShadowColor,
                spotColor = cardShadowColor,
            )
            .clip(RoundedCornerShape(22.dp))
            .background(cardBgBrush)
            .border(
                width = 0.9.dp,
                color = cardBorderColor,
                shape = RoundedCornerShape(22.dp),
            )
            .clickable {
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                onTap()
            },
    ) {
        // 1. Dải sóng chéo nền (`_DiagonalWaveBackgroundPainter`) — cache Path trong drawWithCache
        Spacer(
            modifier = Modifier
                .fillMaxSize()
                .drawWithCache {
                    val w = size.width
                    val h = size.height
                    val path1 = Path().apply {
                        moveTo(0f, h * 0.3f)
                        lineTo(w * 0.85f, 0f)
                        lineTo(w, 0f)
                        lineTo(w, h * 0.7f)
                        lineTo(0f, h)
                        close()
                    }
                    val path2 = Path().apply {
                        moveTo(w * 0.25f, h)
                        lineTo(w * 0.95f, h * 0.25f)
                        lineTo(w, h * 0.35f)
                        lineTo(w * 0.45f, h)
                        close()
                    }
                    val waveColor1 = Color.White.copy(alpha = 0.40f)
                    val waveColor2 = Color.White.copy(alpha = 0.55f)
                    val r1 = 55.dp.toPx()
                    val r2 = 42.dp.toPx()
                    val c1 = Offset(w * 0.15f, h * 0.85f)
                    val c2 = Offset(w * 0.78f, h * 0.18f)

                    onDrawBehind {
                        drawPath(path1, color = waveColor1)
                        drawPath(path2, color = waveColor2)
                        drawCircle(color = circleColor1, radius = r1, center = c1)
                        drawCircle(color = circleColor2, radius = r2, center = c2)
                    }
                },
        )

        // 2. Ảnh ghép chéo bên phải (-0.18 rad ~ -10.3 deg)
        Box(
            modifier = Modifier
                .align(Alignment.CenterEnd)
                .offset(x = 10.dp, y = 2.dp)
                .width(120.dp)
                .height(156.dp)
                .rotate(-10.3f)
                .shadow(8.dp, RoundedCornerShape(20.dp))
                .clip(RoundedCornerShape(20.dp))
                .border(2.dp, Color.White, RoundedCornerShape(20.dp)),
        ) {
            BannerMediaImage(
                source = imageSrc,
                fallbackAsset = "assets/images/banners/slanted_travel_photo.jpg",
                contentDescription = "Du lịch hè",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
                    .height(38.dp)
                    .background(photoFadeBrush),
            )
            Box(
                modifier = Modifier
                    .align(Alignment.BottomCenter)
                    .fillMaxWidth()
                    .padding(horizontal = 6.dp, vertical = 6.dp)
                    .clip(RoundedCornerShape(6.dp))
                    .background(Color.White.copy(alpha = 0.92f))
                    .padding(horizontal = 6.dp, vertical = 2.dp),
                contentAlignment = Alignment.Center,
            ) {
                Text(
                    text = "DU LỊCH HÈ",
                    fontSize = 8.5.sp,
                    fontWeight = FontWeight.Black,
                    color = tokens.brandPrimaryText,
                    textAlign = TextAlign.Center,
                )
            }
        }

        // 3. Nội dung chéo bên trái (-0.05 rad ~ -2.86 deg)
        Column(
            modifier = Modifier
                .fillMaxHeight()
                .padding(start = 16.dp, top = 10.dp, end = 88.dp, bottom = 10.dp)
                .rotate(-2.86f),
            verticalArrangement = Arrangement.Center,
            horizontalAlignment = Alignment.Start,
        ) {
            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(8.dp))
                    .background(Color.White.copy(alpha = 0.92f))
                    .border(0.7.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.30f), RoundedCornerShape(8.dp))
                    .padding(horizontal = 7.dp, vertical = 2.5.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    imageVector = Icons.Rounded.CardGiftcard,
                    contentDescription = null,
                    tint = tokens.brandPrimaryText,
                    modifier = Modifier.size(11.dp),
                )
                Spacer(modifier = Modifier.width(3.dp))
                Text(
                    text = badgeLabel,
                    color = tokens.brandPrimaryText,
                    fontSize = 9.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 0.4.sp,
                )
            }

            Spacer(modifier = Modifier.height(3.dp))

            Text(
                text = titleLabel,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                fontFamily = BeVietnamProFontFamily,
                color = Color(0xFF0F172A),
                fontSize = 16.sp,
                fontWeight = FontWeight.Black,
                letterSpacing = 0.4.sp,
            )

            Spacer(modifier = Modifier.height(2.dp))

            Row(verticalAlignment = Alignment.CenterVertically) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(6.dp))
                        .background(primaryButtonBg)
                        .padding(horizontal = 7.dp, vertical = 2.dp),
                ) {
                    Text(
                        text = highlightPill,
                        color = primaryButtonFg,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.Black,
                    )
                }
                Spacer(modifier = Modifier.width(6.dp))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(8.dp))
                        .background(Color.White.copy(alpha = 0.92f))
                        .border(0.6.dp, tokens.buttonOutlinedBorder.copy(alpha = 0.35f), RoundedCornerShape(8.dp))
                        .padding(horizontal = 6.dp, vertical = 1.5.dp),
                ) {
                    Text(
                        text = "ƯU ĐÃI",
                        color = tokens.brandPrimaryText,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Black,
                    )
                }
            }

            Spacer(modifier = Modifier.height(5.dp))

            Row(
                modifier = Modifier
                    .clip(RoundedCornerShape(16.dp))
                    .background(primaryButtonBg)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onTap()
                    }
                    .padding(horizontal = 10.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = ctaLabel,
                    color = primaryButtonFg,
                    fontSize = 9.5.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = 0.2.sp,
                )
                Spacer(modifier = Modifier.width(3.dp))
                Icon(
                    imageVector = Icons.AutoMirrored.Rounded.ArrowForward,
                    contentDescription = null,
                    tint = primaryButtonFg,
                    modifier = Modifier.size(10.dp),
                )
            }
        }
    }
}

private val DEFAULT_SMART_HINTS = listOf(
    "Dán chuyển tiền AI",
    "Hỏi Trợ lý AI Sen Hồng 24/7",
    "Tìm kiếm dịch vụ & tiện ích",
    "Săn ưu đãi Sen Hồng hôm nay",
    "Thanh toán điện, nước, 4G...",
)

/**
 * Thanh công cụ thông minh khớp 1-1 `SenHongSmartHeaderBar`:
 * - Bo cong duy nhất góc dưới bên trái (`bottomStart = 34.dp`).
 * - Ô tìm kiếm `BorderBeamBox` viền sáng chạy vòng quanh + `AnimatedHintTicker` + biểu tượng dán.
 * - Chuông thông báo + Menu 3 gạch chuẩn Apple HIG `44x44.dp`.
 */
@Composable
fun SenHongSmartHeaderBar(
    hasUnreadNotification: Boolean,
    visible: Boolean,
    onSearchTap: () -> Unit,
    onNotificationTap: () -> Unit,
    onMenuTap: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val isDefaultTheme = tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID
    val haptics = LocalHapticFeedback.current
    val barBg = when {
        tokens.isDark -> Color(0xF5140507)
        isDefaultTheme -> Color(0xFFFAF6EE)
        else -> lerp(Color(0xFFFAF6EE), tokens.meshColors[0], 0.65f)
    }
    val iconColor = when {
        tokens.isDark -> Color.White
        isDefaultTheme -> Color(0xFF2C3E50)
        else -> tokens.brandPrimaryDark
    }
    val beamColors = if (isDefaultTheme && !tokens.isDark) {
        listOf(
            Color(0xFF00C9A7),
            Color(0xFF3BB2FF),
            Color(0xFF7C5CFF),
            Color(0xFFFF6BCB),
        )
    } else {
        listOf(
            tokens.brandPrimary,
            tokens.accentGlow,
            tokens.brandPrimaryLight,
            tokens.buttonShadow,
        )
    }
    val baseBorder = if (isDefaultTheme && !tokens.isDark) {
        Color(0x1A2C3E50)
    } else {
        tokens.buttonOutlinedBorder.copy(alpha = 0.25f)
    }

    val topInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val adjustedTop = if (topInset > 0.dp) topInset + 6.dp else 8.dp
    val barShape = RoundedCornerShape(bottomStart = 34.dp)

    Row(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = 8.dp,
                shape = barShape,
                ambientColor = Color.Black.copy(alpha = 0.08f),
                spotColor = Color.Black.copy(alpha = 0.08f),
            )
            .clip(barShape)
            .background(barBg)
            .padding(top = adjustedTop, bottom = 12.dp, start = 16.dp, end = 16.dp)
            .height(44.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        BorderBeamBox(
            modifier = Modifier
                .weight(1f)
                .height(44.dp)
                .shadow(
                    elevation = 4.dp,
                    shape = RoundedCornerShape(24.dp),
                    ambientColor = (if (isDefaultTheme) Color(0xFF00C9A7) else tokens.brandPrimary).copy(alpha = 0.12f),
                    spotColor = (if (isDefaultTheme) Color(0xFF00C9A7) else tokens.brandPrimary).copy(alpha = 0.12f),
                )
                .clip(RoundedCornerShape(24.dp))
                .background(if (tokens.isDark) Color(0xFF1A0709) else Color.White)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onSearchTap()
                },
            borderRadius = 24.dp,
            strokeWidth = 1.5.dp,
            durationMillis = 4000,
            beamLength = 0.28f,
            glowOpacity = 0.40f,
            colors = beamColors,
            baseBorderColor = baseBorder,
            active = visible,
        ) {
            Row(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 14.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Icon(
                    imageVector = Icons.Rounded.AutoAwesome,
                    contentDescription = null,
                    tint = if (isDefaultTheme) Color(0xFF14B885) else tokens.brandPrimary,
                    modifier = Modifier.size(16.dp),
                )
                Spacer(modifier = Modifier.width(8.dp))
                AnimatedHintTicker(
                    hints = DEFAULT_SMART_HINTS,
                    textStyle = TextStyle(
                        fontFamily = BeVietnamProFontFamily,
                        color = if (tokens.isDark) Color.White.copy(alpha = 0.78f) else Color(0xFF555555),
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.Medium,
                        letterSpacing = (-0.2).sp,
                    ),
                    active = visible,
                    modifier = Modifier.weight(1f),
                )
                Spacer(modifier = Modifier.width(8.dp))
                Icon(
                    imageVector = Icons.Rounded.ContentPaste,
                    contentDescription = "Dán chuyển tiền AI",
                    tint = Color(0xFF8A94A6),
                    modifier = Modifier.size(18.dp),
                )
            }
        }

        Spacer(modifier = Modifier.width(6.dp))

        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(CircleShape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onNotificationTap()
                },
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Rounded.NotificationsNone,
                contentDescription = "Thông báo",
                tint = iconColor,
                modifier = Modifier.size(26.dp),
            )
            if (hasUnreadNotification) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = (-10).dp, y = 10.dp)
                        .size(8.dp)
                        .clip(CircleShape)
                        .background(Color(0xFFEF4444)),
                )
            }
        }

        Box(
            modifier = Modifier
                .size(44.dp)
                .clip(CircleShape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onMenuTap()
                },
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Rounded.Menu,
                contentDescription = "Danh mục mở rộng",
                tint = iconColor,
                modifier = Modifier.size(28.dp),
            )
        }
    }
}

/**
 * Popup quảng bá Du lịch Việt Nam giữa màn hình Trang chủ khớp 1-1 `HomePromoPopup`.
 */
@Composable
fun HomePromoPopupDialog(
    onDismiss: () -> Unit,
    onActionTap: () -> Unit,
) {
    val haptics = LocalHapticFeedback.current
    var visible by remember { mutableStateOf(false) }
    LaunchedEffect(Unit) { visible = true }

    val animProgressState = animateFloatAsState(
        targetValue = if (visible) 1f else 0f,
        animationSpec = tween(durationMillis = AppMotionTokens.EMPHASIZED_MS, easing = AppMotionTokens.SilkCubic),
        label = "promo_popup_enter",
    )
    val config = LocalConfiguration.current
    val aspect = 1024f / 571f
    val maxW = minOf((config.screenWidthDp - 24).toFloat(), 420f)
    val maxH = (config.screenHeightDp - 40).toFloat() * 0.78f
    val popupW = maxOf(120f, minOf(maxW, maxH * aspect)).dp
    val popupH = (popupW.value / aspect).dp

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .drawBehind {
                    drawRect(Color.Black.copy(alpha = 0.56f * animProgressState.value))
                }
                .clickable(
                    interactionSource = remember { MutableInteractionSource() },
                    indication = null,
                    onClick = onDismiss,
                )
                .padding(horizontal = 12.dp, vertical = 20.dp),
            contentAlignment = Alignment.Center,
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .graphicsLayer {
                        val animProgress = animProgressState.value
                        val s = 0.88f + (0.12f * animProgress)
                        scaleX = s
                        scaleY = s
                        alpha = animProgress
                    },
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    modifier = Modifier
                        .size(width = popupW, height = popupH)
                        .clickable(
                            interactionSource = remember { MutableInteractionSource() },
                            indication = null,
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onActionTap()
                            },
                        ),
                ) {
                    SenAssetImage(
                        relativePath = "images/banners/du_lich_viet_nam_popup.webp",
                        contentDescription = "Du lịch Việt Nam - Đặt tour ngay",
                        contentScale = ContentScale.Fit,
                        modifier = Modifier
                            .fillMaxSize()
                            .softPressScale(pressedScale = 0.975f),
                    )

                    // Close X button (>= 44dp touch target, 32dp visible circle)
                    Box(
                        modifier = Modifier
                            .align(Alignment.TopEnd)
                            .size(44.dp)
                            .softPressScale(pressedScale = 0.90f)
                            .clickable(
                                interactionSource = remember { MutableInteractionSource() },
                                indication = null,
                                onClick = {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onDismiss()
                                },
                            ),
                        contentAlignment = Alignment.Center,
                    ) {
                        Box(
                            modifier = Modifier
                                .size(32.dp)
                                .shadow(6.dp, CircleShape)
                                .clip(CircleShape)
                                .background(Color(0xD90F172A))
                                .border(1.2.dp, Color.White.copy(alpha = 0.85f), CircleShape),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.Close,
                                contentDescription = "Đóng thông báo",
                                tint = Color.White,
                                modifier = Modifier.size(16.dp),
                            )
                        }
                    }
                }
            }
        }
    }
}

private data class SmartSearchFeature(
    val title: String,
    val sub: String,
    val keywords: String,
    val icon: ImageVector,
    val route: String,
)

private val SMART_SEARCH_FEATURES = listOf(
    SmartSearchFeature("Rút tiền ATM", "Rút tiền không cần thẻ tại cây ATM toàn quốc", "rut tien atm khong can the ngan hang ma qr", Icons.Rounded.LocalAtm, "/atm-withdrawal"),
    SmartSearchFeature("Mở tài khoản số đẹp", "Tài khoản tứ quý, lộc phát, phong thủy, miễn phí 0đ", "mo tai khoan so dep tu quy loc phat stk vip", Icons.Rounded.AutoAwesome, "/lucky-account"),
    SmartSearchFeature("Chuyển tiền quốc tế", "Chuyển tiền kiều hối, du học, công tác đa ngoại tệ", "chuyen tien quoc te swift kieu hoi du hoc usd jpy", Icons.Rounded.Public, "/international-transfer"),
    SmartSearchFeature("Mua vé máy bay VNA", "Vietnam Airlines, Vietjet Air, Bamboo Airways", "mua ve may bay vietnam airlines vna vietjet bamboo", Icons.Rounded.Flight, "/flight-booking"),
    SmartSearchFeature("Bảo hiểm xã hội", "Nộp BHXH, BHYT trực tuyến nhanh chóng", "bao hiem xa hoi bhxh bhyt bao hiem y te vssid", Icons.Rounded.VerifiedUser, "/social-insurance"),
    SmartSearchFeature("Vua Xổ Số", "Kết quả XSMB, XSMN, XSMT trực tiếp & dò số", "vua xo so ktxs xsmb xsmn xsmt do ve quay thu", Icons.Rounded.AutoAwesome, "/vua-xo-so"),
    SmartSearchFeature("Vé số Vietlott", "Power 6/55, Mega 6/45, Keno chính hãng Vietlott SMS", "ve so vietlott mega 645 power 655 keno jackpot", Icons.Rounded.ConfirmationNumber, "/vietlott"),
    SmartSearchFeature("Data 4G / Nạp tiền", "Gói Data ngày, tháng & Nạp tiền hoàn tiền 3.5%", "data 4g 5g nap tien dien thoai viettel vina mobi", Icons.Rounded.Wifi, "/data-topup"),
    SmartSearchFeature("Vé Máy Bay Số", "Vé máy bay điện tử IATA, Check-in online", "ve may bay so dien tu boarding pass iata check in", Icons.Rounded.AirplanemodeActive, "/digital-flight"),
    SmartSearchFeature("Vé máy bay iMedia", "Đặt vé nội địa & quốc tế, bảo hiểm trễ chuyến", "ve may bay imedia travel quoc te noi dia", Icons.AutoMirrored.Rounded.Send, "/imedia-flight"),
    SmartSearchFeature("Data 4G / Thẻ Game", "Garena, Zing, VTC chiết khấu tới 5%", "the game nap game data garena lien quan free fire zing xu vtc", Icons.Rounded.SportsEsports, "/game-cards"),
    SmartSearchFeature("Vận Số & Phong Thủy", "Ngày hoàng đạo, giờ tài lộc, số đẹp hợp mệnh", "van so phong thuy tu vi hoang dao tai loc que kinh dich", Icons.Rounded.WbSunny, "/van-so"),
    SmartSearchFeature("Tất cả dịch vụ", "Trung tâm tiện ích số Sen Hồng Bank", "tat ca dich vu tien ich mua sam giai tri", Icons.Rounded.GridView, "/all-services"),
    SmartSearchFeature("Chuyển tiền Napas 24/7", "Chuyển liên ngân hàng hoặc nội bộ tức thì", "chuyen tien napas 247 ibft ngan hang stk", Icons.AutoMirrored.Rounded.Send, "/transfer"),
    SmartSearchFeature("Nạp tiền điện thoại (Top-up)", "Chiết khấu 3% Viettel, Vinaphone, Mobifone", "nap dien thoai topup the cao viettel vina mobi", Icons.Rounded.PhoneAndroid, "/bills/phone-recharge"),
    SmartSearchFeature("Thanh toán tiền điện EVN", "Tra cứu và nộp tiền điện toàn quốc", "tien dien evn hoa don dien luc", Icons.Rounded.Bolt, "/bills"),
    SmartSearchFeature("Thanh toán tiền nước sinh hoạt", "Sawaco, Viwaco, Chợ Lớn, Nước ngầm", "tien nuoc hoa don sawaco viwaco", Icons.Rounded.WaterDrop, "/bills"),
)

private val SMART_SUGGESTIONS = listOf(
    "Rút tiền ATM" to "/atm-withdrawal",
    "Mở tài khoản số đẹp" to "/lucky-account",
    "Chuyển tiền quốc tế" to "/international-transfer",
    "Mua vé máy bay VNA" to "/flight-booking",
    "Bảo hiểm xã hội" to "/social-insurance",
)

/**
 * Smart Search Modal Bottom Sheet khớp 1-1 `smart_search_modal_sheet.dart`.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SmartSearchBottomSheet(
    onDismiss: () -> Unit,
    onNavigateRoute: (String) -> Unit,
) {
    val tokens = SenTheme.tokens
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var query by rememberSaveable { mutableStateOf("") }
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = false)

    val matches = remember(query) {
        val trimmed = query.trim().lowercase()
        if (trimmed.isEmpty()) {
            emptyList()
        } else {
            val terms = trimmed.split(Regex("\\s+")).filter { it.isNotEmpty() }
            SMART_SEARCH_FEATURES.filter { f ->
                val searchable = "${f.title} ${f.sub} ${f.keywords}".lowercase()
                terms.all { searchable.contains(it) }
            }
        }
    }

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = if (tokens.isDark) Color(0xFF140709) else Color(0xFFFFFDF9),
        shape = RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp),
        dragHandle = {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(vertical = 12.dp),
                contentAlignment = Alignment.Center,
            ) {
                Box(
                    modifier = Modifier
                        .size(width = 40.dp, height = 4.dp)
                        .clip(RoundedCornerShape(2.dp))
                        .background(Color(0xFFD0C5B4)),
                )
            }
        },
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = 380.dp, max = 580.dp)
                .navigationBarsPadding()
                .padding(horizontal = 20.dp),
        ) {
            // Underline Search Input + "✨ Dán"
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Box(
                    modifier = Modifier
                        .weight(1f)
                        .padding(vertical = 8.dp),
                    contentAlignment = Alignment.CenterStart,
                ) {
                    if (query.isEmpty()) {
                        Text(
                            text = "Tìm kiếm",
                            color = if (tokens.isDark) Color.White.copy(alpha = 0.6f) else Color(0xFF746E64),
                            fontSize = 16.sp,
                        )
                    }
                    BasicTextField(
                        value = query,
                        onValueChange = { query = it },
                        singleLine = true,
                        textStyle = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            color = if (tokens.isDark) Color.White else Color(0xFF3D2B1F),
                            fontSize = 16.sp,
                            fontWeight = FontWeight.Medium,
                        ),
                        cursorBrush = SolidColor(Color(0xFF8B6B43)),
                        modifier = Modifier.fillMaxWidth(),
                    )
                }
                if (query.isNotEmpty()) {
                    IconButton(onClick = { query = "" }) {
                        Icon(
                            imageVector = Icons.Rounded.Close,
                            contentDescription = "Xóa",
                            tint = Color(0xFFA59E92),
                            modifier = Modifier.size(18.dp),
                        )
                    }
                }
                Spacer(modifier = Modifier.width(6.dp))
                Row(
                    modifier = Modifier
                        .defaultMinSize(minWidth = 44.dp, minHeight = 44.dp)
                        .clip(RoundedCornerShape(8.dp))
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            val cm = context.getSystemService(ClipboardManager::class.java)
                            val pasted = cm?.primaryClip?.getItemAt(0)?.coerceToText(context)?.toString().orEmpty().trim()
                            if (pasted.isEmpty()) {
                                Toast.makeText(context, "Bộ nhớ tạm rỗng", Toast.LENGTH_SHORT).show()
                            } else {
                                query = pasted
                            }
                        }
                        .padding(horizontal = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = Icons.Rounded.AutoAwesome,
                        contentDescription = null,
                        tint = Color(0xFF14B885),
                        modifier = Modifier.size(14.dp),
                    )
                    Spacer(modifier = Modifier.width(2.dp))
                    Icon(
                        imageVector = Icons.Rounded.ContentPaste,
                        contentDescription = null,
                        tint = if (tokens.isDark) Color.White else Color(0xFF3D2B1F),
                        modifier = Modifier.size(16.dp),
                    )
                    Spacer(modifier = Modifier.width(4.dp))
                    Text(
                        text = "Dán",
                        color = if (tokens.isDark) Color.White else Color(0xFF3D2B1F),
                        fontSize = 15.sp,
                        fontWeight = FontWeight.Bold,
                    )
                }
            }
            HorizontalDivider(thickness = 1.2.dp, color = Color(0xFFE8E2D8))
            Spacer(modifier = Modifier.height(18.dp))

            if (query.isBlank()) {
                // SenAI Gradient-bordered Card
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(16.dp))
                        .background(
                            Brush.linearGradient(
                                colors = listOf(Color(0xFF14B885), Color(0xFF2B44D6)),
                            ),
                        )
                        .padding(1.2.dp),
                ) {
                    Column(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(14.8.dp))
                            .background(if (tokens.isDark) Color(0xFF1A0709) else Color.White)
                            .padding(14.dp),
                    ) {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .background(
                                    Brush.horizontalGradient(
                                        colors = listOf(Color(0xFF2B44D6), Color(0xFF14B885)),
                                    ),
                                )
                                .padding(horizontal = 8.dp, vertical = 3.5.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(
                                imageVector = Icons.Rounded.AutoAwesome,
                                contentDescription = null,
                                tint = Color.White,
                                modifier = Modifier.size(11.dp),
                            )
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(
                                text = "SenAI",
                                color = Color.White,
                                fontSize = 11.sp,
                                fontWeight = FontWeight.ExtraBold,
                                letterSpacing = 0.3.sp,
                            )
                        }
                        Spacer(modifier = Modifier.height(10.dp))
                        Text(
                            text = "Điền nhanh thông tin chuyển tiền từ văn bản hoặc ảnh mã VietQR",
                            color = if (tokens.isDark) Color.White else Color(0xFF2D231A),
                            fontSize = 13.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            lineHeight = 18.sp,
                        )
                        Spacer(modifier = Modifier.height(14.dp))
                        Row(horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                            AiActionButton(
                                icon = Icons.Rounded.CameraAlt,
                                label = "Chụp ảnh",
                                isDark = tokens.isDark,
                                onClick = {
                                    onDismiss()
                                    onNavigateRoute("/scan-qr")
                                },
                            )
                            AiActionButton(
                                icon = Icons.Rounded.Image,
                                label = "Tải ảnh",
                                isDark = tokens.isDark,
                                onClick = {
                                    onDismiss()
                                    onNavigateRoute("/scan-qr")
                                },
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.height(22.dp))
                Text(
                    text = "Đề xuất",
                    color = if (tokens.isDark) Color.White else Color(0xFF3D2B1F),
                    fontSize = 17.sp,
                    fontWeight = FontWeight.Bold,
                    letterSpacing = (-0.2).sp,
                )
                Spacer(modifier = Modifier.height(14.dp))
                Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    SMART_SUGGESTIONS.forEach { (title, route) ->
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(24.dp))
                                .border(1.dp, Color(0xFF8B6B43).copy(alpha = 0.55f), RoundedCornerShape(24.dp))
                                .clickable {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onDismiss()
                                    onNavigateRoute(route)
                                }
                                .padding(horizontal = 16.dp, vertical = 9.dp),
                        ) {
                            Text(
                                text = title,
                                color = if (tokens.isDark) Color.White else Color(0xFF3D2B1F),
                                fontSize = 13.5.sp,
                                fontWeight = FontWeight.Medium,
                            )
                        }
                    }
                }
            } else {
                LazyColumn(
                    modifier = Modifier.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(8.dp),
                    contentPadding = PaddingValues(bottom = 16.dp),
                ) {
                    if (matches.isEmpty()) {
                        item {
                            Text(
                                text = "Không tìm thấy dịch vụ phù hợp với \"$query\".",
                                color = tokens.textSecondary,
                                fontSize = 14.sp,
                                modifier = Modifier.padding(vertical = 12.dp),
                            )
                        }
                    } else {
                        items(matches, key = { it.title }) { item ->
                            Row(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .clip(RoundedCornerShape(14.dp))
                                    .background(if (tokens.isDark) Color(0xFF200A0C) else Color(0xFFF6EFE6))
                                    .clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        onDismiss()
                                        onNavigateRoute(item.route)
                                    }
                                    .padding(horizontal = 14.dp, vertical = 12.dp),
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                Box(
                                    modifier = Modifier
                                        .size(38.dp)
                                        .clip(RoundedCornerShape(10.dp))
                                        .background(tokens.brandPrimary.copy(alpha = 0.12f)),
                                    contentAlignment = Alignment.Center,
                                ) {
                                    Icon(
                                        imageVector = item.icon,
                                        contentDescription = null,
                                        tint = tokens.brandPrimary,
                                        modifier = Modifier.size(20.dp),
                                    )
                                }
                                Spacer(modifier = Modifier.width(12.dp))
                                Column(modifier = Modifier.weight(1f)) {
                                    Text(
                                        text = item.title,
                                        color = tokens.textPrimary,
                                        fontSize = 14.5.sp,
                                        fontWeight = FontWeight.SemiBold,
                                    )
                                    Text(
                                        text = item.sub,
                                        color = tokens.textSecondary,
                                        fontSize = 12.sp,
                                        maxLines = 1,
                                        overflow = TextOverflow.Ellipsis,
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

@Composable
private fun AiActionButton(
    icon: ImageVector,
    label: String,
    isDark: Boolean,
    onClick: () -> Unit,
) {
    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(if (isDark) Color(0xFF290C10) else Color(0xFFF5EFE6))
            .clickable(onClick = onClick)
            .padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = Color(0xFF14B885),
            modifier = Modifier.size(18.dp),
        )
        Spacer(modifier = Modifier.width(6.dp))
        Text(
            text = label,
            color = if (isDark) Color.White else Color(0xFF3D2B1F),
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
        )
    }
}
