package com.fintech.notification.controller;

import com.fintech.notification.dto.ApiResponse;
import com.fintech.notification.entity.BannerMedia;
import com.fintech.notification.entity.Promotion;
import com.fintech.notification.entity.Voucher;
import com.fintech.notification.service.BannerMediaService;
import com.fintech.notification.service.PromotionService;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping("/api/v1/promotions")
public class PromotionController {

    private final PromotionService promotionService;
    private final BannerMediaService bannerMediaService;

    public PromotionController(PromotionService promotionService, BannerMediaService bannerMediaService) {
        this.promotionService = promotionService;
        this.bannerMediaService = bannerMediaService;
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<Voucher>>> getActivePromotions() {
        return ResponseEntity.ok(ApiResponse.success("Active promotions retrieved",
                promotionService.getActivePromotions()));
    }

    @GetMapping("/campaigns")
    public ResponseEntity<ApiResponse<List<Promotion>>> getActiveCampaigns(
            @RequestParam(required = false) String placement) {
        return ResponseEntity.ok(ApiResponse.success("Active campaigns retrieved",
                promotionService.getActiveCampaigns(placement)));
    }

    @GetMapping("/media/{id}")
    public ResponseEntity<byte[]> getBannerMedia(
            @PathVariable UUID id,
            @RequestHeader(name = "If-None-Match", required = false) String ifNoneMatch) {
        BannerMedia media = bannerMediaService.getMedia(id);
        String etag = "\"" + media.getSha256() + "\"";
        CacheControl cacheControl = CacheControl.maxAge(1, TimeUnit.DAYS).cachePublic();
        if (etag.equals(ifNoneMatch)) {
            return ResponseEntity.status(HttpStatus.NOT_MODIFIED)
                    .eTag(etag)
                    .cacheControl(cacheControl)
                    .build();
        }
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(media.getContentType()))
                .contentLength(media.getByteSize())
                .eTag(etag)
                .cacheControl(cacheControl)
                .header("X-Content-Type-Options", "nosniff")
                .header("Content-Security-Policy", "default-src 'none'")
                .body(media.getData());
    }

    @PostMapping("/redeem")
    public ResponseEntity<ApiResponse<Voucher>> redeemVoucher(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @RequestParam String code) {
        String uid = requireUser(userId);
        return ResponseEntity.ok(ApiResponse.success("Voucher redeemed successfully",
                promotionService.redeemVoucher(uid, code)));
    }

    @PostMapping("/apply")
    public ResponseEntity<ApiResponse<Voucher>> applyVoucher(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @RequestParam String code,
            @RequestParam BigDecimal orderAmount) {
        String uid = requireUser(userId);
        return ResponseEntity.ok(ApiResponse.success("Voucher applied successfully",
                promotionService.applyVoucher(uid, code, orderAmount)));
    }

    @GetMapping("/my-vouchers")
    public ResponseEntity<ApiResponse<List<Voucher>>> getMyVouchers(
            @RequestHeader(name = "X-User-Id", required = false) String userId) {
        String uid = requireUser(userId);
        return ResponseEntity.ok(ApiResponse.success("User vouchers retrieved",
                promotionService.getMyVouchers(uid)));
    }

    private String requireUser(String userId) {
        if (userId == null || userId.isBlank()) {
            throw new IllegalArgumentException("Missing trusted header X-User-Id");
        }
        return userId;
    }
}
