package com.fintech.ekyc.attestation;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.domain.entity.BiometricTemplateEntity;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.port.CameraAttestationPort;
import com.fintech.ekyc.service.EkycOrchestrationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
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
import java.security.SecureRandom;
import java.security.interfaces.RSAPrivateKey;
import java.security.interfaces.RSAPublicKey;
import java.security.spec.MGF1ParameterSpec;
import java.util.Base64;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@SpringBootTest
@ActiveProfiles("test")
class CameraAttestationIntegrationTest {

    @Autowired
    private CameraAttestationPort activePort;
    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private HybridPayloadDecryptor decryptor;
    @Autowired
    private EkycStepResultRepository stepResultRepository;
    @Autowired
    private BiometricTemplateRepository templateRepository;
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
    void primaryCameraAttestationValidatorIsWiredAndEnforcedOnQd2345() throws Exception {
        assertInstanceOf(CameraAttestationValidator.class, activePort);

        String userId = "user-cam-attest-01";
        templateRepository.save(BiometricTemplateEntity.builder()
                .userId(userId)
                .embeddingJson("[0.1, 0.2, 0.3]")
                .modelName("w600k_r50.onnx")
                .modelVersion("arcface@1.0")
                .build());

        // 1. Virtual camera attestation fails BEFORE calling AI inference
        SessionResponse badSession = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("TRANSACTION_QD2345").build(),
                userId, "dev-cam-1", "127.0.0.1");

        String dummyB64 = Base64.getEncoder().encodeToString("jpeg".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest badReq = encrypt(badSession.getSessionId(), badSession.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", List.of("blink"),
                "cameraAttestation", Map.of(
                        "platform", "android",
                        "lensFacing", "FRONT",
                        "isVirtualOrExternal", true
                )
        ));

        VerifyResultResponse badRes = orchestrationService.verifyFaceTransaction(badReq, userId, "dev-cam-1", "127.0.0.1");
        assertEquals("REJECTED", badRes.getDecision());
        assertEquals("EKYC_VIRTUAL_CAMERA_DETECTED", badRes.getErrorCode());
        verifyNoInteractions(aiInferencePort);

        List<EkycStepResultEntity> badSteps = stepResultRepository.findBySessionIdOrderByCreatedAtAsc(badSession.getSessionId());
        assertEquals(1, badSteps.size());
        assertEquals("CAMERA_ATTESTATION", badSteps.get(0).getStepType());
        assertEquals("FAILED", badSteps.get(0).getStatus());

        // 2. Valid hardware attestation passes pre-check and reaches AI inference
        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.96, 0.60,
                        true, "", "", true, "", "",
                        true, "", 22, List.of(), Map.of()));
        when(aiInferencePort.matchFaceWithEmbedding(anyString(), any(), anyList(), anyList()))
                .thenReturn(new FaceMatchResult(
                        true, 0.90, 0.42, "ok",
                        true, true, false, List.of(), List.of(), List.of(), 18, List.of()));

        SessionResponse okSession = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("TRANSACTION_QD2345").build(),
                userId, "dev-cam-1", "127.0.0.1");

        HybridPayloadRequest okReq = encrypt(okSession.getSessionId(), okSession.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", okSession.getChallenges(),
                "cameraAttestation", Map.of(
                        "platform", "android",
                        "lensFacing", "FRONT",
                        "deviceType", "BUILT_IN_FRONT",
                        "hardwareLevel", "FULL",
                        "isVirtualOrExternal", false,
                        "sensorTimestampsNs", List.of(10_000_000_000L, 10_420_000_000L)
                )
        ));

        VerifyResultResponse okRes = orchestrationService.verifyFaceTransaction(okReq, userId, "dev-cam-1", "127.0.0.1");
        assertEquals("APPROVED", okRes.getDecision());
        assertNotNull(okRes.getBiometricProof());

        List<EkycStepResultEntity> okSteps = stepResultRepository.findBySessionIdOrderByCreatedAtAsc(okSession.getSessionId());
        assertEquals("CAMERA_ATTESTATION", okSteps.get(0).getStepType());
        assertEquals("PASSED", okSteps.get(0).getStatus());
    }

    private HybridPayloadRequest encrypt(String sessionId, String nonce, Map<String, Object> payload) throws Exception {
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
