package com.senhong.bank.core.designsystem.kits

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.withTabularFigures

/**
 * Port 1-1 bộ `profile_layout_kit.dart` của bản Flutter cho cụm màn Hồ sơ người dùng:
 * - `ProfileScaffoldAppBar` (`<` bên trái, tiêu đề căn trái màu `brandPrimaryText`, nút Home bên phải)
 * - `ProfileSurfaceCard` (card trắng ngọc trai `0xF7FFFFFF` viền mảnh `0.8.dp`)
 * - `ProfileHeroOverlapCard` (Hero Card có Avatar / Huy hiệu tròn nổi tràn mép trên 50%)
 * - `ProfileHeroEmblemBadge` (huy hiệu tròn viền trắng 3.5dp + gradient + badge góc phải dưới)
 * - `ProfileStatusMiniTile` (ô trạng thái mini trong hàng 2 cột bên trong Hero Card)
 * - `ProfileHighlightActionBox` (khối nổi bật Điểm Loyalty / Hạn mức ngày / Smart OTP / Chip NFC)
 * - `ProfileActionMenuCard` (card menu danh sách chuẩn viền mảnh + icon hộp 34dp)
 */
@Composable
fun ProfileScaffoldAppBar(
    title: String,
    onBack: () -> Unit,
    onHome: (() -> Unit)? = null,
    actions: (@Composable RowScope.() -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .statusBarsPadding()
            .heightIn(min = 56.dp)
            .padding(horizontal = 12.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(
            modifier = Modifier
                .size(42.dp)
                .shadow(
                    elevation = if (tokens.isDark) 0.dp else 2.dp,
                    shape = CircleShape,
                    ambientColor = Color.Black.copy(alpha = 0.08f),
                )
                .clip(CircleShape)
                .background(if (tokens.isDark) tokens.surfaceGlass else Color.White.copy(alpha = 0.92f))
                .border(0.75.dp, if (tokens.isDark) tokens.surfaceHairlineBorder else Color(0xFFCBD5E1), CircleShape)
                .clickable {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onBack()
                },
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Rounded.ChevronLeft,
                contentDescription = "Quay lại",
                tint = tokens.textPrimary,
                modifier = Modifier.size(24.dp),
            )
        }

        Text(
            text = title,
            fontSize = 18.5.sp,
            fontWeight = FontWeight.Bold,
            color = tokens.brandPrimaryText,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f),
        )

        if (actions != null) {
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(4.dp),
                content = actions,
            )
        }

        if (onHome != null) {
            Box(
                modifier = Modifier
                    .size(42.dp)
                    .clip(CircleShape)
                    .clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onHome()
                    },
                contentAlignment = Alignment.Center,
            ) {
                Icon(
                    imageVector = Icons.Rounded.Home,
                    contentDescription = "Về trang chủ",
                    tint = tokens.textPrimary,
                    modifier = Modifier.size(21.dp),
                )
            }
        }
    }
}

@Composable
fun ProfileSectionLabel(
    title: String,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    Text(
        text = title,
        fontSize = 11.5.sp,
        fontWeight = FontWeight.Bold,
        letterSpacing = 0.8.sp,
        color = tokens.textSecondary,
        modifier = modifier.padding(start = 4.dp, bottom = 6.dp),
    )
}

@Composable
fun ProfileSurfaceCard(
    modifier: Modifier = Modifier,
    cornerRadius: Dp = 20.dp,
    borderColor: Color? = null,
    backgroundColor: Color? = null,
    contentPadding: PaddingValues = PaddingValues(0.dp),
    content: @Composable ColumnScope.() -> Unit,
) {
    val tokens = SenTheme.tokens
    val shape = RoundedCornerShape(cornerRadius)
    val bg = backgroundColor ?: if (tokens.isDark) tokens.surfaceGlass else Color(0xF7FFFFFF)
    val border = borderColor ?: if (tokens.isDark) tokens.surfaceHairlineBorder else Color.Black.copy(alpha = 0.065f)

    Column(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (tokens.isDark) 4.dp else 3.dp,
                shape = shape,
                ambientColor = Color.Black.copy(alpha = 0.05f),
                spotColor = Color.Black.copy(alpha = 0.04f),
            )
            .clip(shape)
            .background(bg)
            .border(0.8.dp, border, shape)
            .padding(contentPadding),
        content = content,
    )
}

@Composable
fun ProfileHeroOverlapCard(
    topBadge: @Composable BoxScope.() -> Unit,
    badgeSize: Dp = 88.dp,
    overlapFactor: Float = 0.5f,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val topOverlap = badgeSize * overlapFactor
    val innerTopSpacer = badgeSize - topOverlap + 12.dp

    Box(
        modifier = modifier.fillMaxWidth(),
        contentAlignment = Alignment.TopCenter,
    ) {
        ProfileSurfaceCard(
            modifier = Modifier.padding(top = topOverlap),
            contentPadding = PaddingValues(start = 16.dp, top = 0.dp, end = 16.dp, bottom = 16.dp),
        ) {
            Spacer(modifier = Modifier.height(innerTopSpacer))
            content()
        }
        Box(
            modifier = Modifier.align(Alignment.TopCenter),
            contentAlignment = Alignment.Center,
            content = topBadge,
        )
    }
}

@Composable
fun ProfileHeroEmblemBadge(
    icon: ImageVector,
    size: Dp = 86.dp,
    accentColor: Color? = null,
    trailingBadge: (@Composable () -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val accent = accentColor ?: tokens.brandPrimary
    val ringColor = if (tokens.isDark) Color(0xFF230B0E) else Color.White
    val gradColors = if (tokens.isDark) {
        listOf(lerp(Color(0xFF230B0E), accent, 0.22f), lerp(Color(0xFF230B0E), accent, 0.42f))
    } else {
        listOf(lerp(Color.White, accent, 0.14f), lerp(Color.White, accent, 0.28f))
    }

    Box(
        modifier = Modifier.size(width = size + 8.dp, height = size),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(size)
                .shadow(
                    elevation = 8.dp,
                    shape = CircleShape,
                    ambientColor = accent.copy(alpha = 0.18f),
                    spotColor = accent.copy(alpha = 0.18f),
                )
                .clip(CircleShape)
                .background(ringColor)
                .border(3.5.dp, ringColor, CircleShape)
                .padding(3.5.dp)
                .clip(CircleShape)
                .background(Brush.linearGradient(gradColors)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                tint = tokens.brandPrimaryText,
                modifier = Modifier.size(size * 0.42f),
            )
        }
        if (trailingBadge != null) {
            Box(
                modifier = Modifier
                    .align(Alignment.BottomEnd)
                    .padding(end = 2.dp),
            ) {
                trailingBadge()
            }
        }
    }
}

@Composable
fun ProfileStatusMiniTile(
    icon: ImageVector,
    title: String,
    subtitle: String? = null,
    iconColor: Color? = null,
    onClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val resolvedIconColor = iconColor ?: tokens.brandPrimaryText
    val shape = RoundedCornerShape(14.dp)

    Row(
        modifier = modifier
            .defaultMinSize(minHeight = 58.dp)
            .clip(shape)
            .background(if (tokens.isDark) Color(0xFF230B0E) else Color.White)
            .border(0.8.dp, if (tokens.isDark) tokens.surfaceHairlineBorder else Color.Black.copy(alpha = 0.08f), shape)
            .then(
                if (onClick != null) {
                    Modifier.clickable {
                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                        onClick()
                    }
                } else {
                    Modifier
                },
            )
            .padding(horizontal = 10.dp, vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Box(
            modifier = Modifier
                .size(30.dp)
                .clip(RoundedCornerShape(9.dp))
                .background(resolvedIconColor.copy(alpha = if (tokens.isDark) 0.18f else 0.10f)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = resolvedIconColor, modifier = Modifier.size(17.dp))
        }
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.Center) {
            Text(
                text = title,
                fontSize = if (subtitle == null) 12.5.sp else 11.sp,
                fontWeight = if (subtitle == null) FontWeight.SemiBold else FontWeight.Medium,
                color = if (subtitle == null) tokens.textPrimary else tokens.textSecondary,
                maxLines = if (subtitle == null) 2 else 1,
                overflow = TextOverflow.Ellipsis,
                lineHeight = 15.sp,
            )
            if (subtitle != null) {
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.titleSmall.withTabularFigures().copy(
                        fontSize = 13.5.sp,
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

@Composable
fun ProfileHighlightActionBox(
    label: String,
    value: String,
    ctaLabel: String,
    onCtaClick: (() -> Unit)? = null,
    valueIcon: (@Composable () -> Unit)? = null,
    linkText: String? = null,
    onLinkClick: (() -> Unit)? = null,
    bottomExtra: (@Composable () -> Unit)? = null,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val shape = RoundedCornerShape(16.dp)

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(shape)
            .background(if (tokens.isDark) Color(0xFF230B0E) else Color.White)
            .border(0.8.dp, if (tokens.isDark) tokens.surfaceHairlineBorder else Color.Black.copy(alpha = 0.08f), shape)
            .padding(horizontal = 14.dp, vertical = 12.dp),
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(
                    text = label.uppercase(),
                    fontSize = 11.sp,
                    fontWeight = FontWeight.Bold,
                    letterSpacing = 0.6.sp,
                    color = tokens.textSecondary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    Text(
                        text = value,
                        style = MaterialTheme.typography.headlineSmall.withTabularFigures().copy(
                            fontSize = 21.sp,
                            fontWeight = FontWeight.ExtraBold,
                        ),
                        color = tokens.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    if (valueIcon != null) valueIcon()
                }
                if (linkText != null) {
                    Row(
                        modifier = Modifier
                            .clip(RoundedCornerShape(8.dp))
                            .then(
                                if (onLinkClick != null) {
                                    Modifier.clickable {
                                        haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                        onLinkClick()
                                    }
                                } else {
                                    Modifier
                                },
                            )
                            .padding(vertical = 2.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            text = linkText,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.Bold,
                            color = tokens.brandPrimaryText,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        Icon(
                            imageVector = Icons.Rounded.ChevronRight,
                            contentDescription = null,
                            tint = tokens.brandPrimaryText,
                            modifier = Modifier.size(15.dp),
                        )
                    }
                }
            }

            Button(
                onClick = {
                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                    onCtaClick?.invoke()
                },
                enabled = onCtaClick != null,
                shape = CircleShape,
                colors = ButtonDefaults.buttonColors(
                    containerColor = tokens.buttonPrimaryBg,
                    contentColor = tokens.buttonPrimaryFg,
                ),
                contentPadding = PaddingValues(horizontal = 16.dp, vertical = 10.dp),
                modifier = Modifier.defaultMinSize(minWidth = 84.dp, minHeight = 40.dp),
            ) {
                Text(ctaLabel, fontSize = 13.sp, fontWeight = FontWeight.Bold)
            }
        }

        if (bottomExtra != null) {
            Spacer(modifier = Modifier.height(10.dp))
            bottomExtra()
        }
    }
}

data class ProfileActionMenuItemSpec(
    val icon: ImageVector,
    val title: String,
    val subtitle: String? = null,
    val trailingText: String? = null,
    val trailingColor: Color? = null,
    val onClick: (() -> Unit)? = null,
)

@Composable
fun ProfileActionMenuCard(
    items: List<ProfileActionMenuItemSpec>,
    modifier: Modifier = Modifier,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current

    ProfileSurfaceCard(modifier = modifier) {
        items.forEachIndexed { idx, item ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .then(
                        if (item.onClick != null) {
                            Modifier.clickable {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                item.onClick.invoke()
                            }
                        } else {
                            Modifier
                        },
                    )
                    .padding(horizontal = 16.dp, vertical = 13.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(34.dp)
                        .clip(RoundedCornerShape(10.dp))
                        .background(tokens.brandPrimary.copy(alpha = if (tokens.isDark) 0.18f else 0.08f)),
                    contentAlignment = Alignment.Center,
                ) {
                    Icon(
                        imageVector = item.icon,
                        contentDescription = null,
                        tint = tokens.brandPrimaryText,
                        modifier = Modifier.size(19.dp),
                    )
                }
                Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                    Text(
                        text = item.title,
                        fontSize = 14.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = tokens.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    if (!item.subtitle.isNullOrBlank()) {
                        Text(
                            text = item.subtitle,
                            fontSize = 12.sp,
                            color = tokens.textSecondary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                if (!item.trailingText.isNullOrBlank()) {
                    Text(
                        text = item.trailingText,
                        fontSize = 12.sp,
                        fontWeight = FontWeight.Bold,
                        color = item.trailingColor ?: tokens.brandPrimaryText,
                        maxLines = 1,
                    )
                }
                Icon(
                    imageVector = Icons.Rounded.ChevronRight,
                    contentDescription = null,
                    tint = tokens.textSecondary.copy(alpha = 0.7f),
                    modifier = Modifier.size(18.dp),
                )
            }
            if (idx < items.lastIndex) {
                HorizontalDivider(
                    modifier = Modifier.padding(start = 62.dp, end = 16.dp),
                    thickness = 0.6.dp,
                    color = tokens.surfaceHairlineBorder,
                )
            }
        }
    }
}
