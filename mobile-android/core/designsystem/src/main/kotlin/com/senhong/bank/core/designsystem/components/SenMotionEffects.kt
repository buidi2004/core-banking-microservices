package com.senhong.bank.core.designsystem.components

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.EaseInOutSine
import androidx.compose.animation.core.EaseOutCubic
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.SpringSpec
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.VisibilityOff
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.BlendMode
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.SuspendingPointerInputModifierNode
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.Measurable
import androidx.compose.ui.layout.MeasureResult
import androidx.compose.ui.layout.MeasureScope
import androidx.compose.ui.node.CompositionLocalConsumerModifierNode
import androidx.compose.ui.node.DelegatingNode
import androidx.compose.ui.node.LayoutModifierNode
import androidx.compose.ui.node.ModifierNodeElement
import androidx.compose.ui.node.currentValueOf
import androidx.compose.ui.platform.InspectorInfo
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.sin

/**
 * Hệ thống Motion Tokens chuẩn 1-1 với `AppMotion` bản Flutter.
 */
object AppMotionTokens {
    const val FAST_MS = 100
    const val FADE_MS = 150
    const val STANDARD_MS = 300
    const val EMPHASIZED_MS = 400
    const val LONG_MS = 500
    const val AMBIENT_MS = 1750

    val SilkCubic = CubicBezierEasing(0.22f, 1.0f, 0.36f, 1.0f)
    val ExitCubic = CubicBezierEasing(0.32f, 0.0f, 0.67f, 0.0f)

    val SilkSpring: SpringSpec<Float> = spring(dampingRatio = 0.72f, stiffness = 210f)
    val SnappySpring: SpringSpec<Float> = spring(dampingRatio = 0.73f, stiffness = 290f)
    val GentleSpring: SpringSpec<Float> = spring(dampingRatio = 0.66f, stiffness = 185f)
    val BouncySpring: SpringSpec<Float> = spring(dampingRatio = 0.56f, stiffness = 230f)
}

/**
 * Các kiểu chuyển động vi mô theo ngữ nghĩa cho icon 3D — khớp 1-1 `ServiceIconMotion` bản Flutter.
 */
enum class ServiceIconMotion {
    BOUNCE_LIFT,
    TILT_RIGHT,
    FLIGHT_TAKEOFF,
    COIN_SPIN,
    PULSE_POP,
    WIGGLE_BELL,
}

private val GLEAM_COLORS = listOf(Color.Transparent, Color(0x3EFFFFFF), Color.Transparent)

/**
 * Hiệu ứng nhấn nhún lò xo vật lý `SoftPressScale` — dùng Modifier.Node để tránh overhead của composed{}.
 */
fun Modifier.softPressScale(
    pressedScale: Float = 0.964f,
    springSpec: SpringSpec<Float> = AppMotionTokens.SilkSpring,
    enabled: Boolean = true,
): Modifier = if (!enabled) {
    this
} else {
    this then SoftPressScaleElement(pressedScale = pressedScale, springSpec = springSpec)
}

private data class SoftPressScaleElement(
    val pressedScale: Float,
    val springSpec: SpringSpec<Float>,
) : ModifierNodeElement<SoftPressScaleNode>() {
    override fun create(): SoftPressScaleNode = SoftPressScaleNode(pressedScale, springSpec)

    override fun update(node: SoftPressScaleNode) {
        node.pressedScale = pressedScale
        node.springSpec = springSpec
    }

    override fun InspectorInfo.inspectableProperties() {
        name = "softPressScale"
        properties["pressedScale"] = pressedScale
        properties["springSpec"] = springSpec
    }
}

private class SoftPressScaleNode(
    var pressedScale: Float,
    var springSpec: SpringSpec<Float>,
) : DelegatingNode(), LayoutModifierNode, CompositionLocalConsumerModifierNode {
    override val shouldAutoInvalidate: Boolean = false

    private val scale = Animatable(1f)

    init {
        delegate(
            SuspendingPointerInputModifierNode {
                val dragCancelPx = with(currentValueOf(LocalDensity)) { 14.dp.toPx() }
                awaitEachGesture {
                    val down = awaitFirstDown(requireUnconsumed = false)
                    val downPos = down.position
                    var pressed = true
                    coroutineScope.launch {
                        scale.animateTo(
                            targetValue = pressedScale,
                            animationSpec = tween(durationMillis = 140, easing = EaseOutCubic),
                        )
                    }
                    while (pressed) {
                        val event = awaitPointerEvent(PointerEventPass.Main)
                        val change = event.changes.firstOrNull { it.id == down.id }
                        if (change == null || !change.pressed) {
                            pressed = false
                            break
                        }
                        val dist = hypot(
                            (change.position.x - downPos.x).toDouble(),
                            (change.position.y - downPos.y).toDouble(),
                        )
                        if (dist > dragCancelPx) {
                            pressed = false
                            break
                        }
                    }
                    coroutineScope.launch {
                        scale.animateTo(
                            targetValue = 1f,
                            animationSpec = springSpec,
                        )
                    }
                }
            },
        )
    }

    override fun onAttach() {
        if (scale.value != 1f) {
            coroutineScope.launch { scale.snapTo(1f) }
        }
    }

    override fun MeasureScope.measure(
        measurable: Measurable,
        constraints: Constraints,
    ): MeasureResult {
        val placeable = measurable.measure(constraints)
        return layout(placeable.width, placeable.height) {
            placeable.placeWithLayer(0, 0) {
                val s = scale.value.coerceIn(0.85f, 1.08f)
                scaleX = s
                scaleY = s
            }
        }
    }
}

/**
 * Hiệu ứng trượt lên & hiện mờ theo thứ tự `SoftStaggerEntrance` (khớp 1-1 `motion_effects.dart`).
 */
@Composable
fun SoftStaggerEntrance(
    index: Int,
    modifier: Modifier = Modifier,
    slideOffset: Dp = 14.dp,
    startScale: Float = 0.975f,
    content: @Composable () -> Unit,
) {
    val progress = remember { Animatable(0f) }
    val slideOffsetPx = with(LocalDensity.current) { slideOffset.toPx() }

    LaunchedEffect(Unit) {
        val clamped = index.coerceIn(0, 7)
        val totalMs = 430 + (clamped * 42)
        val startFraction = (clamped * 0.055f).coerceIn(0f, 0.42f)
        val delayMs = (totalMs * startFraction).toLong()
        val activeMs = (totalMs * (1f - startFraction)).toInt().coerceAtLeast(180)
        if (delayMs > 0L) delay(delayMs)
        progress.animateTo(
            targetValue = 1f,
            animationSpec = tween(durationMillis = activeMs, easing = AppMotionTokens.SilkCubic),
        )
    }

    // Đọc progress.value bên trong graphicsLayer để animation chỉ chạy pha Layer/Draw, không recompose.
    Box(
        modifier = modifier.graphicsLayer {
            val p = progress.value.coerceIn(0f, 1f)
            if (p < 0.999f) {
                alpha = p
                translationY = slideOffsetPx * (1f - p)
                val s = startScale + (1f - startScale) * p
                scaleX = s
                scaleY = s
            }
        },
    ) {
        content()
    }
}

/**
 * Gắn hiệu ứng tương tác vi mô theo ngữ nghĩa + quét tia sáng chéo specular gleam khi xuất hiện
 * (khớp 1-1 `AnimatedServiceIcon` trong `animated_service_icon.dart`).
 */
@Composable
fun AnimatedServiceIcon(
    motion: ServiceIconMotion = ServiceIconMotion.BOUNCE_LIFT,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    entranceGleam: Boolean = false,
    entranceGleamDelayMs: Int = 0,
    ambientPulse: Boolean = false,
    ambientPulseScale: Float = 1.07f,
    content: @Composable BoxScope.() -> Unit,
) {
    val pressAnim = remember { Animatable(0f) }
    val burstAnim = remember { Animatable(0f) }
    val gleamAnim = remember { Animatable(0f) }
    val gleamDoneState = remember { mutableStateOf(!entranceGleam) }
    val scope = rememberCoroutineScope()
    val dragCancelPx = with(LocalDensity.current) { 14.dp.toPx() }

    // Giữ State<Float> và chỉ đọc .value trong graphicsLayer để ambient pulse không gây recompose mỗi frame.
    val pulseScaleState: State<Float> = if (ambientPulse) {
        val pulseTransition = rememberInfiniteTransition(label = "ambient_pulse")
        pulseTransition.animateFloat(
            initialValue = 1f,
            targetValue = ambientPulseScale,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = AppMotionTokens.AMBIENT_MS, easing = EaseInOutSine),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "ambient_pulse_scale",
        )
    } else {
        remember { mutableFloatStateOf(1f) }
    }

    LaunchedEffect(entranceGleam, entranceGleamDelayMs) {
        if (entranceGleam && !gleamDoneState.value) {
            val safeDelay = entranceGleamDelayMs.coerceIn(0, 600).toLong()
            if (safeDelay > 0L) delay(safeDelay)
            gleamAnim.animateTo(
                targetValue = 1f,
                animationSpec = tween(durationMillis = 720, easing = EaseInOutSine),
            )
            gleamDoneState.value = true
        }
    }

    Box(
        modifier = modifier
            .then(
                if (enabled) {
                    Modifier.pointerInput(motion, enabled) {
                        awaitEachGesture {
                            val down = awaitFirstDown(requireUnconsumed = false)
                            val downPos = down.position
                            var cancelledByDrag = false
                            scope.launch {
                                pressAnim.animateTo(
                                    1f,
                                    animationSpec = tween(130, easing = EaseOutCubic),
                                )
                            }
                            while (true) {
                                val event = awaitPointerEvent(PointerEventPass.Main)
                                val change = event.changes.firstOrNull { it.id == down.id }
                                if (change == null || !change.pressed) break
                                val dist = hypot(
                                    (change.position.x - downPos.x).toDouble(),
                                    (change.position.y - downPos.y).toDouble(),
                                )
                                if (dist > dragCancelPx) {
                                    cancelledByDrag = true
                                    break
                                }
                            }
                            if (cancelledByDrag) {
                                scope.launch {
                                    pressAnim.animateTo(0f, animationSpec = tween(220, easing = EaseOutCubic))
                                }
                            } else {
                                scope.launch {
                                    pressAnim.snapTo(0f)
                                    burstAnim.snapTo(0f)
                                    burstAnim.animateTo(1f, animationSpec = tween(460, easing = LinearEasing))
                                    burstAnim.snapTo(0f)
                                }
                            }
                        }
                    }
                } else {
                    Modifier
                },
            )
            .graphicsLayer {
                val pressScale = 1f - (0.06f * pressAnim.value)
                val burstT = burstAnim.value
                val burstActive = burstT > 0.001f && burstT < 0.999f
                val burstScale = if (!burstActive) {
                    pressScale
                } else if (burstT < 0.44f) {
                    val local = EaseOutCubic.transform(burstT / 0.44f)
                    0.95f + (1.06f - 0.95f) * local
                } else {
                    val local = EaseInOutSine.transform((burstT - 0.44f) / 0.56f)
                    1.06f + (1.0f - 1.06f) * local
                }

                var dxDp = 0f
                var dyDp = 0f
                var rotDeg = 0f
                if (burstActive) {
                    val envelope = sin(burstT * PI).toFloat()
                    when (motion) {
                        ServiceIconMotion.BOUNCE_LIFT -> dyDp = -2.5f * envelope
                        ServiceIconMotion.TILT_RIGHT -> rotDeg = (0.08f * 57.2958f) * envelope
                        ServiceIconMotion.FLIGHT_TAKEOFF -> {
                            dxDp = 2.0f * envelope
                            dyDp = -2.8f * envelope
                            rotDeg = (-0.07f * 57.2958f) * envelope
                        }
                        ServiceIconMotion.COIN_SPIN -> {
                            dyDp = -2.0f * envelope
                            rotDeg = (0.10f * 57.2958f) * sin(burstT * 2.0 * PI).toFloat() * (1f - burstT * 0.35f)
                        }
                        ServiceIconMotion.PULSE_POP -> Unit
                        ServiceIconMotion.WIGGLE_BELL -> {
                            rotDeg = (0.09f * 57.2958f) * sin(burstT * 2.5 * PI).toFloat() * (1f - burstT * 0.4f)
                        }
                    }
                }

                val gleamT = gleamAnim.value
                val showGleam = !gleamDoneState.value && gleamT > 0.02f && gleamT < 0.98f
                val pulseScale = pulseScaleState.value

                transformOrigin = if (motion == ServiceIconMotion.WIGGLE_BELL) {
                    TransformOrigin(0.5f, 0f)
                } else {
                    TransformOrigin.Center
                }
                translationX = dxDp.dp.toPx()
                translationY = dyDp.dp.toPx()
                rotationZ = rotDeg
                scaleX = burstScale * pulseScale
                scaleY = burstScale * pulseScale
                if (showGleam) {
                    compositingStrategy = CompositingStrategy.Offscreen
                }
            }
            .drawWithContent {
                drawContent()
                val gleamT = gleamAnim.value
                val showGleam = !gleamDoneState.value && gleamT > 0.02f && gleamT < 0.98f
                if (showGleam) {
                    val slide = -1.35f + (2.7f * gleamT)
                    val startX = ((slide - 0.65f) * 0.5f + 0.5f) * size.width
                    val endX = ((slide + 0.65f) * 0.5f + 0.5f) * size.width
                    drawRect(
                        brush = Brush.linearGradient(
                            colors = GLEAM_COLORS,
                            start = Offset(startX, size.height * 0.1f),
                            end = Offset(endX, size.height * 0.9f),
                        ),
                        blendMode = BlendMode.SrcAtop,
                    )
                }
            },
        contentAlignment = Alignment.Center,
        content = content,
    )
}

/**
 * Hiệu ứng tia sáng gradient chạy vòng quanh viền (port 1-1 `BorderBeam` trong `border_beam.dart`).
 */
@Composable
fun BorderBeamBox(
    modifier: Modifier = Modifier,
    borderRadius: Dp = 24.dp,
    strokeWidth: Dp = 1.5.dp,
    durationMillis: Int = 4000,
    beamLength: Float = 0.28f,
    glowOpacity: Float = 0.40f,
    colors: List<Color>,
    baseBorderColor: Color,
    active: Boolean = true,
    content: @Composable BoxScope.() -> Unit,
) {
    val angleState: State<Float> = if (active) {
        val transition = rememberInfiniteTransition(label = "border_beam")
        transition.animateFloat(
            initialValue = 0f,
            targetValue = 360f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = durationMillis, easing = LinearEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "border_beam_angle",
        )
    } else {
        remember { mutableFloatStateOf(50f) }
    }

    val intColors = remember(colors) {
        IntArray(colors.size + 3).apply {
            this[0] = android.graphics.Color.TRANSPARENT
            colors.forEachIndexed { i, c -> this[i + 1] = c.toArgb() }
            this[colors.size + 1] = android.graphics.Color.TRANSPARENT
            this[colors.size + 2] = android.graphics.Color.TRANSPARENT
        }
    }
    val stopPositions = remember(colors, beamLength) {
        FloatArray(colors.size + 3).apply {
            this[0] = 0f
            val n = colors.size.coerceAtLeast(1)
            for (i in colors.indices) {
                this[i + 1] = beamLength * (i + 1) / (n + 1)
            }
            this[colors.size + 1] = beamLength
            this[colors.size + 2] = 1f
        }
    }
    val shaderMatrix = remember { android.graphics.Matrix() }
    val beamPaint = remember {
        android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
            style = android.graphics.Paint.Style.STROKE
            strokeCap = android.graphics.Paint.Cap.ROUND
        }
    }
    val glowPaint = remember {
        android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG).apply {
            style = android.graphics.Paint.Style.STROKE
            strokeCap = android.graphics.Paint.Cap.ROUND
        }
    }
    // Cache SweepGradient ở non-state object để tránh ghi SnapshotState trong pha Draw.
    val sweepCache = remember(intColors, stopPositions) { SweepGradientCache() }

    Box(
        modifier = modifier.drawWithContent {
            drawContent()
            val strokePx = strokeWidth.toPx()
            val radiusPx = borderRadius.toPx()
            val half = strokePx / 2f
            val topLeft = Offset(half, half)
            val rectSize = Size(
                width = (size.width - strokePx).coerceAtLeast(0f),
                height = (size.height - strokePx).coerceAtLeast(0f),
            )
            val corner = CornerRadius(radiusPx, radiusPx)

            drawRoundRect(
                color = baseBorderColor,
                topLeft = topLeft,
                size = rectSize,
                cornerRadius = corner,
                style = Stroke(width = strokePx),
            )

            if (active && rectSize.width > 0f && rectSize.height > 0f) {
                val cx = size.width / 2f
                val cy = size.height / 2f
                val shader = sweepCache.getOrCreate(size, cx, cy, intColors, stopPositions)
                shaderMatrix.setRotate(angleState.value, cx, cy)
                shader.setLocalMatrix(shaderMatrix)

                drawIntoCanvas { canvas ->
                    val nativeCanvas = canvas.nativeCanvas
                    glowPaint.shader = shader
                    glowPaint.strokeWidth = strokePx * 2.4f
                    glowPaint.alpha = (glowOpacity * 0.36f * 255f).toInt().coerceIn(0, 255)
                    nativeCanvas.drawRoundRect(
                        half,
                        half,
                        size.width - half,
                        size.height - half,
                        radiusPx,
                        radiusPx,
                        glowPaint,
                    )

                    beamPaint.shader = shader
                    beamPaint.strokeWidth = strokePx
                    beamPaint.alpha = 255
                    nativeCanvas.drawRoundRect(
                        half,
                        half,
                        size.width - half,
                        size.height - half,
                        radiusPx,
                        radiusPx,
                        beamPaint,
                    )
                }
            }
        },
        content = content,
    )
}

/**
 * Văn bản gợi ý xoay vòng mượt mà với hiệu ứng trượt dọc + mờ dần (port 1-1 `AnimatedHintTicker`).
 */
@Composable
fun AnimatedHintTicker(
    hints: List<String>,
    textStyle: TextStyle,
    modifier: Modifier = Modifier,
    intervalMs: Long = 3500L,
    animationDurationMs: Int = 350,
    active: Boolean = true,
) {
    if (hints.isEmpty()) return
    var currentIndex by remember(hints) { mutableIntStateOf(0) }

    LaunchedEffect(active, hints, intervalMs) {
        if (!active || hints.size <= 1) return@LaunchedEffect
        while (true) {
            delay(intervalMs)
            currentIndex = (currentIndex + 1) % hints.size
        }
    }

    Box(
        modifier = modifier.clipToBounds(),
        contentAlignment = Alignment.CenterStart,
    ) {
        AnimatedContent(
            targetState = currentIndex,
            transitionSpec = {
                ((slideInVertically(
                    animationSpec = tween(animationDurationMs, easing = AppMotionTokens.SilkCubic),
                    initialOffsetY = { it },
                ) + fadeIn(tween(animationDurationMs, easing = AppMotionTokens.SilkCubic))) togetherWith
                    (slideOutVertically(
                        animationSpec = tween(animationDurationMs, easing = AppMotionTokens.ExitCubic),
                        targetOffsetY = { -it },
                    ) + fadeOut(tween((animationDurationMs * 0.65f).toInt().coerceAtLeast(100), easing = AppMotionTokens.ExitCubic))))
                    .using(SizeTransform(clip = false))
            },
            contentAlignment = Alignment.CenterStart,
            modifier = Modifier.fillMaxWidth(),
            label = "smart_hint_ticker",
        ) { idx ->
            Text(
                text = hints[idx % hints.size],
                style = textStyle,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.fillMaxWidth(),
            )
        }
    }
}

/**
 * Icon Quét mã QR trên Bottom Bar có 4 góc bo tròn và thanh quét ngang di chuyển lên xuống hình sin
 * (port 1-1 `AnimatedScanQrIcon` trong `animated_scan_qr_icon.dart`).
 */
@Composable
fun AnimatedScanQrIcon(
    color: Color,
    modifier: Modifier = Modifier,
    size: Dp = 30.dp,
    strokeWidth: Dp? = null,
    repeat: Boolean = true,
) {
    val progressState: State<Float> = if (repeat) {
        val transition = rememberInfiniteTransition(label = "scan_qr_beam")
        transition.animateFloat(
            initialValue = 0f,
            targetValue = 1f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = AppMotionTokens.AMBIENT_MS, easing = LinearEasing),
                repeatMode = RepeatMode.Reverse,
            ),
            label = "scan_qr_progress",
        )
    } else {
        remember { mutableFloatStateOf(0.5f) }
    }

    val glowColor = remember(color) { color.copy(alpha = 0.22f) }

    // Cache Path góc và Stroke trong drawWithCache để vòng lặp 120Hz không cấp phát object mỗi frame.
    Spacer(
        modifier = modifier
            .size(size)
            .drawWithCache {
                val strokePx = strokeWidth?.toPx()
                    ?: (this.size.minDimension * 0.095f).coerceIn(2.2.dp.toPx(), 3.4.dp.toPx())
                val cornerStroke = Stroke(
                    width = strokePx,
                    cap = StrokeCap.Round,
                    join = StrokeJoin.Round,
                )
                val glowStrokeWidth = strokePx * 1.9f
                val inset = strokePx * 0.65f
                val left = inset
                val top = inset
                val right = this.size.width - inset
                val bottom = this.size.height - inset
                val span = (right - left).coerceAtLeast(1f)
                val arm = span * 0.24f
                val r = span * 0.14f

                val corners = Path().apply {
                    // Top-left
                    moveTo(left, top + r + arm * 0.45f)
                    lineTo(left, top + r)
                    quadraticTo(left, top, left + r, top)
                    lineTo(left + r + arm * 0.45f, top)
                    // Top-right
                    moveTo(right - r - arm * 0.45f, top)
                    lineTo(right - r, top)
                    quadraticTo(right, top, right, top + r)
                    lineTo(right, top + r + arm * 0.45f)
                    // Bottom-right
                    moveTo(right, bottom - r - arm * 0.45f)
                    lineTo(right, bottom - r)
                    quadraticTo(right, bottom, right - r, bottom)
                    lineTo(right - r - arm * 0.45f, bottom)
                    // Bottom-left
                    moveTo(left + r + arm * 0.45f, bottom)
                    lineTo(left + r, bottom)
                    quadraticTo(left, bottom, left, bottom - r)
                    lineTo(left, bottom - r - arm * 0.45f)
                }

                val minY = this.size.height * 0.30f
                val maxY = this.size.height * 0.70f
                val lineLeft = this.size.width * 0.25f
                val lineRight = this.size.width * 0.75f

                onDrawBehind {
                    drawPath(
                        path = corners,
                        color = color,
                        style = cornerStroke,
                    )

                    val eased = (0.5 - 0.5 * cos(progressState.value * PI)).toFloat()
                    val scanY = minY + (maxY - minY) * eased

                    drawLine(
                        color = glowColor,
                        start = Offset(lineLeft, scanY),
                        end = Offset(lineRight, scanY),
                        strokeWidth = glowStrokeWidth,
                        cap = StrokeCap.Round,
                    )
                    drawLine(
                        color = color,
                        start = Offset(lineLeft, scanY),
                        end = Offset(lineRight, scanY),
                        strokeWidth = strokePx,
                        cap = StrokeCap.Round,
                    )
                }
            },
    )
}

private class SweepGradientCache {
    private var lastSize: Size = Size.Zero
    private var shader: android.graphics.SweepGradient? = null

    fun getOrCreate(
        size: Size,
        cx: Float,
        cy: Float,
        colors: IntArray,
        positions: FloatArray,
    ): android.graphics.SweepGradient {
        val current = shader
        if (current != null && lastSize == size) return current
        return android.graphics.SweepGradient(cx, cy, colors, positions).also {
            lastSize = size
            shader = it
        }
    }
}

/**
 * Nút toggle ẩn/hiện mật khẩu hoặc số dư với chuyển đổi morph mượt mà
 * (khớp `MorphEyeButton` trong `app_morph_icon.dart`).
 */
@Composable
fun MorphEyeButton(
    isHidden: Boolean,
    onTap: () -> Unit,
    tint: Color,
    modifier: Modifier = Modifier,
    size: Dp = 20.dp,
) {
    val haptics = LocalHapticFeedback.current
    IconButton(
        onClick = {
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            onTap()
        },
        modifier = modifier.size(32.dp),
    ) {
        AnimatedContent(
            targetState = isHidden,
            transitionSpec = {
                (scaleIn(
                    animationSpec = AppMotionTokens.SilkSpring,
                    initialScale = 0.72f,
                ) + fadeIn(tween(140))) togetherWith
                    (scaleOut(
                        animationSpec = tween(120),
                        targetScale = 0.72f,
                    ) + fadeOut(tween(120)))
            },
            label = "morph_eye_icon",
        ) { hidden ->
            Icon(
                imageVector = if (hidden) Icons.Rounded.VisibilityOff else Icons.Rounded.Visibility,
                contentDescription = if (hidden) "Hiện mật khẩu" else "Ẩn mật khẩu",
                tint = tint,
                modifier = Modifier.size(size),
            )
        }
    }
}
