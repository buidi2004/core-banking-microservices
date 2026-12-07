package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.domain.entity.BiometricTemplateEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.grpc.AiInferencePort.ModelVersionMeta;
import com.fintech.ekyc.grpc.AiInferencePort.OcrResult;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.session.EkycRateLimitException;
import com.fintech.ekyc.session.EkycSessionException;
import com.fintech.ekyc.session.EkycSessionService;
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

/**
 * Bộ test TDD cho các lỗ hổng P0 Giai đoạn 0:
 * 1. MANUAL_REVIEW không được ghi đè template đã VERIFIED và không được hạ kycTier.
 * 2. Backfill template legacy phải từ chối model không rõ nguồn và giữ nguyên modelVersion gốc.
 * 3. runOcrStep phải kiểm tra phiên hợp lệ, quyền sở hữu userId và rate limit (không tiêu thụ phiên).
 */
@SpringBootTest
@ActiveProfiles("test")
class EkycP0SecurityHardeningTest {

    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private HybridPayloadDecryptor decryptor;
    @Autowired
    private BiometricTemplateRepository templateRepository;
    @Autowired
    private EkycSessionService sessionService;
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
    void manualReviewDoesNotOverwriteVerifiedTemplateOrDowngradeKycTier() throws Exception {
        String userId = "user-p0-manual-review";
        List<ModelVersionMeta> matchModels = List.of(
                new ModelVersionMeta("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "sha-rec-1", "CUDA")
        );
        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.94, 0.60,
                        true, "", "", true, "", "",
                        true, "", 20, List.of(), Map.of()));
        when(aiInferencePort.matchFaceWithReferenceImage(anyString(), any(), any(), anyList(), eq(true)))
                .thenReturn(new FaceMatchResult(
                        true, 0.88, 0.42, "ok",
                        true, true, false, List.of(), List.of(), List.of(0.0, 0.0, 1.0, 0.0), 20, matchModels));

        SessionResponse sess1 = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("EKYC_ONBOARDING").build(),
                userId, "dev-1", "127.0.0.1");
        String dummyB64 = Base64.getEncoder().encodeToString("jpeg-1".getBytes(StandardCharsets.UTF_8));
        HybridPayloadRequest req1 = encryptPayload(sess1.getSessionId(), sess1.getNonce(), Map.of(
                "selfie", dummyB64,
                "chipPhoto", dummyB64,
                "auxFrames", List.of(dummyB64),
                "documentNumber", "079095777001",
                "expiryDate", "01/01/2035",
                "challengesCompleted", sess1.getChallenges()
        ));
        VerifyResultResponse res1 = orchestrationService.verifyOnboarding(req1, userId, "dev-1", "127.0.0.1");
        assertEquals("APPROVED", res1.getDecision());

        BiometricTemplateEntity savedAfterApprove = templateRepository.findById(userId).orElseThrow();
        assertEquals(sess1.getSessionId(), savedAfterApprove.getSourceSessionId());
        String originalEmbedding = savedAfterApprove.getEmbeddingJson();

        // Lần re-KYC thứ 2 rơi vào vùng MANUAL_REVIEW (sim = 0.45)
        when(aiInferencePort.matchFaceWithReferenceImage(anyString(), any(), any(), anyList(), eq(true)))
                .thenReturn(new FaceMatchResult(
                        false, 0.45, 0.42, "borderline",
                        true, true, false, List.of(), List.of(), List.of(0.1, 0.9), 20, matchModels));

        SessionResponse sess2 = orchestrationService.createSession(
                SessionRequest.builder().userId(userId).purpose("EKYC_ONBOARDING").build(),
                userId, "dev-1", "127.0.0.1");
        HybridPayloadRequest req2 = encryptPayload(sess2.getSessionId(), sess2.getNonce(), Map.of(
                "selfie", dummyB64,
                "chipPhoto", dummyB64,
                "auxFrames", List.of(dummyB64),
                "documentNumber", "079095777001",
                "expiryDate", "01/01/2035",
                "challengesCompleted", sess2.getChallenges()
        ));
        VerifyResultResponse res2 = orchestrationService.verifyOnboarding(req2, userId, "dev-1", "127.0.0.1");
        assertEquals("MANUAL_REVIEW", res2.getDecision());

        // Template đã VERIFIED tuyệt đối không bị ghi đè
        BiometricTemplateEntity afterReview = templateRepository.findById(userId).orElseThrow();
        assertEquals(originalEmbedding, afterReview.getEmbeddingJson());
        assertEquals(sess1.getSessionId(), afterReview.getSourceSessionId());

        // Không được gọi syncKycOutcome với kycTier="UNVERIFIED" làm tụt hạng user đang VERIFIED
        verify(identitySyncClient, never()).syncKycOutcome(eq(userId), eq("UNVERIFIED"), any(), any());
    }

    @Test
    void legacyBackfillRejectsUnknownModelAndPreservesKnownModelVersion() throws Exception {
        String dummyB64 = Base64.getEncoder().encodeToString("jpeg-2".getBytes(StandardCharsets.UTF_8));
        when(aiInferencePort.checkLiveness(anyString(), any(), anyList(), anyList(), eq(true)))
                .thenReturn(new LivenessResult(
                        true, 1, false, true, 0.95, 0.60,
                        true, "", "", true, "", "",
                        true, "", 20, List.of(), Map.of()));

        // Case A: modelVersion không tương thích / không rõ nguồn -> phải từ chối backfill
        String unknownUser = "user-p0-unknown-legacy";
        when(identitySyncClient.fetchLegacyBiometricTemplateDetail(unknownUser))
                .thenReturn(new IdentitySyncClient.LegacyBiometricTemplate(
                        List.of(0.11, 0.22, 0.33), "facenet-v1", "old-sess"));
        SessionResponse sUnknown = orchestrationService.createSession(
                SessionRequest.builder().userId(unknownUser).purpose("TRANSACTION_QD2345").build(),
                unknownUser, "dev-u", "127.0.0.1");
        HybridPayloadRequest reqUnknown = encryptPayload(sUnknown.getSessionId(), sUnknown.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", sUnknown.getChallenges()
        ));
        VerifyResultResponse resUnknown = orchestrationService.verifyFaceTransaction(reqUnknown, unknownUser, "dev-u", "127.0.0.1");
        assertEquals("REJECTED", resUnknown.getDecision());
        assertEquals("EKYC_TEMPLATE_NOT_ENROLLED", resUnknown.getErrorCode());
        assertTrue(templateRepository.findById(unknownUser).isEmpty());

        // Case B: modelVersion hợp lệ từ identity-service -> backfill giữ nguyên modelVersion gốc
        String knownUser = "user-p0-known-legacy";
        when(identitySyncClient.fetchLegacyBiometricTemplateDetail(knownUser))
                .thenReturn(new IdentitySyncClient.LegacyBiometricTemplate(
                        List.of(0.4, 0.5, 0.6), "arcface-w600k-r50@2.0.0", "legacy-sess-9"));
        when(aiInferencePort.matchFaceWithEmbedding(anyString(), any(), eq(List.of(0.4, 0.5, 0.6)), anyList()))
                .thenReturn(new FaceMatchResult(
                        true, 0.90, 0.42, "ok",
                        true, true, false, List.of(), List.of(), List.of(), 15, List.of()));

        SessionResponse sKnown = orchestrationService.createSession(
                SessionRequest.builder().userId(knownUser).purpose("TRANSACTION_QD2345").build(),
                knownUser, "dev-k", "127.0.0.1");
        HybridPayloadRequest reqKnown = encryptPayload(sKnown.getSessionId(), sKnown.getNonce(), Map.of(
                "selfie", dummyB64,
                "auxFrames", List.of(dummyB64),
                "challengesCompleted", sKnown.getChallenges()
        ));
        VerifyResultResponse resKnown = orchestrationService.verifyFaceTransaction(reqKnown, knownUser, "dev-k", "127.0.0.1");
        assertEquals("APPROVED", resKnown.getDecision());

        BiometricTemplateEntity backfilled = templateRepository.findById(knownUser).orElseThrow();
        assertEquals("arcface-w600k-r50@2.0.0", backfilled.getModelVersion());
    }

    @Test
    void runOcrStepEnforcesSessionOwnershipAndRateLimitWithoutConsumingSession() {
        String owner = "user-p0-ocr-owner";
        String attacker = "user-p0-ocr-attacker";
        SessionResponse sess = orchestrationService.createSession(
                SessionRequest.builder().userId(owner).purpose("EKYC_ONBOARDING").build(),
                owner, "dev-ocr", "127.0.0.1");
        byte[] front = "front-jpg".getBytes(StandardCharsets.UTF_8);

        // Sai sessionId -> từ chối
        assertThrows(EkycSessionException.class, () ->
                orchestrationService.runOcrStep("missing-session", owner, front, null, "127.0.0.1"));

        // Sai chủ sở hữu phiên -> từ chối, không gọi AI
        assertThrows(EkycSessionException.class, () ->
                orchestrationService.runOcrStep(sess.getSessionId(), attacker, front, null, "127.0.0.1"));
        verify(aiInferencePort, never()).ocrDocument(anyString(), any(), any(), anyString());

        // Đúng chủ sở hữu nhưng đang bị rate limit -> từ chối 429
        sessionService.recordFailure(owner);
        sessionService.recordFailure(owner);
        assertThrows(EkycRateLimitException.class, () ->
                orchestrationService.runOcrStep(sess.getSessionId(), owner, front, null, "127.0.0.1"));
        sessionService.resetFailure(owner);

        // Hợp lệ -> chạy OCR và KHÔNG tiêu thụ phiên (validateAndConsume sau đó vẫn thành công)
        when(aiInferencePort.ocrDocument(anyString(), any(), any(), eq("CCCD_VN")))
                .thenReturn(new OcrResult(
                        true, "079095001234", "NGUYEN VAN A", "01/01/1995", "NAM",
                        "VIET NAM", "HA NOI", "TP HCM", "01/01/2035", "01/01/2021",
                        "C06", List.of(), 0.98, "", "", 55, List.of()));
        OcrResult ocrRes = orchestrationService.runOcrStep(sess.getSessionId(), owner, front, null, "127.0.0.1");
        assertTrue(ocrRes.success());

        // Phiên vẫn chưa bị tiêu thụ sau bước OCR
        var consumed = sessionService.validateAndConsume(sess.getSessionId(), sess.getNonce(), owner);
        assertEquals(owner, consumed.userId());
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
