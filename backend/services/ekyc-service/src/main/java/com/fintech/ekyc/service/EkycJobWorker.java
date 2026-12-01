package com.fintech.ekyc.service;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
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
            stepResultRepository.save(EkycStepResultEntity.builder()
                    .id(UUID.randomUUID().toString())
                    .sessionId(sessionId != null ? sessionId : applicationId)
                    .applicationId(applicationId)
                    .stepType("OCR_ASYNC_CROSS_CHECK")
                    .status(ocr.success() ? "COMPLETED" : "SKIPPED")
                    .latencyMs(ocr.latencyMs())
                    .modelVersionsJson(objectMapper.writeValueAsString(ocr.modelVersions()))
                    .errorCode(ocr.errorCode())
                    .build());

            if (ocr.success() && applicationId != null) {
                applicationRepository.findById(applicationId).ifPresent(app -> {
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
                });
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
                                "errorCode", ocr.errorCode() != null ? ocr.errorCode() : "")))
                        .modelVersionsJson(objectMapper.writeValueAsString(ocr.modelVersions()))
                        .build());
            }
        } catch (Exception e) {
            log.warn("Không thể lưu kết quả async OCR session={}: {}", sessionId, e.getMessage());
        }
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
