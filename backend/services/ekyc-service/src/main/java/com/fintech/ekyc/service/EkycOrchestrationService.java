package com.fintech.ekyc.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.crypto.BiometricProofSigner;
import com.fintech.ekyc.crypto.EkycCryptoException;
import com.fintech.ekyc.crypto.HybridPayloadDecryptor;
import com.fintech.ekyc.domain.entity.BiometricTemplateEntity;
import com.fintech.ekyc.domain.entity.EkycApplicationEntity;
import com.fintech.ekyc.domain.entity.EkycAuditLogEntity;
import com.fintech.ekyc.domain.entity.EkycOutboxEventEntity;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycAuditLogRepository;
import com.fintech.ekyc.domain.repository.EkycOutboxEventRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.KycResponse;
import com.fintech.ekyc.dto.KycSubmitRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.grpc.AiInferencePort.ImageSource;
import com.fintech.ekyc.grpc.AiInferencePort.ModelVersionMeta;
import com.fintech.ekyc.port.CameraAttestationPort;
import com.fintech.ekyc.port.PassiveAuthenticationPort;
import com.fintech.ekyc.session.EkycSessionService;
import com.fintech.ekyc.storage.MediaStoragePort;
import com.fintech.wallet.kafka.KafkaTopicConstants;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.security.SecureRandom;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Orchestrator trung tâm cho eKYC:
 *  - Quản lý phiên & tiêu nonce chống replay
 *  - Giải mã payload lai RSA-OAEP + AES-GCM
 *  - Lưu ảnh mã hóa trên MinIO/S3
 *  - Gọi ai-inference-service (stateless) qua gRPC + CircuitBreaker
 *  - Lưu kết quả, model_versions, audit log, outbox event và đồng bộ identity-service
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class EkycOrchestrationService {

    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int MAX_IMAGE_BYTES = 6 * 1024 * 1024;
    private static final double MIN_REVIEW_APPROVAL_LIVENESS = 0.60;

    private final EkycProperties properties;
    private final EkycSessionService sessionService;
    private final HybridPayloadDecryptor decryptor;
    private final BiometricProofSigner proofSigner;
    private final AiInferencePort aiInference;
    private final MediaStoragePort storagePort;
    private final PassiveAuthenticationPort passiveAuthenticationPort;
    private final CameraAttestationPort cameraAttestationPort;
    private final EkycDecisionEngine decisionEngine;
    private final IdentitySyncClient identitySyncClient;
    private final EkycMetricsRecorder metricsRecorder;
    private final EkycApplicationRepository applicationRepository;
    private final EkycStepResultRepository stepResultRepository;
    private final BiometricTemplateRepository templateRepository;
    private final EkycAuditLogRepository auditLogRepository;
    private final EkycOutboxEventRepository outboxRepository;
    private final RabbitTemplate rabbitTemplate;
    private final ObjectMapper objectMapper;

    public SessionResponse createSession(SessionRequest request, String xUserId, String deviceId, String ipAddress) {
        String userId = resolveUserId(request != null ? request.getUserId() : null, xUserId);
        String purpose = request != null && request.getPurpose() != null ? request.getPurpose() : "EKYC_ONBOARDING";

        List<String> challenges;
        if ("TRANSACTION_QD2345".equalsIgnoreCase(purpose)) {
            challenges = List.of(
                    RANDOM.nextBoolean() ? "blink" : "smile",
                    RANDOM.nextBoolean() ? "turn_left" : "turn_right"
            );
        } else {
            challenges = List.of(
                    "blink",
                    RANDOM.nextBoolean() ? "turn_left" : "turn_right",
                    "smile"
            );
        }

        EkycSessionService.CreatedSession created = sessionService.createSession(userId, purpose, deviceId, challenges);
        recordAudit(created.sessionId(), null, userId, userId, "ROLE_USER", "SESSION_CREATED",
                Map.of("purpose", purpose, "challenges", challenges), List.of(), ipAddress);

        return SessionResponse.builder()
                .sessionId(created.sessionId())
                .nonce(created.nonce())
                .ttlSeconds(properties.getSessionTtlSeconds())
                .challenges(challenges)
                .build();
    }

    @Transactional
    public VerifyResultResponse verifyOnboarding(
            HybridPayloadRequest body,
            String xUserId,
            String deviceId,
            String ipAddress) {
        long tStart = System.currentTimeMillis();
        String expectedUid = xUserId != null && !xUserId.isBlank() ? xUserId.trim() : null;
        if (properties.isRequireAuthHeader() && expectedUid == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu header X-User-Id xác thực từ API Gateway");
        }

        EkycSessionService.ConsumedSession consumed = sessionService.validateAndConsume(
                body.getSessionId(), body.getNonce(), expectedUid);
        String userId = consumed.userId();
        sessionService.checkRateLimit(userId);

        Map<String, Object> inner = decryptor.decryptJsonPayload(
                body.getSessionId(), body.getWrappedKey(), body.getNonceB64(), body.getCiphertext());

        byte[] selfieBytes = decodeRequiredImage(inner.get("selfie"), "selfie");
        byte[] chipBytes = decodeRequiredImage(inner.get("chipPhoto"), "chipPhoto");
        byte[] frontBytes = decodeOptionalImage(inner.get("frontImage"));
        byte[] backBytes = decodeOptionalImage(inner.get("backImage"));
        List<byte[]> auxBytes = decodeAuxFrames(inner.get("auxFrames"));

        @SuppressWarnings("unchecked")
        Map<String, Object> nfcData = inner.get("nfcData") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;
        @SuppressWarnings("unchecked")
        Map<String, Object> paEvidence = inner.get("paEvidence") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;
        @SuppressWarnings("unchecked")
        Map<String, Object> cameraAttestation = inner.get("cameraAttestation") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;

        CameraAttestationPort.CameraAttestationResult camRes =
                cameraAttestationPort.validate(cameraAttestation, auxBytes.size(), "EKYC_ONBOARDING");
        if (camRes.status() != CameraAttestationPort.Status.SKIPPED) {
            saveStepResult(body.getSessionId(), null, "CAMERA_ATTESTATION",
                    camRes.passed() ? "PASSED" : "FAILED",
                    0,
                    camRes.diagnostics(),
                    List.of(),
                    camRes.errorCode());
        }

        PassiveAuthenticationPort.PassiveAuthResult paRes =
                passiveAuthenticationPort.verify(paEvidence, nfcData, chipBytes);
        if (paRes.status() != PassiveAuthenticationPort.Status.SKIPPED) {
            saveStepResult(body.getSessionId(), null, "PASSIVE_AUTH",
                    paRes.passed() ? "PASSED" : "FAILED",
                    0,
                    paRes.diagnostics(),
                    List.of(),
                    paRes.errorCode());
        }

        EkycDecisionEngine.DecisionOutcome preOutcome = decisionEngine.evaluatePreChecks(paRes, camRes);
        if (preOutcome != null) {
            sessionService.recordFailure(userId);
            sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", preOutcome.errorCode());
            recordAudit(body.getSessionId(), null, userId, userId, "ROLE_USER", "ONBOARDING_REJECTED",
                    Map.of("errorCode", preOutcome.errorCode()), List.of(), ipAddress);
            int latencyMs = (int) (System.currentTimeMillis() - tStart);
            metricsRecorder.recordVerify(preOutcome.decision(), latencyMs, preOutcome.errorCode(), false);
            return VerifyResultResponse.builder()
                    .sessionId(body.getSessionId())
                    .liveness(Map.of())
                    .faceMatch(Map.of())
                    .decision(preOutcome.decision())
                    .latencyMs(latencyMs)
                    .errorCode(preOutcome.errorCode())
                    .errorMessage(preOutcome.errorMessage())
                    .retryStep(preOutcome.retryStep())
                    .modelVersions(List.of())
                    .build();
        }

        List<ImageSource> auxSources = auxBytes.stream().map(ImageSource::fromBytes).toList();
        AiInferencePort.LivenessResult livenessRes = aiInference.checkLiveness(
                body.getSessionId() + ":liv",
                ImageSource.fromBytes(selfieBytes),
                auxSources,
                consumed.challenges(),
                true
        );
        AiInferencePort.FaceMatchResult matchRes = aiInference.matchFaceWithReferenceImage(
                body.getSessionId() + ":match",
                ImageSource.fromBytes(selfieBytes),
                ImageSource.fromBytes(chipBytes),
                auxSources,
                true
        );

        List<ModelVersionMeta> combinedModels = new ArrayList<>();
        combinedModels.addAll(livenessRes.modelVersions());
        combinedModels.addAll(matchRes.modelVersions());

        saveStepResult(body.getSessionId(), null, "LIVENESS",
                livenessRes.isLive() ? "PASSED" : "FAILED",
                livenessRes.latencyMs(),
                Map.of("score", livenessRes.livenessScore(), "padPassed", livenessRes.padLevel2Passed()),
                livenessRes.modelVersions(),
                livenessRes.padErrorCode());
        saveStepResult(body.getSessionId(), null, "FACE_MATCH",
                matchRes.matched() ? "PASSED" : "FAILED",
                matchRes.latencyMs(),
                Map.of("similarity", matchRes.similarity() != null ? matchRes.similarity() : 0.0),
                matchRes.modelVersions(),
                matchRes.matched() ? null : "EKYC_FACE_MISMATCH");

        boolean expired = decisionEngine.isDocumentExpired(asString(inner.get("expiryDate")));
        boolean clientChallengesOk = decisionEngine.challengesSatisfied(
                consumed.challenges(), inner.get("challengesCompleted"));
        EkycDecisionEngine.DecisionOutcome outcome = decisionEngine.evaluateOnboarding(
                livenessRes, matchRes, expired, clientChallengesOk, paRes, camRes);

        String decision = outcome.decision();
        String errorCode = outcome.errorCode();
        String errorMessage = outcome.errorMessage();
        String retryStep = outcome.retryStep();

        if ("REJECTED".equals(decision)) {
            sessionService.recordFailure(userId);
            sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", "ONBOARDING_REJECTED");
            recordAudit(body.getSessionId(), null, userId, userId, "ROLE_USER", "ONBOARDING_REJECTED",
                    Map.of("errorCode", errorCode != null ? errorCode : ""), combinedModels, ipAddress);
        } else {
            sessionService.resetFailure(userId);
            String realDocNum = resolveRealDocumentNumber(asString(inner.get("documentNumber")), nfcData);

            if (realDocNum != null && applicationRepository
                    .findFirstByDocumentNumberAndUserIdNot(realDocNum, userId).isPresent()) {
                decision = "REJECTED";
                errorCode = "EKYC_DOCUMENT_ALREADY_REGISTERED";
                errorMessage = "Số CCCD/CMND này đã được liên kết với một tài khoản khác.";
                retryStep = "NONE";
                sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", "DOCUMENT_CONFLICT");
            } else {
                String chipKey = storeMedia(userId, body.getSessionId(), "chip", chipBytes);
                String selfieKey = storeMedia(userId, body.getSessionId(), "selfie", selfieBytes);
                String frontKey = frontBytes != null ? storeMedia(userId, body.getSessionId(), "front", frontBytes) : null;
                String backKey = backBytes != null ? storeMedia(userId, body.getSessionId(), "back", backBytes) : null;

                EkycApplicationEntity app = persistOnboardingApplication(
                        userId, body.getSessionId(), decision, realDocNum, nfcData, paRes,
                        livenessRes.livenessScore(), matchRes.similarity(),
                        errorMessage, chipKey, frontKey, backKey, selfieKey);

                saveFusedBiometricTemplate(userId, body.getSessionId(), matchRes);

                String targetTier = "APPROVED".equals(decision) ? "VERIFIED" : "UNVERIFIED";
                try {
                    identitySyncClient.syncKycOutcome(userId, targetTier, realDocNum, nfcData);
                } catch (IdentitySyncClient.IdentitySyncException syncEx) {
                    if (syncEx.getStatusCode() == 409) {
                        decision = "REJECTED";
                        errorCode = "EKYC_DOCUMENT_ALREADY_REGISTERED";
                        errorMessage = syncEx.getMessage();
                        retryStep = "NONE";
                    } else {
                        decision = "REJECTED";
                        errorCode = "EKYC_IDENTITY_SYNC_FAILED";
                        errorMessage = "Không thể lưu hồ sơ sinh trắc học lên hệ thống định danh. Vui lòng thử lại.";
                        retryStep = "SELFIE";
                    }
                    app.setVerificationStatus("REJECTED");
                    app.setDecision("REJECTED");
                    app.setRejectReason(errorMessage);
                    applicationRepository.save(app);
                    sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", "IDENTITY_SYNC_FAILED");
                }

                if (!"REJECTED".equals(decision)) {
                    sessionService.updateSessionOutcome(body.getSessionId(), "COMPLETED", decision);
                    recordAudit(body.getSessionId(), app.getId(), userId, userId, "ROLE_USER",
                            "APPROVED".equals(decision) ? "AUTO_APPROVED" : "MANUAL_REVIEW_QUEUED",
                            Map.of("livenessScore", livenessRes.livenessScore(),
                                    "similarity", matchRes.similarity() != null ? matchRes.similarity() : 0.0),
                            combinedModels, ipAddress);
                    enqueueVerificationOutbox(app, targetTier, combinedModels);
                    enqueueAsyncJobs(body.getSessionId(), app, frontKey, backKey, targetTier);
                }
            }
        }

        int latencyMs = (int) (System.currentTimeMillis() - tStart);
        metricsRecorder.recordVerify(decision, latencyMs, errorCode, "APPROVED".equals(decision));
        return VerifyResultResponse.builder()
                .sessionId(body.getSessionId())
                .liveness(buildLivenessMap(livenessRes))
                .faceMatch(buildFaceMatchMap(matchRes, "APPROVED".equals(decision)))
                .decision(decision)
                .latencyMs(latencyMs)
                .errorCode(errorCode)
                .errorMessage(errorMessage)
                .retryStep(retryStep)
                .modelVersions(combinedModels)
                .build();
    }

    @Transactional
    public VerifyResultResponse verifyFaceTransaction(
            HybridPayloadRequest body,
            String xUserId,
            String deviceId,
            String ipAddress) {
        long tStart = System.currentTimeMillis();
        String expectedUid = xUserId != null && !xUserId.isBlank() ? xUserId.trim() : null;
        if (properties.isRequireAuthHeader() && expectedUid == null) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu header X-User-Id xác thực từ API Gateway");
        }

        EkycSessionService.ConsumedSession consumed = sessionService.validateAndConsume(
                body.getSessionId(), body.getNonce(), expectedUid);
        String userId = consumed.userId();
        sessionService.checkRateLimit(userId);

        Map<String, Object> inner = decryptor.decryptJsonPayload(
                body.getSessionId(), body.getWrappedKey(), body.getNonceB64(), body.getCiphertext());

        byte[] selfieBytes = decodeRequiredImage(inner.get("selfie"), "selfie");
        List<byte[]> auxBytes = decodeAuxFrames(inner.get("auxFrames"));

        @SuppressWarnings("unchecked")
        Map<String, Object> cameraAttestation = inner.get("cameraAttestation") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;
        CameraAttestationPort.CameraAttestationResult camRes =
                cameraAttestationPort.validate(cameraAttestation, auxBytes.size(), "TRANSACTION_QD2345");
        if (camRes.status() != CameraAttestationPort.Status.SKIPPED) {
            saveStepResult(body.getSessionId(), null, "CAMERA_ATTESTATION",
                    camRes.passed() ? "PASSED" : "FAILED",
                    0,
                    camRes.diagnostics(),
                    List.of(),
                    camRes.errorCode());
        }
        EkycDecisionEngine.DecisionOutcome preOutcome = decisionEngine.evaluatePreChecks(null, camRes);
        if (preOutcome != null) {
            sessionService.recordFailure(userId);
            sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", "QD2345_REJECTED");
            recordAudit(body.getSessionId(), null, userId, userId, "ROLE_USER", "QD2345_REJECTED",
                    Map.of("decision", preOutcome.decision(), "errorCode", preOutcome.errorCode()), List.of(), ipAddress);
            int latencyMs = (int) (System.currentTimeMillis() - tStart);
            metricsRecorder.recordVerify(preOutcome.decision(), latencyMs, preOutcome.errorCode(), false);
            return VerifyResultResponse.builder()
                    .sessionId(body.getSessionId())
                    .liveness(Map.of())
                    .faceMatch(Map.of("matched", false, "threshold", properties.getFaceMatchThreshold()))
                    .decision(preOutcome.decision())
                    .latencyMs(latencyMs)
                    .errorCode(preOutcome.errorCode())
                    .errorMessage(preOutcome.errorMessage())
                    .retryStep(preOutcome.retryStep())
                    .modelVersions(List.of())
                    .build();
        }

        List<Double> storedEmbedding = resolveOrBackfillEmbedding(userId, body.getSessionId());
        if (storedEmbedding == null || storedEmbedding.isEmpty()) {
            int latencyMs = (int) (System.currentTimeMillis() - tStart);
            metricsRecorder.recordVerify("REJECTED", latencyMs, "EKYC_TEMPLATE_NOT_ENROLLED", false);
            return VerifyResultResponse.builder()
                    .sessionId(body.getSessionId())
                    .liveness(Map.of())
                    .faceMatch(Map.of("matched", false, "threshold", properties.getFaceMatchThreshold()))
                    .decision("REJECTED")
                    .latencyMs(latencyMs)
                    .errorCode("EKYC_TEMPLATE_NOT_ENROLLED")
                    .errorMessage("Tài khoản chưa có dữ liệu khuôn mặt eKYC. Vui lòng thực hiện eKYC CCCD trước khi giao dịch.")
                    .retryStep("NONE")
                    .build();
        }

        List<ImageSource> auxSources = auxBytes.stream().map(ImageSource::fromBytes).toList();
        AiInferencePort.LivenessResult livenessRes = aiInference.checkLiveness(
                body.getSessionId() + ":qd-liv",
                ImageSource.fromBytes(selfieBytes),
                auxSources,
                consumed.challenges(),
                true
        );
        AiInferencePort.FaceMatchResult matchRes = aiInference.matchFaceWithEmbedding(
                body.getSessionId() + ":qd-match",
                ImageSource.fromBytes(selfieBytes),
                storedEmbedding,
                auxSources
        );

        List<ModelVersionMeta> combinedModels = new ArrayList<>();
        combinedModels.addAll(livenessRes.modelVersions());
        combinedModels.addAll(matchRes.modelVersions());

        boolean clientChallengesOk = decisionEngine.challengesSatisfied(
                consumed.challenges(), inner.get("challengesCompleted"));
        EkycDecisionEngine.DecisionOutcome outcome = decisionEngine.evaluateTransactionFaceVerify(
                livenessRes, matchRes, clientChallengesOk, camRes);

        String biometricProof = null;
        if ("APPROVED".equals(outcome.decision())) {
            sessionService.resetFailure(userId);
            try {
                biometricProof = proofSigner.sign(
                        properties.getProofSigningKey(),
                        userId,
                        body.getSessionId(),
                        matchRes.similarity() != null ? matchRes.similarity() : 0.0,
                        livenessRes.livenessScore(),
                        properties.getBiometricProofTtlSeconds(),
                        "TRANSACTION_QD2345",
                        deviceId
                );
            } catch (IllegalStateException signEx) {
                log.error("Không ký được biometricProof: {}", signEx.getMessage());
                throw new ResponseStatusException(
                        HttpStatus.SERVICE_UNAVAILABLE,
                        "Khóa ký biometricProof chưa cấu hình đúng (EKYC_PROOF_SIGNING_KEY).");
            }
            sessionService.updateSessionOutcome(body.getSessionId(), "COMPLETED", "QD2345_APPROVED");
        } else {
            sessionService.recordFailure(userId);
            sessionService.updateSessionOutcome(body.getSessionId(), "FAILED", "QD2345_REJECTED");
        }

        saveStepResult(body.getSessionId(), null, "QD2345_FACE_VERIFY",
                outcome.decision(),
                livenessRes.latencyMs() + matchRes.latencyMs(),
                Map.of("livenessScore", livenessRes.livenessScore(),
                        "similarity", matchRes.similarity() != null ? matchRes.similarity() : 0.0),
                combinedModels,
                outcome.errorCode());
        recordAudit(body.getSessionId(), null, userId, userId, "ROLE_USER",
                "APPROVED".equals(outcome.decision()) ? "QD2345_VERIFIED" : "QD2345_REJECTED",
                Map.of("decision", outcome.decision()), combinedModels, ipAddress);

        int latencyMs = (int) (System.currentTimeMillis() - tStart);
        metricsRecorder.recordVerify(outcome.decision(), latencyMs, outcome.errorCode(), false);
        return VerifyResultResponse.builder()
                .sessionId(body.getSessionId())
                .liveness(buildLivenessMap(livenessRes))
                .faceMatch(buildFaceMatchMap(matchRes, "APPROVED".equals(outcome.decision())))
                .decision(outcome.decision())
                .latencyMs(latencyMs)
                .errorCode(outcome.errorCode())
                .errorMessage(outcome.errorMessage())
                .retryStep(outcome.retryStep())
                .biometricProof(biometricProof)
                .modelVersions(combinedModels)
                .build();
    }

    @Transactional
    public AiInferencePort.OcrResult runOcrStep(
            String sessionId,
            String userId,
            byte[] frontBytes,
            byte[] backBytes,
            String ipAddress) {
        String frontKey = frontBytes != null ? storeMedia(userId, sessionId, "front", frontBytes) : null;
        String backKey = backBytes != null ? storeMedia(userId, sessionId, "back", backBytes) : null;
        ImageSource frontSrc = frontBytes != null ? ImageSource.fromBytes(frontBytes) : null;
        ImageSource backSrc = backBytes != null ? ImageSource.fromBytes(backBytes) : null;

        AiInferencePort.OcrResult res = aiInference.ocrDocument(sessionId + ":ocr", frontSrc, backSrc, "CCCD_VN");
        saveStepResult(sessionId, null, "OCR_DOCUMENT",
                res.success() ? "PASSED" : "FAILED",
                res.latencyMs(),
                Map.of("confidence", res.confidence(), "hasFrontKey", frontKey != null, "hasBackKey", backKey != null),
                res.modelVersions(),
                res.errorCode());
        recordAudit(sessionId, null, userId, userId, "ROLE_USER", "OCR_EXECUTED",
                Map.of("success", res.success()), res.modelVersions(), ipAddress);
        return res;
    }

    @Transactional
    public KycResponse submitKyc(String userId, KycSubmitRequest request, String ipAddress) {
        String docNum = request.getDocumentNumber() != null ? request.getDocumentNumber().trim() : null;
        if (docNum != null && !docNum.isBlank()
                && applicationRepository.findFirstByDocumentNumberAndUserIdNot(docNum, userId).isPresent()) {
            throw new EkycConflictException("Số CCCD/CMND này đã được liên kết với một tài khoản khác.");
        }
        if (docNum != null && !docNum.isBlank()) {
            try {
                identitySyncClient.syncKycOutcome(userId, null, docNum, null);
            } catch (IdentitySyncClient.IdentitySyncException syncEx) {
                if (syncEx.getStatusCode() == 409) {
                    throw new EkycConflictException(syncEx.getMessage());
                }
                log.warn("Đồng bộ kiểm tra trùng CCCD sang identity-service tạm thời thất bại ({}): {}",
                        syncEx.getStatusCode(), syncEx.getMessage());
            }
        }

        String kycId = UUID.randomUUID().toString();
        EkycApplicationEntity entity = EkycApplicationEntity.builder()
                .id(kycId)
                .userId(userId)
                .documentType(request.getDocumentType())
                .documentNumber(docNum)
                .documentNumberMasked(maskDocNumber(docNum))
                .frontImageUrl(request.getFrontImageUrl())
                .backImageUrl(request.getBackImageUrl())
                .faceImageUrl(request.getFaceImageUrl())
                .verificationStatus("PENDING")
                .build();
        applicationRepository.save(entity);
        recordAudit(null, kycId, userId, userId, "ROLE_USER", "KYC_SUBMITTED",
                Map.of("documentType", request.getDocumentType()), List.of(), ipAddress);
        return mapToResponse(entity, "UNVERIFIED");
    }

    private List<Double> resolveOrBackfillEmbedding(String userId, String sessionId) {
        BiometricTemplateEntity template = templateRepository.findById(userId).orElse(null);
        if (template != null) {
            try {
                return objectMapper.readValue(template.getEmbeddingJson(), new TypeReference<>() {});
            } catch (Exception e) {
                throw new IllegalStateException("Không thể đọc vector sinh trắc học đã lưu", e);
            }
        }
        List<Double> legacyEmb = identitySyncClient.fetchLegacyBiometricTemplate(userId);
        if (legacyEmb == null || legacyEmb.isEmpty()) {
            return null;
        }
        try {
            templateRepository.save(BiometricTemplateEntity.builder()
                    .userId(userId)
                    .embeddingJson(objectMapper.writeValueAsString(legacyEmb))
                    .modelName("w600k_r50.onnx")
                    .modelVersion("arcface-w600k-r50@legacy-sync")
                    .sourceSessionId(sessionId)
                    .build());
        } catch (Exception e) {
            log.warn("Không thể lưu backfill biometric template cho user {}: {}", userId, e.getMessage());
        }
        return legacyEmb;
    }

    @Transactional(readOnly = true)
    public KycResponse getKycStatus(String userId) {
        return getKycStatus(userId, true);
    }

    @Transactional(readOnly = true)
    public KycResponse getKycStatus(String userId, boolean includeChipPhoto) {
        EkycApplicationEntity app = applicationRepository.findTopByUserIdOrderByCreatedAtDesc(userId).orElse(null);
        if (app == null) {
            return KycResponse.builder()
                    .userId(userId)
                    .verificationStatus("NOT_SUBMITTED")
                    .currentKycTier("UNVERIFIED")
                    .build();
        }
        String tier = "APPROVED".equalsIgnoreCase(app.getVerificationStatus())
                || "VERIFIED".equalsIgnoreCase(app.getVerificationStatus())
                ? "VERIFIED"
                : "UNVERIFIED";
        return includeChipPhoto ? toKycResponseWithChip(app, tier) : mapToResponse(app, tier);
    }

    @Transactional(readOnly = true)
    public List<KycResponse> getPendingKycs() {
        return applicationRepository.findByVerificationStatusOrderByCreatedAtAsc("PENDING").stream()
                .map(app -> toKycResponseWithChip(app, "UNVERIFIED"))
                .toList();
    }

    @Transactional(readOnly = true)
    public List<KycResponse> getKycApplications(String status) {
        List<EkycApplicationEntity> rows = (status == null || status.isBlank() || "ALL".equalsIgnoreCase(status.trim()))
                ? applicationRepository.findAllByOrderByCreatedAtDesc()
                : applicationRepository.findByVerificationStatusOrderByCreatedAtDesc(status.trim().toUpperCase());
        return rows.stream()
                .map(app -> {
                    String tier = "APPROVED".equalsIgnoreCase(app.getVerificationStatus())
                            || "VERIFIED".equalsIgnoreCase(app.getVerificationStatus())
                            ? "VERIFIED"
                            : "UNVERIFIED";
                    return toKycResponseWithChip(app, tier);
                })
                .toList();
    }

    private KycResponse toKycResponseWithChip(EkycApplicationEntity app, String tier) {
        KycResponse resp = mapToResponse(app, tier);
        if (app.getChipObjectKey() != null) {
            try {
                byte[] chip = storagePort.getObject(app.getChipObjectKey());
                resp.setChipPhotoBase64(Base64.getEncoder().encodeToString(chip));
            } catch (Exception ignored) {
            }
        }
        return resp;
    }

    @Transactional
    public KycResponse reviewKyc(String kycId, String status, String reason, String adminId, String ipAddress) {
        EkycApplicationEntity app = applicationRepository.findById(kycId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy hồ sơ eKYC ID: " + kycId));
        if ("APPROVED".equalsIgnoreCase(status)
                && app.getLivenessScore() != null
                && app.getLivenessScore() < MIN_REVIEW_APPROVAL_LIVENESS) {
            throw new ResponseStatusException(
                    HttpStatus.UNPROCESSABLE_ENTITY,
                    "Điểm liveness dưới ngưỡng tối thiểu (" + MIN_REVIEW_APPROVAL_LIVENESS + "), không thể phê duyệt"
            );
        }
        app.setVerificationStatus(status.toUpperCase());
        app.setDecision(status.toUpperCase());
        app.setRejectReason(reason);
        app.setVerifiedBy(adminId);
        app.setVerifiedAt(Instant.now());
        applicationRepository.save(app);

        String targetTier = "APPROVED".equalsIgnoreCase(status) ? "VERIFIED" : "UNVERIFIED";
        if ("APPROVED".equalsIgnoreCase(status)) {
            try {
                identitySyncClient.syncKycOutcome(app.getUserId(), targetTier, app.getDocumentNumber(), null);
            } catch (IdentitySyncClient.IdentitySyncException syncEx) {
                if (syncEx.getStatusCode() == 409) {
                    throw new EkycConflictException(syncEx.getMessage());
                }
                throw new ResponseStatusException(
                        HttpStatus.BAD_GATEWAY,
                        "Không thể đồng bộ kết quả duyệt eKYC sang identity-service: " + syncEx.getMessage());
            }
        }
        recordAudit(app.getSessionId(), app.getId(), app.getUserId(),
                adminId != null ? adminId : "MANAGER", "ROLE_MANAGER",
                "MANUAL_REVIEW_" + status.toUpperCase(),
                Map.of("reason", reason != null ? reason : ""), List.of(), ipAddress);
        enqueueVerificationOutbox(app, targetTier, List.of());
        return mapToResponse(app, targetTier);
    }

    @Transactional
    public byte[] getKycImageBytes(String targetUserId, String imageType, String actorId, String actorRole, String ipAddress) {
        EkycApplicationEntity app = applicationRepository.findTopByUserIdOrderByCreatedAtDesc(targetUserId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Chưa có ảnh eKYC cho tài khoản này"));
        String key = switch (imageType.toLowerCase()) {
            case "chip" -> app.getChipObjectKey();
            case "front" -> app.getFrontObjectKey() != null ? app.getFrontObjectKey() : app.getChipObjectKey();
            case "back" -> app.getBackObjectKey();
            case "selfie" -> app.getSelfieObjectKey();
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Loại ảnh không hợp lệ: " + imageType);
        };
        if (key == null || key.isBlank()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh " + imageType);
        }
        recordAudit(app.getSessionId(), app.getId(), targetUserId, actorId, actorRole, "IMAGE_VIEWED",
                Map.of("imageType", imageType), List.of(), ipAddress);
        return storagePort.getObject(key);
    }

    private EkycApplicationEntity persistOnboardingApplication(
            String userId,
            String sessionId,
            String decision,
            String realDocNum,
            Map<String, Object> nfcData,
            PassiveAuthenticationPort.PassiveAuthResult paRes,
            double livenessScore,
            Double similarity,
            String reason,
            String chipKey,
            String frontKey,
            String backKey,
            String selfieKey) {
        EkycApplicationEntity app = applicationRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .filter(existing -> "PENDING".equalsIgnoreCase(existing.getVerificationStatus()))
                .orElseGet(() -> EkycApplicationEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .documentType("CHIP_ID_CARD")
                        .build());
        app.setSessionId(sessionId);
        app.setDocumentNumber(realDocNum != null ? realDocNum : "UNSPECIFIED");
        app.setDocumentNumberMasked(maskDocNumber(realDocNum));
        app.setDocumentNumberHash(realDocNum != null ? EkycSessionService.sha256Hex(realDocNum) : null);
        app.setFrontObjectKey(frontKey);
        app.setBackObjectKey(backKey);
        app.setChipObjectKey(chipKey);
        app.setSelfieObjectKey(selfieKey);
        app.setFrontImageUrl(frontKey != null ? "/api/v1/kyc/images/front" : "/api/v1/kyc/images/chip");
        app.setBackImageUrl(backKey != null ? "/api/v1/kyc/images/back" : null);
        app.setFaceImageUrl("/api/v1/kyc/images/selfie");
        app.setLivenessScore(livenessScore);
        app.setFaceSimilarity(similarity);
        app.setDecision(decision);
        if ("APPROVED".equals(decision)) {
            app.setVerificationStatus("APPROVED");
            app.setVerifiedBy("AI_EKYC_PIPELINE");
            app.setVerifiedAt(Instant.now());
            app.setRejectReason("Duyệt tự động bởi eKYC Service");
        } else {
            app.setVerificationStatus("PENDING");
            app.setRejectReason(reason != null ? reason : "Chờ chuyên viên hậu kiểm");
        }
        if (nfcData != null && !nfcData.isEmpty()) {
            try {
                String nfcJson = objectMapper.writeValueAsString(nfcData);
                app.setNfcData(nfcJson);
                app.setOcrExtractedData(nfcJson);
            } catch (Exception ignored) {
            }
        }
        if (paRes != null) {
            app.setPaStatus(paRes.status().name());
            app.setPaDscSubject(paRes.dscSubject());
            app.setPaCscaSubject(paRes.cscaSubject());
            Object fp = paRes.diagnostics() != null ? paRes.diagnostics().get("dscFingerprintSha256") : null;
            if (fp != null) {
                app.setPaDscFingerprintSha256(fp.toString());
            }
            if (paRes.verifiedDataGroups() != null && !paRes.verifiedDataGroups().isEmpty()) {
                app.setPaVerifiedDgs(String.join(",", paRes.verifiedDataGroups()));
            }
            app.setPaErrorCode(paRes.errorCode());
            app.setPaVerifiedAt(Instant.now());
        }
        return applicationRepository.save(app);
    }

    private void saveFusedBiometricTemplate(String userId, String sessionId, AiInferencePort.FaceMatchResult matchRes) {
        List<Double> emb = !matchRes.fusedEmbedding().isEmpty()
                ? matchRes.fusedEmbedding()
                : matchRes.selfieEmbedding();
        if (emb == null || emb.isEmpty()) {
            return;
        }
        ModelVersionMeta recogMeta = matchRes.modelVersions().stream()
                .filter(m -> "face_recognizer".equals(m.capability()))
                .findFirst()
                .orElse(new ModelVersionMeta("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "", "UNKNOWN"));
        try {
            BiometricTemplateEntity entity = templateRepository.findById(userId)
                    .orElseGet(() -> BiometricTemplateEntity.builder().userId(userId).build());
            entity.setEmbeddingJson(objectMapper.writeValueAsString(emb));
            entity.setModelName(recogMeta.modelName());
            entity.setModelVersion(recogMeta.modelVersion());
            entity.setModelSha256(recogMeta.modelSha256());
            entity.setSourceSessionId(sessionId);
            templateRepository.save(entity);
        } catch (Exception e) {
            throw new IllegalStateException("Không thể lưu biometric template", e);
        }
    }

    private String storeMedia(String userId, String sessionId, String kind, byte[] bytes) {
        String ext = ".jpg";
        String contentType = "image/jpeg";
        if (bytes != null && bytes.length >= 8) {
            if ((bytes[0] & 0xFF) == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47) {
                ext = ".png";
                contentType = "image/png";
            } else if ((bytes[0] == 0x00 && bytes[1] == 0x00 && bytes[2] == 0x00 && bytes[3] == 0x0C
                    && bytes[4] == 0x6A && bytes[5] == 0x50 && bytes[6] == 0x20 && bytes[7] == 0x20)
                    || ((bytes[0] & 0xFF) == 0xFF && (bytes[1] & 0xFF) == 0x4F
                    && (bytes[2] & 0xFF) == 0xFF && (bytes[3] & 0xFF) == 0x51)) {
                ext = ".jp2";
                contentType = "image/jp2";
            }
        }
        String key = userId + "/" + sessionId + "/" + kind + ext;
        storagePort.putObject(key, bytes, contentType);
        return key;
    }

    private void saveStepResult(
            String sessionId,
            String applicationId,
            String stepType,
            String status,
            int latencyMs,
            Map<String, Object> scores,
            List<ModelVersionMeta> models,
            String errorCode) {
        try {
            stepResultRepository.save(EkycStepResultEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .sessionId(sessionId)
                    .applicationId(applicationId)
                    .stepType(stepType)
                    .status(status)
                    .latencyMs(latencyMs)
                    .rawScoresJson(objectMapper.writeValueAsString(scores))
                    .modelVersionsJson(objectMapper.writeValueAsString(models))
                    .errorCode(errorCode)
                    .build());
        } catch (Exception e) {
            log.warn("Không thể lưu step result {}: {}", stepType, e.getMessage());
        }
    }

    private void recordAudit(
            String sessionId,
            String applicationId,
            String userId,
            String actorId,
            String actorRole,
            String action,
            Map<String, Object> details,
            List<ModelVersionMeta> models,
            String ipAddress) {
        try {
            auditLogRepository.save(EkycAuditLogEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .sessionId(sessionId)
                    .applicationId(applicationId)
                    .userId(userId)
                    .actorId(actorId)
                    .actorRole(actorRole)
                    .action(action)
                    .detailsJson(objectMapper.writeValueAsString(details))
                    .modelVersionsJson(objectMapper.writeValueAsString(models))
                    .ipAddress(ipAddress)
                    .build());
        } catch (Exception e) {
            log.warn("Không thể lưu audit log {}: {}", action, e.getMessage());
        }
    }

    private void enqueueVerificationOutbox(
            EkycApplicationEntity app,
            String kycTier,
            List<ModelVersionMeta> models) {
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("userId", app.getUserId());
            payload.put("sessionId", app.getSessionId() != null ? app.getSessionId() : app.getId());
            payload.put("applicationId", app.getId());
            payload.put("decision", app.getDecision() != null ? app.getDecision() : app.getVerificationStatus());
            payload.put("verificationStatus", app.getVerificationStatus());
            payload.put("kycTier", kycTier);
            payload.put("documentNumberMasked", app.getDocumentNumberMasked());
            payload.put("livenessScore", app.getLivenessScore());
            payload.put("faceSimilarity", app.getFaceSimilarity());
            payload.put("modelVersions", models);
            payload.put("completedAt", Instant.now().toString());

            outboxRepository.save(EkycOutboxEventEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .aggregateId(app.getUserId())
                    .eventType("EKYC_VERIFICATION_COMPLETED")
                    .topic(KafkaTopicConstants.TOPIC_EKYC_VERIFICATION_COMPLETED)
                    .payloadJson(objectMapper.writeValueAsString(payload))
                    .status("PENDING")
                    .build());
        } catch (Exception e) {
            log.warn("Không thể tạo outbox event eKYC: {}", e.getMessage());
        }
    }

    private void enqueueAsyncJobs(
            String sessionId,
            EkycApplicationEntity app,
            String frontKey,
            String backKey,
            String kycTier) {
        try {
            if (frontKey != null || backKey != null) {
                Map<String, Object> ocrJob = new LinkedHashMap<>();
                ocrJob.put("jobType", "FULL_OCR_CROSS_CHECK");
                ocrJob.put("sessionId", sessionId);
                ocrJob.put("applicationId", app.getId());
                ocrJob.put("userId", app.getUserId());
                if (frontKey != null) ocrJob.put("frontObjectKey", frontKey);
                if (backKey != null) ocrJob.put("backObjectKey", backKey);
                rabbitTemplate.convertAndSend(properties.getRabbitmq().getExchange(),
                        properties.getRabbitmq().getRoutingKey(), ocrJob);
            }
            if (properties.getWebhook().getCallbackUrl() != null
                    && !properties.getWebhook().getCallbackUrl().isBlank()) {
                rabbitTemplate.convertAndSend(properties.getRabbitmq().getExchange(),
                        properties.getRabbitmq().getRoutingKey(),
                        Map.of(
                                "jobType", "WEBHOOK_DISPATCH",
                                "payload", Map.of(
                                        "applicationId", app.getId(),
                                        "userId", app.getUserId(),
                                        "status", app.getVerificationStatus(),
                                        "kycTier", kycTier)));
            }
        } catch (Exception e) {
            log.debug("RabbitMQ enqueue skipped: {}", e.getMessage());
        }
    }

    private String resolveUserId(String bodyUserId, String xUserId) {
        String headerUid = xUserId != null ? xUserId.trim() : "";
        String bodyUid = bodyUserId != null ? bodyUserId.trim() : "";
        if (!headerUid.isEmpty()) {
            if (!bodyUid.isEmpty() && !bodyUid.equals(headerUid)) {
                throw new ResponseStatusException(HttpStatus.FORBIDDEN, "userId không khớp danh tính JWT");
            }
            return headerUid;
        }
        if (properties.isRequireAuthHeader()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu header X-User-Id xác thực từ API Gateway");
        }
        if (bodyUid.length() < 6) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "userId không hợp lệ (tối thiểu 6 ký tự)");
        }
        return bodyUid;
    }

    private static byte[] decodeRequiredImage(Object b64Obj, String field) {
        byte[] bytes = decodeOptionalImage(b64Obj);
        if (bytes == null || bytes.length == 0) {
            throw new EkycCryptoException("Thiếu ảnh (" + field + ")");
        }
        return bytes;
    }

    private static byte[] decodeOptionalImage(Object b64Obj) {
        if (!(b64Obj instanceof String s) || s.isBlank()) {
            return null;
        }
        byte[] raw = Base64.getDecoder().decode(s.replaceAll("\\s+", ""));
        if (raw.length > MAX_IMAGE_BYTES) {
            throw new EkycCryptoException("Dung lượng file ảnh vượt quá 6MB");
        }
        return raw;
    }

    private static List<byte[]> decodeAuxFrames(Object rawAux) {
        if (!(rawAux instanceof List<?> list)) {
            return List.of();
        }
        List<byte[]> out = new ArrayList<>();
        for (int i = 0; i < Math.min(3, list.size()); i++) {
            byte[] decoded = decodeOptionalImage(list.get(i));
            if (decoded != null) {
                out.add(decoded);
            }
        }
        return out;
    }

    private static String resolveRealDocumentNumber(String rawDocNum, Map<String, Object> nfcData) {
        String candidate = asString(rawDocNum);
        if (isValidDocNumber(candidate)) {
            return candidate;
        }
        if (nfcData != null) {
            String fromNfc = asString(nfcData.get("documentNumber"));
            if (isValidDocNumber(fromNfc)) {
                return fromNfc;
            }
        }
        return null;
    }

    private static boolean isValidDocNumber(String val) {
        return val != null
                && !val.isBlank()
                && !"NFC_VERIFIED".equalsIgnoreCase(val)
                && !"NFC_PENDING".equalsIgnoreCase(val)
                && !"UNSPECIFIED".equalsIgnoreCase(val);
    }

    private static String maskDocNumber(String docNum) {
        if (docNum == null || docNum.length() <= 4) {
            return "****";
        }
        return "*".repeat(docNum.length() - 4) + docNum.substring(docNum.length() - 4);
    }

    private static String asString(Object o) {
        if (o == null) return null;
        String s = String.valueOf(o).trim();
        return s.isEmpty() ? null : s;
    }

    private static Map<String, Object> buildLivenessMap(AiInferencePort.LivenessResult l) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("engine", "MiniFASNetV2+PAD-L2");
        map.put("is_live", l.isLive());
        map.put("score", l.livenessScore());
        map.put("threshold", l.threshold());
        map.put("latency_ms", l.latencyMs());
        if (l.padErrorCode() != null && !l.padErrorCode().isBlank()) {
            map.put("pad_error_code", l.padErrorCode());
            map.put("pad_error_message", l.padErrorMessage());
        }
        Map<String, Object> padLevel2 = new LinkedHashMap<>();
        padLevel2.put("passed", l.padLevel2Passed());
        padLevel2.put("errorCode", l.padErrorCode());
        padLevel2.put("errorMessage", l.padErrorMessage());
        map.put("padLevel2", padLevel2);
        return map;
    }

    private static Map<String, Object> buildFaceMatchMap(AiInferencePort.FaceMatchResult m, boolean overrideMatched) {
        Map<String, Object> map = new LinkedHashMap<>();
        map.put("matched", overrideMatched || m.matched());
        map.put("similarity", m.similarity());
        map.put("threshold", m.threshold());
        map.put("reason", m.reason());
        List<Map<String, Object>> normalizedAux = m.auxFrames() == null ? List.of() : m.auxFrames().stream()
                .map(f -> {
                    Map<String, Object> item = new LinkedHashMap<>();
                    item.put("index", f.frameIndex());
                    item.put("frameIndex", f.frameIndex());
                    item.put("faceDetected", f.faceDetected());
                    item.put("matched", f.matched());
                    item.put("similarity", f.similarity());
                    item.put("reason", f.reason());
                    return item;
                })
                .toList();
        map.put("auxFrames", normalizedAux);
        return map;
    }

    private KycResponse mapToResponse(EkycApplicationEntity app, String tier) {
        Map<String, Object> ocrMap = null;
        String rawMeta = (app.getOcrExtractedData() != null && !app.getOcrExtractedData().isBlank())
                ? app.getOcrExtractedData()
                : app.getNfcData();
        if (rawMeta != null && !rawMeta.isBlank()) {
            try {
                ocrMap = objectMapper.readValue(rawMeta, new TypeReference<>() {});
            } catch (Exception ignored) {
            }
        }
        return KycResponse.builder()
                .id(app.getId())
                .userId(app.getUserId())
                .documentType(app.getDocumentType())
                .documentNumber(app.getDocumentNumber())
                .frontImageUrl(app.getFrontImageUrl())
                .backImageUrl(app.getBackImageUrl())
                .faceImageUrl(app.getFaceImageUrl())
                .verificationStatus(app.getVerificationStatus())
                .rejectReason(app.getRejectReason())
                .currentKycTier(tier)
                .livenessScore(app.getLivenessScore())
                .faceSimilarity(app.getFaceSimilarity())
                .ekycSessionId(app.getSessionId())
                .decision(app.getDecision())
                .ocrExtractedData(ocrMap)
                .createdAt(app.getCreatedAt())
                .verifiedAt(app.getVerifiedAt())
                .build();
    }
}
