package com.fintech.ekyc.client;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Đồng bộ trạng thái kycTier và thông tin nhân thân CCCD sang identity-service.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class IdentitySyncClient {

    private final EkycProperties properties;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(3))
            .build();

    public static class IdentitySyncException extends RuntimeException {
        private final int statusCode;

        public IdentitySyncException(int statusCode, String message) {
            super(message);
            this.statusCode = statusCode;
        }

        public int getStatusCode() {
            return statusCode;
        }
    }

    public void syncKycOutcome(
            String userId,
            String kycTier,
            String documentNumber,
            Map<String, Object> nfcData) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("kycTier", kycTier);
        if (documentNumber != null && !documentNumber.isBlank()) {
            payload.put("documentNumber", documentNumber);
        }
        if (nfcData != null && !nfcData.isEmpty()) {
            payload.put("nfcData", nfcData);
        }
        try {
            String json = objectMapper.writeValueAsString(payload);
            HttpRequest req = HttpRequest.newBuilder(
                            URI.create(stripTrailingSlash(properties.getIdentityServiceUrl())
                                    + "/api/v1/internal/users/" + userId + "/kyc-sync"))
                    .timeout(Duration.ofSeconds(8))
                    .header("Content-Type", "application/json")
                    .header("X-Internal-Key", properties.getInternalApiKey())
                    .POST(HttpRequest.BodyPublishers.ofString(json))
                    .build();
            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            if (resp.statusCode() >= 200 && resp.statusCode() < 300) {
                return;
            }
            String detail = extractDetail(resp.body());
            throw new IdentitySyncException(resp.statusCode(), detail != null ? detail : "HTTP " + resp.statusCode());
        } catch (IdentitySyncException e) {
            throw e;
        } catch (Exception e) {
            throw new IdentitySyncException(502, "Không thể kết nối identity-service: " + e.getMessage());
        }
    }

    public record LegacyBiometricTemplate(
            List<Double> embedding,
            String modelVersion,
            String sourceSessionId
    ) {}

    /**
     * Fallback đọc vector sinh trắc học legacy kèm modelVersion từ identity-service
     * khi DB ekyc-service chưa kịp backfill.
     */
    public LegacyBiometricTemplate fetchLegacyBiometricTemplateDetail(String userId) {
        if (userId == null || userId.isBlank()) {
            return null;
        }
        try {
            String internalKey = properties.getInternalApiKey() != null ? properties.getInternalApiKey() : "";
            HttpRequest req = HttpRequest.newBuilder(
                            URI.create(stripTrailingSlash(properties.getIdentityServiceUrl())
                                    + "/api/v1/kyc/internal/biometric-template/" + userId))
                    .timeout(Duration.ofSeconds(5))
                    .header("X-Internal-Key", internalKey)
                    .GET()
                    .build();
            HttpResponse<String> resp = httpClient.send(req, HttpResponse.BodyHandlers.ofString());
            if (resp.statusCode() == 404 || resp.statusCode() < 200 || resp.statusCode() >= 300) {
                return null;
            }
            JsonNode root = objectMapper.readTree(resp.body());
            JsonNode data = root.has("data") ? root.get("data") : root;
            JsonNode embNode = data != null ? data.get("embedding") : null;
            if (embNode == null || !embNode.isArray() || embNode.isEmpty()) {
                return null;
            }
            List<Double> vector = new ArrayList<>(embNode.size());
            for (JsonNode val : embNode) {
                vector.add(val.asDouble());
            }
            String modelVersion = data.hasNonNull("modelVersion") ? data.get("modelVersion").asText().trim() : "";
            String sourceSessionId = data.hasNonNull("sourceSessionId") ? data.get("sourceSessionId").asText().trim() : "";
            return new LegacyBiometricTemplate(List.copyOf(vector), modelVersion, sourceSessionId);
        } catch (Exception e) {
            log.debug("Fallback lấy biometric template legacy thất bại cho user {}: {}", userId, e.getMessage());
            return null;
        }
    }

    public List<Double> fetchLegacyBiometricTemplate(String userId) {
        LegacyBiometricTemplate detail = fetchLegacyBiometricTemplateDetail(userId);
        return detail != null ? detail.embedding() : null;
    }

    private String extractDetail(String body) {
        if (body == null || body.isBlank()) return null;
        try {
            JsonNode node = objectMapper.readTree(body);
            if (node.hasNonNull("message")) return node.get("message").asText();
            if (node.hasNonNull("detail")) return node.get("detail").asText();
            if (node.hasNonNull("error")) return node.get("error").asText();
        } catch (Exception ignored) {
        }
        return null;
    }

    private static String stripTrailingSlash(String s) {
        return s != null && s.endsWith("/") ? s.substring(0, s.length() - 1) : (s != null ? s : "");
    }
}
