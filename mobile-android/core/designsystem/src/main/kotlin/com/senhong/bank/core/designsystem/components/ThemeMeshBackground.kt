package com.senhong.bank.core.designsystem.components

import android.graphics.RuntimeShader
import android.os.Build
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.State
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.drawWithCache
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.drawscope.translate
import androidx.compose.ui.layout.ContentScale
import com.senhong.bank.core.designsystem.kits.SenAssetImage
import com.senhong.bank.core.designsystem.theme.SenTheme
import com.senhong.bank.core.designsystem.theme.SenThemePresets
import kotlin.math.cos
import kotlin.math.sin

private const val THEME_MESH_AGSL = """
uniform float2 uResolution;
uniform float uTime;
uniform float3 uColor0;
uniform float3 uColor1;
uniform float3 uColor2;
uniform float3 uColor3;

half4 main(float2 fragCoord) {
    float2 res = max(uResolution, float2(1.0));
    float2 uv = fragCoord / res;
    float aspect = res.x / max(res.y, 1.0);
    float2 p = float2(uv.x * aspect, uv.y);

    float t = uTime * 0.35;
    float2 b0 = float2(sin(t * 0.55) * 0.28 + 0.30 * aspect, cos(t * 0.45) * 0.24 + 0.25);
    float2 b1 = float2(cos(t * 0.50 + 1.3) * 0.28 + 0.72 * aspect, sin(t * 0.65 + 0.9) * 0.24 + 0.30);
    float2 b2 = float2(sin(t * 0.40 + 2.4) * 0.30 + 0.25 * aspect, cos(t * 0.55 + 1.8) * 0.26 + 0.75);
    float2 b3 = float2(cos(t * 0.60 + 3.6) * 0.30 + 0.75 * aspect, sin(t * 0.50 + 2.7) * 0.26 + 0.78);

    float d0 = 1.0 / (pow(distance(p, b0), 1.5) * 2.6 + 0.32);
    float d1 = 1.0 / (pow(distance(p, b1), 1.5) * 2.6 + 0.32);
    float d2 = 1.0 / (pow(distance(p, b2), 1.5) * 2.6 + 0.32);
    float d3 = 1.0 / (pow(distance(p, b3), 1.5) * 2.6 + 0.32);

    float sum = max(d0 + d1 + d2 + d3, 0.001);
    float3 col = (uColor0 * d0 + uColor1 * d1 + uColor2 * d2 + uColor3 * d3) / sum;

    float studioGlow = exp(-pow(distance(p, float2(0.18 * aspect, 0.14)), 2.0) * 1.4) * 0.045;
    col += float3(studioGlow);

    float noise = fract(sin(dot(fragCoord, float2(12.9898, 78.233))) * 43758.5453);
    col += (noise - 0.5) * 0.008;

    return half4(half3(clamp(col, 0.0, 1.0)), 1.0);
}
"""

/**
 * Nền Mesh Gradient động theo chủ đề:
 * - Android 13+ (API 33+): chạy AGSL RuntimeShader trực tiếp trên GPU (port 1-1 từ theme_mesh.frag).
 * - Android 8–12 (API 26–32): fallback Canvas đa tâm mượt 60fps không tốn GPU.
 */
@Composable
fun ThemeMeshBackground(
    modifier: Modifier = Modifier,
    animate: Boolean = false,
) {
    val tokens = SenTheme.tokens
    val colors = tokens.meshColors
    val isClassicLight = !tokens.isDark && tokens.presetId == SenThemePresets.DEFAULT_PRESET_ID
    val shouldAnimate = animate && !isClassicLight

    val phaseState: State<Float> = if (shouldAnimate) {
        val transition = rememberInfiniteTransition(label = "mesh_drift")
        transition.animateFloat(
            initialValue = 0f,
            targetValue = 62.8318f,
            animationSpec = infiniteRepeatable(
                animation = tween(durationMillis = 48_000, easing = LinearEasing),
                repeatMode = RepeatMode.Restart,
            ),
            label = "mesh_phase",
        )
    } else {
        remember { mutableFloatStateOf(0f) }
    }

    Box(modifier = modifier.fillMaxSize()) {
        if (tokens.isDark) {
            // Chế độ tối Đêm Đỏ Hào Quang (#000000 -> #140000 -> #800002 -> #FB0208) khớp 1-1 CrimsonAuraBackground
            Spacer(
                modifier = Modifier
                    .fillMaxSize()
                    .drawWithCache {
                        val w = size.width.coerceAtLeast(1f)
                        val r1 = (w * 0.90f).coerceAtLeast(1f)
                        val r2 = (w * 0.85f).coerceAtLeast(1f)
                        val bgBrush = Brush.verticalGradient(
                            colorStops = arrayOf(
                                0.0f to Color(0xFF000000),
                                0.45f to Color(0xFF140000),
                                0.82f to Color(0xFF3A0001),
                                1.0f to Color(0xFF1A0001),
                            ),
                        )
                        val glow1Brush = Brush.radialGradient(
                            colors = listOf(Color(0x55800002), Color(0x22FB0208), Color.Transparent),
                            center = Offset.Zero,
                            radius = r1,
                        )
                        val glow2Brush = Brush.radialGradient(
                            colors = listOf(Color(0x44800002), Color.Transparent),
                            center = Offset.Zero,
                            radius = r2,
                        )
                        onDrawBehind {
                            drawRect(brush = bgBrush)
                            if (size.width <= 0f || size.height <= 0f) return@onDrawBehind
                            val time = phaseState.value
                            val driftX = sin(time * 0.25f) * size.width * 0.08f
                            val driftY = cos(time * 0.22f) * size.height * 0.06f
                            translate(left = size.width * 0.78f + driftX, top = size.height * 0.26f + driftY) {
                                drawCircle(brush = glow1Brush, radius = r1, center = Offset.Zero)
                            }
                            translate(left = size.width * 0.18f - driftX, top = size.height * 0.80f - driftY) {
                                drawCircle(brush = glow2Brush, radius = r2, center = Offset.Zero)
                            }
                        }
                    },
            )
        } else if (isClassicLight) {
            // Khớp 1-1 Flutter default (useMeshBackground = false): ảnh kính ngọc trai sáng full-bleed
            SenAssetImage(
                relativePath = "images/glass_background_pattern.webp",
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize(),
                maxWidthPx = 720,
                maxHeightPx = 1280,
            )
        } else {
            val currentColors by rememberUpdatedState(colors)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val shader = remember { RuntimeShader(THEME_MESH_AGSL) }
                val shaderBrush = remember(shader) { ShaderBrush(shader) }
                Spacer(
                    modifier = Modifier
                        .fillMaxSize()
                        .drawWithCache {
                            val c = currentColors
                            shader.setFloatUniform("uResolution", size.width, size.height)
                            shader.setFloatUniform("uColor0", c[0].red, c[0].green, c[0].blue)
                            shader.setFloatUniform("uColor1", c[1].red, c[1].green, c[1].blue)
                            shader.setFloatUniform("uColor2", c[2].red, c[2].green, c[2].blue)
                            shader.setFloatUniform("uColor3", c[3].red, c[3].green, c[3].blue)
                            onDrawBehind {
                                shader.setFloatUniform("uTime", phaseState.value)
                                drawRect(brush = shaderBrush)
                            }
                        },
                )
            } else {
                Spacer(
                    modifier = Modifier
                        .fillMaxSize()
                        .drawWithCache {
                            val c = currentColors
                            val w = size.width.coerceAtLeast(1f)
                            val h = size.height.coerceAtLeast(1f)
                            val bgBrush = Brush.linearGradient(
                                colors = c,
                                start = Offset.Zero,
                                end = Offset(w, h),
                            )
                            val r1 = (w * 0.85f).coerceAtLeast(1f)
                            val r2 = (w * 0.90f).coerceAtLeast(1f)
                            val glow1Brush = Brush.radialGradient(
                                colors = listOf(c[2].copy(alpha = 0.55f), c[0].copy(alpha = 0f)),
                                center = Offset.Zero,
                                radius = r1,
                            )
                            val glow2Brush = Brush.radialGradient(
                                colors = listOf(c[3].copy(alpha = 0.50f), c[1].copy(alpha = 0f)),
                                center = Offset.Zero,
                                radius = r2,
                            )
                            onDrawBehind {
                                drawRect(brush = bgBrush)
                                if (size.width <= 0f || size.height <= 0f) return@onDrawBehind
                                val time = phaseState.value
                                val driftX = sin(time * 0.25f) * size.width * 0.12f
                                val driftY = cos(time * 0.20f) * size.height * 0.10f
                                translate(left = size.width * 0.25f + driftX, top = size.height * 0.22f + driftY) {
                                    drawCircle(brush = glow1Brush, radius = r1, center = Offset.Zero)
                                }
                                translate(left = size.width * 0.78f - driftX, top = size.height * 0.72f - driftY) {
                                    drawCircle(brush = glow2Brush, radius = r2, center = Offset.Zero)
                                }
                            }
                        },
                )
            }
            SenAssetImage(
                relativePath = "images/glass_background_pattern.webp",
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier
                    .fillMaxSize()
                    .alpha(0.18f),
                maxWidthPx = 540,
                maxHeightPx = 960,
            )
            val tintOverlayBrush = remember(colors) {
                Brush.linearGradient(
                    colors = listOf(
                        colors[0].copy(alpha = 0.35f),
                        colors[1].copy(alpha = 0.28f),
                        colors[2].copy(alpha = 0.38f),
                    ),
                )
            }
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(tintOverlayBrush),
            )
        }
    }
}
