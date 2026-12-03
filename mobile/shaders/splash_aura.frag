#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uTime;
uniform float uReveal;

out vec4 fragColor;

// Bright Luminous Pearl, Glacier Ice & Soft Sen Hồng Silk Aurora — KHÔNG BAO GIỜ NỀN ĐEN
const vec3 C_PEARL    = vec3(0.969, 0.984, 1.000); // #F7FBFF
const vec3 C_SKY_ICE  = vec3(0.894, 0.949, 0.996); // #E4F2FE
const vec3 C_SEN_MIST = vec3(0.992, 0.922, 0.961); // #FDEBF5
const vec3 C_GLACIER  = vec3(0.749, 0.875, 0.996); // #BFDFFE
const vec3 C_PURE     = vec3(1.000, 1.000, 1.000); // #FFFFFF

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = fragCoord / max(uResolution, vec2(1.0));

    float aspect = uResolution.x / max(uResolution.y, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y);
    float reveal = clamp(uReveal, 0.0, 1.0);

    float t = uTime * 0.55;
    vec2 center = vec2(0.50 * aspect, 0.43);

    // Dải lụa sáng trôi nhẹ dịu mắt trên nền ngọc trai sáng
    float silkA = sin((p.x * 2.1 + p.y * 1.6) - t * 1.0 + cos(p.y * 2.5 + t * 0.5) * 0.45);
    float silkB = cos((p.x * 1.5 - p.y * 2.0) + t * 0.8 + sin(p.x * 2.2 - t * 0.4) * 0.40);
    float silk = clamp(0.5 + 0.25 * silkA + 0.25 * silkB, 0.0, 1.0);

    float gradY = smoothstep(0.0, 1.0, uv.y);
    vec3 col = mix(C_PEARL, C_SKY_ICE, 0.28 + 0.42 * gradY);
    col = mix(col, C_SEN_MIST, silk * 0.48 * (0.35 + 0.65 * reveal));

    // Quầng ánh sáng Sen Hồng nhẹ phía trên-trái và Băng Lam phía dưới-phải
    vec2 rosePos = center + vec2(-0.16 + sin(t * 0.65) * 0.06, -0.09 + cos(t * 0.5) * 0.05);
    vec2 icePos  = center + vec2(0.18 + cos(t * 0.55) * 0.07, 0.11 + sin(t * 0.55) * 0.06);

    float roseGlow = exp(-pow(distance(p, rosePos), 2.0) * 4.5) * (0.35 + 0.65 * reveal);
    float iceGlow  = exp(-pow(distance(p, icePos), 2.0) * 4.2) * (0.35 + 0.65 * reveal);

    // Hào quang trắng tinh khiết quanh giọt kính hoa sen trung tâm
    float distCenter = length(p - center);
    float centerHalo = exp(-distCenter * distCenter * 6.0) * (0.40 + 0.60 * reveal);

    col = mix(col, C_SEN_MIST, clamp(roseGlow * 0.60, 0.0, 1.0));
    col = mix(col, C_GLACIER, clamp(iceGlow * 0.26, 0.0, 1.0));
    col = mix(col, C_PURE, clamp(centerHalo * 0.65, 0.0, 1.0));

    // Khử banding nhẹ trên màn hình OLED
    float noise = fract(sin(dot(fragCoord, vec2(12.9898, 78.233))) * 43758.5453);
    col += (noise - 0.5) * 0.003;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
