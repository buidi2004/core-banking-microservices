package com.fintech.identity.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.domain.entity.UserBiometricTemplateEntity;
import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserKycEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.dto.KycAutoApproveRequest;
import com.fintech.identity.dto.KycManualReviewRequest;
import com.fintech.identity.dto.KycResponse;
import com.fintech.identity.dto.KycSubmitRequest;
import com.fintech.identity.repository.UserBiometricTemplateRepository;
import com.fintech.identity.repository.UserKycRepository;
import com.fintech.identity.repository.UserProfileRepository;
import com.fintech.identity.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class KycService {

    private static final double MIN_REVIEW_APPROVAL_LIVENESS = 0.60;

    private final UserKycRepository userKycRepository;
    private final UserRepository userRepository;
    private final UserProfileRepository userProfileRepository;
    private final UserBiometricTemplateRepository biometricTemplateRepository;
    private final ObjectMapper objectMapper;

    @Transactional
    public KycResponse submitKyc(String userId, KycSubmitRequest request) {
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        // Lưu hồ sơ eKYC mới
        String kycId = UUID.randomUUID().toString();
        UserKycEntity kyc = UserKycEntity.builder()
                .id(kycId)
                .userId(userId)
                .documentType(request.getDocumentType())
                .documentNumber(request.getDocumentNumber())
                .frontImageUrl(request.getFrontImageUrl())
                .backImageUrl(request.getBackImageUrl())
                .faceImageUrl(request.getFaceImageUrl())
                .verificationStatus("PENDING")
                .build();
        userKycRepository.save(kyc);

        // Đồng bộ số CCCD/CMND vào UserProfile
        UserProfileEntity profile = userProfileRepository.findByUserId(userId)
                .orElseGet(() -> UserProfileEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .build());
        profile.setIdentityCardNumber(request.getDocumentNumber());
        if (request.getIssuedDate() != null) profile.setIdentityCardIssuedDate(request.getIssuedDate());
        if (request.getIssuedPlace() != null) profile.setIdentityCardIssuedPlace(request.getIssuedPlace());
        userProfileRepository.save(profile);

        log.info("Người dùng userId={} đã gửi hồ sơ eKYC (kycId={}, status=PENDING)", userId, kycId);

        return mapToResponse(kyc, user.getKycTier());
    }

    @Transactional(readOnly = true)
    public KycResponse getKycStatus(String userId) {
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        UserKycEntity kyc = userKycRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .orElse(null);

        if (kyc == null) {
            return KycResponse.builder()
                    .userId(userId)
                    .verificationStatus("NOT_SUBMITTED")
                    .currentKycTier(user.getKycTier())
                    .build();
        }

        return mapToResponse(kyc, user.getKycTier());
    }

    @Transactional(readOnly = true)
    public List<KycResponse> getPendingKycs() {
        return userKycRepository.findByVerificationStatus("PENDING").stream()
                .map(kyc -> {
                    UserEntity user = userRepository.findById(kyc.getUserId()).orElse(null);
                    String tier = user != null ? user.getKycTier() : "UNVERIFIED";
                    return mapToResponse(kyc, tier);
                })
                .toList();
    }

    @Transactional
    public KycResponse reviewKyc(String kycId, String status, String reason, String verifiedBy) {
        UserKycEntity kyc = userKycRepository.findById(kycId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy hồ sơ eKYC ID: " + kycId));

        kyc.setVerificationStatus(status);
        kyc.setRejectReason(reason);
        kyc.setVerifiedBy(verifiedBy);
        kyc.setVerifiedAt(Instant.now());
        userKycRepository.save(kyc);

        UserEntity user = userRepository.findById(kyc.getUserId())
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy user: " + kyc.getUserId()));

        if ("APPROVED".equalsIgnoreCase(status)) {
            if (kyc.getLivenessScore() != null && kyc.getLivenessScore() < MIN_REVIEW_APPROVAL_LIVENESS) {
                throw new ResponseStatusException(
                        HttpStatus.UNPROCESSABLE_ENTITY,
                        "Điểm liveness dưới ngưỡng tối thiểu (" + MIN_REVIEW_APPROVAL_LIVENESS + "), không thể phê duyệt"
                );
            }
            user.setKycTier("VERIFIED");
            userRepository.save(user);
            log.info("eKYC đã được phê duyệt! Nâng cấp userId={} lên kycTier=VERIFIED", user.getId());
        } else if ("REJECTED".equalsIgnoreCase(status)) {
            log.warn("eKYC bị từ chối cho userId={}, lý do: {}", user.getId(), reason);
        }

        return mapToResponse(kyc, user.getKycTier());
    }

    @Transactional
    public KycResponse autoApproveKyc(KycAutoApproveRequest request) {
        String userId = request.getUserId();
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        UserKycEntity kyc = userKycRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .orElseGet(() -> UserKycEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .documentType("CHIP_ID_CARD")
                        .documentNumber(request.getDocumentNumber() != null ? request.getDocumentNumber() : "NFC_VERIFIED")
                        .frontImageUrl("NFC_DG2_CHIP_PHOTO")
                        .faceImageUrl("BIOMETRIC_LIVENESS_SELFIE")
                        .build());

        String reviewer = request.getVerifiedBy() != null ? request.getVerifiedBy() : "AI_EKYC_PIPELINE";
        String note = String.format("Duyệt tự động bởi AI eKYC Pipeline (Liveness: %.2f, Sim: %.2f, Session: %s)",
                request.getLivenessScore() != null ? request.getLivenessScore() : 1.0,
                request.getSimilarity() != null ? request.getSimilarity() : 1.0,
                request.getSessionId() != null ? request.getSessionId() : "N/A");

        kyc.setVerificationStatus("APPROVED");
        kyc.setDecision("APPROVED");
        kyc.setLivenessScore(request.getLivenessScore());
        kyc.setFaceSimilarity(request.getSimilarity());
        kyc.setEkycSessionId(request.getSessionId());
        kyc.setRejectReason(note);
        kyc.setVerifiedBy(reviewer);
        kyc.setVerifiedAt(Instant.now());
        if (request.getDocumentNumber() != null) {
            kyc.setDocumentNumber(request.getDocumentNumber());
            // Đồng bộ số CCCD vào UserProfile khi duyệt tự động qua AI
            if (!"NFC_VERIFIED".equals(request.getDocumentNumber())) {
                UserProfileEntity profile = userProfileRepository.findByUserId(userId)
                        .orElseGet(() -> UserProfileEntity.builder()
                                .id(UUID.randomUUID().toString())
                                .userId(userId)
                                .build());
                profile.setIdentityCardNumber(request.getDocumentNumber());
                userProfileRepository.save(profile);
            }
        }
        userKycRepository.save(kyc);

        if (request.getFaceEmbedding() != null && !request.getFaceEmbedding().isEmpty()) {
            saveBiometricTemplate(userId, request.getFaceEmbedding(), request.getSessionId());
        }

        user.setKycTier("VERIFIED");
        userRepository.save(user);
        log.info("eKYC tự động phê duyệt thành công qua AI Pipeline cho userId={} (Session: {})", userId, request.getSessionId());

        return mapToResponse(kyc, user.getKycTier());
    }

    @Transactional
    public KycResponse recordManualReviewKyc(KycManualReviewRequest request) {
        String userId = request.getUserId();
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        UserKycEntity kyc = userKycRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .filter(existing -> "PENDING".equalsIgnoreCase(existing.getVerificationStatus()))
                .orElseGet(() -> UserKycEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .documentType("CHIP_ID_CARD")
                        .documentNumber(request.getDocumentNumber() != null ? request.getDocumentNumber() : "NFC_PENDING")
                        .frontImageUrl("NFC_DG2_CHIP_PHOTO")
                        .faceImageUrl("BIOMETRIC_LIVENESS_SELFIE")
                        .build());

        kyc.setVerificationStatus("PENDING");
        kyc.setDecision("MANUAL_REVIEW");
        kyc.setLivenessScore(request.getLivenessScore());
        kyc.setFaceSimilarity(request.getSimilarity());
        kyc.setEkycSessionId(request.getSessionId());
        kyc.setRejectReason(request.getReason() != null
                ? request.getReason()
                : String.format("Chờ hậu kiểm (Liveness: %.2f, Sim: %.2f)",
                        request.getLivenessScore() != null ? request.getLivenessScore() : 0.0,
                        request.getSimilarity() != null ? request.getSimilarity() : 0.0));
        if (request.getDocumentNumber() != null) {
            kyc.setDocumentNumber(request.getDocumentNumber());
        }
        userKycRepository.save(kyc);
        if (request.getFaceEmbedding() != null && !request.getFaceEmbedding().isEmpty()) {
            saveBiometricTemplate(userId, request.getFaceEmbedding(), request.getSessionId());
        }
        log.info("eKYC chuyển hậu kiểm PENDING cho userId={} (Session: {})", userId, request.getSessionId());

        return mapToResponse(kyc, user.getKycTier());
    }

    @Transactional(readOnly = true)
    public Map<String, Object> getBiometricTemplate(String userId) {
        UserBiometricTemplateEntity entity = biometricTemplateRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(
                        HttpStatus.NOT_FOUND, "Chưa có dữ liệu khuôn mặt gốc cho userId: " + userId));
        try {
            List<Double> embedding = objectMapper.readValue(
                    entity.getEmbeddingJson(), new TypeReference<>() {});
            return Map.of(
                    "userId", entity.getUserId(),
                    "modelVersion", entity.getModelVersion(),
                    "sourceSessionId", entity.getSourceSessionId() != null ? entity.getSourceSessionId() : "",
                    "embedding", embedding
            );
        } catch (Exception e) {
            throw new IllegalStateException("Lỗi giải mã vector khuôn mặt đã lưu", e);
        }
    }

    private void saveBiometricTemplate(String userId, List<Double> faceEmbedding, String sessionId) {
        try {
            String json = objectMapper.writeValueAsString(faceEmbedding);
            UserBiometricTemplateEntity entity = biometricTemplateRepository.findById(userId)
                    .orElseGet(() -> UserBiometricTemplateEntity.builder()
                            .userId(userId)
                            .build());
            entity.setEmbeddingJson(json);
            entity.setSourceSessionId(sessionId);
            biometricTemplateRepository.save(entity);
        } catch (Exception e) {
            throw new IllegalStateException("Không thể lưu vector khuôn mặt cho userId=" + userId, e);
        }
    }

    private KycResponse mapToResponse(UserKycEntity kyc, String currentKycTier) {
        return KycResponse.builder()
                .id(kyc.getId())
                .userId(kyc.getUserId())
                .documentType(kyc.getDocumentType())
                .documentNumber(kyc.getDocumentNumber())
                .frontImageUrl(kyc.getFrontImageUrl())
                .backImageUrl(kyc.getBackImageUrl())
                .faceImageUrl(kyc.getFaceImageUrl())
                .verificationStatus(kyc.getVerificationStatus())
                .rejectReason(kyc.getRejectReason())
                .currentKycTier(currentKycTier)
                .livenessScore(kyc.getLivenessScore())
                .faceSimilarity(kyc.getFaceSimilarity())
                .ekycSessionId(kyc.getEkycSessionId())
                .decision(kyc.getDecision())
                .createdAt(kyc.getCreatedAt())
                .verifiedAt(kyc.getVerifiedAt())
                .build();
    }
}
