package com.senhong.bank.nativeapp.feature.ekyc

import android.provider.Settings
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.CenterFocusWeak
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.ChevronLeft
import androidx.compose.material.icons.rounded.ChevronRight
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.FaceRetouchingNatural
import androidx.compose.material.icons.rounded.Visibility
import androidx.compose.material.icons.rounded.WbSunny
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.senhong.bank.core.designsystem.theme.BeVietnamProFontFamily
import com.senhong.ekyc_sdk.camera.LivenessUiSnapshot
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

private val FACE_ID_GREEN = Color(0xFF30D158)
private val FACE_ID_GREEN_BRIGHT = Color(0xFF5CEB7F)
private val FACE_ID_GREEN_MINT = Color(0xFF5EEAD4)
private val FACE_ID_SKY = Color(0xFF38BDF8)
private val FACE_ID_SKY_LIGHT = Color(0xFF7DD3FC)
private val FACE_ID_SKY_DARK = Color(0xFF0284C7)
private val FACE_ID_AMBER = Color(0xFFF59E0B)
private val FACE_ID_AMBER_BRIGHT = Color(0xFFFBBF24)
private val FACE_ID_AMBER_GOLD = Color(0xFFFDE68A)
private val FILL_LIGHT_BG = Color(0xFFF5F7FA)

private val REPOSITION_HINT_CODES = setOf(
    "NOT_IN_OVAL",
    "TOO_FAR",
    "TOO_CLOSE",
    "PITCH_HIGH",
    "PITCH_LOW",
    "ROLL_TILTED",
    "OCCLUDED",
    "MULTIPLE_FACES",
    "WRONG_TURN_DIRECTION",
    "TOO_DARK",
    "BACKLIGHT_UNEVEN",
    "TOO_BLURRY",
    "MOTION_UNSTABLE",
)

internal enum class FaceRingState {
    SEARCHING,
    REPOSITION,
    ALIGNED,
    COMPLETED,
}

internal data class FaceIdLayoutGeometry(
    val safeTopDp: Float,
    val safeBottomDp: Float,
    val ringCenterYDp: Float,
    val ringRadiusDp: Float,
    val ringBottomDp: Float,
    val previewLeftDp: Float,
    val previewTopDp: Float,
    val previewWidthDp: Float,
    val previewHeightDp: Float,
)

/**
 * Shared geometry matching Flutter `ekyc_camera_view.dart` + `computeFacePreviewRect`:
 * keeps wide uncropped camera FOV aligned 1:1 at (0.5, 0.45) with `LivenessAnalyzer`.
 */
internal fun computeFaceIdLayoutGeometry(
    widthDp: Float,
    heightDp: Float,
    statusTopDp: Float,
    navBottomDp: Float,
    previewAspect: Float = 0.75f,
): FaceIdLayoutGeometry {
    val safeTop = max(statusTopDp, 22f)
    val safeBottom = max(navBottomDp, 16f)
    val usableH = (heightDp - safeTop - safeBottom).coerceAtLeast(260f)
    val diameterDp = min(widthDp * 0.74f, (usableH - 196f) * 0.84f).coerceIn(144f, 344f)
    val ringRadiusDp = diameterDp / 2f
    val gapDp = (ringRadiusDp * 0.07f).coerceIn(5.5f, 10f)
    val baseTickDp = (ringRadiusDp * 0.125f).coerceIn(10f, 17f)
    val outerExtentDp = ringRadiusDp + gapDp + baseTickDp * 1.30f

    val minCenterY = safeTop + 56f + outerExtentDp + 8f
    val maxCenterY = max(minCenterY, heightDp - safeBottom - 152f - outerExtentDp)
    val ringCenterYDp = (safeTop + usableH * 0.42f).coerceIn(minCenterY, maxCenterY)
    val ringBottomDp = ringCenterYDp + outerExtentDp

    val safeAspect = previewAspect.coerceIn(0.45f, 1.33f)
    var displayW = max(widthDp, (ringRadiusDp * 2f) / 0.74f)
    var displayH = displayW / safeAspect
    val minCoverage = ringRadiusDp + 6f
    if (displayH * 0.45f < minCoverage) {
        displayH = minCoverage / 0.45f
        displayW = displayH * safeAspect
    }
    if (displayH * 0.55f < minCoverage) {
        displayH = minCoverage / 0.55f
        displayW = displayH * safeAspect
    }
    val previewLeft = (widthDp - displayW) / 2f
    val previewTop = ringCenterYDp - displayH * 0.45f
    return FaceIdLayoutGeometry(
        safeTopDp = safeTop,
        safeBottomDp = safeBottom,
        ringCenterYDp = ringCenterYDp,
        ringRadiusDp = ringRadiusDp,
        ringBottomDp = ringBottomDp,
        previewLeftDp = previewLeft,
        previewTopDp = previewTop,
        previewWidthDp = displayW,
        previewHeightDp = displayH,
    )
}

/**
 * Shared Face ID circular cutout + 76 radial tick overlay matching Flutter
 * `EkycCameraView` + `FaceIdCircleRingPainter`. Used by both `FaceLivenessScreen`
 * and `Qd2345FaceVerifyDialog` to keep geometry and guidance 100% consistent.
 */
@Composable
fun FaceIdLivenessOverlay(
    snapshot: LivenessUiSnapshot,
    fillLightOn: Boolean,
    onToggleFillLight: () -> Unit,
    onCancel: () -> Unit,
    title: String? = null,
    skipLabel: String? = null,
    onSkip: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val context = LocalContext.current
    val haptics = LocalHapticFeedback.current
    val density = LocalDensity.current
    val statusTopDp = WindowInsets.statusBars.asPaddingValues().calculateTopPadding().value
    val navBottomDp = WindowInsets.navigationBars.asPaddingValues().calculateBottomPadding().value
    val reduceMotion = remember(context) {
        runCatching {
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        }.getOrDefault(false)
    }

    val ringState = when {
        snapshot.isCompleted -> FaceRingState.COMPLETED
        !snapshot.faceDetected -> FaceRingState.SEARCHING
        !snapshot.inOval || snapshot.hintCode in REPOSITION_HINT_CODES -> FaceRingState.REPOSITION
        else -> FaceRingState.ALIGNED
    }

    val stateAccent by animateColorAsState(
        targetValue = when (ringState) {
            FaceRingState.COMPLETED -> FACE_ID_GREEN
            FaceRingState.ALIGNED -> FACE_ID_GREEN
            FaceRingState.REPOSITION -> FACE_ID_AMBER_BRIGHT
            FaceRingState.SEARCHING -> FACE_ID_SKY
        },
        animationSpec = tween(240),
        label = "face_ring_accent",
    )

    val smoothProgress by animateFloatAsState(
        targetValue = when {
            snapshot.isCompleted -> 1f
            ringState == FaceRingState.ALIGNED -> snapshot.progress.coerceAtLeast(0.08f)
            else -> snapshot.progress
        }.coerceIn(0f, 1f),
        animationSpec = tween(if (reduceMotion) 0 else 280, easing = FastOutSlowInEasing),
        label = "face_ring_progress",
    )

    // Challenge-pass green ripple trigger
    var lastPassedCount by remember { mutableIntStateOf(0) }
    val rippleProgress = remember { Animatable(0f) }
    LaunchedEffect(snapshot.completedChallenges.size, snapshot.stepJustPassed) {
        val currentCount = snapshot.completedChallenges.size
        if (currentCount > lastPassedCount || snapshot.stepJustPassed) {
            lastPassedCount = currentCount
            haptics.performHapticFeedback(HapticFeedbackType.TextHandleMove)
            if (!reduceMotion) {
                rippleProgress.snapTo(0f)
                rippleProgress.animateTo(1f, tween(650, easing = FastOutSlowInEasing))
            }
        } else if (currentCount == 0) {
            lastPassedCount = 0
        }
    }

    val infinite = rememberInfiniteTransition(label = "face_id_ring")
    val sweepPhase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(2400, easing = LinearEasing), RepeatMode.Restart),
        label = "sweep_phase",
    )
    val pulsePhase = if (reduceMotion) 0.5f else (0.5f - 0.5f * cos(sweepPhase * 2f * PI.toFloat()))

    val maskBgColor = if (fillLightOn) FILL_LIGHT_BG else Color.Black
    val primaryTextColor = if (fillLightOn) Color(0xFF0F172A) else Color.White
    val secondaryTextColor = if (fillLightOn) Color(0xFF475569) else Color.White.copy(alpha = 0.62f)
    val cancelTint = if (fillLightOn) FACE_ID_SKY_DARK else FACE_ID_SKY

    BoxWithConstraints(modifier = modifier.fillMaxSize()) {
        val geom = computeFaceIdLayoutGeometry(
            widthDp = maxWidth.value,
            heightDp = maxHeight.value,
            statusTopDp = statusTopDp,
            navBottomDp = navBottomDp,
        )

        // Lớp phủ cắt lỗ tròn Even-Odd + bloom halo + specular SweepGradient + ripple + 76 radial Gaussian ticks
        Canvas(modifier = Modifier.fillMaxSize()) {
            val ringRadiusPx = with(density) { geom.ringRadiusDp.dp.toPx() }
            val center = Offset(size.width / 2f, with(density) { geom.ringCenterYDp.dp.toPx() })
            drawFaceIdRingCanvas(
                size = size,
                center = center,
                ringRadiusPx = ringRadiusPx,
                progress = smoothProgress,
                sweepPhase = sweepPhase,
                pulsePhase = pulsePhase,
                rippleProgress = rippleProgress.value,
                ringState = ringState,
                stateAccent = stateAccent,
                maskBgColor = maskBgColor,
                fillLightOn = fillLightOn,
                drawCutout = true,
                reduceMotion = reduceMotion,
            )
        }

        // Top Bar tối giản kiểu iOS Face ID ("Hủy" | optional title | Fill-Light Sun | "Bước X/3")
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = (geom.safeTopDp + 4f).dp, start = 12.dp, end = 14.dp),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Box(
                modifier = Modifier
                    .defaultMinSize(minWidth = 56.dp, minHeight = 44.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .clickable(onClick = onCancel)
                    .padding(horizontal = 10.dp),
                contentAlignment = Alignment.CenterStart,
            ) {
                Text(
                    text = "Hủy",
                    fontFamily = BeVietnamProFontFamily,
                    fontSize = 16.5.sp,
                    fontWeight = FontWeight.Medium,
                    color = cancelTint,
                )
            }

            if (!title.isNullOrBlank()) {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(20.dp))
                        .background(
                            if (fillLightOn) Color.Black.copy(alpha = 0.06f) else Color.White.copy(alpha = 0.10f),
                        )
                        .border(
                            0.5.dp,
                            if (fillLightOn) Color.Black.copy(alpha = 0.12f) else Color.White.copy(alpha = 0.16f),
                            RoundedCornerShape(20.dp),
                        )
                        .padding(horizontal = 12.dp, vertical = 6.dp),
                ) {
                    Text(
                        text = title,
                        fontSize = 12.5.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = primaryTextColor,
                    )
                }
            }

            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                Box(
                    modifier = Modifier
                        .size(44.dp)
                        .clip(CircleShape)
                        .clickable(onClick = onToggleFillLight),
                    contentAlignment = Alignment.Center,
                ) {
                    Box(
                        modifier = Modifier
                            .size(34.dp)
                            .clip(CircleShape)
                            .background(
                                when {
                                    fillLightOn -> FACE_ID_AMBER.copy(alpha = 0.18f)
                                    else -> Color.White.copy(alpha = 0.12f)
                                },
                            )
                            .border(
                                0.6.dp,
                                if (fillLightOn) FACE_ID_AMBER.copy(alpha = 0.45f) else Color.White.copy(alpha = 0.20f),
                                CircleShape,
                            ),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(
                            imageVector = Icons.Rounded.WbSunny,
                            contentDescription = "Trợ sáng màn hình",
                            tint = if (fillLightOn) FACE_ID_AMBER else Color.White,
                            modifier = Modifier.size(17.dp),
                        )
                    }
                }

                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(20.dp))
                        .background(
                            if (fillLightOn) Color.Black.copy(alpha = 0.07f) else Color.White.copy(alpha = 0.12f),
                        )
                        .border(
                            0.6.dp,
                            if (fillLightOn) Color.Black.copy(alpha = 0.14f) else Color.White.copy(alpha = 0.20f),
                            RoundedCornerShape(20.dp),
                        )
                        .padding(horizontal = 11.dp, vertical = 6.dp),
                ) {
                    Text(
                        text = "Bước ${snapshot.stepNumber}/${snapshot.totalSteps}",
                        style = TextStyle(
                            fontFamily = BeVietnamProFontFamily,
                            fontSize = 12.5.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = primaryTextColor,
                            fontFeatureSettings = "tnum",
                        ),
                    )
                }
            }
        }

        // Bottom Guidance neo giới hạn giữa đáy vòng tròn và safe bottom — không bao giờ bị tràn/cắt chữ
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(
                    top = (geom.ringBottomDp + 16f).dp,
                    bottom = (geom.safeBottomDp + 14f).dp,
                    start = 22.dp,
                    end = 22.dp,
                ),
            contentAlignment = Alignment.TopCenter,
        ) {
            Column(
                modifier = Modifier.fillMaxWidth(),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                ChallengeStatusBadge(
                    ringState = ringState,
                    currentChallenge = snapshot.currentChallenge,
                    accentColor = stateAccent,
                    fillLightOn = fillLightOn,
                )

                AnimatedContent(
                    targetState = snapshot.hintMessage,
                    transitionSpec = {
                        (fadeIn(tween(180)) + scaleIn(initialScale = 0.96f, animationSpec = tween(200))) togetherWith fadeOut(tween(140))
                    },
                    label = "liveness_hint",
                ) { hint ->
                    Text(
                        text = hint,
                        fontFamily = BeVietnamProFontFamily,
                        fontSize = 18.sp,
                        fontWeight = FontWeight.SemiBold,
                        color = primaryTextColor,
                        textAlign = TextAlign.Center,
                        lineHeight = 24.sp,
                    )
                }

                // Segmented challenge bars (animated width + color matching Flutter)
                Row(
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    val total = snapshot.totalSteps.coerceAtLeast(1)
                    val completedCount = snapshot.completedChallenges.size
                    for (i in 0 until total) {
                        val isDone = snapshot.isCompleted || i < completedCount || i < (snapshot.stepNumber - 1)
                        val isCurrent = !snapshot.isCompleted && i == (snapshot.stepNumber - 1)
                        val targetW by animateDpAsState(
                            targetValue = if (isCurrent) 28.dp else 20.dp,
                            animationSpec = tween(240, easing = FastOutSlowInEasing),
                            label = "bar_w_$i",
                        )
                        val targetBarColor by animateColorAsState(
                            targetValue = when {
                                isDone -> FACE_ID_GREEN
                                isCurrent -> stateAccent
                                fillLightOn -> Color(0xFFCBD5E1)
                                else -> Color.White.copy(alpha = 0.22f)
                            },
                            animationSpec = tween(220),
                            label = "bar_c_$i",
                        )
                        Box(
                            modifier = Modifier
                                .width(targetW)
                                .height(4.5.dp)
                                .clip(RoundedCornerShape(3.dp))
                                .background(targetBarColor),
                        )
                    }
                }

                Text(
                    text = "Giữ khuôn mặt trong vòng tròn ở nơi đủ ánh sáng",
                    fontSize = 12.sp,
                    color = secondaryTextColor,
                    textAlign = TextAlign.Center,
                    lineHeight = 16.sp,
                )

                if (!skipLabel.isNullOrBlank() && onSkip != null) {
                    TextButton(onClick = onSkip) {
                        Text(
                            text = skipLabel,
                            fontSize = 13.sp,
                            fontWeight = FontWeight.SemiBold,
                            color = cancelTint,
                        )
                    }
                }
            }
        }
    }
}

/**
 * Reusable circular Apple Face ID animated ring (khớp `FaceIdAnimatedRing` Flutter)
 * dùng cho trạng thái khởi động camera / đang mã hóa gửi ảnh.
 */
@Composable
fun FaceIdAnimatedRing(
    diameter: Dp = 184.dp,
    progress: Float = 0f,
    isCompleted: Boolean = false,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current
    val density = LocalDensity.current
    val reduceMotion = remember(context) {
        runCatching {
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f
        }.getOrDefault(false)
    }
    val ringState = if (isCompleted) FaceRingState.COMPLETED else FaceRingState.SEARCHING
    val stateAccent = if (isCompleted) FACE_ID_GREEN else FACE_ID_SKY
    val infinite = rememberInfiniteTransition(label = "animated_face_ring")
    val sweepPhase by infinite.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(2400, easing = LinearEasing), RepeatMode.Restart),
        label = "ring_sweep",
    )
    val pulsePhase = if (reduceMotion) 0.5f else (0.5f - 0.5f * cos(sweepPhase * 2f * PI.toFloat()))
    val outerExtentDp = (diameter.value / 2f) + ((diameter.value / 2f) * 0.07f).coerceIn(5.5f, 10f) +
        ((diameter.value / 2f) * 0.125f).coerceIn(10f, 17f) * 1.30f

    Box(
        modifier = modifier.size((outerExtentDp * 2f).dp),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier = Modifier
                .size(diameter)
                .clip(CircleShape)
                .background(Color(0xFF0A0F1A)),
            contentAlignment = Alignment.Center,
        ) {
            content()
        }
        Canvas(modifier = Modifier.fillMaxSize()) {
            val rPx = with(density) { (diameter / 2f).toPx() }
            drawFaceIdRingCanvas(
                size = size,
                center = Offset(size.width / 2f, size.height / 2f),
                ringRadiusPx = rPx,
                progress = progress,
                sweepPhase = sweepPhase,
                pulsePhase = pulsePhase,
                rippleProgress = 0f,
                ringState = ringState,
                stateAccent = stateAccent,
                maskBgColor = Color.Black,
                fillLightOn = false,
                drawCutout = false,
                reduceMotion = reduceMotion,
            )
        }
    }
}

private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawFaceIdRingCanvas(
    size: androidx.compose.ui.geometry.Size,
    center: Offset,
    ringRadiusPx: Float,
    progress: Float,
    sweepPhase: Float,
    pulsePhase: Float,
    rippleProgress: Float,
    ringState: FaceRingState,
    stateAccent: Color,
    maskBgColor: Color,
    fillLightOn: Boolean,
    drawCutout: Boolean,
    reduceMotion: Boolean,
) {
    if (ringRadiusPx <= 0f) return
    val clampedProgress = progress.coerceIn(0f, 1f)
    val clampedPulse = pulsePhase.coerceIn(0f, 1f)

    if (drawCutout) {
        val cutoutPath = Path().apply {
            fillType = PathFillType.EvenOdd
            addRect(Rect(0f, 0f, size.width, size.height))
            addOval(Rect(center = center, radius = ringRadiusPx))
        }
        drawPath(path = cutoutPath, color = maskBgColor)
    }

    // 1. Ambient halo matching Flutter alphas
    val haloColor = when (ringState) {
        FaceRingState.SEARCHING -> FACE_ID_SKY.copy(alpha = 0.08f + 0.06f * clampedPulse)
        FaceRingState.REPOSITION -> FACE_ID_AMBER.copy(alpha = 0.12f + 0.06f * clampedPulse)
        FaceRingState.ALIGNED -> FACE_ID_GREEN.copy(alpha = 0.15f + 0.07f * clampedPulse)
        FaceRingState.COMPLETED -> FACE_ID_GREEN.copy(alpha = 0.24f)
    }
    drawCircle(
        color = haloColor,
        radius = ringRadiusPx + 3.dp.toPx(),
        center = center,
        style = Stroke(width = 10.dp.toPx()),
    )

    // 2. Crisp base border rim
    val baseRimColor = when (ringState) {
        FaceRingState.SEARCHING -> if (fillLightOn) Color(0xFF0F172A).copy(alpha = 0.24f) else Color.White.copy(alpha = 0.22f)
        FaceRingState.REPOSITION -> if (fillLightOn) Color(0xFFD97706).copy(alpha = 0.65f) else FACE_ID_AMBER.copy(alpha = 0.50f)
        FaceRingState.ALIGNED -> FACE_ID_GREEN.copy(alpha = 0.55f)
        FaceRingState.COMPLETED -> FACE_ID_GREEN
    }
    drawCircle(
        color = baseRimColor,
        radius = ringRadiusPx,
        center = center,
        style = Stroke(width = if (ringState == FaceRingState.COMPLETED) 2.4.dp.toPx() else 1.6.dp.toPx()),
    )

    // 3. Dual-layer bloom + 5-stop specular SweepGradient (or solid emerald halo on completion)
    if (ringState == FaceRingState.COMPLETED) {
        drawCircle(
            color = FACE_ID_GREEN.copy(alpha = 0.24f),
            radius = ringRadiusPx,
            center = center,
            style = Stroke(width = 7.dp.toPx()),
        )
    } else if (!reduceMotion) {
        val sweepStops = when (ringState) {
            FaceRingState.SEARCHING -> listOf(
                0.00f to Color.Transparent,
                0.56f to FACE_ID_SKY.copy(alpha = 0.35f),
                0.78f to FACE_ID_SKY_LIGHT,
                0.91f to Color.White.copy(alpha = if (fillLightOn) 0.72f else 0.92f),
                1.00f to Color.Transparent,
            )
            FaceRingState.REPOSITION -> listOf(
                0.00f to Color.Transparent,
                0.56f to FACE_ID_AMBER.copy(alpha = 0.35f),
                0.78f to FACE_ID_AMBER_BRIGHT,
                0.91f to FACE_ID_AMBER_GOLD,
                1.00f to Color.Transparent,
            )
            FaceRingState.ALIGNED -> listOf(
                0.00f to Color.Transparent,
                0.56f to FACE_ID_GREEN.copy(alpha = 0.40f),
                0.78f to FACE_ID_GREEN_BRIGHT,
                0.91f to FACE_ID_GREEN_MINT,
                1.00f to Color.Transparent,
            )
            FaceRingState.COMPLETED -> listOf(0.0f to FACE_ID_GREEN, 1.0f to FACE_ID_GREEN_BRIGHT)
        }
        val bloomStops = sweepStops.map { (pos, c) ->
            pos to if (c == Color.Transparent) c else c.copy(alpha = 0.24f)
        }
        rotate(degrees = sweepPhase * 360f - 90f, pivot = center) {
            drawCircle(
                brush = Brush.sweepGradient(colorStops = bloomStops.toTypedArray(), center = center),
                radius = ringRadiusPx,
                center = center,
                style = Stroke(width = 6.5.dp.toPx(), cap = StrokeCap.Round),
            )
            drawCircle(
                brush = Brush.sweepGradient(colorStops = sweepStops.toTypedArray(), center = center),
                radius = ringRadiusPx,
                center = center,
                style = Stroke(width = 2.6.dp.toPx(), cap = StrokeCap.Round),
            )
        }
    }

    // 4. Challenge pass ripple shockwave
    if (rippleProgress > 0f && rippleProgress < 1f && !reduceMotion) {
        val eased = FastOutSlowInEasing.transform(rippleProgress.coerceIn(0f, 1f))
        val rippleR = ringRadiusPx + 5.dp.toPx() + eased * (ringRadiusPx * 0.28f)
        drawCircle(
            color = FACE_ID_GREEN.copy(alpha = (1f - eased) * 0.55f),
            radius = rippleR,
            center = center,
            style = Stroke(width = (2.6f * (1f - 0.5f * eased)).dp.toPx()),
        )
    }

    // 5. 76 radial Face ID ticks with Gaussian travelling wave + sinusoidal breathing length
    val tickCount = 76
    val gap = (ringRadiusPx * 0.07f).coerceIn(5.5.dp.toPx(), 10.dp.toPx())
    val innerR = ringRadiusPx + gap
    val baseLen = (ringRadiusPx * 0.125f).coerceIn(10.dp.toPx(), 17.dp.toPx())
    val tickWidth = (ringRadiusPx * 0.022f).coerceIn(1.8.dp.toPx(), 2.8.dp.toPx())

    val baseUnlitColor = when (ringState) {
        FaceRingState.SEARCHING -> if (fillLightOn) Color(0xFF0F172A).copy(alpha = 0.18f) else Color.White.copy(alpha = 0.20f)
        FaceRingState.REPOSITION -> if (fillLightOn) Color(0xFFD97706).copy(alpha = 0.34f) else FACE_ID_AMBER.copy(alpha = 0.28f)
        FaceRingState.ALIGNED -> if (fillLightOn) Color(0xFF0F172A).copy(alpha = 0.20f) else Color.White.copy(alpha = 0.22f)
        FaceRingState.COMPLETED -> FACE_ID_GREEN
    }
    val waveTargetColor = when (ringState) {
        FaceRingState.SEARCHING -> FACE_ID_SKY
        FaceRingState.REPOSITION -> FACE_ID_AMBER_BRIGHT
        FaceRingState.ALIGNED -> FACE_ID_GREEN_BRIGHT
        FaceRingState.COMPLETED -> FACE_ID_GREEN_BRIGHT
    }
    val effectiveProgress = if (ringState == FaceRingState.COMPLETED) 1f else clampedProgress

    for (i in 0 until tickCount) {
        val norm = i.toFloat() / tickCount.toFloat()
        val angleRad = (-PI / 2.0) + (norm * 2.0 * PI)
        val cosA = cos(angleRad).toFloat()
        val sinA = sin(angleRad).toFloat()

        val lit = ((effectiveProgress * tickCount) - i).coerceIn(0f, 1f)
        val wave = if (!reduceMotion && ringState != FaceRingState.COMPLETED) {
            var dist = abs(norm - (sweepPhase % 1f))
            if (dist > 0.5f) dist = 1f - dist
            exp(-(dist * dist) / (2f * 0.052f * 0.052f))
        } else {
            0f
        }
        val breath = if (reduceMotion || lit > 0f) {
            0f
        } else {
            0.45f * sin(clampedPulse * 2f * PI.toFloat() + norm * 4f * PI.toFloat()).dp.toPx()
        }

        val unlitWithWave = lerp(baseUnlitColor, waveTargetColor, wave * 0.85f)
        val litColor = lerp(FACE_ID_GREEN, FACE_ID_GREEN_BRIGHT, wave * 0.55f)
        val tickColor = if (lit > 0f) lerp(unlitWithWave, litColor, lit) else unlitWithWave
        val len = baseLen + lit * (baseLen * 0.24f) + wave * (baseLen * 0.18f) + breath

        val p1 = Offset(center.x + innerR * cosA, center.y + innerR * sinA)
        val p2 = Offset(center.x + (innerR + len) * cosA, center.y + (innerR + len) * sinA)

        val glowStrength = max(lit, wave * 0.85f)
        if (glowStrength > 0.35f) {
            drawLine(
                color = tickColor.copy(alpha = 0.20f * glowStrength),
                start = p1,
                end = p2,
                strokeWidth = tickWidth * 2.25f,
                cap = StrokeCap.Round,
            )
        }
        drawLine(
            color = tickColor,
            start = p1,
            end = p2,
            strokeWidth = tickWidth,
            cap = StrokeCap.Round,
        )
    }
}

@Composable
private fun ChallengeStatusBadge(
    ringState: FaceRingState,
    currentChallenge: String?,
    accentColor: Color,
    fillLightOn: Boolean,
) {
    val (icon, label) = when {
        ringState == FaceRingState.COMPLETED -> Icons.Rounded.CheckCircle to "Hoàn tất thu thập"
        ringState == FaceRingState.SEARCHING -> Icons.Rounded.Face to "Đang tìm khuôn mặt"
        ringState == FaceRingState.REPOSITION -> Icons.Rounded.CenterFocusWeak to "Căn giữa khung tròn"
        currentChallenge == "blink" -> Icons.Rounded.Visibility to "Nháy mắt tự nhiên"
        currentChallenge == "turn_left" -> Icons.Rounded.ChevronLeft to "Nghiêng đầu sang trái"
        currentChallenge == "turn_right" -> Icons.Rounded.ChevronRight to "Nghiêng đầu sang phải"
        currentChallenge == "smile" -> Icons.Rounded.FaceRetouchingNatural to "Mỉm cười nhẹ"
        else -> Icons.Rounded.CenterFocusWeak to "Giữ yên khuôn mặt"
    }

    Row(
        modifier = Modifier
            .clip(RoundedCornerShape(20.dp))
            .background(
                accentColor.copy(alpha = if (fillLightOn) 0.14f else 0.18f),
            )
            .border(0.75.dp, accentColor.copy(alpha = 0.50f), RoundedCornerShape(20.dp))
            .padding(horizontal = 12.dp, vertical = 5.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(imageVector = icon, contentDescription = null, tint = accentColor, modifier = Modifier.size(16.dp))
        Text(
            text = label,
            fontSize = 12.sp,
            fontWeight = FontWeight.Bold,
            color = accentColor,
        )
    }
}
