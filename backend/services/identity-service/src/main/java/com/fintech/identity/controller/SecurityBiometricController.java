package com.fintech.identity.controller;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.dto.ApiResponse;
import com.fintech.identity.repository.UserRepository;
import com.fintech.identity.security.JwtTokenProvider;
import com.fintech.identity.service.AuthService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;

@Slf4j
@RestController
@RequestMapping("/api/v1/security")
@RequiredArgsConstructor
public class SecurityBiometricController {

    private static final double MIN_SIMILARITY = 0.42;
    private static final double MIN_LIVENESS = 0.60;
    private static final long QD2345_MANDATORY_THRESHOLD = 10_000_000L;
    private static final long QD2345_DAILY_CUMULATIVE_THRESHOLD = 20_000_000L;
    private static final String PROOF_REPLAY_PREFIX = "biometric:proof:used:";
    private static final String PROOF_JTI_PREFIX = "biometric:proof:jti:";

    private final JwtTokenProvider jwtTokenProvider;
    private final AuthService authService;
    private final UserRepository userRepository;
    private final ObjectMapper objectMapper;
    private final StringRedisTemplate redisTemplate;

    @Value("${ekyc.proof.signing.key:}")
    private String ekycInternalKey;

    @Value("${security.biometric.min-similarity:0.42}")
    private double minSimilarity = MIN_SIMILARITY;

    @Value("${security.biometric.min-liveness:0.60}")
    private double minLiveness = MIN_LIVENESS;

    @PostMapping("/biometric/verify")
    public ResponseEntity<ApiResponse<Map<String, Object>>> verifyBiometric(
            @RequestHeader("X-User-Id") String userId,
            @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
            @RequestBody(required = false) Map<String, Object> payload) {
        String proof = payload != null && payload.get("biometricProof") != null
                ? payload.get("biometricProof").toString().trim()
                : "";
        if (proof.isEmpty()) {
            log.warn("QĐ 2345: Từ chối cấp biometricToken do thiếu biometricProof từ eKYC AI");
            throw new ResponseStatusException(
                    HttpStatus.UNAUTHORIZED,
                    "Yêu cầu chứng từ xác thực khuôn mặt hợp lệ từ eKYC AI Service (QĐ 2345/QĐ-NHNN)"
            );
        }

        Map<String, Object> verifiedClaims = verifySignedProof(proof, userId, deviceId);
        String sessionId = String.valueOf(verifiedClaims.get("sessionId"));
        long exp = verifiedClaims.get("exp") instanceof Number n ? n.longValue() : 0L;
        long replayTtlSeconds = Math.max(exp - Instant.now().getEpochSecond(), 60L);

        // Chống replay chứng từ sinh trắc học trong Redis đúng theo TTL còn lại của proof (theo sessionId + jti)
        Boolean firstUse = redisTemplate.opsForValue()
                .setIfAbsent(PROOF_REPLAY_PREFIX + sessionId, "1", Duration.ofSeconds(replayTtlSeconds));
        if (Boolean.FALSE.equals(firstUse)) {
            log.warn("Cảnh báo replay biometricProof");
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Chứng từ sinh trắc học đã được sử dụng");
        }
        Object rawJti = verifiedClaims.get("jti");
        if (rawJti != null && !rawJti.toString().isBlank()) {
            Boolean jtiFirstUse = redisTemplate.opsForValue()
                    .setIfAbsent(PROOF_JTI_PREFIX + rawJti.toString().trim(), "1", Duration.ofSeconds(replayTtlSeconds));
            if (Boolean.FALSE.equals(jtiFirstUse)) {
                log.warn("Cảnh báo replay jti biometricProof");
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Chứng từ sinh trắc học đã được sử dụng");
            }
        }

        log.info("Xác thực sinh trắc học eKYC AI thành công");
        String pinToken = jwtTokenProvider.generateBiometricToken(userId);
        return ResponseEntity.ok(ApiResponse.ok(
                Map.of(
                        "pinToken", pinToken,
                        "biometricToken", pinToken,
                        "expiresIn", 120L,
                        "standard", "QĐ 2345/QĐ-NHNN",
                        "sessionId", sessionId,
                        "similarity", verifiedClaims.get("sim"),
                        "livenessScore", verifiedClaims.get("liveness")
                ),
                "Xác thực sinh trắc học thành công theo Quyết định 2345/QĐ-NHNN"
        ));
    }

    private Map<String, Object> verifySignedProof(String proof, String expectedUserId, String expectedDeviceId) {
        String[] parts = proof.split("\\.");
        if (parts.length != 2) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Định dạng biometricProof không hợp lệ");
        }
        String payloadB64 = parts[0];
        String sigB64 = parts[1];

        try {
            if (ekycInternalKey == null || ekycInternalKey.length() < 32) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Khóa xác thực eKYC chưa được cấu hình an toàn");
            }
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(ekycInternalKey.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] expectedSig = mac.doFinal(payloadB64.getBytes(StandardCharsets.US_ASCII));
            String expectedSigB64 = Base64.getUrlEncoder().withoutPadding().encodeToString(expectedSig);

            if (!MessageDigest.isEqual(
                    expectedSigB64.getBytes(StandardCharsets.US_ASCII),
                    sigB64.getBytes(StandardCharsets.US_ASCII))) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Chữ ký biometricProof không hợp lệ");
            }

            byte[] decoded = Base64.getUrlDecoder().decode(payloadB64);
            Map<String, Object> claims = objectMapper.readValue(decoded, new TypeReference<>() {});

            String proofUserId = claims.get("userId") != null ? claims.get("userId").toString() : "";
            if (!expectedUserId.equals(proofUserId)) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof không khớp người dùng");
            }

            long exp = claims.get("exp") instanceof Number n ? n.longValue() : 0L;
            if (exp <= Instant.now().getEpochSecond()) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof đã hết hạn");
            }

            String purpose = claims.get("purpose") != null ? claims.get("purpose").toString() : null;
            if (purpose != null && !"TRANSACTION_QD2345".equals(purpose)) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof sai mục đích giao dịch");
            }

            double sim = claims.get("sim") instanceof Number n ? n.doubleValue() : 0.0;
            double liveness = claims.get("liveness") instanceof Number n ? n.doubleValue() : 0.0;
            if (sim < minSimilarity || liveness < minLiveness) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Điểm sinh trắc học không đạt ngưỡng QĐ 2345");
            }

            String sessionId = claims.get("sessionId") != null ? claims.get("sessionId").toString() : "";
            if (sessionId.isBlank()) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof thiếu sessionId");
            }

            String proofDeviceId = claims.get("deviceId") != null ? claims.get("deviceId").toString().trim() : "";
            if (!proofDeviceId.isEmpty() && expectedDeviceId != null && !expectedDeviceId.isBlank()
                    && !proofDeviceId.equals(expectedDeviceId.trim())) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof không khớp thiết bị thực hiện");
            }

            return claims;
        } catch (ResponseStatusException rse) {
            throw rse;
        } catch (Exception e) {
            log.warn("Lỗi giải mã biometricProof: {}", e.getMessage());
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "biometricProof không hợp lệ");
        }
    }

    @GetMapping("/biometric/settings")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getBiometricSettings(
            @RequestHeader(value = "X-User-Id", required = false) String userId) {
        if (userId == null || userId.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu thông tin xác thực người dùng");
        }
        UserEntity user = userRepository.findById(userId.trim())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy người dùng"));
        return ResponseEntity.ok(ApiResponse.ok(buildBiometricSettingsMap(user), "Cấu hình xác thực khuôn mặt QĐ 2345"));
    }

    @PutMapping("/biometric/settings")
    public ResponseEntity<ApiResponse<Map<String, Object>>> updateBiometricSettings(
            @RequestHeader(value = "X-User-Id", required = false) String userId,
            @RequestBody(required = false) Map<String, Object> payload) {
        if (userId == null || userId.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu thông tin xác thực người dùng");
        }
        UserEntity user = userRepository.findById(userId.trim())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy người dùng"));

        if (payload != null && payload.containsKey("biometricPaymentEnabled") && payload.get("biometricPaymentEnabled") != null) {
            boolean enabled = Boolean.parseBoolean(payload.get("biometricPaymentEnabled").toString());
            user.setBiometricPaymentEnabled(enabled);
        }

        if (payload != null && payload.containsKey("biometricThresholdAmount") && payload.get("biometricThresholdAmount") != null) {
            long threshold;
            try {
                threshold = Long.parseLong(payload.get("biometricThresholdAmount").toString());
            } catch (NumberFormatException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Ngưỡng xác thực khuôn mặt không hợp lệ");
            }
            if (threshold < 0 || threshold > QD2345_MANDATORY_THRESHOLD) {
                throw new ResponseStatusException(
                        HttpStatus.BAD_REQUEST,
                        "Theo QĐ 2345/QĐ-NHNN, ngưỡng xác thực khuôn mặt phải nằm trong [0 - 10.000.000] VND"
                );
            }
            user.setBiometricThresholdAmount(threshold);
        }

        UserEntity saved = userRepository.save(user);
        log.info("Cập nhật cấu hình sinh trắc học QĐ 2345 cho userId={}: enabled={}, threshold={}",
                userId, saved.getBiometricPaymentEnabled(), saved.getBiometricThresholdAmount());
        return ResponseEntity.ok(ApiResponse.ok(buildBiometricSettingsMap(saved), "Đã lưu cấu hình xác thực khuôn mặt"));
    }

    private Map<String, Object> buildBiometricSettingsMap(UserEntity user) {
        boolean enabled = user.getBiometricPaymentEnabled() != null ? user.getBiometricPaymentEnabled() : true;
        long threshold = user.getBiometricThresholdAmount() != null ? user.getBiometricThresholdAmount() : QD2345_MANDATORY_THRESHOLD;
        return Map.of(
                "biometricPaymentEnabled", enabled,
                "biometricThresholdAmount", threshold,
                "qd2345MandatoryThreshold", QD2345_MANDATORY_THRESHOLD,
                "qd2345DailyCumulativeThreshold", QD2345_DAILY_CUMULATIVE_THRESHOLD
        );
    }

    @PostMapping("/emergency-lock")
    public ResponseEntity<ApiResponse<Map<String, Object>>> emergencyLock(
            @RequestHeader(value = "Authorization", required = false) String authHeader,
            @RequestHeader(value = "X-User-Id", required = false) String headerUserId,
            @RequestBody(required = false) Map<String, String> body) {
        String reason = (body != null && body.containsKey("reason")) ? body.get("reason") : "Nghi ngờ bị lừa đảo / lộ thông tin tài khoản";
        var result = authService.emergencyLock(authHeader, headerUserId, reason);
        return ResponseEntity.ok(ApiResponse.ok(result, "Đã kích hoạt khóa khẩn cấp tài khoản an toàn"));
    }
}

