package com.fintech.identity.controller;

import com.fintech.identity.dto.ApiResponse;
import com.fintech.identity.dto.KycAutoApproveRequest;
import com.fintech.identity.dto.KycManualReviewRequest;
import com.fintech.identity.dto.KycResponse;
import com.fintech.identity.dto.KycSubmitRequest;
import com.fintech.identity.service.KycService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Map;

/**
 * Controller xử lý hồ sơ eKYC xác minh danh tính.
 */
@Slf4j
@RestController
@RequestMapping("/api/v1/kyc")
@RequiredArgsConstructor
public class KycController {

    private final KycService kycService;

    @Value("${ekyc.internal.api.key:}")
    private String expectedInternalKey;

    @PostMapping("/submit")
    public ResponseEntity<ApiResponse<KycResponse>> submitKyc(
            @RequestHeader(value = "X-User-Id") String userId,
            @Valid @RequestBody KycSubmitRequest request) {
        log.info("Nhận hồ sơ eKYC từ X-User-Id={}", userId);
        KycResponse response = kycService.submitKyc(userId, request);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok(response, "Gửi hồ sơ eKYC thành công, vui lòng chờ duyệt"));
    }

    @GetMapping("/status")
    public ResponseEntity<ApiResponse<KycResponse>> getKycStatus(
            @RequestHeader(value = "X-User-Id") String userId,
            @RequestParam(value = "includeChipPhoto", required = false) Boolean includeChipPhoto) {
        KycResponse response = Boolean.FALSE.equals(includeChipPhoto)
                ? kycService.getKycStatus(userId, false)
                : kycService.getKycStatus(userId);
        return ResponseEntity.ok(ApiResponse.ok(response));
    }

    @GetMapping("/images/{imageType}")
    public ResponseEntity<byte[]> getKycImage(
            @RequestHeader(value = "X-User-Id") String userId,
            @RequestHeader(value = "X-User-Role", required = false) String userRole,
            @RequestParam(value = "ownerId", required = false) String ownerId,
            @PathVariable String imageType) {
        // Portal kiểm duyệt (Manager/Checker): cho phép xem ảnh eKYC của khách theo ownerId.
        // Mobile app không truyền ownerId -> vẫn xem ảnh của chính người gọi (giữ nguyên hành vi cũ).
        String effectiveUserId = userId;
        if (ownerId != null && !ownerId.isBlank() && "ROLE_MANAGER".equals(userRole)) {
            effectiveUserId = ownerId;
        }
        byte[] bytes = kycService.getKycImageBytes(effectiveUserId, imageType);
        return ResponseEntity.ok()
                .header("Content-Type", "image/jpeg")
                // Ảnh eKYC có thể được nộp lại — không cache dài để portal & mobile luôn thấy ảnh mới
                .header("Cache-Control", "private, no-cache")
                .body(bytes);
    }

    @GetMapping("/pending")
    public ResponseEntity<ApiResponse<List<KycResponse>>> getPendingKycs() {
        List<KycResponse> response = kycService.getPendingKycs();
        return ResponseEntity.ok(ApiResponse.ok(response, "Lấy danh sách hồ sơ eKYC chờ duyệt thành công"));
    }

    @PutMapping("/{kycId}/review")
    public ResponseEntity<ApiResponse<KycResponse>> reviewKyc(
            @PathVariable String kycId,
            @RequestParam String status, // APPROVED hoặc REJECTED
            @RequestParam(required = false) String reason,
            @RequestHeader(value = "X-User-Id", required = false) String adminId) {
        log.info("Admin {} đánh giá hồ sơ eKYC kycId={}: status={}", adminId, kycId, status);
        KycResponse response = kycService.reviewKyc(kycId, status, reason, adminId);
        return ResponseEntity.ok(ApiResponse.ok(response, "Đã cập nhật trạng thái duyệt eKYC"));
    }

    @PostMapping("/internal/auto-approve")
    public ResponseEntity<ApiResponse<KycResponse>> autoApproveKyc(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @Valid @RequestBody KycAutoApproveRequest request) {
        requireInternalKey(internalKey, request.getUserId());
        log.info("Nhận yêu cầu duyệt tự động eKYC từ AI Service cho userId={}", request.getUserId());
        KycResponse response = kycService.autoApproveKyc(request);
        return ResponseEntity.ok(ApiResponse.ok(response, "eKYC đã được AI phê duyệt tự động"));
    }

    @PostMapping("/internal/manual-review")
    public ResponseEntity<ApiResponse<KycResponse>> manualReviewKyc(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @Valid @RequestBody KycManualReviewRequest request) {
        requireInternalKey(internalKey, request.getUserId());
        log.info("Nhận hồ sơ hậu kiểm eKYC từ AI Service cho userId={}", request.getUserId());
        KycResponse response = kycService.recordManualReviewKyc(request);
        return ResponseEntity.ok(ApiResponse.ok(response, "Đã ghi nhận hồ sơ eKYC chờ hậu kiểm"));
    }

    @GetMapping("/internal/biometric-template/{userId}")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getBiometricTemplate(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String userId) {
        requireInternalKey(internalKey, userId);
        return ResponseEntity.ok(ApiResponse.ok(kycService.getBiometricTemplate(userId)));
    }

    private void requireInternalKey(String internalKey, String userId) {
        if (expectedInternalKey == null || expectedInternalKey.length() < 32
                || internalKey == null || !java.security.MessageDigest.isEqual(
                        expectedInternalKey.getBytes(java.nio.charset.StandardCharsets.UTF_8),
                        internalKey.getBytes(java.nio.charset.StandardCharsets.UTF_8))) {
            log.warn("Cảnh báo bảo mật: Truy cập nội bộ eKYC bị từ chối do sai X-Internal-Key (userId={})", userId);
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Khóa nội bộ X-Internal-Key không hợp lệ");
        }
    }
}
