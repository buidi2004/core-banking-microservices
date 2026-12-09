package com.senhong.bank.nativeapp.feature.home

import android.content.ClipData
import android.content.ClipboardManager
import android.widget.Toast
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ArrowCircleDown
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Contactless
import androidx.compose.material.icons.rounded.ContentCopy
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.Error
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import coil.compose.AsyncImage
import coil.request.ImageRequest
import coil.size.Precision
import java.io.File
import com.senhong.bank.core.designsystem.components.AppMotionTokens
import com.senhong.bank.core.designsystem.components.SenSkeletonBox
import com.senhong.bank.core.designsystem.components.softPressScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.kits.SenMediaPaths
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import com.senhong.bank.core.designsystem.theme.withTabularFigures
import com.senhong.bank.core.model.MoneyFormatter
import com.senhong.bank.nativeapp.feature.settings.decodeAvatarDataUri
import kotlinx.coroutines.delay
import java.math.BigDecimal

/**
 * Chiều cao chuẩn 1-1 của `VietnamHeroHeader.headerHeightFor(context)` bên Flutter: `300.dp + statusBarTop`.
 */
@Composable
fun rememberHeroHeaderHeight(): Dp {
    val topInset = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    return 300.dp + topInset
}

private data class HeroFallbackPalette(val top: Color, val bottom: Color)

private fun heroFallbackForPreset(linkedHeroBannerId: String): HeroFallbackPalette = when (linkedHeroBannerId) {
    "crimson_forest" -> HeroFallbackPalette(Color(0xFF4A0A14), Color(0xFF881322))
    "emerald_forest" -> HeroFallbackPalette(Color(0xFF063B32), Color(0xFF047857))
    "amber_sunset" -> HeroFallbackPalette(Color(0xFF451A03), Color(0xFF92400E))
    "violet_sakura" -> HeroFallbackPalette(Color(0xFF2E1065), Color(0xFF5B21B6))
    "obsidian_peak" -> HeroFallbackPalette(Color(0xFF090D16), Color(0xFF1E293B))
    else -> HeroFallbackPalette(Color(0xFF041E3A), Color(0xFF0E4D7A))
}

/**
 * Header Lễ Hội SenBank khớp 1-1 `vietnam_hero_header.dart`:
 * - Ảnh phong cảnh mờ dần ở đáy (`BlendMode.DstIn`) hòa tan tự nhiên vào nền Mesh bên dưới Bento Grid.
 * - Nút kính tròn Thông báo (badge đỏ giới hạn 99+) & Tìm kiếm ở bên trái; Lời chào + Avatar viền sáng bên phải.
 * - `TK THANH TOÁN`, huy hiệu `SenBank Premier`, chip sao chép STK morph icon, toggle ẩn/hiện số dư,
 *   số dư Tabular Figures, và chip hạn mức thấu chi (nếu có).
 */
@Composable
fun VietnamHeroHeader(
    balance: BigDecimal,
    overdraftLimit: BigDecimal,
    isHidden: Boolean,
    isBalanceLoading: Boolean,
    displayName: String,
    accountNumber: String,
    avatarUrl: String?,
    unreadCount: Int,
    onToggleVisibility: () -> Unit,
    onNotificationTap: () -> Unit,
    onSearchTap: () -> Unit,
    onProfileTap: () -> Unit,
    onPremierTap: () -> Unit,
    heroBannerId: String = "tropical_beach",
    customHeroBannerPath: String? = null,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val preset = SenThemePresets.byId(tokens.presetId)
    val effectiveHeroId = heroBannerId.ifBlank { preset.linkedHeroBannerId }
    val isDefaultTheme = tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID
    val topPadding = WindowInsets.statusBars.asPaddingValues().calculateTopPadding()
    val bannerHeight = 300.dp + topPadding
    val haptics = LocalHapticFeedback.current

    val heroHighlight = lerp(tokens.accentGlow, Color.White, 0.56f)
    val scrimTop = lerp(
        Color(0xFF060C18),
        tokens.brandPrimaryDark,
        if (isDefaultTheme) 0.34f else 0.18f,
    ).copy(alpha = 0.54f)
    val scrimMid = lerp(
        Color(0xFF060C18),
        tokens.brandPrimaryDark,
        if (isDefaultTheme) 0.24f else 0.10f,
    ).copy(alpha = 0.20f)

    val totalAvailable = balance.add(overdraftLimit)
    val displayAmount = if (isHidden) {
        "••••••••"
    } else {
        val effective = if (overdraftLimit > BigDecimal.ZERO) totalAvailable else balance
        MoneyFormatter.formatVnd(effective, includeSymbol = false)
    }

    Box(
        modifier = modifier
            .fillMaxWidth()
            .height(bannerHeight),
    ) {
        // 1. Hero Backdrop with gradient + DstIn vertical mask + top-left scrim (exact _HeroBannerBackdrop)
        HeroBannerBackdrop(
            linkedHeroBannerId = effectiveHeroId,
            customHeroBannerPath = customHeroBannerPath,
            tokens = tokens,
            isDefaultTheme = isDefaultTheme,
            scrimTop = scrimTop,
            scrimMid = scrimMid,
            modifier = Modifier.fillMaxSize(),
        )

        // 2. Account content in upper half (topPadding + 10.dp, horizontal 14.dp)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = topPadding + 10.dp, start = 14.dp, end = 14.dp),
        ) {
            // ROW 1: Bell + Search glass circle buttons (left) & Greeting + Avatar (right)
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box {
                        HeroGlassCircleButton(
                            icon = Icons.Rounded.Notifications,
                            contentDescription = "Thông báo",
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onNotificationTap()
                            },
                        )
                        if (unreadCount > 0) {
                            Box(
                                modifier = Modifier
                                    .align(Alignment.TopEnd)
                                    .offset(x = (-2).dp, y = 2.dp)
                                    .defaultMinSize(minWidth = 10.dp, minHeight = 10.dp)
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(Color(0xFFEF4444))
                                    .border(1.dp, Color.White, RoundedCornerShape(8.dp))
                                    .padding(horizontal = 4.dp, vertical = 1.dp),
                                contentAlignment = Alignment.Center,
                            ) {
                                Text(
                                    text = if (unreadCount > 99) "99+" else "$unreadCount",
                                    color = Color.White,
                                    fontSize = 9.sp,
                                    fontWeight = FontWeight.Bold,
                                    lineHeight = 10.sp,
                                )
                            }
                        }
                    }

                    HeroGlassCircleButton(
                        icon = Icons.Rounded.Search,
                        contentDescription = "Tìm kiếm",
                        onClick = {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onSearchTap()
                        },
                    )
                }

                Spacer(modifier = Modifier.width(8.dp))

                Row(
                    modifier = Modifier
                        .weight(1f)
                        .defaultMinSize(minHeight = 44.dp)
                        .clip(RoundedCornerShape(24.dp))
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onProfileTap()
                        },
                    horizontalArrangement = Arrangement.End,
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Column(
                        modifier = Modifier.weight(1f, fill = false),
                        horizontalAlignment = Alignment.End,
                    ) {
                        Text(
                            text = "Xin chào,",
                            fontFamily = BeVietnamProFontFamily,
                            color = Color.White.copy(alpha = 0.70f),
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Medium,
                        )
                        Text(
                            text = displayName.ifBlank { "Chưa có thông tin" },
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            style = TextStyle(
                                fontFamily = BeVietnamProFontFamily,
                                color = Color.White,
                                fontSize = 15.sp,
                                fontWeight = FontWeight.Bold,
                                letterSpacing = 0.2.sp,
                                shadow = Shadow(
                                    color = Color.Black.copy(alpha = 0.45f),
                                    offset = Offset(0f, 2f),
                                    blurRadius = 8f,
                                ),
                            ),
                        )
                    }
                    Spacer(modifier = Modifier.width(8.dp))
                    HeroUserAvatar(
                        avatarUrl = avatarUrl,
                        borderColor = heroHighlight,
                        accentGlow = tokens.accentGlow,
                        cardColors = tokens.balanceCardColors,
                    )
                }
            }

            Spacer(modifier = Modifier.height(18.dp))

            // ROW 2: Chip EMV + TK THANH TOÁN & Huy hiệu SenBank Premier
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.SpaceBetween,
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    modifier = Modifier.weight(1f, fill = false),
                ) {
                    Icon(
                        imageVector = Icons.Rounded.CreditCard,
                        contentDescription = null,
                        tint = heroHighlight,
                        modifier = Modifier.size(18.dp),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Icon(
                        imageVector = Icons.Rounded.Contactless,
                        contentDescription = null,
                        tint = Color.White.copy(alpha = 0.70f),
                        modifier = Modifier.size(15.dp),
                    )
                    Spacer(modifier = Modifier.width(8.dp))
                    Text(
                        text = "TK THANH TOÁN",
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.70f),
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 0.8.sp,
                    )
                }

                Spacer(modifier = Modifier.width(8.dp))

                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(16.dp))
                        .background(lerp(Color.Black, tokens.brandPrimaryDark, 0.45f).copy(alpha = 0.48f))
                        .border(0.8.dp, heroHighlight.copy(alpha = 0.55f), RoundedCornerShape(16.dp))
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onPremierTap()
                        }
                        .padding(horizontal = 9.dp, vertical = 3.5.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    SenAssetImage(
                        relativePath = SenMediaPaths.LOTUS_MARK,
                        contentDescription = null,
                        contentScale = ContentScale.Fit,
                        modifier = Modifier.size(14.dp),
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    Text(
                        text = "SenBank Premier",
                        fontFamily = BeVietnamProFontFamily,
                        color = heroHighlight,
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.Bold,
                        letterSpacing = 0.2.sp,
                    )
                }
            }

            Spacer(modifier = Modifier.height(6.dp))

            // ROW 3: STK copy chip + Khả dụng eye toggle
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    text = "STK:",
                    fontFamily = BeVietnamProFontFamily,
                    color = Color.White.copy(alpha = 0.70f),
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Medium,
                )
                Spacer(modifier = Modifier.width(6.dp))
                Box(modifier = Modifier.weight(1f, fill = false)) {
                    CopyStkChip(accountNumber = accountNumber)
                }
                Spacer(modifier = Modifier.weight(1f))
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .clickable {
                            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                            onToggleVisibility()
                        }
                        .padding(horizontal = 6.dp, vertical = 6.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Text(
                        text = "Khả dụng",
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.70f),
                        fontSize = 11.5.sp,
                        fontWeight = FontWeight.Medium,
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    AnimatedContent(
                        targetState = isHidden,
                        transitionSpec = {
                            (fadeIn(tween(180)) + scaleIn(initialScale = 0.78f, animationSpec = AppMotionTokens.SnappySpring)) togetherWith
                                (fadeOut(tween(140)) + scaleOut(targetScale = 0.78f))
                        },
                        label = "eye_morph",
                    ) { hidden ->
                        Icon(
                            imageVector = if (hidden) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                            contentDescription = "Ẩn/Hiện số dư",
                            tint = Color.White,
                            modifier = Modifier.size(16.dp),
                        )
                    }
                }
            }

            Spacer(modifier = Modifier.height(2.dp))

            // ROW 4: Balance display with Tabular Figures or skeleton
            if (isBalanceLoading && !isHidden) {
                Row(
                    verticalAlignment = Alignment.Bottom,
                    horizontalArrangement = Arrangement.spacedBy(7.dp),
                ) {
                    SenSkeletonBox(height = 28.dp, shape = RoundedCornerShape(8.dp), modifier = Modifier.width(148.dp))
                    SenSkeletonBox(height = 15.dp, shape = RoundedCornerShape(5.dp), modifier = Modifier.width(34.dp))
                }
            } else {
                Row(
                    verticalAlignment = Alignment.Bottom,
                ) {
                    Text(
                        text = displayAmount,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        style = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 28.sp,
                            fontWeight = FontWeight.ExtraBold,
                            color = Color.White,
                            letterSpacing = 0.6.sp,
                            shadow = Shadow(
                                color = Color.Black.copy(alpha = 0.54f),
                                offset = Offset(0f, 3f),
                                blurRadius = 12f,
                            ),
                        ).withTabularFigures(),
                    )
                    Spacer(modifier = Modifier.width(7.dp))
                    Text(
                        text = "VND",
                        style = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 14.sp,
                            fontWeight = FontWeight.Bold,
                            color = heroHighlight,
                            letterSpacing = 0.8.sp,
                            shadow = Shadow(
                                color = Color.Black.copy(alpha = 0.45f),
                                offset = Offset(0f, 2f),
                                blurRadius = 6f,
                            ),
                        ),
                        modifier = Modifier.padding(bottom = 3.dp),
                    )
                }
            }

            // ROW 5: Chip hạn mức thấu chi (khi có)
            if (overdraftLimit > BigDecimal.ZERO && !isHidden) {
                Spacer(modifier = Modifier.height(8.dp))
                val isOverdrawn = balance < BigDecimal.ZERO
                Row(
                    modifier = Modifier
                        .clip(RoundedCornerShape(16.dp))
                        .background(lerp(Color.Black, tokens.brandPrimaryDark, 0.55f).copy(alpha = 0.42f))
                        .border(
                            width = 0.8.dp,
                            color = if (isOverdrawn) Color(0xFFF59E0B).copy(alpha = 0.55f) else heroHighlight.copy(alpha = 0.45f),
                            shape = RoundedCornerShape(16.dp),
                        )
                        .padding(horizontal = 10.dp, vertical = 4.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = if (isOverdrawn) Icons.Rounded.Error else Icons.Rounded.ArrowCircleDown,
                        contentDescription = null,
                        tint = if (isOverdrawn) Color(0xFFF59E0B) else heroHighlight,
                        modifier = Modifier.size(13.dp),
                    )
                    Spacer(modifier = Modifier.width(5.dp))
                    val limitMsg = if (isOverdrawn) {
                        "Dư nợ thấu chi ${MoneyFormatter.formatVnd(balance.abs())} — khả dụng ${MoneyFormatter.formatVnd(totalAvailable)}"
                    } else {
                        "Tiền ví: ${MoneyFormatter.formatVnd(balance)} • Thấu chi: ${MoneyFormatter.formatVnd(overdraftLimit)}"
                    }
                    Text(
                        text = limitMsg,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        fontFamily = BeVietnamProFontFamily,
                        color = Color.White.copy(alpha = 0.88f),
                        fontSize = 10.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        letterSpacing = 0.2.sp,
                    )
                }
            }
        }
    }
}

private val HERO_EDGE_MASK_BRUSH = Brush.verticalGradient(
    colorStops = arrayOf(
        0.00f to Color.Black,
        0.35f to Color.Black,
        0.45f to Color.Black.copy(alpha = 0.85f),
        0.55f to Color.Black.copy(alpha = 0.70f),
        0.65f to Color.Black.copy(alpha = 0.50f),
        0.75f to Color.Black.copy(alpha = 0.30f),
        0.84f to Color.Black.copy(alpha = 0.15f),
        0.92f to Color.Black.copy(alpha = 0.08f),
        1.00f to Color.Transparent,
    ),
)

private val HERO_DARK_ORB_BRUSH = Brush.radialGradient(
    colors = listOf(Color(0xCCFB0208), Color(0xFF800002), Color(0xFF140000), Color.Black),
    center = Offset(x = 760f, y = 260f),
    radius = 900f,
)

private val HERO_GLASS_FILL_BRUSH = Brush.verticalGradient(
    listOf(Color(0x5CFBFBFF), Color(0x36FBFBFF)),
)

private val HERO_GLASS_BORDER_BRUSH = Brush.verticalGradient(
    listOf(Color.White.copy(alpha = 0.72f), Color.White.copy(alpha = 0.24f)),
)

@Composable
private fun HeroBannerBackdrop(
    linkedHeroBannerId: String,
    customHeroBannerPath: String?,
    tokens: SenThemeTokens,
    isDefaultTheme: Boolean,
    scrimTop: Color,
    scrimMid: Color,
    modifier: Modifier = Modifier,
) {
    val palette = heroFallbackForPreset(linkedHeroBannerId)
    val themeBlend = if (isDefaultTheme) 0f else 0.18f
    val backdropBrush = remember(palette, tokens.balanceCardColors, themeBlend) {
        val topColor = lerp(palette.top, tokens.balanceCardColors.first(), themeBlend)
        val bottomColor = lerp(palette.bottom, tokens.balanceCardColors[2], themeBlend)
        val midColor = lerp(topColor, bottomColor, 0.45f)
        Brush.verticalGradient(
            colorStops = arrayOf(
                0.00f to topColor,
                0.35f to midColor,
                0.50f to bottomColor,
                0.60f to bottomColor.copy(alpha = 0.95f),
                0.68f to bottomColor.copy(alpha = 0.85f),
                0.76f to bottomColor.copy(alpha = 0.70f),
                0.84f to bottomColor.copy(alpha = 0.50f),
                0.90f to bottomColor.copy(alpha = 0.30f),
                0.95f to bottomColor.copy(alpha = 0.15f),
                1.00f to Color.Transparent,
            ),
        )
    }
    val scrimBrush = remember(scrimTop, scrimMid) {
        Brush.linearGradient(
            colorStops = arrayOf(
                0.00f to scrimTop,
                0.45f to scrimMid,
                0.85f to Color.Transparent,
            ),
            start = Offset.Zero,
            end = Offset(900f, 900f),
        )
    }
    val bottomTintBrush = remember(tokens.isDark, tokens.meshColors) {
        Brush.verticalGradient(
            colorStops = arrayOf(
                0.76f to Color.Transparent,
                1.00f to if (tokens.isDark) {
                    Color(0xFF040203).copy(alpha = 0.85f)
                } else {
                    tokens.meshColors[1].copy(alpha = 0.24f)
                },
            ),
        )
    }

    Box(modifier = modifier.background(backdropBrush)) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer { compositingStrategy = CompositingStrategy.Offscreen }
                .drawWithContent {
                    drawContent()
                    // BlendMode.DstIn fading out bottom edge cleanly matching Flutter ShaderMask
                    drawRect(
                        brush = HERO_EDGE_MASK_BRUSH,
                        blendMode = BlendMode.DstIn,
                    )
                },
        ) {
            val hasCustomBanner = remember(customHeroBannerPath) {
                !customHeroBannerPath.isNullOrBlank() && File(customHeroBannerPath).exists()
            }
            when {
                linkedHeroBannerId == "custom" &&
                    !customHeroBannerPath.isNullOrBlank() &&
                    hasCustomBanner -> {
                    val context = LocalContext.current
                    val customBannerRequest = remember(customHeroBannerPath, context) {
                        ImageRequest.Builder(context)
                            .data(File(customHeroBannerPath))
                            .size(1080, 720)
                            .precision(Precision.INEXACT)
                            .crossfade(false)
                            .build()
                    }
                    AsyncImage(
                        model = customBannerRequest,
                        contentDescription = "Hero Banner tùy chỉnh",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                    )
                }
                linkedHeroBannerId == "crimson_aura" ||
                    (tokens.isDark && linkedHeroBannerId == SenThemePresets.byId(tokens.presetId).linkedHeroBannerId) -> {
                    // Dark mode Crimson Aura backdrop orb matching CrimsonAuraBackground
                    Box(
                        modifier = Modifier
                            .fillMaxSize()
                            .background(HERO_DARK_ORB_BRUSH),
                    )
                }
                else -> {
                    SenAssetImage(
                        relativePath = SenMediaPaths.heroBannerForPreset(linkedHeroBannerId),
                        contentDescription = "Hero Banner Sen Hồng",
                        contentScale = ContentScale.Crop,
                        modifier = Modifier.fillMaxSize(),
                        maxWidthPx = 1080,
                        maxHeightPx = 720,
                    )
                }
            }

            // Diagonal top-left text-protection scrim
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(scrimBrush),
            )

            if (!isDefaultTheme || tokens.isDark) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(bottomTintBrush),
                )
            }
        }
    }
}

@Composable
private fun HeroGlassCircleButton(
    icon: ImageVector,
    contentDescription: String,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .size(44.dp)
            .softPressScale(pressedScale = 0.90f, springSpec = AppMotionTokens.SnappySpring)
            .clip(CircleShape)
            .background(HERO_GLASS_FILL_BRUSH)
            .border(
                width = 0.85.dp,
                brush = HERO_GLASS_BORDER_BRUSH,
                shape = CircleShape,
            )
            .clickable(onClick = onClick),
        contentAlignment = Alignment.Center,
    ) {
        Icon(
            imageVector = icon,
            contentDescription = contentDescription,
            tint = Color.White,
            modifier = Modifier.size(19.dp),
        )
    }
}

@Composable
private fun HeroUserAvatar(
    avatarUrl: String?,
    borderColor: Color,
    accentGlow: Color,
    cardColors: List<Color>,
) {
    val context = LocalContext.current
    val localAvatarBitmap = remember(avatarUrl) { decodeAvatarDataUri(avatarUrl) }
    val fallbackBrush = remember(cardColors) {
        Brush.linearGradient(colors = listOf(cardColors[0], cardColors[1]))
    }
    Box(
        modifier = Modifier
            .size(38.dp)
            .shadow(
                elevation = 8.dp,
                shape = CircleShape,
                ambientColor = accentGlow.copy(alpha = 0.25f),
                spotColor = accentGlow.copy(alpha = 0.25f),
            )
            .clip(CircleShape)
            .border(1.5.dp, borderColor, CircleShape)
            .background(Color.White),
        contentAlignment = Alignment.Center,
    ) {
        val fallback: @Composable () -> Unit = {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(fallbackBrush),
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Rounded.Person,
                    contentDescription = "Hồ sơ",
                    tint = lerp(accentGlow, Color.White, 0.35f),
                    modifier = Modifier.size(21.dp),
                )
            }
        }

        if (localAvatarBitmap != null) {
            Image(
                bitmap = localAvatarBitmap,
                contentDescription = "Ảnh đại diện",
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
            )
        } else if (!avatarUrl.isNullOrBlank()) {
            var avatarLoaded by remember(avatarUrl) { mutableStateOf(false) }
            var avatarFailed by remember(avatarUrl) { mutableStateOf(false) }
            if (!avatarLoaded || avatarFailed) {
                fallback()
            }
            if (!avatarFailed) {
                val req = remember(avatarUrl, context) {
                    ImageRequest.Builder(context)
                        .data(avatarUrl)
                        .size(160, 160)
                        .precision(Precision.INEXACT)
                        .crossfade(true)
                        .build()
                }
                AsyncImage(
                    model = req,
                    contentDescription = "Ảnh đại diện",
                    contentScale = ContentScale.Crop,
                    onSuccess = { avatarLoaded = true },
                    onError = { avatarFailed = true },
                    modifier = Modifier.fillMaxSize(),
                )
            }
        } else {
            fallback()
        }
    }
}

@Composable
private fun CopyStkChip(accountNumber: String) {
    val tokens = SenTheme.tokens
    val heroHighlight = lerp(tokens.accentGlow, Color.White, 0.36f)
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    var copied by remember { mutableStateOf(false) }

    LaunchedEffect(copied) {
        if (copied) {
            delay(2000L)
            copied = false
        }
    }

    val chipBg by animateColorAsState(
        targetValue = if (copied) {
            heroHighlight.copy(alpha = 0.18f)
        } else {
            lerp(Color.Black, tokens.brandPrimaryDark, 0.55f).copy(alpha = 0.36f)
        },
        animationSpec = tween(200),
        label = "copy_stk_bg",
    )
    val chipBorder by animateColorAsState(
        targetValue = if (copied) heroHighlight.copy(alpha = 0.85f) else Color.White.copy(alpha = 0.20f),
        animationSpec = tween(200),
        label = "copy_stk_border",
    )

    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(12.dp))
            .background(chipBg)
            .border(0.8.dp, chipBorder, RoundedCornerShape(12.dp))
            .clickable {
                if (accountNumber.isBlank()) return@clickable
                val cm = context.getSystemService(ClipboardManager::class.java)
                cm?.setPrimaryClip(ClipData.newPlainText("STK Sen Hồng", accountNumber))
                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                copied = true
                Toast.makeText(context, "Đã sao chép STK: $accountNumber", Toast.LENGTH_SHORT).show()
            }
            .padding(horizontal = 8.dp, vertical = 3.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(
            text = accountNumber.ifBlank { "Chưa có số tài khoản" },
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            fontFamily = BeVietnamProFontFamily,
            color = Color.White,
            fontSize = 13.sp,
            fontWeight = FontWeight.Bold,
            letterSpacing = 1.0.sp,
        )
        Spacer(modifier = Modifier.width(5.dp))
        AnimatedContent(
            targetState = copied,
            transitionSpec = {
                (fadeIn(tween(180)) + scaleIn(initialScale = 0.72f, animationSpec = AppMotionTokens.SnappySpring)) togetherWith
                    (fadeOut(tween(120)) + scaleOut(targetScale = 0.72f))
            },
            label = "copy_stk_icon_morph",
        ) { isCopied ->
            Icon(
                imageVector = if (isCopied) Icons.Rounded.CheckCircle else Icons.Rounded.ContentCopy,
                contentDescription = "Sao chép STK",
                tint = if (isCopied) heroHighlight else Color.White.copy(alpha = 0.70f),
                modifier = Modifier.size(13.dp),
            )
        }
    }
}
