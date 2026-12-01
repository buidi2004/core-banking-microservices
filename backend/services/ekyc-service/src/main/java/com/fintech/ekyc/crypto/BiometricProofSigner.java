package com.fintech.ekyc.crypto;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.SerializationFeature;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.TreeMap;
import java.util.UUID;

/**
 * Ký assertion HMAC-SHA256 xác nhận FaceMatch + Liveness QĐ 2345 thành công.
 * Bổ sung `jti` (UUID dùng 1 lần) và `deviceId` (nếu có) để chống replay chéo thiết bị/phiên.
 */
@Component
public class BiometricProofSigner {

    private final ObjectMapper canonicalMapper;

    public BiometricProofSigner() {
        this.canonicalMapper = new ObjectMapper();
        this.canonicalMapper.configure(SerializationFeature.ORDER_MAP_ENTRIES_BY_KEYS, true);
    }

    public String sign(
            String secret,
            String userId,
            String sessionId,
            double similarity,
            double livenessScore,
            int ttlSeconds,
            String purpose,
            String deviceId) {
        if (secret == null || secret.length() < 32) {
            throw new IllegalStateException("EKYC_PROOF_SIGNING_KEY phải có tối thiểu 32 ký tự");
        }
        Map<String, Object> claims = new TreeMap<>();
        claims.put("exp", Instant.now().getEpochSecond() + ttlSeconds);
        claims.put("jti", UUID.randomUUID().toString());
        claims.put("liveness", Math.round(livenessScore * 10000.0) / 10000.0);
        claims.put("purpose", purpose != null ? purpose : "TRANSACTION_QD2345");
        claims.put("sessionId", sessionId);
        claims.put("sim", Math.round(similarity * 10000.0) / 10000.0);
        claims.put("userId", userId);
        if (deviceId != null && !deviceId.isBlank()) {
            claims.put("deviceId", deviceId.trim());
        }

        try {
            byte[] jsonBytes = canonicalMapper.writeValueAsBytes(new LinkedHashMap<>(claims));
            String payloadB64 = Base64.getUrlEncoder().withoutPadding().encodeToString(jsonBytes);
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] sig = mac.doFinal(payloadB64.getBytes(StandardCharsets.US_ASCII));
            String sigB64 = Base64.getUrlEncoder().withoutPadding().encodeToString(sig);
            return payloadB64 + "." + sigB64;
        } catch (Exception e) {
            throw new IllegalStateException("Không thể ký biometricProof", e);
        }
    }
}
