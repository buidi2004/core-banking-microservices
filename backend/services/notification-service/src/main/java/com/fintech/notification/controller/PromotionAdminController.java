package com.fintech.notification.controller;

import com.fintech.notification.dto.ApiResponse;
import com.fintech.notification.dto.BannerCampaignRequest;
import com.fintech.notification.dto.BannerMediaResponse;
import com.fintech.notification.dto.BannerPresetsResponse;
import com.fintech.notification.dto.BannerReorderRequest;
import com.fintech.notification.dto.BannerStatusRequest;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.service.BannerMediaService;
import com.fintech.notification.service.PromotionAdminService;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Locale;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/promotions/admin")
public class PromotionAdminController {

    private final PromotionAdminService promotionAdminService;
    private final BannerMediaService bannerMediaService;

    public PromotionAdminController(
            PromotionAdminService promotionAdminService,
            BannerMediaService bannerMediaService) {
        this.promotionAdminService = promotionAdminService;
        this.bannerMediaService = bannerMediaService;
    }

    @GetMapping("/campaigns")
    public ResponseEntity<ApiResponse<List<Promotion>>> listCampaigns(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @RequestParam(required = false, defaultValue = "NON_DELETED") String status,
            @RequestParam(required = false) String placement,
            @RequestParam(required = false) String search) {
        requireStaffRead(actorId, role, roles);
        return ResponseEntity.ok(ApiResponse.success("Admin campaigns retrieved",
                promotionAdminService.listCampaigns(status, placement, search)));
    }

    @GetMapping("/campaigns/{id}")
    public ResponseEntity<ApiResponse<Promotion>> getCampaign(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @PathVariable UUID id) {
        requireStaffRead(actorId, role, roles);
        return ResponseEntity.ok(ApiResponse.success("Campaign retrieved",
                promotionAdminService.getCampaign(id)));
    }

    @PostMapping("/campaigns")
    public ResponseEntity<ApiResponse<Promotion>> createCampaign(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @Valid @RequestBody BannerCampaignRequest request) {
        requireManagerOrAdmin(actorId, role, roles);
        Promotion created = promotionAdminService.createCampaign(request, actorId);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tạo banner thành công", created));
    }

    @PutMapping("/campaigns/{id}")
    public ResponseEntity<ApiResponse<Promotion>> updateCampaign(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @PathVariable UUID id,
            @Valid @RequestBody BannerCampaignRequest request) {
        requireManagerOrAdmin(actorId, role, roles);
        Promotion updated = promotionAdminService.updateCampaign(id, request, actorId);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật banner thành công", updated));
    }

    @PatchMapping("/campaigns/{id}/status")
    public ResponseEntity<ApiResponse<Promotion>> toggleStatus(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @PathVariable UUID id,
            @Valid @RequestBody BannerStatusRequest request) {
        requireManagerOrAdmin(actorId, role, roles);
        Promotion updated = promotionAdminService.toggleStatus(id, Boolean.TRUE.equals(request.getActive()), actorId);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật trạng thái banner thành công", updated));
    }

    @PatchMapping("/campaigns/reorder")
    public ResponseEntity<ApiResponse<List<Promotion>>> reorderCampaigns(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @Valid @RequestBody BannerReorderRequest request) {
        requireManagerOrAdmin(actorId, role, roles);
        List<Promotion> ordered = promotionAdminService.reorderCampaigns(request, actorId);
        return ResponseEntity.ok(ApiResponse.success("Cập nhật thứ tự banner thành công", ordered));
    }

    @DeleteMapping("/campaigns/{id}")
    public ResponseEntity<ApiResponse<Promotion>> deleteCampaign(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @PathVariable UUID id) {
        requireManagerOrAdmin(actorId, role, roles);
        Promotion deleted = promotionAdminService.softDeleteCampaign(id, actorId);
        return ResponseEntity.ok(ApiResponse.success("Đã xóa mềm banner", deleted));
    }

    @PostMapping("/campaigns/{id}/restore")
    public ResponseEntity<ApiResponse<Promotion>> restoreCampaign(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @PathVariable UUID id) {
        requireManagerOrAdmin(actorId, role, roles);
        Promotion restored = promotionAdminService.restoreCampaign(id, actorId);
        return ResponseEntity.ok(ApiResponse.success("Đã khôi phục banner", restored));
    }

    @PostMapping(value = "/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<ApiResponse<BannerMediaResponse>> uploadBannerMedia(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles,
            @RequestParam("file") MultipartFile file) {
        requireManagerOrAdmin(actorId, role, roles);
        BannerMediaResponse response = bannerMediaService.store(file, actorId);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.success("Tải ảnh banner thành công", response));
    }

    @GetMapping("/banner-presets")
    public ResponseEntity<ApiResponse<BannerPresetsResponse>> getBannerPresets(
            @RequestHeader(value = "X-User-Id", required = false) String actorId,
            @RequestHeader(value = "X-User-Role", required = false) String role,
            @RequestHeader(value = "X-User-Roles", required = false) String roles) {
        requireStaffRead(actorId, role, roles);
        return ResponseEntity.ok(ApiResponse.success("Banner presets retrieved",
                promotionAdminService.getPresetsAndRoutes()));
    }

    private void requireUser(String actorId) {
        if (actorId == null || actorId.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Missing trusted user header");
        }
    }

    private void requireStaffRead(String actorId, String role, String roles) {
        requireUser(actorId);
        if (!hasAnyRole(role, roles, "TELLER", "MANAGER", "ADMIN", "STAFF", "SUPPORT")) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Chỉ cán bộ ngân hàng mới có quyền xem quản trị Banner.");
        }
    }

    private void requireManagerOrAdmin(String actorId, String role, String roles) {
        requireUser(actorId);
        if (!hasAnyRole(role, roles, "MANAGER", "ADMIN")) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                    "Chỉ Kiểm soát viên (ROLE_MANAGER) hoặc Quản trị viên (ROLE_ADMIN) mới có quyền thêm/sửa/xóa Banner.");
        }
    }

    private static boolean hasAnyRole(String role, String roles, String... allowedTokens) {
        String combined = ((role != null ? role : "") + "," + (roles != null ? roles : ""))
                .toUpperCase(Locale.ROOT);
        for (String raw : combined.split(",")) {
            String token = raw.trim();
            if (token.startsWith("ROLE_")) {
                token = token.substring("ROLE_".length());
            }
            for (String allowed : allowedTokens) {
                if (allowed.equals(token)) {
                    return true;
                }
            }
        }
        return false;
    }
}
