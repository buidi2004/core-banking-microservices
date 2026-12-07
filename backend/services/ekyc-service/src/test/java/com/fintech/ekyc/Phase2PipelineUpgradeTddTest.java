package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.TemplateCryptoService;
import com.fintech.ekyc.domain.entity.EkycApplicationEntity;
import com.fintech.ekyc.domain.entity.EkycAuditLogEntity;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateGalleryRepository;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycAuditLogRepository;
import com.fintech.ekyc.domain.repository.EkycReviewLabelRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.FaceMatchResult;
import com.fintech.ekyc.grpc.AiInferencePort.LivenessResult;
import com.fintech.ekyc.grpc.AiInferencePort.OcrResult;
import com.fintech.ekyc.service.EkycDecisionEngine;
import com.fintech.ekyc.service.EkycJobWorker;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.service.FaceDeduplicationService;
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

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@SpringBootTest
@ActiveProfiles("test")
class Phase2PipelineUpgradeTddTest {

    @Autowired
    private TemplateCryptoService templateCryptoService;
    @Autowired
    private FaceDeduplicationService faceDeduplicationService;
    @Autowired
    private BiometricTemplateGalleryRepository galleryRepository;
    @Autowired
    private EkycApplicationRepository applicationRepository;
    @Autowired
    private EkycStepResultRepository stepResultRepository;
    @Autowired
    private EkycAuditLogRepository auditLogRepository;
    @Autowired
    private EkycReviewLabelRepository reviewLabelRepository;
    @Autowired
    private EkycJobWorker jobWorker;
    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private MediaStoragePort storagePort;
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

    @BeforeEach
    void setup() {
        when(redisTemplate.opsForHash()).thenThrow(new RuntimeException("redis disabled in test"));
        when(redisTemplate.execute(any(), anyList())).thenThrow(new RuntimeException("redis disabled"));
        when(redisTemplate.execute(any(), anyList(), any(), any())).thenThrow(new RuntimeException("redis disabled"));
        when(redisTemplate.getExpire(anyString())).thenThrow(new RuntimeException("redis disabled"));
    }

    @Test
    void templateCryptoService_encryptsDecryptsAndDetectsTampering() {
        List<Double> emb = List.of(0.1234, -0.5678, 0.8123);
        String encrypted = templateCryptoService.encryptEmbedding(emb);
        assertTrue(encrypted.startsWith("v1:"));
        assertFalse(encrypted.contains("0.1234"));

        List<Double> decrypted = templateCryptoService.decryptEmbedding(encrypted);
        assertEquals(emb.size(), decrypted.size());
        for (int i = 0; i < emb.size(); i++) {
            assertEquals(emb.get(i), decrypted.get(i), 1e-6);
        }

        String tampered = encrypted.substring(0, encrypted.length() - 2) + "AA";
        assertThrows(IllegalStateException.class, () -> templateCryptoService.decryptEmbedding(tampered));
    }

    @Test
    void faceDeduplicationService_detectsDuplicateAcrossDifferentUsersSameModelOnly() {
        List<Double> vecA = unitVec(0, 1.0, 1, 0.0);
        List<Double> vecNearA = unitVec(0, 0.99, 1, 0.14); // cosine ~ 0.99
        List<Double> vecOther = unitVec(0, 0.0, 1, 1.0); // cosine = 0.0

        faceDeduplicationService.enrollTemplate(
                "user-dedup-a", "ONBOARDING_SELFIE", vecA, 0.92,
                "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "sha-a", "sess-a");

        // Cùng user -> không coi là trùng gian lận
        assertTrue(faceDeduplicationService.findDuplicate(
                "user-dedup-a", vecNearA, "arcface-w600k-r50@1.0.0").isEmpty());

        // Khác modelVersion -> không so sánh chéo
        assertTrue(faceDeduplicationService.findDuplicate(
                "user-dedup-b", vecNearA, "adaface-ir101@1.0.0").isEmpty());

        // Khác mặt -> không trùng
        assertTrue(faceDeduplicationService.findDuplicate(
                "user-dedup-b", vecOther, "arcface-w600k-r50@1.0.0").isEmpty());

        // Khác user, cùng modelVersion, mặt trùng -> phát hiện trùng
        var dupOpt = faceDeduplicationService.findDuplicate(
                "user-dedup-b", vecNearA, "arcface-w600k-r50@1.0.0");
        assertTrue(dupOpt.isPresent());
        assertEquals("user-dedup-a", dupOpt.get().matchedUserId());
        assertTrue(dupOpt.get().similarity() >= 0.95);
        assertFalse(galleryRepository.findByUserIdAndActiveTrueOrderByCreatedAtDesc("user-dedup-a").isEmpty());
    }

    @Test
    void jobWorker_performsTrueOcrAndDocumentFaceCrossCheck() {
        String uid = "user-xcheck-1";
        String appId = "app-xcheck-1";
        String sessId = "sess-xcheck-1";
        String frontKey = uid + "/" + sessId + "/front.jpg";
        String chipKey = uid + "/" + sessId + "/chip.jpg";
        storagePort.putObject(frontKey, "front-bytes".getBytes(StandardCharsets.UTF_8), "image/jpeg");
        storagePort.putObject(chipKey, "chip-bytes".getBytes(StandardCharsets.UTF_8), "image/jpeg");

        applicationRepository.save(EkycApplicationEntity.builder()
                .id(appId)
                .userId(uid)
                .sessionId(sessId)
                .documentType("CHIP_ID_CARD")
                .documentNumber("079095001234")
                .frontImageUrl("/api/v1/kyc/images/front")
                .faceImageUrl("/api/v1/kyc/images/selfie")
                .frontObjectKey(frontKey)
                .chipObjectKey(chipKey)
                .verificationStatus("APPROVED")
                .build());

        when(aiInferencePort.ocrDocument(anyString(), any(), any(), eq("CCCD_VN")))
                .thenReturn(new OcrResult(
                        true, "079095999999", "NGUYEN VAN B", "01/01/1990", "NAM",
                        "VIET NAM", "HA NOI", "TP HCM", "01/01/2035", "01/01/2021",
                        "C06", List.of("IDVNM0959999990079095999999<<<"), 0.95, "", "", 40, List.of()));
        when(aiInferencePort.matchFaceWithReferenceImage(
                eq("face-doc-xcheck-" + sessId), any(), any(), anyList(), eq(false)))
                .thenReturn(new FaceMatchResult(
                        false, 0.18, 0.42, "mismatch",
                        true, true, false, List.of(), List.of(), List.of(), 25, List.of()));

        jobWorker.handleJob(Map.of(
                "jobType", "FULL_OCR_CROSS_CHECK",
                "sessionId", sessId,
                "applicationId", appId,
                "userId", uid,
                "frontObjectKey", frontKey
        ));

        List<EkycStepResultEntity> steps = stepResultRepository.findBySessionIdOrderByCreatedAtAsc(sessId);
        assertTrue(steps.stream().anyMatch(s ->
                "OCR_ASYNC_CROSS_CHECK".equals(s.getStepType())
                        && "MISMATCH".equals(s.getStatus())
                        && "EKYC_DOCUMENT_CROSS_CHECK_MISMATCH".equals(s.getErrorCode())));
        assertTrue(steps.stream().anyMatch(s ->
                "DOCUMENT_FACE_CROSS_CHECK".equals(s.getStepType())
                        && "MISMATCH".equals(s.getStatus())
                        && "EKYC_DOCUMENT_FACE_MISMATCH".equals(s.getErrorCode())));

        List<EkycAuditLogEntity> audits = auditLogRepository.findByUserIdOrderByCreatedAtDesc(uid);
        assertTrue(audits.stream().anyMatch(a -> "DOCUMENT_CROSS_CHECK_MISMATCH".equals(a.getAction())));
    }

    @Test
    void reviewKyc_persistsHumanInTheLoopReviewLabel() {
        String uid = "user-hitl-1";
        String appId = "app-hitl-1";
        applicationRepository.save(EkycApplicationEntity.builder()
                .id(appId)
                .userId(uid)
                .sessionId("sess-hitl-1")
                .documentType("CHIP_ID_CARD")
                .documentNumber("079095333444")
                .frontImageUrl("/api/v1/kyc/images/front")
                .faceImageUrl("/api/v1/kyc/images/selfie")
                .verificationStatus("PENDING")
                .decision("MANUAL_REVIEW")
                .livenessScore(0.85)
                .faceSimilarity(0.47)
                .build());

        orchestrationService.reviewKyc(appId, "APPROVED", "Chuyên viên xác nhận cùng 1 người", "mgr-007", "10.0.0.1");

        var labels = reviewLabelRepository.findByApplicationId(appId);
        assertEquals(1, labels.size());
        assertEquals("MANUAL_REVIEW", labels.get(0).getAiDecision());
        assertEquals("APPROVED", labels.get(0).getReviewerDecision());
        assertEquals("mgr-007", labels.get(0).getReviewerId());
        assertEquals(0.47, labels.get(0).getFaceSimilarity(), 1e-6);
    }

    @Test
    void sessionResponse_exposesQualityConfigAndFlashSequence_and_channelSplitThresholdsWork() {
        SessionResponse sess = orchestrationService.createSession(
                SessionRequest.builder().userId("user-sess-cfg").purpose("EKYC_ONBOARDING").build(),
                "user-sess-cfg", "dev-1", "127.0.0.1");
        assertNotNull(sess.getQualityConfig());
        assertEquals(14.0, ((Number) sess.getQualityConfig().get("minSharpnessScore")).doubleValue());
        assertNotNull(sess.getFlashSequence());
        assertEquals(3, sess.getFlashSequence().size());

        EkycProperties props = new EkycProperties();
        props.setAutoApproveThreshold(0.52);
        props.setTransactionFaceMatchThreshold(0.58);
        EkycDecisionEngine engine = new EkycDecisionEngine(props);

        var livOk = new LivenessResult(
                true, 1, false, true, 0.92, 0.60,
                true, "", "", true, "", "", true, "", 10, List.of(), Map.of());
        var sim55 = new FaceMatchResult(
                true, 0.55, 0.42, "ok",
                true, true, false, List.of(), List.of(), List.of(), 10, List.of());

        // Onboarding threshold 0.52 -> APPROVED; Transaction threshold 0.58 -> REJECTED
        assertEquals("APPROVED", engine.evaluateOnboarding(livOk, sim55, false, true, null, null).decision());
        assertEquals("REJECTED", engine.evaluateTransactionFaceVerify(livOk, sim55, true, null).decision());
    }

    private static List<Double> unitVec(int idx1, double val1, int idx2, double val2) {
        List<Double> v = new ArrayList<>(512);
        for (int i = 0; i < 512; i++) {
            v.add(0.0);
        }
        v.set(idx1, val1);
        v.set(idx2, val2);
        double norm = Math.sqrt(val1 * val1 + val2 * val2);
        v.set(idx1, val1 / norm);
        v.set(idx2, val2 / norm);
        return v;
    }
}
