package com.fintech.identity.service;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fintech.identity.domain.entity.UserBiometricTemplateEntity;
import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserKycEntity;
import com.fintech.identity.domain.entity.UserKycImageEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.dto.KycAutoApproveRequest;
import com.fintech.identity.dto.KycManualReviewRequest;
import com.fintech.identity.dto.KycResponse;
import com.fintech.identity.dto.KycSubmitRequest;
import com.fintech.identity.repository.UserBiometricTemplateRepository;
import com.fintech.identity.repository.UserKycImageRepository;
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
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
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
    private final UserKycImageRepository kycImageRepository;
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
        return getKycStatus(userId, true);
    }

    @Transactional(readOnly = true)
    public KycResponse getKycStatus(String userId, boolean includeChipPhoto) {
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

        KycResponse response = mapToResponse(kyc, user.getKycTier());
        if (includeChipPhoto) {
            kycImageRepository.findById(userId).ifPresent(img -> response.setChipPhotoBase64(img.getChipPhotoB64()));
        }
        return response;
    }

    @Transactional(readOnly = true)
    public byte[] getKycImageBytes(String userId, String imageType) {
        UserKycImageEntity img = kycImageRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Chưa có ảnh eKYC cho tài khoản này"));
        String b64 = switch (imageType.toLowerCase()) {
            case "chip" -> img.getChipPhotoB64();
            case "front" -> img.getFrontImageB64() != null ? img.getFrontImageB64() : img.getChipPhotoB64();
            case "back" -> img.getBackImageB64();
            case "selfie" -> img.getSelfieImageB64();
            default -> throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Loại ảnh không hợp lệ: " + imageType);
        };
        if (b64 == null || b64.isBlank()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy ảnh " + imageType);
        }
        try {
            return java.util.Base64.getDecoder().decode(b64.replaceAll("\\s+", ""));
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Dữ liệu ảnh bị hỏng");
        }
    }

    @Transactional(readOnly = true)
    public List<KycResponse> getPendingKycs() {
        return userKycRepository.findByVerificationStatus("PENDING").stream()
                .map(kyc -> {
                    UserEntity user = userRepository.findById(kyc.getUserId()).orElse(null);
                    String tier = user != null ? user.getKycTier() : "UNVERIFIED";
                    KycResponse response = mapToResponse(kyc, tier);
                    // Nhúng ảnh chip CCCD (DG2) để Portal kiểm duyệt hiển thị ngay trong danh sách/modal
                    kycImageRepository.findById(kyc.getUserId())
                            .ifPresent(img -> response.setChipPhotoBase64(img.getChipPhotoB64()));
                    return response;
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

        String realDocNum = resolveRealDocumentNumber(request.getDocumentNumber(), request.getNfcData());
        UserKycEntity kyc = userKycRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .orElseGet(() -> UserKycEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .documentType("CHIP_ID_CARD")
                        .documentNumber(realDocNum != null ? realDocNum : "UNSPECIFIED")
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
        if (realDocNum != null) {
            kyc.setDocumentNumber(realDocNum);
        }
        if (request.getNfcData() != null && !request.getNfcData().isEmpty()) {
            kyc.setOcrExtractedData(serializeNfcData(request.getNfcData()));
        }
        syncProfileAndUserFromKyc(user, realDocNum, request.getNfcData());
        saveKycImages(
                userId,
                kyc,
                request.getChipPhotoBase64(),
                request.getFrontImageBase64(),
                request.getBackImageBase64(),
                request.getSelfieBase64()
        );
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

        String realDocNum = resolveRealDocumentNumber(request.getDocumentNumber(), request.getNfcData());
        UserKycEntity kyc = userKycRepository.findTopByUserIdOrderByCreatedAtDesc(userId)
                .filter(existing -> "PENDING".equalsIgnoreCase(existing.getVerificationStatus()))
                .orElseGet(() -> UserKycEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .documentType("CHIP_ID_CARD")
                        .documentNumber(realDocNum != null ? realDocNum : "UNSPECIFIED")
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
        if (realDocNum != null) {
            kyc.setDocumentNumber(realDocNum);
        }
        if (request.getNfcData() != null && !request.getNfcData().isEmpty()) {
            kyc.setOcrExtractedData(serializeNfcData(request.getNfcData()));
        }
        syncProfileAndUserFromKyc(user, realDocNum, request.getNfcData());
        saveKycImages(
                userId,
                kyc,
                request.getChipPhotoBase64(),
                request.getFrontImageBase64(),
                request.getBackImageBase64(),
                request.getSelfieBase64()
        );
        userKycRepository.save(kyc);
        userRepository.save(user);
        if (request.getFaceEmbedding() != null && !request.getFaceEmbedding().isEmpty()) {
            saveBiometricTemplate(userId, request.getFaceEmbedding(), request.getSessionId());
        }
        log.info("eKYC chuyển hậu kiểm PENDING cho userId={} (Session: {})", userId, request.getSessionId());

        return mapToResponse(kyc, user.getKycTier());
    }

    private static String resolveRealDocumentNumber(String rawDocNum, Map<String, Object> nfcData) {
        String candidate = asNonBlankString(rawDocNum);
        if (candidate != null
                && !"NFC_VERIFIED".equalsIgnoreCase(candidate)
                && !"NFC_PENDING".equalsIgnoreCase(candidate)
                && !"UNSPECIFIED".equalsIgnoreCase(candidate)) {
            return candidate;
        }
        if (nfcData != null) {
            String fromNfc = asNonBlankString(nfcData.get("documentNumber"));
            if (fromNfc != null
                    && !"NFC_VERIFIED".equalsIgnoreCase(fromNfc)
                    && !"NFC_PENDING".equalsIgnoreCase(fromNfc)
                    && !"UNSPECIFIED".equalsIgnoreCase(fromNfc)) {
                return fromNfc;
            }
        }
        return null;
    }

    private void syncProfileAndUserFromKyc(UserEntity user, String rawDocNum, Map<String, Object> nfcData) {
        String docNum = rawDocNum != null ? rawDocNum.trim() : "";
        boolean hasRealDocNum = !docNum.isEmpty()
                && !"NFC_VERIFIED".equals(docNum)
                && !"NFC_PENDING".equals(docNum);

        if (hasRealDocNum) {
            userProfileRepository.findByIdentityCardNumber(docNum).ifPresent(existing -> {
                if (!existing.getUserId().equals(user.getId())) {
                    throw new ResponseStatusException(
                            HttpStatus.CONFLICT,
                            "Số CCCD/CMND đã được liên kết với một tài khoản khác"
                    );
                }
            });
        }

        if (!hasRealDocNum && (nfcData == null || nfcData.isEmpty())) {
            return;
        }

        UserProfileEntity profile = userProfileRepository.findByUserId(user.getId())
                .orElseGet(() -> UserProfileEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(user.getId())
                        .build());

        if (hasRealDocNum) {
            profile.setIdentityCardNumber(docNum);
        }

        if (nfcData != null && !nfcData.isEmpty()) {
            String fullName = asNonBlankString(nfcData.get("fullName"));
            if (fullName != null) {
                user.setFullName(fullName);
            }
            LocalDate dob = parseFlexibleDate(asNonBlankString(nfcData.get("dateOfBirth")));
            if (dob != null) {
                profile.setDateOfBirth(dob);
            }
            String gender = normalizeGender(asNonBlankString(nfcData.get("gender")));
            if (gender != null) {
                profile.setGender(gender);
            }
            String address = asNonBlankString(nfcData.get("placeOfResidence"));
            if (address == null) {
                address = asNonBlankString(nfcData.get("placeOfOrigin"));
            }
            if (address != null) {
                profile.setAddress(address);
            }
            LocalDate issueDate = parseFlexibleDate(asNonBlankString(nfcData.get("issueDate")));
            if (issueDate != null) {
                profile.setIdentityCardIssuedDate(issueDate);
            }
            String issuingAuthority = asNonBlankString(nfcData.get("issuingAuthority"));
            if (issuingAuthority != null) {
                profile.setIdentityCardIssuedPlace(
                        issuingAuthority.length() > 100 ? issuingAuthority.substring(0, 100) : issuingAuthority
                );
            }
        }
        userProfileRepository.save(profile);
    }

    private String serializeNfcData(Map<String, Object> nfcData) {
        try {
            return objectMapper.writeValueAsString(nfcData);
        } catch (Exception e) {
            log.warn("Không thể tuần tự hóa nfcData sang JSON: {}", e.getMessage());
            return null;
        }
    }

    private static String asNonBlankString(Object value) {
        if (value == null) return null;
        String s = String.valueOf(value).trim();
        return s.isEmpty() ? null : s;
    }

    private static LocalDate parseFlexibleDate(String raw) {
        if (raw == null || raw.isBlank()) return null;
        List<DateTimeFormatter> formatters = List.of(
                DateTimeFormatter.ofPattern("dd/MM/yyyy"),
                DateTimeFormatter.ofPattern("dd-MM-yyyy"),
                DateTimeFormatter.ISO_LOCAL_DATE,
                DateTimeFormatter.ofPattern("yyyy/MM/dd")
        );
        for (DateTimeFormatter fmt : formatters) {
            try {
                return LocalDate.parse(raw.trim(), fmt);
            } catch (DateTimeParseException ignored) {
            }
        }
        return null;
    }

    private static String normalizeGender(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String lower = raw.trim().toLowerCase();
        if (lower.equals("nam") || lower.equals("m") || lower.equals("male")) {
            return "MALE";
        }
        if (lower.equals("nữ") || lower.equals("nu") || lower.equals("f") || lower.equals("female")) {
            return "FEMALE";
        }
        return "OTHER";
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

    private void saveKycImages(
            String userId,
            UserKycEntity kyc,
            String chipB64,
            String frontB64,
            String backB64,
            String selfieB64) {
        boolean hasAny = (chipB64 != null && !chipB64.isBlank())
                || (frontB64 != null && !frontB64.isBlank())
                || (backB64 != null && !backB64.isBlank())
                || (selfieB64 != null && !selfieB64.isBlank());
        if (!hasAny) {
            return;
        }
        UserKycImageEntity img = kycImageRepository.findById(userId)
                .orElseGet(() -> UserKycImageEntity.builder().userId(userId).build());
        if (chipB64 != null && !chipB64.isBlank()) img.setChipPhotoB64(chipB64);
        if (frontB64 != null && !frontB64.isBlank()) {
            img.setFrontImageB64(frontB64);
            kyc.setFrontImageUrl("/api/v1/kyc/images/front");
        } else if (chipB64 != null && !chipB64.isBlank()) {
            kyc.setFrontImageUrl("/api/v1/kyc/images/chip");
        }
        if (backB64 != null && !backB64.isBlank()) {
            img.setBackImageB64(backB64);
            kyc.setBackImageUrl("/api/v1/kyc/images/back");
        }
        if (selfieB64 != null && !selfieB64.isBlank()) {
            img.setSelfieImageB64(selfieB64);
            kyc.setFaceImageUrl("/api/v1/kyc/images/selfie");
        }
        kycImageRepository.save(img);
    }

    private KycResponse mapToResponse(UserKycEntity kyc, String currentKycTier) {
        Map<String, Object> ocrMap = null;
        if (kyc.getOcrExtractedData() != null && !kyc.getOcrExtractedData().isBlank()) {
            try {
                ocrMap = objectMapper.readValue(kyc.getOcrExtractedData(), new TypeReference<>() {});
            } catch (Exception e) {
                log.warn("Không thể đọc ocrExtractedData cho kycId={}: {}", kyc.getId(), e.getMessage());
            }
        }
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
                .ocrExtractedData(ocrMap)
                .createdAt(kyc.getCreatedAt())
                .verifiedAt(kyc.getVerifiedAt())
                .build();
    }
}
