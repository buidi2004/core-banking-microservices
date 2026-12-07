package com.fintech.identity.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.dto.KycAutoApproveRequest;
import com.fintech.identity.dto.KycManualReviewRequest;
import com.fintech.identity.dto.KycResponse;
import com.fintech.identity.service.KycService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Map;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = KycController.class,
        properties = "ekyc.internal.api.key=0123456789abcdef0123456789abcdef")
@AutoConfigureMockMvc(addFilters = false)
class KycControllerTest {

    private static final String INTERNAL_KEY = "0123456789abcdef0123456789abcdef";

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @MockBean
    private KycService kycService;

    @Test
    @DisplayName("POST /api/v1/kyc/internal/manual-review: Ghi nhận hồ sơ hậu kiểm hợp lệ")
    void manualReview_Success() throws Exception {
        KycManualReviewRequest req = KycManualReviewRequest.builder()
                .userId("user-001")
                .sessionId("sess-001")
                .livenessScore(0.92)
                .similarity(0.46)
                .documentNumber("079095012345")
                .reason("Ranh giới sinh trắc")
                .build();
        when(kycService.recordManualReviewKyc(any())).thenReturn(KycResponse.builder()
                .id("kyc-001")
                .userId("user-001")
                .verificationStatus("PENDING")
                .decision("MANUAL_REVIEW")
                .currentKycTier("UNVERIFIED")
                .build());

        mockMvc.perform(post("/api/v1/kyc/internal/manual-review")
                        .header("X-Internal-Key", INTERNAL_KEY)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.verificationStatus").value("PENDING"))
                .andExpect(jsonPath("$.data.decision").value("MANUAL_REVIEW"));
    }

    @Test
    @DisplayName("GET /api/v1/kyc/internal/biometric-template/{userId}: Chặn 401 nếu sai X-Internal-Key, 200 nếu hợp lệ")
    void getBiometricTemplate_AuthAndSuccess() throws Exception {
        mockMvc.perform(get("/api/v1/kyc/internal/biometric-template/user-001"))
                .andExpect(status().isUnauthorized());

        when(kycService.getBiometricTemplate("user-001")).thenReturn(Map.of(
                "userId", "user-001",
                "modelVersion", "arcface-w600k-r50",
                "embedding", List.of(0.1, 0.2, 0.3)
        ));

        mockMvc.perform(get("/api/v1/kyc/internal/biometric-template/user-001")
                        .header("X-Internal-Key", INTERNAL_KEY))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.embedding[0]").value(0.1));
    }

    @Test
    @DisplayName("POST /api/v1/kyc/internal/auto-approve: Chấp nhận faceEmbedding từ AI Service")
    void autoApprove_WithEmbedding_Success() throws Exception {
        KycAutoApproveRequest req = KycAutoApproveRequest.builder()
                .userId("user-001")
                .sessionId("sess-001")
                .livenessScore(0.98)
                .similarity(0.87)
                .documentNumber("079095012345")
                .faceEmbedding(List.of(0.5, -0.5))
                .build();
        when(kycService.autoApproveKyc(any())).thenReturn(KycResponse.builder()
                .id("kyc-001")
                .userId("user-001")
                .verificationStatus("APPROVED")
                .currentKycTier("VERIFIED")
                .build());

        mockMvc.perform(post("/api/v1/kyc/internal/auto-approve")
                        .header("X-Internal-Key", INTERNAL_KEY)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(req)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.currentKycTier").value("VERIFIED"));
    }

    @Test
    @DisplayName("GET /api/v1/kyc/status?includeChipPhoto=false: Bỏ qua tải ảnh chip base64")
    void getKycStatus_WithoutChipPhoto() throws Exception {
        when(kycService.getKycStatus("user-001", false)).thenReturn(KycResponse.builder()
                .id("kyc-001")
                .userId("user-001")
                .verificationStatus("APPROVED")
                .currentKycTier("VERIFIED")
                .build());

        mockMvc.perform(get("/api/v1/kyc/status")
                        .header("X-User-Id", "user-001")
                        .param("includeChipPhoto", "false"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.verificationStatus").value("APPROVED"));

        verify(kycService).getKycStatus("user-001", false);
    }
}
