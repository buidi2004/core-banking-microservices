package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.attestation.CameraAttestationValidator;
import com.fintech.ekyc.attestation.DefaultPlayIntegrityVerifier;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.ImageSource;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.port.CameraAttestationPort.CameraAttestationResult;
import com.fintech.ekyc.port.PlayIntegrityPort;
import com.fintech.ekyc.port.PlayIntegrityPort.PlayIntegrityResult;
import com.fintech.ekyc.service.EkycOrchestrationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.context.ActiveProfiles;

import javax.crypto.Cipher;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.OAEPParameterSpec;
import javax.crypto.spec.PSource;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.security.interfaces.RSAPrivateKey;
import java.security.interfaces.RSAPublicKey;
import java.security.spec.MGF1ParameterSpec;
import java.util.Base64;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@SpringBootTest
@ActiveProfiles("test")
class PlayIntegrityAndBurstTddTest {

    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private HybridPayloadDecryptor decryptor;
    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private AiInferencePort aiInferencePort;
    @MockBean
    private IdentitySyncClient identitySyncClient;
    @MockBean
    private RabbitTemplate rabbitTemplate;
    @MockBean
    private StringRedisTemplate redisTemplate;
    @MockBean
    private KafkaTemplate<String, Object> kafkaTemplate;

    private RSAPublicKey publicKey;

    @BeforeEach
    void setup() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("RSA");
        kpg.initialize(2048);
        KeyPair kp = kpg.generateKeyPair();
        this.publicKey = (RSAPublicKey) kp.getPublic();
        decryptor.setPrivateKey((RSAPrivateKey) kp.getPrivate());

        when(redisTemplate.opsForHash()).thenThrow(new RuntimeException("redis disabled in test"));
        when(redisTemplate.execute(any(), anyList())).thenThrow(new RuntimeException("redis disabled"));
        when(redisTemplate.execute(any(), anyList(), any(), any())).thenThrow(new RuntimeException("redis disabled"));
        when(redisTemplate.getExpire(anyString())).thenThrow(new RuntimeException("redis disabled"));
    }

    @Test
    void cameraAttestationValidator_rejectsSwappedSelfieNotInFrameHashes() throws Exception {
        EkycProperties props = new EkycProperties();
        props.getCamera().getAttestation().setEnabled(true);
        props.getCamera().getAttestation().setStrictMode(true);
        CameraAttestationValidator validator = new CameraAttestationValidator(props);

        byte[] capturedSelfie = "authentic-camera-frame".getBytes(StandardCharsets.UTF_8);
        byte[] swappedSelfie = "swapped-gallery-frame".getBytes(StandardCharsets.UTF_8);
        String authenticHash = sha256Hex(capturedSelfie);
        String swappedHash = sha256Hex(swappedSelfie);

        Map<String, Object> att = new LinkedHashMap<>();
        att.put("platform", "android");
        att.put("cameraId", "1");
        att.put("lensFacing", "FRONT");
        att.put("deviceType", "BUILT_IN_FRONT");
        att.put("hardwareLevel", "FULL");
        att.put("isVirtualOrExternal", false);
        att.put("isEmulator", false);
        att.put("sensorTimestampsNs", List.of(100_000_000_000L, 100_420_000_000L));
        att.put("exposureTimesNs", List.of(16_000_000L, 16_200_000L));
        att.put("isoValues", List.of(200, 205));
        att.put("frameHashes", List.of("aux-hash-1", authenticHash));

        CameraAttestationResult ok = validator.validateWithMedia(att, 1, "EKYC_ONBOARDING", authenticHash);
        assertTrue(ok.passed());

        CameraAttestationResult swapped = validator.validateWithMedia(att, 1, "EKYC_ONBOARDING", swappedHash);
        assertFalse(swapped.passed());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", swapped.errorCode());
    }

    @Test
    void playIntegrityVerifier_checksNonceAndDeviceVerdictWhenStrict() throws Exception {
        EkycProperties props = new EkycProperties();
        props.getCamera().getAttestation().setPlayIntegrityStrict(true);
        props.getCamera().getAttestation().setAndroidPackageName("com.senhong.ewallet");

        String sessionId = "sess-pi-001";
        String expectedNonce = sha256Hex(sessionId.getBytes(StandardCharsets.UTF_8));

        DefaultPlayIntegrityVerifier verifier = new DefaultPlayIntegrityVerifier(props, token -> {
            if ("valid-token".equals(token)) {
                return Map.of(
                        "requestDetails", Map.of("requestPackageName", "com.senhong.ewallet", "nonce", expectedNonce),
                        "appIntegrity", Map.of("appRecognitionVerdict", "PLAY_RECOGNIZED"),
                        "deviceIntegrity", Map.of("deviceRecognitionVerdict", List.of("MEETS_DEVICE_INTEGRITY"))
                );
            }
            if ("bad-nonce-token".equals(token)) {
                return Map.of(
                        "requestDetails", Map.of("requestPackageName", "com.senhong.ewallet", "nonce", "wrong-nonce"),
                        "appIntegrity", Map.of("appRecognitionVerdict", "PLAY_RECOGNIZED"),
                        "deviceIntegrity", Map.of("deviceRecognitionVerdict", List.of("MEETS_DEVICE_INTEGRITY"))
                );
            }
            return Map.of(
                    "requestDetails", Map.of("requestPackageName", "com.senhong.ewallet", "nonce", expectedNonce),
                    "appIntegrity", Map.of("appRecognitionVerdict", "UNRECOGNIZED_VERSION"),
                    "deviceIntegrity", Map.of("deviceRecognitionVerdict", List.of())
            );
        });

        PlayIntegrityResult missing = verifier.verify("android", null, sessionId);
        assertFalse(missing.passed());
        assertEquals("EKYC_PLAY_INTEGRITY_MISSING", missing.errorCode());

        PlayIntegrityResult badNonce = verifier.verify("android", "bad-nonce-token", sessionId);
        assertFalse(badNonce.passed());
        assertEquals("EKYC_PLAY_INTEGRITY_NONCE_MISMATCH", badNonce.errorCode());

        PlayIntegrityResult weakDevice = verifier.verify("android", "weak-token", sessionId);
        assertFalse(weakDevice.passed());
        assertEquals("EKYC_PLAY_INTEGRITY_FAILED", weakDevice.errorCode());

        PlayIntegrityResult ok = verifier.verify("android", "valid-token", sessionId);
        assertTrue(ok.passed());
        assertEquals(PlayIntegrityPort.Status.VERIFIED, ok.status());

        // iOS bị bỏ qua khỏi Play Integrity
        PlayIntegrityResult iosSkipped = verifier.verify("ios", null, sessionId);
        assertTrue(iosSkipped.passed());
        assertEquals(PlayIntegrityPort.Status.SKIPPED, iosSkipped.status());
    }

    @Test
    @SuppressWarnings("unchecked")
    void orchestrationService_forwardsBurstFramesToAiInference() throws Exception {
        String userId = "user-burst-e2e";
        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.95, 0.60,
                        true, "", "", true, "", "",
                        true, "", 20, List.of(), Map.of()));
        when(aiInferencePort.matchFaceWithReferenceImage(anyString(), any(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new FaceMatchResult(
                        true, 0.89, 0.42, "ok",
                        true, true, false, List.of(), List.of(), List.of(0.0, 0.0, 0.0, 1.0), 20, List.of()));

        SessionResponse sess = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("EKYC_ONBOARDING").build(),
                userId, "dev-b", "127.0.0.1");

        String b64Selfie = Base64.getEncoder().encodeToString("selfie".getBytes(StandardCharsets.UTF_8));
        String b64Burst1 = Base64.getEncoder().encodeToString("burst-1".getBytes(StandardCharsets.UTF_8));
        String b64Burst2 = Base64.getEncoder().encodeToString("burst-2".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest req = encryptPayload(sess.getSessionId(), sess.getNonce(), Map.of(
                "selfie", b64Selfie,
                "chipPhoto", b64Selfie,
                "auxFrames", List.of(b64Selfie),
                "burstFrames", List.of(b64Burst1, b64Burst2),
                "documentNumber", "079095888111",
                "expiryDate", "01/01/2035",
                "challengesCompleted", sess.getChallenges()
        ));

        VerifyResultResponse res = orchestrationService.verifyOnboarding(req, userId, "dev-b", "127.0.0.1");
        assertEquals("APPROVED", res.getDecision());

        ArgumentCaptor<List<ImageSource>> burstCaptor = ArgumentCaptor.forClass(List.class);
        verify(aiInferencePort).matchFaceWithReferenceImage(
                anyString(), any(), any(), anyList(), burstCaptor.capture(), eq(true));
        assertEquals(2, burstCaptor.getValue().size());
    }

    private static String sha256Hex(byte[] bytes) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(bytes));
    }

    private HybridPayloadRequest encryptPayload(String sessionId, String nonce, Map<String, Object> payload) throws Exception {
        byte[] aesKey = new byte[32];
        byte[] gcmNonce = new byte[12];
        new SecureRandom().nextBytes(aesKey);
        new SecureRandom().nextBytes(gcmNonce);

        Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.ENCRYPT_MODE, new SecretKeySpec(aesKey, "AES"), new GCMParameterSpec(128, gcmNonce));
        aes.updateAAD(("ekyc-session:" + sessionId).getBytes(StandardCharsets.UTF_8));
        byte[] ct = aes.doFinal(objectMapper.writeValueAsBytes(payload));

        Cipher rsa = Cipher.getInstance("RSA/ECB/OAEPPadding");
        rsa.init(Cipher.ENCRYPT_MODE, publicKey,
                new OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT));
        byte[] wrapped = rsa.doFinal(aesKey);

        return HybridPayloadRequest.builder()
                .sessionId(sessionId)
                .nonce(nonce)
                .wrappedKey(Base64.getEncoder().encodeToString(wrapped))
                .nonceB64(Base64.getEncoder().encodeToString(gcmNonce))
                .ciphertext(Base64.getEncoder().encodeToString(ct))
                .build();
    }
}
