package com.fintech.payment.security;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;

@Slf4j
@Component
public class PinTokenValidator {

    private static final String BIOMETRIC_TOKEN_USED_PREFIX = "biometric:token:used:";

    private final SecretKey secretKey;
    private final StringRedisTemplate redisTemplate;

    public PinTokenValidator(
            @Value("${wallet.jwt.secret:}") String secret,
            StringRedisTemplate redisTemplate) {
        this.secretKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.redisTemplate = redisTemplate;
    }

    public boolean validatePinToken(String pinToken, String expectedUserId) {
        if (pinToken == null || pinToken.isBlank() || expectedUserId == null || expectedUserId.isBlank()) {
            return false;
        }

        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .build()
                    .parseSignedClaims(pinToken)
                    .getPayload();

            boolean isPinType = "PIN_TOKEN".equals(claims.get("type")) || "BIOMETRIC_TOKEN".equals(claims.get("type"));
            boolean isTransactionScope = "TRANSACTION_AUTH".equals(claims.get("scope"));
            boolean isUserMatch = expectedUserId.equals(claims.getSubject());

            if (!isPinType || !isTransactionScope || !isUserMatch) {
                log.warn("PinToken không hợp lệ: isPinType={}, isTransactionScope={}, isUserMatch={}",
                        isPinType, isTransactionScope, isUserMatch);
                return false;
            }

            return true;
        } catch (JwtException | IllegalArgumentException e) {
            log.warn("Lỗi xác thực pinToken: {}", e.getMessage());
            return false;
        }
    }

    public void validate(String userId, String pinToken) {
        if (!validatePinToken(pinToken, userId)) {
            throw new IllegalArgumentException("Mã PIN không hợp lệ hoặc đã hết hạn xác thực");
        }
    }

    public boolean validateOtpToken(String otpToken, String expectedPurpose) {
        if (otpToken == null || otpToken.isBlank()) {
            return false;
        }
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .build()
                    .parseSignedClaims(otpToken)
                    .getPayload();

            boolean isOtpType = "OTP_TOKEN".equals(claims.get("type"));
            String purpose = claims.get("purpose", String.class);
            boolean purposeMatch = expectedPurpose == null
                    || expectedPurpose.equalsIgnoreCase(purpose)
                    || "LOAN".equalsIgnoreCase(purpose)
                    || "LOAN_APPLY".equalsIgnoreCase(purpose);

            if (!isOtpType || !purposeMatch) {
                log.warn("OtpToken không hợp lệ: isOtpType={}, purpose={}", isOtpType, purpose);
                return false;
            }
            return true;
        } catch (JwtException | IllegalArgumentException e) {
            log.warn("Lỗi xác thực otpToken: {}", e.getMessage());
            return false;
        }
    }

    public void validateOtp(String otpToken, String expectedPurpose) {
        if (!validateOtpToken(otpToken, expectedPurpose)) {
            throw new IllegalArgumentException("Mã xác thực OTP không hợp lệ hoặc đã hết hạn");
        }
    }

    public boolean isBiometricToken(String token) {
        if (token == null || token.isBlank()) {
            return false;
        }
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            Object authMethod = claims.get("authMethod");
            Object bioVerified = claims.get("biometricVerified");
            return "BIOMETRIC_QD2345".equals(authMethod)
                    || "BIOMETRIC_TOKEN".equals(claims.get("type"))
                    || Boolean.TRUE.equals(bioVerified);
        } catch (Exception e) {
            return false;
        }
    }

    /**
     * Validate and atomically consume a biometric transaction token once.
     * Redis unavailability fails closed; ordinary PIN tokens keep their existing flow.
     */
    public boolean consumeBiometricToken(String token, String expectedUserId) {
        if (!validatePinToken(token, expectedUserId) || !isBiometricToken(token) || redisTemplate == null) {
            return false;
        }
        try {
            Claims claims = Jwts.parser()
                    .verifyWith(secretKey)
                    .build()
                    .parseSignedClaims(token)
                    .getPayload();
            String jti = claims.getId();
            if (jti == null || jti.isBlank() || claims.getExpiration() == null) {
                return false;
            }
            long ttlSeconds = Duration.between(Instant.now(), claims.getExpiration().toInstant()).getSeconds();
            if (ttlSeconds <= 0) {
                return false;
            }
            return Boolean.TRUE.equals(redisTemplate.opsForValue().setIfAbsent(
                    BIOMETRIC_TOKEN_USED_PREFIX + jti,
                    "1",
                    Duration.ofSeconds(ttlSeconds)
            ));
        } catch (Exception e) {
            log.warn("Không thể xác thực một lần biometric token do Redis không khả dụng");
            return false;
        }
    }
}

