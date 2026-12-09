package com.senhong.bank.core.designsystem.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectHorizontalDragGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CardGiftcard
import androidx.compose.material.icons.rounded.CreditCard
import androidx.compose.material.icons.rounded.GridView
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemeTokens
import io.github.itshedimisawi.vitro.Glass
import io.github.itshedimisawi.vitro.GlassAppearance
import io.github.itshedimisawi.vitro.GlassBackdrop
import io.github.itshedimisawi.vitro.GlassEffectState
import io.github.itshedimisawi.vitro.glassEffect
import io.github.itshedimisawi.vitro.glassEffectContainer
import io.github.itshedimisawi.vitro.rememberGlassEffectState
import kotlin.math.roundToInt

/**
 * Khoảng đệm đáy bắt buộc ở cuối mọi LazyColumn/Column cuộn để thanh Bottom Bar nổi không che nội dung.
 */
val LiquidGlassBottomBarClearance = 118.dp

enum class SenMainTab(
    val label: String,
    val icon: ImageVector,
    val hasBadge: Boolean = false,
) {
    HOME("Trang chủ", Icons.Rounded.Home),
    CARDS("Thẻ", Icons.Rounded.CreditCard),
    PROMOTIONS("Ưu đãi", Icons.Rounded.CardGiftcard, hasBadge = true),
    MORE("Xem thêm", Icons.Rounded.GridView),
}

/**
 * Thanh điều hướng đáy Liquid Glass 2 mảnh dùng thư viện Vitro (AGSL shader trên Android 13+,
 * blur/snapshot fallback trên Android thấp hơn):
 * - Capsule 4 Tab với thấu kính trượt lò xo & hỗ trợ vuốt ngang chọn tab.
 * - Nút Quét QR tròn tách rời tích hợp `AnimatedScanQrIcon` trong RenderNode độc lập để tránh
 *   invalidating toàn bộ GlassNode / BackdropNode khi đứng yên.
 */
@Composable
fun LiquidGlassBottomBar(
    selectedTab: SenMainTab,
    onTabSelected: (SenMainTab) -> Unit,
    onQrScanClick: () -> Unit,
    modifier: Modifier = Modifier,
    backdrop: GlassBackdrop? = null,
) {
    val tokens = SenTheme.tokens
    val haptics = LocalHapticFeedback.current
    val density = LocalDensity.current

    val pillState = rememberGlassEffectState()
    val qrState = rememberGlassEffectState()
    val glassMaterial = remember {
        Glass.Clear.copy(
            blurRadius = 2.dp,
            refractionHeight = 12.dp,
            refractionAmount = 26.dp,
            dispersion = 0.04f,
            magnification = 1.05f,
            saturation = 1.15f,
            brightness = 0.08f,
            highlightIntensity = 1.05f,
            shadowRadius = 24.dp,
            shadowOffset = 6.dp,
            shadowOpacity = 0.16f,
        ).interactive()
    }

    val isGlassDark by remember(backdrop, tokens.isDark) {
        derivedStateOf {
            if (backdrop != null) pillState.appearance == GlassAppearance.Dark else tokens.isDark
        }
    }
    val activeColor = when {
        tokens.isDark -> tokens.accentGlow
        isGlassDark -> Color.White
        else -> tokens.brandPrimary
    }
    val inactiveColor = if (isGlassDark) {
        Color.White.copy(alpha = 0.78f)
    } else {
        Color(0xFF334155).copy(alpha = 0.88f)
    }

    val isQrGlassDark by remember(backdrop, tokens.isDark) {
        derivedStateOf {
            if (backdrop != null) qrState.appearance == GlassAppearance.Dark else tokens.isDark
        }
    }
    val qrColor = when {
        tokens.isDark -> tokens.accentGlow
        isQrGlassDark -> Color.White
        else -> tokens.brandPrimary
    }

    // Fallback surface colors when rendered without a GlassBackdrop (e.g., Compose previews)
    val fallbackPillFill = if (tokens.isDark) Color(0xCC120C10) else Color(0xD9FBFBFF)
    val fallbackPillBorder = remember(tokens.isDark, tokens.accentGlow) {
        if (tokens.isDark) {
            Brush.verticalGradient(
                listOf(
                    Color.White.copy(alpha = 0.28f),
                    tokens.accentGlow.copy(alpha = 0.18f),
                    Color.White.copy(alpha = 0.10f),
                ),
            )
        } else {
            Brush.verticalGradient(
                listOf(
                    Color.White.copy(alpha = 0.96f),
                    Color(0x1A0F172A),
                    Color.White.copy(alpha = 0.72f),
                ),
            )
        }
    }
    val fallbackSheen = remember(tokens.isDark) {
        Brush.verticalGradient(
            listOf(
                Color.White.copy(alpha = if (tokens.isDark) 0.10f else 0.42f),
                Color.Transparent,
            ),
        )
    }

    val tabs = SenMainTab.entries
    val selectedIndex = tabs.indexOf(selectedTab).coerceAtLeast(0)
    val isDraggingState = remember { mutableStateOf(false) }
    val dragSlotState = remember { mutableFloatStateOf(selectedIndex.toFloat()) }
    val currentSelectedIndex by rememberUpdatedState(selectedIndex)
    val currentSelectedTab by rememberUpdatedState(selectedTab)

    val highlightedIndexState = remember {
        derivedStateOf {
            if (isDraggingState.value) {
                dragSlotState.floatValue.roundToInt().coerceIn(0, tabs.lastIndex)
            } else {
                currentSelectedIndex
            }
        }
    }

    val lensBrush = remember(backdrop != null, isGlassDark, tokens.isDark, tokens.brandPrimary) {
        if (backdrop != null) {
            if (isGlassDark) {
                Brush.verticalGradient(
                    listOf(
                        Color.White.copy(alpha = 0.16f),
                        tokens.brandPrimary.copy(alpha = 0.22f),
                    ),
                )
            } else {
                Brush.verticalGradient(
                    listOf(
                        Color.White.copy(alpha = 0.24f),
                        tokens.brandPrimary.copy(alpha = 0.14f),
                    ),
                )
            }
        } else {
            val alpha = if (tokens.isDark) 0.34f else 0.18f
            Brush.verticalGradient(
                listOf(
                    tokens.brandPrimary.copy(alpha = alpha),
                    tokens.brandPrimary.copy(alpha = alpha),
                ),
            )
        }
    }
    val lensBorderBrush = remember(isGlassDark, activeColor) {
        Brush.verticalGradient(
            listOf(
                Color.White.copy(alpha = if (isGlassDark) 0.30f else 0.55f),
                activeColor.copy(alpha = 0.22f),
            ),
        )
    }

    Row(
        modifier = modifier
            .fillMaxWidth()
            .navigationBarsPadding()
            .padding(horizontal = 16.dp, vertical = 14.dp)
            .then(
                if (backdrop != null) {
                    Modifier.glassEffectContainer(spacing = 8.5.dp)
                } else {
                    Modifier
                },
            ),
        horizontalArrangement = Arrangement.spacedBy(12.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // Left 4-Tab Liquid Glass Capsule (62dp height) with sliding spring lens & drag-to-scrub
        val pillShape = RoundedCornerShape(31.dp)
        Box(
            modifier = Modifier
                .weight(1f)
                .height(62.dp)
                .then(
                    if (backdrop != null) {
                        Modifier.glassEffect(
                            backdrop = backdrop,
                            glass = glassMaterial,
                            shape = pillShape,
                            state = pillState,
                        )
                    } else {
                        Modifier
                            .shadow(
                                elevation = if (tokens.isDark) 12.dp else 16.dp,
                                shape = pillShape,
                                ambientColor = Color.Black.copy(alpha = 0.12f),
                                spotColor = Color.Black.copy(alpha = 0.12f),
                            )
                            .clip(pillShape)
                            .background(fallbackPillFill)
                            .background(fallbackSheen)
                            .border(1.dp, fallbackPillBorder, pillShape)
                    },
                ),
        ) {
            val tabCount = tabs.size
            // Dùng layout width trực tiếp và scope drag/animation state xuống SlidingGlassLens để tránh BoxWithConstraints và không recompose cả thanh khi kéo.
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(horizontal = 4.dp, vertical = 4.dp)
                    .pointerInput(tabCount) {
                        var lastHapticSlot = currentSelectedIndex
                        detectHorizontalDragGestures(
                            onDragStart = { offset ->
                                val slotWidthPx = (size.width.toFloat() / tabCount).coerceAtLeast(1f)
                                isDraggingState.value = true
                                val slot = (offset.x / slotWidthPx - 0.5f)
                                    .coerceIn(0f, (tabCount - 1).toFloat())
                                dragSlotState.floatValue = slot
                                lastHapticSlot = slot.roundToInt().coerceIn(0, tabCount - 1)
                            },
                            onHorizontalDrag = { change, _ ->
                                change.consume()
                                val slotWidthPx = (size.width.toFloat() / tabCount).coerceAtLeast(1f)
                                val slot = (change.position.x / slotWidthPx - 0.5f)
                                    .coerceIn(0f, (tabCount - 1).toFloat())
                                dragSlotState.floatValue = slot
                                val snapped = slot.roundToInt().coerceIn(0, tabCount - 1)
                                if (snapped != lastHapticSlot) {
                                    lastHapticSlot = snapped
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                }
                            },
                            onDragEnd = {
                                val target = dragSlotState.floatValue.roundToInt().coerceIn(0, tabCount - 1)
                                isDraggingState.value = false
                                val targetTab = tabs[target]
                                if (targetTab != currentSelectedTab) {
                                    haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                    onTabSelected(targetTab)
                                }
                            },
                            onDragCancel = {
                                isDraggingState.value = false
                            },
                        )
                    },
            ) {
                SlidingGlassLens(
                    tabCount = tabCount,
                    selectedIndex = selectedIndex,
                    isDraggingState = isDraggingState,
                    dragSlotState = dragSlotState,
                    pillState = pillState,
                    lensBrush = lensBrush,
                    lensBorderBrush = lensBorderBrush,
                )

                Row(
                    modifier = Modifier.fillMaxSize(),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    tabs.forEachIndexed { index, tab ->
                        LiquidBottomBarTabItem(
                            tab = tab,
                            index = index,
                            highlightedIndexState = highlightedIndexState,
                            activeColor = activeColor,
                            inactiveColor = inactiveColor,
                            hasBackdrop = backdrop != null,
                            onClick = {
                                haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
                                onTabSelected(tab)
                            },
                        )
                    }
                }
            }
        }

        // Detached 62dp Circular Liquid Glass QR Button:
        // GlassNode and animated beam sit in separate sibling RenderNodes so idle beam ticks
        // never re-record GlassNode or BackdropNode.
        QrScanGlassButton(
            backdrop = backdrop,
            glassMaterial = glassMaterial,
            qrState = qrState,
            qrColor = qrColor,
            tokens = tokens,
            fallbackPillFill = fallbackPillFill,
            fallbackPillBorder = fallbackPillBorder,
            fallbackSheen = fallbackSheen,
            onClick = {
                haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                onQrScanClick()
            },
        )
    }
}

@Composable
private fun RowScope.LiquidBottomBarTabItem(
    tab: SenMainTab,
    index: Int,
    highlightedIndexState: State<Int>,
    activeColor: Color,
    inactiveColor: Color,
    hasBackdrop: Boolean,
    onClick: () -> Unit,
) {
    val isSelected by remember(index) {
        derivedStateOf { highlightedIndexState.value == index }
    }
    val tint by animateColorAsState(
        targetValue = if (isSelected) activeColor else inactiveColor,
        label = "tab_tint_${tab.name}",
    )
    val itemScaleState = animateFloatAsState(
        targetValue = if (isSelected) 1.05f else 1.0f,
        animationSpec = AppMotionTokens.SnappySpring,
        label = "tab_scale_${tab.name}",
    )
    val interactionSource = remember { MutableInteractionSource() }

    Column(
        modifier = Modifier
            .weight(1f)
            .defaultMinSize(minHeight = 52.dp)
            .then(
                if (!hasBackdrop) {
                    Modifier.softPressScale(
                        pressedScale = 0.93f,
                        springSpec = AppMotionTokens.BouncySpring,
                    )
                } else {
                    Modifier
                },
            )
            .clip(RoundedCornerShape(27.dp))
            .clickable(
                interactionSource = interactionSource,
                indication = null,
                onClick = onClick,
            )
            .graphicsLayer {
                val s = itemScaleState.value
                scaleX = s
                scaleY = s
            },
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Box {
            Icon(
                imageVector = tab.icon,
                contentDescription = tab.label,
                tint = tint,
                modifier = Modifier.size(22.dp),
            )
            if (tab.hasBadge) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .offset(x = 4.dp, y = (-2).dp)
                        .size(7.dp)
                        .clip(CircleShape)
                        .background(Color(0xFFFF3B30)),
                )
            }
        }
        Text(
            text = tab.label,
            style = MaterialTheme.typography.labelSmall.copy(
                fontSize = 10.5.sp,
                fontWeight = if (isSelected) FontWeight.Bold else FontWeight.Medium,
            ),
            color = tint,
            maxLines = 1,
        )
    }
}

@Composable
private fun SlidingGlassLens(
    tabCount: Int,
    selectedIndex: Int,
    isDraggingState: State<Boolean>,
    dragSlotState: State<Float>,
    pillState: GlassEffectState,
    lensBrush: Brush,
    lensBorderBrush: Brush,
) {
    val currentSelectedIndex by rememberUpdatedState(selectedIndex)
    val isDragging = isDraggingState.value
    val targetSlotState = remember {
        derivedStateOf { if (isDraggingState.value) dragSlotState.value else currentSelectedIndex.toFloat() }
    }
    val animatedIndexState = animateFloatAsState(
        targetValue = targetSlotState.value,
        animationSpec = if (isDragging) {
            spring(dampingRatio = 0.92f, stiffness = 1400f)
        } else {
            spring(dampingRatio = 0.74f, stiffness = 360f)
        },
        label = "liquid_lens_slot",
    )
    val lensSwellState = animateFloatAsState(
        targetValue = if (isDragging || pillState.isHeld) 1.045f else 1.0f,
        animationSpec = spring(dampingRatio = 0.65f, stiffness = 420f),
        label = "liquid_lens_swell",
    )
    Box(
        modifier = Modifier
            .layout { measurable, constraints ->
                val slotWidthPx = constraints.maxWidth.toFloat() / tabCount
                val slotW = slotWidthPx.roundToInt().coerceAtLeast(1)
                val placeable = measurable.measure(
                    constraints.copy(minWidth = slotW, maxWidth = slotW),
                )
                layout(slotW, placeable.height) {
                    val xOffset = (animatedIndexState.value * slotWidthPx).roundToInt()
                    placeable.placeRelativeWithLayer(xOffset, 0) {
                        val s = lensSwellState.value
                        scaleX = s
                        scaleY = s
                    }
                }
            }
            .fillMaxHeight()
            .clip(RoundedCornerShape(27.dp))
            .background(lensBrush)
            .border(
                width = 0.8.dp,
                brush = lensBorderBrush,
                shape = RoundedCornerShape(27.dp),
            ),
    )
}

@Composable
private fun QrScanGlassButton(
    backdrop: GlassBackdrop?,
    glassMaterial: Glass,
    qrState: GlassEffectState,
    qrColor: Color,
    tokens: SenThemeTokens,
    fallbackPillFill: Color,
    fallbackPillBorder: Brush,
    fallbackSheen: Brush,
    onClick: () -> Unit,
) {
    val qrInteractionSource = remember { MutableInteractionSource() }
    Box(
        modifier = Modifier.size(62.dp),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .then(
                    if (backdrop != null) {
                        Modifier
                            .glassEffect(
                                backdrop = backdrop,
                                glass = glassMaterial,
                                shape = CircleShape,
                                state = qrState,
                                interactionSource = qrInteractionSource,
                            )
                            .clickable(
                                interactionSource = qrInteractionSource,
                                indication = null,
                                onClick = onClick,
                            )
                    } else {
                        Modifier
                            .softPressScale(
                                pressedScale = 0.92f,
                                springSpec = AppMotionTokens.BouncySpring,
                            )
                            .shadow(
                                elevation = if (tokens.isDark) 12.dp else 16.dp,
                                shape = CircleShape,
                                ambientColor = Color.Black.copy(alpha = 0.12f),
                                spotColor = Color.Black.copy(alpha = 0.12f),
                            )
                            .clip(CircleShape)
                            .background(fallbackPillFill)
                            .background(fallbackSheen)
                            .border(1.dp, fallbackPillBorder, CircleShape)
                            .clickable(
                                interactionSource = qrInteractionSource,
                                indication = null,
                                onClick = onClick,
                            )
                    },
                ),
        )

        Box(
            modifier = Modifier
                .fillMaxSize()
                .graphicsLayer {
                    if (backdrop != null) {
                        val s = qrState.scale
                        val o = qrState.offset
                        scaleX = s.scaleX
                        scaleY = s.scaleY
                        translationX = o.x
                        translationY = o.y
                    }
                },
            contentAlignment = Alignment.Center,
        ) {
            AnimatedScanQrIcon(
                color = qrColor,
                size = 30.dp,
                repeat = true,
            )
        }
    }
}
