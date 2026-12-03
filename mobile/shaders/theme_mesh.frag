#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uTime;
uniform vec3 uColor0;
uniform vec3 uColor1;
uniform vec3 uColor2;
uniform vec3 uColor3;

out vec4 fragColor;

const float GRAIN_STRENGTH = 0.008;

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = fragCoord / max(uResolution, vec2(1.0));

    float aspect = uResolution.x / max(uResolution.y, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y);

    float t = uTime * 0.35;
    vec2 b0 = vec2(sin(t * 0.55) * 0.28 + 0.30 * aspect, cos(t * 0.45) * 0.24 + 0.25);
    vec2 b1 = vec2(cos(t * 0.50 + 1.3) * 0.28 + 0.72 * aspect, sin(t * 0.65 + 0.9) * 0.24 + 0.30);
    vec2 b2 = vec2(sin(t * 0.40 + 2.4) * 0.30 + 0.25 * aspect, cos(t * 0.55 + 1.8) * 0.26 + 0.75);
    vec2 b3 = vec2(cos(t * 0.60 + 3.6) * 0.30 + 0.75 * aspect, sin(t * 0.50 + 2.7) * 0.26 + 0.78);

    float d0 = 1.0 / (pow(distance(p, b0), 1.5) * 2.6 + 0.32);
    float d1 = 1.0 / (pow(distance(p, b1), 1.5) * 2.6 + 0.32);
    float d2 = 1.0 / (pow(distance(p, b2), 1.5) * 2.6 + 0.32);
    float d3 = 1.0 / (pow(distance(p, b3), 1.5) * 2.6 + 0.32);

    float sum = d0 + d1 + d2 + d3;
    vec3 col = (uColor0 * d0 + uColor1 * d1 + uColor2 * d2 + uColor3 * d3) / max(sum, 0.001);

    // Ánh sáng studio dịu ở góc trên-trái giúp hiệu ứng Liquid Glass nổi khối
    float studioGlow = exp(-pow(distance(p, vec2(0.18 * aspect, 0.14)), 2.0) * 1.4) * 0.045;
    col += vec3(studioGlow);

    // Dither nhẹ chống banding
    float noise = fract(sin(dot(fragCoord, vec2(12.9898, 78.233))) * 43758.5453);
    col += (noise - 0.5) * GRAIN_STRENGTH;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
