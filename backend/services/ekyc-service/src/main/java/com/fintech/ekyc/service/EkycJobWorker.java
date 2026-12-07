package com.fintech.ekyc.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.domain.entity.EkycApplicationEntity;
import com.fintech.ekyc.domain.entity.EkycAuditLogEntity;
import com.fintech.ekyc.domain.entity.EkycStepResultEntity;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycAuditLogRepository;
import com.fintech.ekyc.domain.repository.EkycStepResultRepository;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.storage.MediaStoragePort;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Worker tiêu thụ job nặng/bất đồng bộ từ RabbitMQ (Full OCR qua presigned URL, Webhook callback).
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class EkycJobWorker {

    private final AiInferencePort aiInferencePort;
    private final MediaStoragePort storagePort;
    private final EkycApplicationRepository applicationRepository;
    private final EkycStepResultRepository stepResultRepository;
    private final EkycAuditLogRepository auditLogRepository;
    private final EkycProperties properties;
    private final ObjectMapper objectMapper;
    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(3))
            .build();

    @RabbitListener(queues = "${ekyc.rabbitmq.queue:ekyc.jobs.queue}")
    public void handleJob(Map<String, Object> job) {
        String jobType = String.valueOf(job.getOrDefault("jobType", ""));
        if ("FULL_OCR_CROSS_CHECK".equals(jobType)) {
            handleFullOcrCrossCheck(job);
        } else if ("WEBHOOK_DISPATCH".equals(jobType)) {
            handleWebhookDispatch(job);
        } else {
            log.warn("Bỏ qua job eKYC không xác định: {}", jobType);
        }
    }

    private void handleFullOcrCrossCheck(Map<String, Object> job) {
        String sessionId = str(job.get("sessionId"));
        String applicationId = str(job.get("applicationId"));
        String userId = str(job.get("userId"));
        String frontKey = str(job.get("frontObjectKey"));
        String backKey = str(job.get("backObjectKey"));
        int ttl = properties.getStorage().getPresignedTtlSeconds();

        AiInferencePort.ImageSource frontSrc = frontKey != null
                ? AiInferencePort.ImageSource.fromPresignedUrl(storagePort.generatePresignedGetUrl(frontKey, ttl), null)
                : null;
        AiInferencePort.ImageSource backSrc = backKey != null
                ? AiInferencePort.ImageSource.fromPresignedUrl(storagePort.generatePresignedGetUrl(backKey, ttl), null)
                : null;
        if (frontSrc == null && backSrc == null) {
            return;
        }

        AiInferencePort.OcrResult ocr = aiInferencePort.ocrDocument(
                "ocr-async-" + sessionId, frontSrc, backSrc, "CCCD_VN");
        try {
            EkycApplicationEntity app = applicationId != null
                    ? applicationRepository.findById(applicationId).orElse(null)
                    : null;

            String crossCheckErrorCode = null;
            String crossCheckStatus = ocr.success() ? "COMPLETED" : "SKIPPED";
            if (ocr.success() && app != null) {
                String expectedDoc = resolveExpectedDocNumber(app);
                String ocrDoc = normalizeDocNum(ocr.documentNumber());
                if (expectedDoc != null && ocrDoc != null && !expectedDoc.equals(ocrDoc)) {
                    crossCheckStatus = "MISMATCH";
                    crossCheckErrorCode = "EKYC_DOCUMENT_CROSS_CHECK_MISMATCH";
                }
            }

            stepResultRepository.save(EkycStepResultEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .sessionId(sessionId != null ? sessionId : applicationId)
                    .applicationId(applicationId)
                    .stepType("OCR_ASYNC_CROSS_CHECK")
                    .status(crossCheckStatus)
                    .latencyMs(ocr.latencyMs())
                    .modelVersionsJson(objectMapper.writeValueAsString(ocr.modelVersions()))
                    .errorCode(crossCheckErrorCode != null ? crossCheckErrorCode : ocr.errorCode())
                    .build());

            if ("MISMATCH".equals(crossCheckStatus) && userId != null) {
                auditLogRepository.save(EkycAuditLogEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .sessionId(sessionId)
                        .applicationId(applicationId)
                        .userId(userId)
                        .actorId("ekyc-job-worker")
                        .actorRole("SYSTEM")
                        .action("DOCUMENT_CROSS_CHECK_MISMATCH")
                        .detailsJson(objectMapper.writeValueAsString(Map.of(
                                "ocrDocMasked", maskDoc(ocr.documentNumber()),
                                "expectedDocMasked", maskDoc(app != null ? app.getDocumentNumber() : null))))
                        .modelVersionsJson(objectMapper.writeValueAsString(ocr.modelVersions()))
                        .build());
            }

            if (ocr.success() && app != null) {
                if (app.getOcrExtractedData() == null || app.getOcrExtractedData().isBlank()) {
                    try {
                        Map<String, Object> extracted = new LinkedHashMap<>();
                        extracted.put("documentNumber", ocr.documentNumber());
                        extracted.put("fullName", ocr.fullName());
                        extracted.put("dateOfBirth", ocr.dateOfBirth());
                        extracted.put("expiryDate", ocr.expiryDate());
                        extracted.put("placeOfOrigin", ocr.placeOfOrigin());
                        extracted.put("placeOfResidence", ocr.placeOfResidence());
                        app.setOcrExtractedData(objectMapper.writeValueAsString(extracted));
                        applicationRepository.save(app);
                    } catch (Exception ignored) {
                    }
                }
            }

            // Tam giác nhất quán mặt trước thẻ <-> ảnh chip DG2 (nếu có cả 2)
            if (app != null && frontSrc != null && app.getChipObjectKey() != null && !app.getChipObjectKey().isBlank()) {
                AiInferencePort.ImageSource chipSrc = AiInferencePort.ImageSource.fromPresignedUrl(
                        storagePort.generatePresignedGetUrl(app.getChipObjectKey(), ttl), null);
                AiInferencePort.FaceMatchResult docFace = aiInferencePort.matchFaceWithReferenceImage(
                        "face-doc-xcheck-" + sessionId, frontSrc, chipSrc, List.of(), false);
                boolean faceMismatch = !docFace.matched()
                        || (docFace.similarity() != null && docFace.similarity() < properties.getFaceMatchThreshold());
                stepResultRepository.save(EkycStepResultEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .sessionId(sessionId != null ? sessionId : applicationId)
                        .applicationId(applicationId)
                        .stepType("DOCUMENT_FACE_CROSS_CHECK")
                        .status(faceMismatch ? "MISMATCH" : "PASSED")
                        .latencyMs(docFace.latencyMs())
                        .rawScoresJson(objectMapper.writeValueAsString(Map.of(
                                "similarity", docFace.similarity() != null ? docFace.similarity() : 0.0)))
                        .modelVersionsJson(objectMapper.writeValueAsString(docFace.modelVersions()))
                        .errorCode(faceMismatch ? "EKYC_DOCUMENT_FACE_MISMATCH" : null)
                        .build());
                if (faceMismatch && userId != null) {
                    auditLogRepository.save(EkycAuditLogEntity.builder()
                            .id(UUID.randomUUID().toString())
                            .sessionId(sessionId)
                            .applicationId(applicationId)
                            .userId(userId)
                            .actorId("ekyc-job-worker")
                            .actorRole("SYSTEM")
                            .action("DOCUMENT_FACE_CROSS_CHECK_MISMATCH")
                            .detailsJson(objectMapper.writeValueAsString(Map.of(
                                    "similarity", docFace.similarity() != null ? docFace.similarity() : 0.0)))
                            .modelVersionsJson(objectMapper.writeValueAsString(docFace.modelVersions()))
                            .build());
                }
            }

            if (userId != null) {
                auditLogRepository.save(EkycAuditLogEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .sessionId(sessionId)
                        .applicationId(applicationId)
                        .userId(userId)
                        .actorId("ekyc-job-worker")
                        .actorRole("SYSTEM")
                        .action("ASYNC_OCR_COMPLETED")
                        .detailsJson(objectMapper.writeValueAsString(Map.of(
                                "success", ocr.success(),
                                "crossCheckStatus", crossCheckStatus,
                                "errorCode", crossCheckErrorCode != null
                                        ? crossCheckErrorCode
                                        : (ocr.errorCode() != null ? ocr.errorCode() : ""))))
                        .modelVersionsJson(objectMapper.writeValueAsString(ocr.modelVersions()))
                        .build());
            }
        } catch (Exception e) {
            log.warn("Không thể lưu kết quả async OCR session={}: {}", sessionId, e.getMessage());
        }
    }

    private String resolveExpectedDocNumber(EkycApplicationEntity app) {
        String doc = normalizeDocNum(app.getDocumentNumber());
        if (doc != null && !"UNSPECIFIED".equalsIgnoreCase(doc)) {
            return doc;
        }
        if (app.getNfcData() != null && !app.getNfcData().isBlank()) {
            try {
                Map<String, Object> nfc = objectMapper.readValue(app.getNfcData(), new TypeReference<>() {});
                return normalizeDocNum(str(nfc.get("documentNumber")));
            } catch (Exception ignored) {
            }
        }
        return null;
    }

    private static String normalizeDocNum(String raw) {
        if (raw == null) return null;
        String cleaned = raw.replaceAll("[^0-9A-Za-z]", "").trim();
        return cleaned.isEmpty() ? null : cleaned.toUpperCase(java.util.Locale.ROOT);
    }

    private static String maskDoc(String raw) {
        if (raw == null || raw.length() <= 4) return "****";
        return "*".repeat(raw.length() - 4) + raw.substring(raw.length() - 4);
    }

    private void handleWebhookDispatch(Map<String, Object> job) {
        String callbackUrl = properties.getWebhook().getCallbackUrl();
        if (callbackUrl == null || callbackUrl.isBlank()) {
            return;
        }
        try {
            String body = objectMapper.writeValueAsString(job.get("payload"));
            HttpRequest.Builder req = HttpRequest.newBuilder(URI.create(callbackUrl))
                    .timeout(Duration.ofSeconds(5))
                    .header("Content-Type", "application/json")
                    .POST(HttpRequest.BodyPublishers.ofString(body));
            String secret = properties.getWebhook().getSigningSecret();
            if (secret != null && !secret.isBlank()) {
                Mac mac = Mac.getInstance("HmacSHA256");
                mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
                String sig = HexFormat.of().formatHex(mac.doFinal(body.getBytes(StandardCharsets.UTF_8)));
                req.header("X-Ekyc-Webhook-Signature", "sha256=" + sig);
            }
            HttpResponse<Void> resp = httpClient.send(req.build(), HttpResponse.BodyHandlers.discarding());
            if (resp.statusCode() < 200 || resp.statusCode() >= 300) {
                throw new IllegalStateException("Webhook HTTP " + resp.statusCode());
            }
        } catch (Exception e) {
            throw new IllegalStateException("Webhook dispatch failed: " + e.getMessage(), e);
        }
    }

    private static String str(Object o) {
        return o == null ? null : String.valueOf(o);
    }
}
