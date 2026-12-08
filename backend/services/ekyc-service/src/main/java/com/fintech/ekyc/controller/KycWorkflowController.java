package com.fintech.ekyc.controller;

import com.fintech.ekyc.dto.ApiResponse;
import com.fintech.ekyc.dto.KycNfcSyncRequest;
import com.fintech.ekyc.dto.KycResponse;
import com.fintech.ekyc.dto.KycSubmitRequest;
import com.fintech.ekyc.service.EkycOrchestrationService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

/**
 * Controller nghiệp vụ eKYC (/api/v1/kyc/**) — chuyển quyền sở hữu từ identity-service sang ekyc-service.
 */
@RestController
@RequestMapping("/api/v1/kyc")
@RequiredArgsConstructor
public class KycWorkflowController {

    private final EkycOrchestrationService orchestrationService;

    @PostMapping("/submit")
    public ResponseEntity<ApiResponse<KycResponse>> submitKyc(
            @RequestHeader("X-User-Id") String userId,
            @Valid @RequestBody KycSubmitRequest request,
            HttpServletRequest servletReq) {
        KycResponse response = orchestrationService.submitKyc(userId, request, servletReq.getRemoteAddr());
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok(response, "Gửi hồ sơ eKYC thành công, vui lòng chờ duyệt"));
    }

    @PostMapping("/nfc-sync")
    public ResponseEntity<ApiResponse<KycResponse>> syncNfcChip(
            @RequestHeader("X-User-Id") String userId,
            @RequestBody KycNfcSyncRequest request,
            HttpServletRequest servletReq) {
        KycResponse response = orchestrationService.syncNfcDraft(userId, request, servletReq.getRemoteAddr());
        return ResponseEntity.ok(ApiResponse.ok(response, "Đã đồng bộ dữ liệu chip CCCD lên hệ thống"));
    }

    @GetMapping("/status")
    public ResponseEntity<ApiResponse<KycResponse>> getKycStatus(
            @RequestHeader("X-User-Id") String userId,
            @RequestHeader(value = "X-User-Role", required = false) String userRole,
            @RequestHeader(value = "X-User-Roles", required = false) String userRoles,
            @RequestParam(value = "ownerId", required = false) String ownerId,
            @RequestParam(value = "includeChipPhoto", required = false) Boolean includeChipPhoto) {
        String effectiveUserId = userId;
        if (ownerId != null && !ownerId.isBlank()) {
            if (!isStaffViewer(userRole, userRoles)) {
                throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Không có quyền xem hồ sơ eKYC của khách hàng khác");
            }
            effectiveUserId = ownerId.trim();
        }
        KycResponse response = Boolean.FALSE.equals(includeChipPhoto)
                ? orchestrationService.getKycStatus(effectiveUserId, false)
                : orchestrationService.getKycStatus(effectiveUserId);
        return ResponseEntity.ok(ApiResponse.ok(response));
    }

    @GetMapping("/images/{imageType}")
    public ResponseEntity<byte[]> getKycImage(
            @RequestHeader("X-User-Id") String userId,
            @RequestHeader(value = "X-User-Role", required = false) String userRole,
            @RequestHeader(value = "X-User-Roles", required = false) String userRoles,
            @RequestParam(value = "ownerId", required = false) String ownerId,
            @PathVariable String imageType,
            HttpServletRequest servletReq) {
        String effectiveUserId = userId;
        if (ownerId != null && !ownerId.isBlank() && isStaffViewer(userRole, userRoles)) {
            effectiveUserId = ownerId.trim();
        }
        byte[] bytes = orchestrationService.getKycImageBytes(
                effectiveUserId, imageType, userId, userRole, servletReq.getRemoteAddr());
        return ResponseEntity.ok()
                .header("Content-Type", "image/jpeg")
                .header("Cache-Control", "private, no-cache")
                .body(bytes);
    }

    private static boolean isStaffViewer(String userRole, String userRoles) {
        String combined = ((userRole != null ? userRole : "") + "," + (userRoles != null ? userRoles : "")).toUpperCase();
        return combined.contains("ROLE_MANAGER")
                || combined.contains("ROLE_ADMIN")
                || combined.contains("ROLE_TELLER");
    }

    @GetMapping("/applications")
    public ResponseEntity<ApiResponse<List<KycResponse>>> getKycApplications(
            @RequestHeader(value = "X-User-Role", required = false) String userRole,
            @RequestHeader(value = "X-User-Roles", required = false) String userRoles,
            @RequestParam(value = "status", required = false, defaultValue = "ALL") String status) {
        if (!isStaffViewer(userRole, userRoles)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Chỉ nhân viên ngân hàng mới được xem danh sách hồ sơ eKYC");
        }
        return ResponseEntity.ok(ApiResponse.ok(
                orchestrationService.getKycApplications(status), "Lấy danh sách hồ sơ eKYC thành công"));
    }

    @GetMapping("/pending")
    public ResponseEntity<ApiResponse<List<KycResponse>>> getPendingKycs() {
        return ResponseEntity.ok(ApiResponse.ok(
                orchestrationService.getPendingKycs(), "Lấy danh sách hồ sơ eKYC chờ duyệt thành công"));
    }

    @PutMapping("/{kycId}/review")
    public ResponseEntity<ApiResponse<KycResponse>> reviewKyc(
            @PathVariable String kycId,
            @RequestParam String status,
            @RequestParam(required = false) String reason,
            @RequestHeader(value = "X-User-Id", required = false) String adminId,
            HttpServletRequest servletReq) {
        KycResponse response = orchestrationService.reviewKyc(kycId, status, reason, adminId, servletReq.getRemoteAddr());
        return ResponseEntity.ok(ApiResponse.ok(response, "Đã cập nhật trạng thái duyệt eKYC"));
    }
}
