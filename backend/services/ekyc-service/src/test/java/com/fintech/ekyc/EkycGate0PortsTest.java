package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.BiometricProofSigner;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycAuditLogRepository;
import com.fintech.ekyc.domain.repository.EkycOutboxEventRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.port.CameraAttestationPort;
import com.fintech.ekyc.port.CameraAttestationPort.CameraAttestationResult;
import com.fintech.ekyc.port.PassiveAuthenticationPort;
import com.fintech.ekyc.port.PassiveAuthenticationPort.PassiveAuthResult;
import com.fintech.ekyc.service.EkycDecisionEngine;
import com.fintech.ekyc.service.EkycMetricsRecorder;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.session.EkycSessionService;
import com.fintech.ekyc.storage.MediaStoragePort;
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
class EkycGate0PortsTest {

    @Autowired
    private EkycProperties properties;
    @Autowired
    private EkycDecisionEngine decisionEngine;
    @Autowired
    private PassiveAuthenticationPort passiveAuthenticationPort;
    @Autowired
    private CameraAttestationPort cameraAttestationPort;
    @Autowired
    private HybridPayloadDecryptor decryptor;
    @Autowired
    private EkycSessionService sessionService;
    @Autowired
    private BiometricProofSigner proofSigner;
    @Autowired
    private MediaStoragePort storagePort;
    @Autowired
    private EkycMetricsRecorder metricsRecorder;
    @Autowired
    private EkycApplicationRepository applicationRepository;
    @Autowired
    private EkycStepResultRepository stepResultRepository;
    @Autowired
    private BiometricTemplateRepository templateRepository;
    @Autowired
    private EkycAuditLogRepository auditLogRepository;
    @Autowired
    private EkycOutboxEventRepository outboxRepository;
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
    void gate0PropertiesAndNoopPortsAreWiredWithExpectedDefaults() {
        assertTrue(properties.getNfc().getCsca().isEnabled());
        assertFalse(properties.getNfc().getCsca().isStrictMode());
        assertEquals("classpath:certs/csca", properties.getNfc().getCsca().getTrustStorePath());
        assertTrue(properties.getCamera().getAttestation().isEnabled());
        assertFalse(properties.getCamera().getAttestation().isStrictMode());

        PassiveAuthResult pa = passiveAuthenticationPort.verify(null, null, new byte[0]);
        assertTrue(pa.passed());
        assertEquals(PassiveAuthenticationPort.Status.SKIPPED, pa.status());

        CameraAttestationResult cam = cameraAttestationPort.validate(null, 0, "EKYC_ONBOARDING");
        assertTrue(cam.passed());
        assertEquals(CameraAttestationPort.Status.SKIPPED, cam.status());
    }

    @Test
    void decisionEngineRejectsWhenPassiveAuthOrCameraAttestationFails() {
        var livOk = new LivenessResult(
                true, 1, false, true, 0.95, 0.60,
                true, "", "", true, "", "",
                true, "", 20, List.of(), Map.of());
        var matchOk = new FaceMatchResult(
                true, 0.91, 0.42, "ok",
                true, true, false, List.of(), List.of(), List.of(), 20, List.of());

        var badCam = new CameraAttestationResult(
                false,
                CameraAttestationPort.Status.REJECTED,
                "EKYC_VIRTUAL_CAMERA_DETECTED",
                "Phát hiện camera ảo",
                "SELFIE",
                Map.of("externalCamera", true));
        var camRejected = decisionEngine.evaluateOnboarding(livOk, matchOk, false, true, null, badCam);
        assertEquals("REJECTED", camRejected.decision());
        assertEquals("EKYC_VIRTUAL_CAMERA_DETECTED", camRejected.errorCode());

        var badPa = new PassiveAuthResult(
                false,
                PassiveAuthenticationPort.Status.TAMPERED,
                "EKYC_NFC_TAMPERED",
                "EF.SOD mismatch",
                "DSC",
                "CSCA",
                List.of(),
                Map.of("tamperedDg", "DG2"));
        var paRejected = decisionEngine.evaluateOnboarding(livOk, matchOk, false, true, badPa, null);
        assertEquals("REJECTED", paRejected.decision());
        assertEquals("EKYC_NFC_TAMPERED", paRejected.errorCode());

        var qdCamRejected = decisionEngine.evaluateTransactionFaceVerify(livOk, matchOk, true, badCam);
        assertEquals("REJECTED", qdCamRejected.decision());
        assertEquals("EKYC_VIRTUAL_CAMERA_DETECTED", qdCamRejected.errorCode());
    }

    @Test
    void orchestrationServiceInvokesBothPortsAndPersistsStepResults() throws Exception {
        PassiveAuthenticationPort mockPa = mock(PassiveAuthenticationPort.class);
        CameraAttestationPort mockCam = mock(CameraAttestationPort.class);
        when(mockCam.validate(any(), eq(1), eq("EKYC_ONBOARDING"))).thenReturn(
                new CameraAttestationResult(
                        false,
                        CameraAttestationPort.Status.REJECTED,
                        "EKYC_CAMERA_INJECTION_SUSPECTED",
                        "Sensor timestamp không đơn điệu",
                        "SELFIE",
                        Map.of("monotonic", false)));
        when(mockPa.verify(any(), any(), any())).thenReturn(
                new PassiveAuthResult(
                        true,
                        PassiveAuthenticationPort.Status.VERIFIED,
                        null,
                        "OK",
                        "CN=VN-DSC",
                        "CN=VN-CSCA",
                        List.of("DG1", "DG2"),
                        Map.of("verified", true)));

        EkycOrchestrationService service = new EkycOrchestrationService(
                properties, sessionService, decryptor, proofSigner, aiInferencePort, storagePort,
                mockPa, mockCam, decisionEngine, identitySyncClient, metricsRecorder,
                applicationRepository, stepResultRepository, templateRepository,
                auditLogRepository, outboxRepository, rabbitTemplate, objectMapper);

        SessionResponse session = service.createSession(
                SessionRequest.builder().userId("user-gate0-01").purpose("EKYC_ONBOARDING").build(),
                "user-gate0-01", "dev-gate0", "127.0.0.1");

        String dummyB64 = Base64.getEncoder().encodeToString("fake-jpeg-bytes".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest req = encryptPayload(session.getSessionId(), session.getNonce(), Map.of(
                "selfie", dummyB64,
                "chipPhoto", dummyB64,
                "auxFrames", List.of(dummyB64),
                "paEvidence", Map.of("sodBytes", dummyB64),
                "cameraAttestation", Map.of("lensFacing", "FRONT")
        ));

        VerifyResultResponse res = service.verifyOnboarding(req, "user-gate0-01", "dev-gate0", "127.0.0.1");
        assertEquals("REJECTED", res.getDecision());
        assertEquals("EKYC_CAMERA_INJECTION_SUSPECTED", res.getErrorCode());

        List<EkycStepResultEntity> steps = stepResultRepository.findBySessionIdOrderByCreatedAtAsc(session.getSessionId());
        assertEquals(2, steps.size());
        Map<String, EkycStepResultEntity> byType = steps.stream()
                .collect(java.util.stream.Collectors.toMap(EkycStepResultEntity::getStepType, s -> s));
        assertEquals("FAILED", byType.get("CAMERA_ATTESTATION").getStatus());
        assertEquals("PASSED", byType.get("PASSIVE_AUTH").getStatus());
        verifyNoInteractions(aiInferencePort);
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
