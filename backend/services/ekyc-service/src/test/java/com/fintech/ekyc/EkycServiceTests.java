package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.BiometricProofSigner;
import com.fintech.ekyc.crypto.EkycCryptoException;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.domain.entity.EkycAuditLogEntity;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycAuditLogRepository;
import com.fintech.ekyc.domain.repository.EkycOutboxEventRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.KycSubmitRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.*;
import com.fintech.ekyc.service.EkycConflictException;
import com.fintech.ekyc.service.EkycDecisionEngine;
import com.fintech.ekyc.service.EkycMetricsRecorder;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.session.EkycRateLimitException;
import com.fintech.ekyc.session.EkycSessionException;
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
class EkycServiceTests {

    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private EkycDecisionEngine decisionEngine;
    @Autowired
    private EkycMetricsRecorder metricsRecorder;
    @Autowired
    private HybridPayloadDecryptor decryptor;
    @Autowired
    private MediaStoragePort storagePort;
    @Autowired
    private EkycSessionService sessionService;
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
    void setupKeys() throws Exception {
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
    void hybridDecryptor_matchesRsaOaepSha256AndAesGcmWithSessionAad() throws Exception {
        String sessionId = "sess-crypto-1";
        Map<String, Object> inner = Map.of("hello", "senhong", "count", 2);
        HybridPayloadRequest req = encryptPayload(sessionId, "nonce-1", inner);

        Map<String, Object> decrypted = decryptor.decryptJsonPayload(
                req.getSessionId(), req.getWrappedKey(), req.getNonceB64(), req.getCiphertext());
        assertEquals("senhong", decrypted.get("hello"));

        assertThrows(EkycCryptoException.class, () ->
                decryptor.decryptJsonPayload("wrong-session", req.getWrappedKey(), req.getNonceB64(), req.getCiphertext()));
    }

    @Test
    void onboardingAndQd2345Flow_persistsModelVersionsAuditOutboxAndSignsProof() throws Exception {
        String userId = "user-ekyc-001";
        List<ModelVersionMeta> livModels = List.of(
                new ModelVersionMeta("face_detector", "det_10g.onnx", "scrfd-10g@1.0.0", "sha-det", "CUDA"),
                new ModelVersionMeta("liveness", "minifasnet_v2.onnx", "minifasnet-v2+pad-l2@1.0.0", "sha-liv", "CUDA")
        );
        List<ModelVersionMeta> matchModels = List.of(
                new ModelVersionMeta("face_detector", "det_10g.onnx", "scrfd-10g@1.0.0", "sha-det", "CUDA"),
                new ModelVersionMeta("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "sha-rec", "CUDA")
        );

        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.95, 0.60,
                        true, "", "", true, "", "",
                        true, "", 42, livModels, Map.of("pad_min_frame_mad", "6.2")));
        when(aiInferencePort.matchFaceWithReferenceImage(anyString(), any(), any(), anyList(), eq(true)))
                .thenReturn(new FaceMatchResult(
                        true, 0.87, 0.42, "So khớp thành công",
                        true, true, false, List.of(), List.of(), List.of(0.6, 0.8), 35, matchModels));

        SessionResponse session = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("EKYC_ONBOARDING").build(),
                userId, "dev-01", "10.0.0.5");

        String dummyB64 = Base64.getEncoder().encodeToString("fake-jpeg-bytes".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest verifyReq = encryptPayload(session.getSessionId(), session.getNonce(), Map.of(
                "selfie", dummyB64,
                "chipPhoto", dummyB64,
                "frontImage", dummyB64,
                "auxFrames", List.of(dummyB64),
                "documentNumber", "079095001234",
                "expiryDate", "01/01/2035",
                "challengesCompleted", session.getChallenges()
        ));

        VerifyResultResponse res = orchestrationService.verifyOnboarding(verifyReq, userId, "dev-01", "10.0.0.5");
        assertEquals("APPROVED", res.getDecision());
        assertEquals(4, res.getModelVersions().size());
        verify(identitySyncClient, times(1)).syncKycOutcome(eq(userId), eq("VERIFIED"), eq("079095001234"), isNull());

        // Replay phải bị chặn
        assertThrows(EkycSessionException.class, () ->
                orchestrationService.verifyOnboarding(verifyReq, userId, "dev-01", "10.0.0.5"));

        // Kiểm tra DB lưu đủ application, template kèm model_version, step_results, audit_logs, outbox
        var appOpt = applicationRepository.findTopByUserIdOrderByCreatedAtDesc(userId);
        assertTrue(appOpt.isPresent());
        assertEquals("APPROVED", appOpt.get().getVerificationStatus());
        assertNotNull(appOpt.get().getSelfieObjectKey());
        assertTrue(storagePort.getObject(appOpt.get().getSelfieObjectKey()).length > 0);

        var tpl = templateRepository.findById(userId).orElseThrow();
        assertEquals("arcface-w600k-r50@1.0.0", tpl.getModelVersion());
        assertEquals("sha-rec", tpl.getModelSha256());

        List<EkycStepResultEntity> steps = stepResultRepository.findBySessionIdOrderByCreatedAtAsc(session.getSessionId());
        assertEquals(2, steps.size());
        assertTrue(steps.get(0).getModelVersionsJson().contains("minifasnet-v2+pad-l2@1.0.0"));

        List<EkycAuditLogEntity> audits = auditLogRepository.findByUserIdOrderByCreatedAtDesc(userId);
        assertFalse(audits.isEmpty());
        assertFalse(outboxRepository.findAll().isEmpty());

        // Kiểm tra luồng QĐ 2345 match với template đã lưu & cấp biometricProof có jti + deviceId
        when(aiInferencePort.matchFaceWithEmbedding(anyString(), any(), anyList(), anyList()))
                .thenReturn(new FaceMatchResult(
                        true, 0.91, 0.42, "So khớp thành công",
                        true, true, false, List.of(), List.of(), List.of(), 25, matchModels));
        SessionResponse qdSess = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("TRANSACTION_QD2345").build(),
                userId, "dev-01", "10.0.0.5");
        HybridPayloadRequest qdReq = encryptPayload(qdSess.getSessionId(), qdSess.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", qdSess.getChallenges()
        ));
        VerifyResultResponse qdRes = orchestrationService.verifyFaceTransaction(qdReq, userId, "dev-01", "10.0.0.5");
        assertEquals("APPROVED", qdRes.getDecision());
        assertNotNull(qdRes.getBiometricProof());

        String claimsJson = new String(Base64.getUrlDecoder().decode(qdRes.getBiometricProof().split("\\.")[0]), StandardCharsets.UTF_8);
        assertTrue(claimsJson.contains("\"jti\":"));
        assertTrue(claimsJson.contains("\"deviceId\":\"dev-01\""));
    }

    @Test
    void storagePresignedUrl_and_decisionEngineExpiry_and_rateLimit() {
        String url = storagePort.generatePresignedGetUrl("u1/s1/front.jpg", 60);
        assertTrue(url.contains("X-Amz-Signature="));
        assertTrue(decisionEngine.isDocumentExpired("01/01/2020"));
        assertFalse(decisionEngine.isDocumentExpired("01/01/2035"));

        sessionService.recordFailure("rate-user-1");
        sessionService.recordFailure("rate-user-1");
        assertThrows(EkycRateLimitException.class, () -> sessionService.checkRateLimit("rate-user-1"));
        sessionService.resetFailure("rate-user-1");
        assertDoesNotThrow(() -> sessionService.checkRateLimit("rate-user-1"));
    }

    @Test
    void legacyTemplateFallback_duplicateCccdConflict_and_padAuxMetricsShape() throws Exception {
        String ownerUid = "user-cccd-owner";
        KycSubmitRequest firstReq = KycSubmitRequest.builder()
                .documentType("ID_CARD")
                .documentNumber("079095999888")
                .frontImageUrl("https://cdn.local/f.jpg")
                .faceImageUrl("https://cdn.local/s.jpg")
                .build();
        orchestrationService.submitKyc(ownerUid, firstReq, "127.0.0.1");

        assertThrows(EkycConflictException.class, () ->
                orchestrationService.submitKyc("user-other", firstReq, "127.0.0.1"));

        String legacyUser = "user-legacy-only";
        when(identitySyncClient.fetchLegacyBiometricTemplateDetail(legacyUser))
                .thenReturn(new IdentitySyncClient.LegacyBiometricTemplate(
                        List.of(0.11, 0.22, 0.33), "arcface-w600k-r50@1.0.0", "legacy-sess-1"));
        List<ModelVersionMeta> livModels = List.of(
                new ModelVersionMeta("liveness", "minifasnet_v2.onnx", "minifasnet-v2+pad-l2@1.0.0", "sha-liv", "CPU"));
        List<ModelVersionMeta> matchModels = List.of(
                new ModelVersionMeta("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "sha-rec", "CPU"));
        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.94, 0.60,
                        true, "", "", true, "", "",
                        true, "", 33, livModels, Map.of()));
        when(aiInferencePort.matchFaceWithEmbedding(anyString(), any(), eq(List.of(0.11, 0.22, 0.33)), anyList()))
                .thenReturn(new FaceMatchResult(
                        true, 0.89, 0.42, "Khớp template legacy",
                        true, true, false,
                        List.of(new AuxFrameMatch(0, true, true, 0.87, "ok")),
                        List.of(), List.of(), 28, matchModels));

        SessionResponse qdSess = orchestrationService.createSession(
                SessionRequest.builder().userId(legacyUser).purpose("TRANSACTION_QD2345").build(),
                legacyUser, "dev-legacy", "10.0.0.8");
        String dummyB64 = Base64.getEncoder().encodeToString("fake-jpeg-bytes".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest qdReq = encryptPayload(qdSess.getSessionId(), qdSess.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", qdSess.getChallenges()
        ));

        VerifyResultResponse qdRes = orchestrationService.verifyFaceTransaction(qdReq, legacyUser, "dev-legacy", "10.0.0.8");
        assertEquals("APPROVED", qdRes.getDecision());
        assertTrue(templateRepository.findById(legacyUser).isPresent());

        @SuppressWarnings("unchecked")
        Map<String, Object> padLevel2 = (Map<String, Object>) qdRes.getLiveness().get("padLevel2");
        assertNotNull(padLevel2);
        assertEquals(Boolean.TRUE, padLevel2.get("passed"));

        @SuppressWarnings("unchecked")
        List<Map<String, Object>> auxList = (List<Map<String, Object>>) qdRes.getFaceMatch().get("auxFrames");
        assertEquals(1, auxList.size());
        assertEquals(0, auxList.get(0).get("index"));
        assertEquals(0, auxList.get(0).get("frameIndex"));

        Map<String, Object> snap = metricsRecorder.snapshot();
        assertTrue(((Integer) snap.get("windowSize")) >= 1);
    }

    @Test
    void decisionEngineReachesManualReviewZone_and_reviewKycMaps409ToConflict() {
        var livOk = new LivenessResult(
                true, 1, false, true, 0.92, 0.60,
                true, "", "", true, "", "",
                true, "", 20, List.of(), Map.of());
        var borderMatch = new FaceMatchResult(
                false, 0.45, 0.42, "ranh giới",
                true, true, false, List.of(), List.of(), List.of(), 20, List.of());
        var manualOutcome = decisionEngine.evaluateOnboarding(livOk, borderMatch, false, true);
        assertEquals("MANUAL_REVIEW", manualOutcome.decision());
        assertEquals("EKYC_MANUAL_REVIEW", manualOutcome.errorCode());

        var mismatchWithoutAux = new FaceMatchResult(
                false, 0.12, 0.42, "khác mặt",
                true, true, false, List.of(), List.of(), List.of(), 20, List.of());
        var livNoAux = new LivenessResult(
                true, 1, false, true, 0.92, 0.60,
                true, "", "", true, "", "",
                false, "thiếu auxFrames", 20, List.of(), Map.of());
        var mismatchOutcome = decisionEngine.evaluateOnboarding(livNoAux, mismatchWithoutAux, false, true);
        assertEquals("REJECTED", mismatchOutcome.decision());
        assertEquals("EKYC_FACE_MISMATCH", mismatchOutcome.errorCode());

        KycSubmitRequest req = KycSubmitRequest.builder()
                .documentType("ID_CARD")
                .documentNumber("079095111222")
                .frontImageUrl("https://cdn.local/f2.jpg")
                .faceImageUrl("https://cdn.local/s2.jpg")
                .build();
        var submitted = orchestrationService.submitKyc("user-review-409", req, "127.0.0.1");
        doThrow(new IdentitySyncClient.IdentitySyncException(409, "Số CCCD trùng trên identity"))
                .when(identitySyncClient).syncKycOutcome(eq("user-review-409"), eq("VERIFIED"), eq("079095111222"), isNull());

        assertThrows(EkycConflictException.class, () ->
                orchestrationService.reviewKyc(submitted.getId(), "APPROVED", null, "mgr-1", "127.0.0.1"));
    }

    @Test
    void getKycStatusWithIncludeChipPhotoFalse_skipsChipPhotoBase64() {
        String userId = "user-kyc-status-fast";
        String dummyB64 = Base64.getEncoder().encodeToString("chip-bytes".getBytes(StandardCharsets.UTF_8));
        storagePort.putObject(userId + "/sess-1/chip.jpg", Base64.getDecoder().decode(dummyB64), "image/jpeg");

        var entity = com.fintech.ekyc.domain.entity.EkycApplicationEntity.builder()
                .id("app-fast-1")
                .userId(userId)
                .documentType("CHIP_ID_CARD")
                .documentNumber("079095123456")
                .frontImageUrl("/api/v1/kyc/images/front")
                .faceImageUrl("/api/v1/kyc/images/selfie")
                .chipObjectKey(userId + "/sess-1/chip.jpg")
                .verificationStatus("APPROVED")
                .build();
        applicationRepository.save(entity);

        var slim = orchestrationService.getKycStatus(userId, false);
        assertEquals("APPROVED", slim.getVerificationStatus());
        assertNull(slim.getChipPhotoBase64());

        var full = orchestrationService.getKycStatus(userId, true);
        assertEquals(dummyB64, full.getChipPhotoBase64());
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
