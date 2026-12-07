package com.fintech.ekyc.controller;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.SessionRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.service.EkycMetricsRecorder;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.session.EkycSessionService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Facade tương thích 100% với Mobile EkycAiRemoteDataSource & ekyc_sdk
 * (/api/v1/ekyc/ai/**) đồng thời bổ sung step OCR (/api/v1/ekyc/sessions/{id}/ocr).
 */
@RestController
@RequiredArgsConstructor
public class EkycCompatibilityController {

    private final EkycOrchestrationService orchestrationService;
    private final AiInferencePort aiInferencePort;
    private final EkycSessionService sessionService;
    private final EkycMetricsRecorder metricsRecorder;
    private final EkycProperties properties;

    @PostMapping("/api/v1/ekyc/ai/session")
    public ResponseEntity<SessionResponse> createSession(
            @Valid @RequestBody(required = false) SessionRequest request,
            @RequestHeader(value = "X-User-Id", required = false) String userId,
            @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
            @RequestHeader(value = "X-Ekyc-Gateway-Key", required = false) String gatewayKey,
            HttpServletRequest servletReq) {
        requireGatewayKey(gatewayKey);
        return ResponseEntity.ok(orchestrationService.createSession(request, userId, deviceId, servletReq.getRemoteAddr()));
    }

    @PostMapping("/api/v1/ekyc/ai/verify")
    public ResponseEntity<VerifyResultResponse> verify(
            @Valid @RequestBody HybridPayloadRequest request,
            @RequestHeader(value = "X-User-Id", required = false) String userId,
            @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
            @RequestHeader(value = "X-Ekyc-Gateway-Key", required = false) String gatewayKey,
            HttpServletRequest servletReq) {
        requireGatewayKey(gatewayKey);
        return ResponseEntity.ok(
                orchestrationService.verifyOnboarding(request, userId, deviceId, servletReq.getRemoteAddr()));
    }

    @PostMapping("/api/v1/ekyc/ai/face-verify")
    public ResponseEntity<VerifyResultResponse> faceVerify(
            @Valid @RequestBody HybridPayloadRequest request,
            @RequestHeader(value = "X-User-Id", required = false) String userId,
            @RequestHeader(value = "X-Device-Id", required = false) String deviceId,
            @RequestHeader(value = "X-Ekyc-Gateway-Key", required = false) String gatewayKey,
            HttpServletRequest servletReq) {
        requireGatewayKey(gatewayKey);
        return ResponseEntity.ok(
                orchestrationService.verifyFaceTransaction(request, userId, deviceId, servletReq.getRemoteAddr()));
    }

    @PostMapping("/api/v1/ekyc/sessions/{sessionId}/ocr")
    public ResponseEntity<AiInferencePort.OcrResult> ocrStep(
            @PathVariable String sessionId,
            @RequestBody Map<String, String> body,
            @RequestHeader("X-User-Id") String userId,
            @RequestHeader(value = "X-Ekyc-Gateway-Key", required = false) String gatewayKey,
            HttpServletRequest servletReq) {
        requireGatewayKey(gatewayKey);
        byte[] front = decodeB64(body.get("frontImageBase64"));
        byte[] back = decodeB64(body.get("backImageBase64"));
        return ResponseEntity.ok(
                orchestrationService.runOcrStep(sessionId, userId, front, back, servletReq.getRemoteAddr()));
    }

    @GetMapping("/api/v1/ekyc/ai/health")
    public ResponseEntity<Map<String, Object>> health() {
        AiInferencePort.HealthStatus aiHealth = aiInferencePort.health();
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("service", "ekyc-service");
        out.put("status", "UP");
        out.put("redisBacked", sessionService.isRedisHealthy());
        out.put("aiStatus", aiHealth.status());
        out.put("provider", aiHealth.executionProvider());
        out.put("loadedModels", aiHealth.loadedModels());
        out.put("faceMatchThreshold", properties.getFaceMatchThreshold());
        out.put("sessionTtlSeconds", properties.getSessionTtlSeconds());
        out.put("cameraAttestationStrict", properties.getCamera().getAttestation().isStrictMode());
        out.put("nfcCscaStrict", properties.getNfc().getCsca().isStrictMode());
        return ResponseEntity.ok(out);
    }

    @GetMapping("/api/v1/ekyc/ai/metrics")
    public ResponseEntity<Map<String, Object>> metrics(
            @RequestHeader(value = "X-Ekyc-Gateway-Key", required = false) String gatewayKey) {
        requireGatewayKey(gatewayKey);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("service", "ekyc-service");
        out.putAll(metricsRecorder.snapshot());
        return ResponseEntity.ok(out);
    }

    private void requireGatewayKey(String suppliedKey) {
        if (!properties.isRequireAuthHeader()) {
            return;
        }
        String expected = properties.getInternalApiKey();
        if (expected == null || expected.length() < 32 || suppliedKey == null
                || !MessageDigest.isEqual(
                        expected.getBytes(StandardCharsets.UTF_8),
                        suppliedKey.getBytes(StandardCharsets.UTF_8))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Yêu cầu xác thực từ API Gateway");
        }
    }

    private static byte[] decodeB64(String b64) {
        if (b64 == null || b64.isBlank()) return null;
        return Base64.getDecoder().decode(b64.replaceAll("\\s+", ""));
    }
}
