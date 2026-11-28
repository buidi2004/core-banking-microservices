package com.fintech.payment.security;

import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class PinTokenValidatorTest {

    private static final String SECRET = "SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!";
    private PinTokenValidator validator;
    private SecretKey secretKey;
    private StringRedisTemplate redisTemplate;
    private ValueOperations<String, String> valueOperations;

    @BeforeEach
    void setUp() {
        secretKey = Keys.hmacShaKeyFor(SECRET.getBytes(StandardCharsets.UTF_8));
        redisTemplate = mock(StringRedisTemplate.class);
        valueOperations = mock(ValueOperations.class);
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        validator = new PinTokenValidator(SECRET, redisTemplate);
    }

    private String createToken(String userId, String type, String scope, Instant expiry) {
        return Jwts.builder()
                .id(UUID.randomUUID().toString())
                .subject(userId)
                .claim("type", type)
                .claim("scope", scope)
                .issuedAt(Date.from(Instant.now()))
                .expiration(Date.from(expiry))
                .signWith(secretKey)
                .compact();
    }

    private String createBiometricToken(String userId, Instant expiry) {
        return Jwts.builder()
                .id(UUID.randomUUID().toString())
                .subject(userId)
                .claim("type", "PIN_TOKEN")
                .claim("scope", "TRANSACTION_AUTH")
                .claim("authMethod", "BIOMETRIC_QD2345")
                .claim("biometricVerified", true)
                .issuedAt(Date.from(Instant.now()))
                .expiration(Date.from(expiry))
                .signWith(secretKey)
                .compact();
    }

    @Test
    @DisplayName("PinToken hợp lệ: đúng userId, type=PIN_TOKEN, scope=TRANSACTION_AUTH và chưa hết hạn -> true")
    void validPinToken_ShouldReturnTrue() {
        String token = createToken("user-123", "PIN_TOKEN", "TRANSACTION_AUTH", Instant.now().plusSeconds(300));
        boolean isValid = validator.validatePinToken(token, "user-123");
        assertThat(isValid).isTrue();
    }

    @Test
    @DisplayName("PinToken sai userId -> false")
    void wrongUserId_ShouldReturnFalse() {
        String token = createToken("user-999", "PIN_TOKEN", "TRANSACTION_AUTH", Instant.now().plusSeconds(300));
        boolean isValid = validator.validatePinToken(token, "user-123");
        assertThat(isValid).isFalse();
    }

    @Test
    @DisplayName("PinToken hết hạn -> false")
    void expiredPinToken_ShouldReturnFalse() {
        String token = createToken("user-123", "PIN_TOKEN", "TRANSACTION_AUTH", Instant.now().minusSeconds(10));
        boolean isValid = validator.validatePinToken(token, "user-123");
        assertThat(isValid).isFalse();
    }

    @Test
    @DisplayName("PinToken sai scope hoặc type -> false")
    void wrongScopeOrType_ShouldReturnFalse() {
        String wrongType = createToken("user-123", "ACCESS", "TRANSACTION_AUTH", Instant.now().plusSeconds(300));
        assertThat(validator.validatePinToken(wrongType, "user-123")).isFalse();

        String wrongScope = createToken("user-123", "PIN_TOKEN", "USER_PROFILE", Instant.now().plusSeconds(300));
        assertThat(validator.validatePinToken(wrongScope, "user-123")).isFalse();
    }

    @Test
    @DisplayName("Token null hoặc chuỗi rác -> false")
    void invalidTokenString_ShouldReturnFalse() {
        assertThat(validator.validatePinToken(null, "user-123")).isFalse();
        assertThat(validator.validatePinToken("", "user-123")).isFalse();
        assertThat(validator.validatePinToken("not-a-valid-jwt-token", "user-123")).isFalse();
    }

    @Test
    @DisplayName("Biometric token is consumed atomically once and expires with its JWT")
    void biometricToken_ShouldBeConsumedOnce() {
        String token = createBiometricToken("user-123", Instant.now().plusSeconds(90));
        when(valueOperations.setIfAbsent(anyString(), eq("1"), any(java.time.Duration.class)))
                .thenReturn(true, false);

        assertThat(validator.consumeBiometricToken(token, "user-123")).isTrue();
        assertThat(validator.consumeBiometricToken(token, "user-123")).isFalse();
    }

    @Test
    @DisplayName("Biometric token consumption fails closed when Redis is unavailable")
    void biometricToken_ShouldFailClosedWhenRedisFails() {
        String token = createBiometricToken("user-123", Instant.now().plusSeconds(90));
        when(valueOperations.setIfAbsent(anyString(), eq("1"), any(java.time.Duration.class)))
                .thenThrow(new IllegalStateException("redis unavailable"));

        assertThat(validator.consumeBiometricToken(token, "user-123")).isFalse();
    }
}

