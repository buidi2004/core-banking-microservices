package com.fintech.ekyc;

import com.fintech.ekyc.client.IdentitySyncClient;
import com.fintech.ekyc.domain.entity.EkycApplicationEntity;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.dto.KycNfcSyncRequest;
import com.fintech.ekyc.dto.KycResponse;
import com.fintech.ekyc.grpc.AiInferencePort;
import com.fintech.ekyc.service.EkycConflictException;
import com.fintech.ekyc.service.EkycOrchestrationService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.amqp.rabbit.core.RabbitTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@SpringBootTest
@ActiveProfiles("test")
class EkycNfcSyncTest {

    @Autowired
    private EkycOrchestrationService orchestrationService;
    @Autowired
    private EkycApplicationRepository applicationRepository;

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

    private static final String SAMPLE_JPEG_B64 = Base64.getEncoder()
            .encodeToString("fake-jpeg-bytes-for-test".getBytes(StandardCharsets.UTF_8));

    @BeforeEach
    void setup() {
        reset(identitySyncClient);
        applicationRepository.deleteAll();
    }

    @Test
    void syncNfcDraft_persistsChipCapturedWithImagesAndSyncsProfileWithoutVerifying() {
        String userId = "user-nfc-" + UUID.randomUUID();
        KycNfcSyncRequest req = KycNfcSyncRequest.builder()
                .documentNumber("087205019999")
                .chipPhotoBase64("data:image/jpeg;base64," + SAMPLE_JPEG_B64)
                .frontImageBase64(SAMPLE_JPEG_B64)
                .backImageBase64(SAMPLE_JPEG_B64)
                .nfcData(Map.of(
                        "source", "NFC_CHIP",
                        "fullName", "NGUYEN THANH NAM",
                        "dateOfBirth", "06/10/2005",
                        "gender", "Nam",
                        "placeOfResidence", "Hiep Hung"
                ))
                .build();

        KycResponse resp = orchestrationService.syncNfcDraft(userId, req, "127.0.0.1");

        assertEquals("CHIP_CAPTURED", resp.getVerificationStatus());
        assertEquals("PENDING_BIOMETRIC", resp.getDecision());
        assertEquals("UNVERIFIED", resp.getCurrentKycTier());
        assertEquals("087205019999", resp.getDocumentNumber());
        assertEquals(SAMPLE_JPEG_B64, resp.getChipPhotoBase64());
        assertNotNull(resp.getOcrExtractedData());
        assertEquals("NGUYEN THANH NAM", resp.getOcrExtractedData().get("fullName"));

        // Phải đồng bộ profile với kycTier = null (KHÔNG nâng cấp VERIFIED khi chưa đối soát mặt)
        verify(identitySyncClient, times(1))
                .syncKycOutcome(eq(userId), isNull(), eq("087205019999"), anyMap());

        // Cán bộ không được duyệt APPROVED cho hồ sơ CHIP_CAPTURED chưa xác thực khuôn mặt
        ResponseStatusException reviewEx = assertThrows(
                ResponseStatusException.class,
                () -> orchestrationService.reviewKyc(resp.getId(), "APPROVED", "try approve", "mgr-1", "127.0.0.1"));
        assertEquals(422, reviewEx.getStatusCode().value());

        // Ảnh chip/front/back đều đọc được qua getKycImageBytes; selfie vẫn 404
        assertArrayEquals("fake-jpeg-bytes-for-test".getBytes(StandardCharsets.UTF_8),
                orchestrationService.getKycImageBytes(userId, "chip", "mgr-1", "ROLE_MANAGER", "127.0.0.1"));
        assertArrayEquals("fake-jpeg-bytes-for-test".getBytes(StandardCharsets.UTF_8),
                orchestrationService.getKycImageBytes(userId, "front", "mgr-1", "ROLE_MANAGER", "127.0.0.1"));
        ResponseStatusException selfieEx = assertThrows(
                ResponseStatusException.class,
                () -> orchestrationService.getKycImageBytes(userId, "selfie", "mgr-1", "ROLE_MANAGER", "127.0.0.1"));
        assertEquals(404, selfieEx.getStatusCode().value());
    }

    @Test
    void syncNfcDraft_doesNotDowngradeApprovedApplication() {
        String userId = "user-approved-" + UUID.randomUUID();
        applicationRepository.save(EkycApplicationEntity.builder()
                .id(UUID.randomUUID().toString())
                .userId(userId)
                .documentType("CHIP_ID_CARD")
                .documentNumber("087205018888")
                .frontImageUrl("/api/v1/kyc/images/front")
                .faceImageUrl("/api/v1/kyc/images/selfie")
                .verificationStatus("APPROVED")
                .decision("APPROVED")
                .livenessScore(0.95)
                .faceSimilarity(0.88)
                .build());

        KycResponse resp = orchestrationService.syncNfcDraft(
                userId,
                KycNfcSyncRequest.builder()
                        .documentNumber("087205018888")
                        .chipPhotoBase64(SAMPLE_JPEG_B64)
                        .build(),
                "127.0.0.1");

        assertEquals("APPROVED", resp.getVerificationStatus());
        assertEquals("VERIFIED", resp.getCurrentKycTier());
    }

    @Test
    void syncNfcDraft_rejectsDuplicateDocumentNumberAcrossUsers() {
        applicationRepository.save(EkycApplicationEntity.builder()
                .id(UUID.randomUUID().toString())
                .userId("other-user")
                .documentType("CHIP_ID_CARD")
                .documentNumber("087205017777")
                .frontImageUrl("x")
                .faceImageUrl("y")
                .verificationStatus("APPROVED")
                .build());

        assertThrows(
                EkycConflictException.class,
                () -> orchestrationService.syncNfcDraft(
                        "new-user",
                        KycNfcSyncRequest.builder().documentNumber("087205017777").build(),
                        "127.0.0.1"));
    }
}
