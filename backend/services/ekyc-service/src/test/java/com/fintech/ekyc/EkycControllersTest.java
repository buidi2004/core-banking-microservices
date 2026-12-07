package com.fintech.ekyc;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.controller.EkycCompatibilityController;
import com.fintech.ekyc.controller.KycWorkflowController;
import com.fintech.ekyc.dto.HybridPayloadRequest;
import com.fintech.ekyc.dto.KycResponse;
import com.fintech.ekyc.dto.KycSubmitRequest;
import com.fintech.ekyc.dto.SessionResponse;
import com.fintech.ekyc.dto.VerifyResultResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.service.EkycConflictException;
import com.fintech.ekyc.service.EkycMetricsRecorder;
import com.fintech.ekyc.service.EkycOrchestrationService;
import com.fintech.ekyc.session.EkycRateLimitException;
import com.fintech.ekyc.session.EkycSessionService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(
        controllers = {EkycCompatibilityController.class, KycWorkflowController.class},
        properties = {
                "ekyc.require-auth-header=true",
                "ekyc.internal-api-key=0123456789abcdef0123456789abcdef"
        }
)
@Import(EkycMetricsRecorder.class)
@EnableConfigurationProperties(EkycProperties.class)
class EkycControllersTest {

    private static final String GATEWAY_KEY = "0123456789abcdef0123456789abcdef";

    @Autowired
    private MockMvc mockMvc;
    @Autowired
    private ObjectMapper objectMapper;
    @Autowired
    private EkycMetricsRecorder metricsRecorder;

    @MockBean
    private EkycOrchestrationService orchestrationService;
    @MockBean
    private AiInferencePort aiInferencePort;
    @MockBean
    private EkycSessionService sessionService;

    @Test
    void sessionRequiresGatewayKey_and_returnsSessionWhenAuthorized() throws Exception {
        mockMvc.perform(post("/api/v1/ekyc/ai/session")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"purpose\":\"EKYC_ONBOARDING\"}"))
                .andExpect(status().isUnauthorized());

        when(orchestrationService.createSession(any(), eq("user-123"), any(), any()))
                .thenReturn(SessionResponse.builder()
                        .sessionId("sess-1")
                        .nonce("nonce-1")
                        .ttlSeconds(900)
                        .challenges(List.of("blink", "smile"))
                        .build());

        mockMvc.perform(post("/api/v1/ekyc/ai/session")
                        .header("X-Ekyc-Gateway-Key", GATEWAY_KEY)
                        .header("X-User-Id", "user-123")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"purpose\":\"EKYC_ONBOARDING\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sessionId").value("sess-1"))
                .andExpect(jsonPath("$.challenges[0]").value("blink"));
    }

    @Test
    void verifyReturns429WithRetryAfterOnRateLimit() throws Exception {
        when(orchestrationService.verifyOnboarding(any(), eq("user-123"), any(), any()))
                .thenThrow(new EkycRateLimitException(8));

        HybridPayloadRequest req = HybridPayloadRequest.builder()
                .sessionId("sess-1")
                .nonce("nonce-1")
                .wrappedKey("abc")
                .nonceB64("def")
                .ciphertext("ghi")
                .build();

        mockMvc.perform(post("/api/v1/ekyc/ai/verify")
                        .header("X-Ekyc-Gateway-Key", GATEWAY_KEY)
                        .header("X-User-Id", "user-123")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().string("Retry-After", "8"));
    }

    @Test
    void kycStatusAndImagesRouteThroughEkycService() throws Exception {
        when(orchestrationService.getKycStatus("user-123"))
                .thenReturn(KycResponse.builder()
                        .id("kyc-1")
                        .userId("user-123")
                        .verificationStatus("APPROVED")
                        .currentKycTier("VERIFIED")
                        .build());

        mockMvc.perform(get("/api/v1/kyc/status")
                        .header("X-User-Id", "user-123"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verificationStatus").value("APPROVED"));

        when(orchestrationService.getKycImageBytes(eq("owner-99"), eq("front"), eq("mgr-1"), eq("ROLE_MANAGER"), any()))
                .thenReturn("jpeg-bytes".getBytes());

        mockMvc.perform(get("/api/v1/kyc/images/front")
                        .header("X-User-Id", "mgr-1")
                        .header("X-User-Role", "ROLE_MANAGER")
                        .param("ownerId", "owner-99"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Type", "image/jpeg"));
    }

    @Test
    void healthReportsLoadedAiModels() throws Exception {
        when(sessionService.isRedisHealthy()).thenReturn(true);
        when(aiInferencePort.health()).thenReturn(new AiInferencePort.HealthStatus(
                "ai-inference-service", "SERVING", "CUDAExecutionProvider",
                List.of(new AiInferencePort.ModelVersionMeta("liveness", "minifasnet_v2.onnx", "minifasnet-v2+pad-l2@1.0.0", "d7b3", "CUDA"))
        ));

        mockMvc.perform(get("/api/v1/ekyc/ai/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.service").value("ekyc-service"))
                .andExpect(jsonPath("$.aiStatus").value("SERVING"))
                .andExpect(jsonPath("$.loadedModels[0].modelVersion").value("minifasnet-v2+pad-l2@1.0.0"));
    }

    @Test
    void sessionAllowsMissingOrEmptyBody_and_metricsRequiresGatewayKeyWithoutPii() throws Exception {
        when(orchestrationService.createSession(isNull(), eq("user-123"), any(), any()))
                .thenReturn(SessionResponse.builder()
                        .sessionId("sess-empty")
                        .nonce("nonce-empty")
                        .ttlSeconds(900)
                        .challenges(List.of("blink", "smile"))
                        .build());

        mockMvc.perform(post("/api/v1/ekyc/ai/session")
                        .header("X-Ekyc-Gateway-Key", GATEWAY_KEY)
                        .header("X-User-Id", "user-123"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sessionId").value("sess-empty"));

        mockMvc.perform(get("/api/v1/ekyc/ai/metrics"))
                .andExpect(status().isUnauthorized());

        metricsRecorder.recordVerify("APPROVED", 450, null, true);

        mockMvc.perform(get("/api/v1/ekyc/ai/metrics")
                        .header("X-Ekyc-Gateway-Key", GATEWAY_KEY))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.service").value("ekyc-service"))
                .andExpect(jsonPath("$.decisions.autoApproved").value(1))
                .andExpect(jsonPath("$.latencyMs.slaTargetMs").value(1500))
                .andExpect(content().string(not(containsString("similarity"))))
                .andExpect(content().string(not(containsString("livenessScore"))));
    }

    @Test
    void submitKycConflictReturns409DataConflict() throws Exception {
        when(orchestrationService.submitKyc(eq("user-123"), any(), any()))
                .thenThrow(new EkycConflictException("Số CCCD đã được đăng ký bởi tài khoản khác"));

        KycSubmitRequest req = KycSubmitRequest.builder()
                .documentType("ID_CARD")
                .documentNumber("079095001234")
                .frontImageUrl("https://cdn.local/front.jpg")
                .faceImageUrl("https://cdn.local/selfie.jpg")
                .build();

        mockMvc.perform(post("/api/v1/kyc/submit")
                        .header("X-User-Id", "user-123")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.error").value("DATA_CONFLICT"))
                .andExpect(jsonPath("$.success").value(false));

        when(orchestrationService.getKycImageBytes(eq("owner-admin-1"), eq("chip"), eq("admin-1"), any(), any()))
                .thenReturn("chip-bytes".getBytes());

        mockMvc.perform(get("/api/v1/kyc/images/chip")
                        .header("X-User-Id", "admin-1")
                        .header("X-User-Roles", "ROLE_TELLER,ROLE_ADMIN")
                        .param("ownerId", "owner-admin-1"))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Type", "image/jpeg"));
    }

    @Test
    void staffCanQueryCustomerStatusAndApplicationsList_whileCustomerBlocked() throws Exception {
        when(orchestrationService.getKycStatus("cust-99"))
                .thenReturn(KycResponse.builder()
                        .id("kyc-99")
                        .userId("cust-99")
                        .verificationStatus("APPROVED")
                        .currentKycTier("VERIFIED")
                        .livenessScore(0.99)
                        .faceSimilarity(0.65)
                        .build());
        when(orchestrationService.getKycApplications("APPROVED"))
                .thenReturn(List.of(KycResponse.builder()
                        .id("kyc-99")
                        .userId("cust-99")
                        .verificationStatus("APPROVED")
                        .currentKycTier("VERIFIED")
                        .build()));

        mockMvc.perform(get("/api/v1/kyc/status")
                        .header("X-User-Id", "teller-1")
                        .header("X-User-Role", "ROLE_TELLER")
                        .param("ownerId", "cust-99"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.userId").value("cust-99"))
                .andExpect(jsonPath("$.data.livenessScore").value(0.99));

        mockMvc.perform(get("/api/v1/kyc/applications")
                        .header("X-User-Id", "teller-1")
                        .header("X-User-Role", "ROLE_TELLER")
                        .param("status", "APPROVED"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value("kyc-99"));

        mockMvc.perform(get("/api/v1/kyc/applications")
                        .header("X-User-Id", "user-123")
                        .header("X-User-Role", "ROLE_USER"))
                .andExpect(status().isForbidden());
    }

    @Test
    void kycStatusWithIncludeChipPhotoFalseSkipsChipFetch() throws Exception {
        when(orchestrationService.getKycStatus("user-fast", false))
                .thenReturn(KycResponse.builder()
                        .id("kyc-fast")
                        .userId("user-fast")
                        .verificationStatus("APPROVED")
                        .currentKycTier("VERIFIED")
                        .build());

        mockMvc.perform(get("/api/v1/kyc/status")
                        .header("X-User-Id", "user-fast")
                        .param("includeChipPhoto", "false"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verificationStatus").value("APPROVED"))
                .andExpect(jsonPath("$.data.chipPhotoBase64").doesNotExist());

        verify(orchestrationService).getKycStatus("user-fast", false);
        verify(orchestrationService, never()).getKycStatus("user-fast");
    }

    @Test
    void ocrStepRequiresGatewayKeyWhenAuthHeaderRequired() throws Exception {
        mockMvc.perform(post("/api/v1/ekyc/sessions/sess-ocr-1/ocr")
                        .header("X-User-Id", "user-123")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"frontImageBase64\":\"ZmFrZQ==\"}"))
                .andExpect(status().isUnauthorized());
    }
}
