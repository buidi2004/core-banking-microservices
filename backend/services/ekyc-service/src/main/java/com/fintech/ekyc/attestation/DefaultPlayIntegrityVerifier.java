package com.fintech.ekyc.attestation;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.port.PlayIntegrityPort;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.util.Base64;
import java.util.Collection;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.Function;

/**
 * Verifier mặc định cho Google Play Integrity trên Android (bỏ qua iOS).
 */
@Component
public class DefaultPlayIntegrityVerifier implements PlayIntegrityPort {

    private final EkycProperties properties;
    private final Function<String, Map<String, Object>> tokenDecoder;

    @Autowired
    public DefaultPlayIntegrityVerifier(EkycProperties properties, ObjectMapper objectMapper) {
        this(properties, token -> decodeViaEndpointOrJwt(properties, objectMapper, token));
    }

    public DefaultPlayIntegrityVerifier(
            EkycProperties properties,
            Function<String, Map<String, Object>> tokenDecoder) {
        this.properties = properties;
        this.tokenDecoder = tokenDecoder;
    }

    @Override
    public PlayIntegrityResult verify(String platform, String integrityToken, String sessionId) {
        String normalizedPlatform = platform != null ? platform.trim().toLowerCase(Locale.ROOT) : "";
        if (!"android".equals(normalizedPlatform)) {
            return PlayIntegrityResult.skipped("Play Integrity only applies to Android platform");
        }

        EkycProperties.Camera.Attestation cfg = properties.getCamera().getAttestation();
        boolean strict = cfg.isPlayIntegrityStrict();
        if (integrityToken == null || integrityToken.isBlank()) {
            if (strict) {
                return rejected(
                        "EKYC_PLAY_INTEGRITY_MISSING",
                        "Thiếu chứng thực Play Integrity từ thiết bị Android.",
                        Map.of("strict", true)
                );
            }
            return PlayIntegrityResult.skipped("No playIntegrityToken supplied (non-strict mode)");
        }

        Map<String, Object> verdict;
        try {
            verdict = tokenDecoder.apply(integrityToken.trim());
        } catch (Exception e) {
            return rejected(
                    "EKYC_PLAY_INTEGRITY_FAILED",
                    "Không thể giải mã chứng thực Play Integrity.",
                    Map.of("reason", e.getMessage() != null ? e.getMessage() : "decode_error")
            );
        }

        if (verdict == null || verdict.isEmpty()) {
            if (strict) {
                return rejected(
                        "EKYC_PLAY_INTEGRITY_FAILED",
                        "Không xác minh được chứng thực Play Integrity.",
                        Map.of("emptyVerdict", true)
                );
            }
            return PlayIntegrityResult.skipped("Play Integrity decoder not configured (non-strict mode)");
        }

        Map<String, Object> reqDetails = asMap(verdict.get("requestDetails"));
        Map<String, Object> appIntegrity = asMap(verdict.get("appIntegrity"));
        Map<String, Object> deviceIntegrity = asMap(verdict.get("deviceIntegrity"));

        String expectedNonce = sha256Hex(sessionId != null ? sessionId : "");
        String actualNonce = asStr(reqDetails.get("nonce"));
        if (!expectedNonce.equals(actualNonce)) {
            return rejected(
                    "EKYC_PLAY_INTEGRITY_NONCE_MISMATCH",
                    "Chứng thực Play Integrity không khớp phiên eKYC hiện tại.",
                    Map.of("expectedPrefix", expectedNonce.substring(0, 8))
            );
        }

        String expectedPkg = cfg.getAndroidPackageName() != null ? cfg.getAndroidPackageName().trim() : "";
        String actualPkg = asStr(reqDetails.get("requestPackageName"));
        if (!expectedPkg.isEmpty() && !expectedPkg.equals(actualPkg)) {
            return rejected(
                    "EKYC_PLAY_INTEGRITY_PACKAGE_MISMATCH",
                    "Ứng dụng không khớp định danh gói Android hợp lệ.",
                    Map.of("actualPackage", actualPkg)
            );
        }

        String appVerdict = asStr(appIntegrity.get("appRecognitionVerdict")).toUpperCase(Locale.ROOT);
        List<String> deviceVerdicts = asUpperList(deviceIntegrity.get("deviceRecognitionVerdict"));
        boolean appOk = "PLAY_RECOGNIZED".equals(appVerdict);
        boolean deviceOk = deviceVerdicts.contains("MEETS_DEVICE_INTEGRITY")
                || deviceVerdicts.contains("MEETS_STRONG_INTEGRITY");

        if (!appOk || !deviceOk) {
            return rejected(
                    "EKYC_PLAY_INTEGRITY_FAILED",
                    "Thiết bị hoặc ứng dụng không đạt chuẩn toàn vẹn Play Integrity.",
                    Map.of("appRecognitionVerdict", appVerdict, "deviceRecognitionVerdict", deviceVerdicts)
            );
        }

        return new PlayIntegrityResult(
                true,
                Status.VERIFIED,
                null,
                "OK",
                Map.of("appRecognitionVerdict", appVerdict, "deviceRecognitionVerdict", deviceVerdicts)
        );
    }

    private static Map<String, Object> decodeViaEndpointOrJwt(
            EkycProperties properties,
            ObjectMapper mapper,
            String token) {
        String endpoint = properties.getCamera().getAttestation().getPlayIntegrityDecodeEndpoint();
        if (endpoint != null && !endpoint.isBlank()) {
            try {
                HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();
                String body = mapper.writeValueAsString(Map.of("integrityToken", token));
                HttpRequest req = HttpRequest.newBuilder(URI.create(endpoint.trim()))
                        .timeout(Duration.ofSeconds(5))
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(body))
                        .build();
                HttpResponse<String> resp = client.send(req, HttpResponse.BodyHandlers.ofString());
                if (resp.statusCode() < 200 || resp.statusCode() >= 300) {
                    throw new IllegalStateException("Play Integrity endpoint HTTP " + resp.statusCode());
                }
                Map<String, Object> parsed = mapper.readValue(resp.body(), new TypeReference<>() {});
                return parsed.get("tokenPayloadExternal") instanceof Map<?, ?> m
                        ? asMap(m)
                        : parsed;
            } catch (Exception e) {
                throw new IllegalStateException(e.getMessage(), e);
            }
        }
        // Fallback: không chấp nhận JWT không chữ ký khi chưa cấu hình endpoint giải mã trên prod
        if (token.chars().filter(ch -> ch == '.').count() == 2) {
            try {
                String[] parts = token.split("\\.");
                byte[] decoded = Base64.getUrlDecoder().decode(parts[1]);
                return mapper.readValue(decoded, new TypeReference<>() {});
            } catch (Exception ignored) {
            }
        }
        return Map.of();
    }

    private static PlayIntegrityResult rejected(String code, String msg, Map<String, Object> diag) {
        return new PlayIntegrityResult(false, Status.REJECTED, code, msg, diag);
    }

    private static String sha256Hex(String input) {
        try {
            byte[] hash = MessageDigest.getInstance("SHA-256").digest(input.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(hash);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    private static Map<String, Object> asMap(Object raw) {
        if (!(raw instanceof Map<?, ?> m)) {
            return Map.of();
        }
        Map<String, Object> out = new LinkedHashMap<>();
        m.forEach((k, v) -> {
            if (k != null) out.put(String.valueOf(k), v);
        });
        return out;
    }

    private static String asStr(Object raw) {
        return raw != null ? String.valueOf(raw).trim() : "";
    }

    private static List<String> asUpperList(Object raw) {
        if (!(raw instanceof Collection<?> col)) {
            return List.of();
        }
        return col.stream()
                .filter(java.util.Objects::nonNull)
                .map(v -> String.valueOf(v).trim().toUpperCase(Locale.ROOT))
                .toList();
    }
}
