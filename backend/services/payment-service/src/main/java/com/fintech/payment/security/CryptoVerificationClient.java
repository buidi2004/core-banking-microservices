package com.fintech.payment.security;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClient;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * HTTP Client giao tiếp nội bộ từ payment-service sang crypto-signing-otp-service (:8098)
 * để xác thực Smart OTP / PKI Ed25519 phía server-side.
 */
@Slf4j
@Component
public class CryptoVerificationClient {

    public record SmartOtpVerifyResult(
            boolean valid,
            String errorCode,
            String message,
            String verifiedToken) {
    }

    private final RestClient restClient;
    private final String internalApiKey;
    private final ObjectMapper objectMapper;

    public CryptoVerificationClient(
            @Value("${crypto.service.url:http://crypto-signing-otp-service:8098}") String cryptoServiceUrl,
            @Value("${internal.api.key:senhong-internal-chatbot-key-2026}") String internalApiKey,
            ObjectMapper objectMapper) {
        this.restClient = RestClient.builder().baseUrl(cryptoServiceUrl).build();
        this.internalApiKey = internalApiKey != null ? internalApiKey : "";
        this.objectMapper = objectMapper;
    }

    public SmartOtpVerifyResult verifySmartOtp(String userId, String otpCode, String transactionChallenge) {
        if (userId == null || userId.isBlank() || otpCode == null || otpCode.isBlank()) {
            return new SmartOtpVerifyResult(false, "INVALID_OTP", "Thiếu thông tin Smart OTP", null);
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("userId", userId.trim());
        payload.put("otpCode", otpCode.trim());
        if (transactionChallenge != null && !transactionChallenge.isBlank()) {
            payload.put("transactionChallenge", transactionChallenge.trim());
        }

        try {
            String raw = restClient.post()
                    .uri("/internal/v1/crypto/verify-otp")
                    .contentType(MediaType.APPLICATION_JSON)
                    .header("X-Internal-Key", internalApiKey)
                    .body(payload)
                    .retrieve()
                    .body(String.class);

            JsonNode root = objectMapper.readTree(raw != null ? raw : "{}");
            boolean ok = root.path("success").asBoolean(false);
            JsonNode data = root.path("data");
            boolean valid = ok && data.path("valid").asBoolean(false);
            String token = data.path("verifiedToken").asText(null);
            String msg = root.path("message").asText(valid ? "Smart OTP verified" : "Mã Smart OTP không hợp lệ");
            String errCode = valid ? null : root.path("errorCode").asText("INVALID_OTP");
            return new SmartOtpVerifyResult(valid, errCode, msg, token);
        } catch (HttpStatusCodeException httpEx) {
            String body = httpEx.getResponseBodyAsString();
            try {
                JsonNode root = objectMapper.readTree(body);
                String code = root.path("errorCode").asText("INVALID_OTP");
                String msg = root.path("message").asText("Xác thực Smart OTP thất bại");
                return new SmartOtpVerifyResult(false, code, msg, null);
            } catch (Exception ignored) {
                log.warn("Crypto service rejected Smart OTP status={} body={}", httpEx.getStatusCode(), body);
                return new SmartOtpVerifyResult(false, "INVALID_OTP", "Mã Smart OTP không hợp lệ hoặc đã hết hạn", null);
            }
        } catch (Exception ex) {
            log.warn("Cannot reach crypto-signing-otp-service for userId={}: {}", userId, ex.getMessage());
            return new SmartOtpVerifyResult(false, "CRYPTO_SERVICE_UNAVAILABLE",
                    "Dịch vụ xác thực Smart OTP/PKI tạm thời không khả dụng", null);
        }
    }
}
