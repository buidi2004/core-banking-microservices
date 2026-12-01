package com.fintech.identity.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.repository.UserRepository;
import com.fintech.identity.security.JwtTokenProvider;
import com.fintech.identity.service.AuthService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = SecurityBiometricController.class,
        properties = "ekyc.proof.signing.key=0123456789abcdef0123456789abcdef")
@AutoConfigureMockMvc(addFilters = false)
class SecurityBiometricControllerTest {

    private static final String TEST_SECRET = "0123456789abcdef0123456789abcdef";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private JwtTokenProvider jwtTokenProvider;

    @MockBean
    private AuthService authService;

    @MockBean
    private UserRepository userRepository;

    @MockBean
    private StringRedisTemplate redisTemplate;

    private final String userId = UUID.randomUUID().toString();

    private String signProof(String uid, String sessionId, double sim, double liveness, long exp) throws Exception {
        String payloadJson = objectMapper.writeValueAsString(Map.of(
                "userId", uid,
                "sessionId", sessionId,
                "sim", sim,
                "liveness", liveness,
                "exp", exp
        ));
        String payloadB64 = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(payloadJson.getBytes(StandardCharsets.UTF_8));
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(TEST_SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String sigB64 = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(mac.doFinal(payloadB64.getBytes(StandardCharsets.US_ASCII)));
        return payloadB64 + "." + sigB64;
    }

    @Test
    @DisplayName("POST /api/v1/security/biometric/verify: Từ chối 401 nếu thiếu biometricProof")
    void verifyBiometric_MissingProof_Unauthorized() throws Exception {
        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", userId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("POST /api/v1/security/biometric/verify: Xác thực biometricProof hợp lệ và cấp PinToken")
    void verifyBiometric_Success() throws Exception {
        String sessionId = "sess-" + UUID.randomUUID();
        String proof = signProof(userId, sessionId, 0.89, 0.97, Instant.now().plusSeconds(120).getEpochSecond());

        @SuppressWarnings("unchecked")
        ValueOperations<String, String> valueOps = mock(ValueOperations.class);
        when(redisTemplate.opsForValue()).thenReturn(valueOps);
        when(valueOps.setIfAbsent(eq("biometric:proof:used:" + sessionId), eq("1"), any(Duration.class)))
                .thenReturn(Boolean.TRUE);
        when(jwtTokenProvider.generateBiometricToken(userId)).thenReturn("mock-pin-jwt-token-12345");

        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", userId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("biometricProof", proof))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.pinToken").value("mock-pin-jwt-token-12345"))
                .andExpect(jsonPath("$.data.biometricToken").value("mock-pin-jwt-token-12345"));
    }

    @Test
    @DisplayName("POST /api/v1/security/biometric/verify: Chặn 401 nếu proof bị dùng lại (replay) hoặc sai userId")
    void verifyBiometric_ReplayOrWrongUser_Unauthorized() throws Exception {
        String sessionId = "sess-replay";
        String proof = signProof(userId, sessionId, 0.89, 0.97, Instant.now().plusSeconds(120).getEpochSecond());

        @SuppressWarnings("unchecked")
        ValueOperations<String, String> valueOps = mock(ValueOperations.class);
        when(redisTemplate.opsForValue()).thenReturn(valueOps);
        when(valueOps.setIfAbsent(anyString(), anyString(), any(Duration.class))).thenReturn(Boolean.FALSE);

        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", userId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("biometricProof", proof))))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", "another-user-id")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("biometricProof", proof))))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("POST /api/v1/security/biometric/verify: Chặn 401 nếu jti bị replay hoặc sai X-Device-Id")
    void verifyBiometric_JtiReplayAndDeviceMismatch_Unauthorized() throws Exception {
        String sessionId = "sess-jti-check";
        String payloadJson = objectMapper.writeValueAsString(Map.of(
                "userId", userId,
                "sessionId", sessionId,
                "jti", "jti-once-1",
                "deviceId", "dev-trusted",
                "sim", 0.91,
                "liveness", 0.96,
                "exp", Instant.now().plusSeconds(120).getEpochSecond()
        ));
        String payloadB64 = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(payloadJson.getBytes(StandardCharsets.UTF_8));
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(TEST_SECRET.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String sigB64 = Base64.getUrlEncoder().withoutPadding()
                .encodeToString(mac.doFinal(payloadB64.getBytes(StandardCharsets.US_ASCII)));
        String proof = payloadB64 + "." + sigB64;

        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", userId)
                        .header("X-Device-Id", "dev-attacker")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("biometricProof", proof))))
                .andExpect(status().isUnauthorized());

        @SuppressWarnings("unchecked")
        ValueOperations<String, String> valueOps = mock(ValueOperations.class);
        when(redisTemplate.opsForValue()).thenReturn(valueOps);
        when(valueOps.setIfAbsent(eq("biometric:proof:used:" + sessionId), eq("1"), any(Duration.class)))
                .thenReturn(Boolean.TRUE);
        when(valueOps.setIfAbsent(eq("biometric:proof:jti:jti-once-1"), eq("1"), any(Duration.class)))
                .thenReturn(Boolean.FALSE);

        mockMvc.perform(post("/api/v1/security/biometric/verify")
                        .header("X-User-Id", userId)
                        .header("X-Device-Id", "dev-trusted")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("biometricProof", proof))))
                .andExpect(status().isUnauthorized());
    }

    @Test
    @DisplayName("POST /api/v1/security/emergency-lock: Khóa khẩn cấp tài khoản an toàn")
    void emergencyLock_Success() throws Exception {
        when(authService.emergencyLock(any(), eq(userId), any())).thenReturn(Map.of("status", "BLOCKED"));

        mockMvc.perform(post("/api/v1/security/emergency-lock")
                        .header("X-User-Id", userId)
                        .header("Authorization", "Bearer test-token")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("reason", "Nghi lừa đảo"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.status").value("BLOCKED"));
    }
}

