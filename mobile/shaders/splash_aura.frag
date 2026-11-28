#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform float uTime;
uniform float uReveal;

out vec4 fragColor;

// Pearl, Ice Sky & Sapphire Studio Light palette matching Sen Hồng Bank light Liquid Glass
const vec3 C_PEARL    = vec3(0.972, 0.984, 0.998); // #F8FBFF
const vec3 C_ICE      = vec3(0.875, 0.949, 0.996); // #DFF2FE
const vec3 C_CYAN     = vec3(0.735, 0.905, 0.994); // #BBE7FE
const vec3 C_SAPPHIRE = vec3(0.835, 0.908, 0.995); // #D5E8FE
const vec3 C_SUNLIGHT = vec3(1.000, 1.000, 1.000); // Pure Studio Key Light

void main() {
    vec2 fragCoord = FlutterFragCoord().xy;
    vec2 uv = fragCoord / max(uResolution, vec2(1.0));

    float aspect = uResolution.x / max(uResolution.y, 1.0);
    vec2 p = vec2(uv.x * aspect, uv.y);
    float reveal = clamp(uReveal, 0.0, 1.0);

    // Chuyển động chậm rãi, tự nhiên trong 5 giây
    float t = uTime * 0.55;
    vec2 center = vec2(0.50 * aspect, 0.41);

    // 3 khối ánh sáng ngọc trôi nhẹ phía sau huy hiệu kính
    vec2 b0 = center + vec2(sin(t * 0.85) * 0.24, cos(t * 0.62) * 0.18);
    vec2 b1 = center + vec2(cos(t * 0.68 + 1.5) * 0.28, sin(t * 0.82 + 0.9) * 0.22);
    vec2 b2 = center + vec2(sin(t * 0.56 + 2.9) * 0.20, cos(t * 0.74 + 2.1) * 0.24);

    float d0 = 1.0 / (pow(distance(p, b0), 1.55) * 3.2 + 0.34);
    float d1 = 1.0 / (pow(distance(p, b1), 1.55) * 3.5 + 0.36);
    float d2 = 1.0 / (pow(distance(p, b2), 1.55) * 3.8 + 0.38);

    float sum = d0 + d1 + d2;
    vec3 aura = (C_ICE * d0 + C_CYAN * d1 + C_SAPPHIRE * d2) / max(sum, 0.001);

    // Hiệu ứng caustics quang học dịu (ánh sáng xuyên lăng kính / mặt nước tinh khiết)
    float diag = (p.x + p.y) * 4.2;
    float wave1 = sin(diag - t * 1.45 + sin(p.y * 5.0 + t * 0.7) * 0.65);
    float wave2 = cos((p.x - p.y) * 3.6 + t * 1.05 + cos(p.x * 4.5 - t * 0.6) * 0.55);
    float caustic = pow(clamp((wave1 * 0.5 + wave2 * 0.5) * 0.5 + 0.5, 0.0, 1.0), 3.0);

    // Nguồn sáng studio góc trên-trái 45° đồng bộ với dải Specular Sheen
    vec2 keyLightPos = vec2(0.16 * aspect, 0.12);
    float keyBeam = exp(-pow(distance(p, keyLightPos), 2.0) * 1.8) * (0.28 + 0.42 * reveal);

    // Quầng sáng hội tụ sau huy hiệu Liquid Glass để tạo độ sâu khúc xạ
    float distCenter = length(p - center);
    float centerHalo = exp(-distCenter * distCenter * 4.4) * (0.30 + 0.70 * reveal);

    vec3 col = mix(C_PEARL, aura, 0.52 + 0.32 * centerHalo);
    col = mix(col, C_SUNLIGHT, caustic * 0.10 * reveal + keyBeam * 0.24);

    // Khử dải màu banding 8-bit trên màn hình OLED/AMOLED
    float noise = fract(sin(dot(fragCoord, vec2(12.9898, 78.233))) * 43758.5453);
    col += (noise - 0.5) * 0.005;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
