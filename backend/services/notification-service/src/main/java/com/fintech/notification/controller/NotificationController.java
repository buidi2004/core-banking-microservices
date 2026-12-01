package com.fintech.notification.controller;

import com.fintech.notification.dto.ApiResponse;
import com.fintech.notification.dto.PageResponse;
import com.fintech.notification.entity.Notification;
import com.fintech.notification.service.NotificationService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/notifications")
public class NotificationController {

    private final NotificationService notificationService;

    public NotificationController(NotificationService notificationService) {
        this.notificationService = notificationService;
    }

    @GetMapping("/public")
    public ResponseEntity<ApiResponse<PageResponse<Notification>>> getPublicNotifications(
            @RequestParam(required = false) String type,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        PageResponse<Notification> notifications = notificationService.getPublicNotifications(type, page, size);
        return ResponseEntity.ok(ApiResponse.success("Public notifications retrieved", notifications));
    }

    @GetMapping
    public ResponseEntity<ApiResponse<PageResponse<Notification>>> getNotifications(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @RequestParam(required = false) String type,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        String uid = requireUser(userId);
        PageResponse<Notification> notifications = notificationService.getNotifications(uid, type, page, size);
        return ResponseEntity.ok(ApiResponse.success("Notifications retrieved", notifications));
    }

    @GetMapping("/unread-count")
    public ResponseEntity<ApiResponse<Map<String, Long>>> getUnreadCount(
            @RequestHeader(name = "X-User-Id", required = false) String userId) {
        String uid = requireUser(userId);
        return ResponseEntity.ok(ApiResponse.success("Unread count retrieved",
                Map.of("unread", notificationService.countUnread(uid))));
    }

    @RequestMapping(value = "/{id}/read", method = {org.springframework.web.bind.annotation.RequestMethod.PATCH, org.springframework.web.bind.annotation.RequestMethod.PUT, org.springframework.web.bind.annotation.RequestMethod.POST})
    public ResponseEntity<ApiResponse<Void>> markAsRead(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @PathVariable String id) {
        String uid = requireUser(userId);
        notificationService.markAsRead(uid, id);
        return ResponseEntity.ok(ApiResponse.success("Notification marked as read", null));
    }

    @RequestMapping(value = "/read-all", method = {org.springframework.web.bind.annotation.RequestMethod.PATCH, org.springframework.web.bind.annotation.RequestMethod.PUT, org.springframework.web.bind.annotation.RequestMethod.POST})
    public ResponseEntity<ApiResponse<Void>> markAllAsRead(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @RequestParam(required = false) String type) {
        String uid = requireUser(userId);
        notificationService.markAllAsRead(uid, type);
        return ResponseEntity.ok(ApiResponse.success("All notifications marked as read", null));
    }

    @GetMapping("/settings")
    public ResponseEntity<ApiResponse<Map<String, Object>>> getSettings(
            @RequestHeader(name = "X-User-Id", required = false) String userId) {
        String uid = requireUser(userId);
        Map<String, Boolean> settings = notificationService.getSettings(uid);
        return ResponseEntity.ok(ApiResponse.success("Notification settings retrieved", Map.of(
                "transactionEnabled", settings.getOrDefault("TRANSACTION", true),
                "promoEnabled", settings.getOrDefault("PROMO", true),
                "settings", settings
        )));
    }

    @RequestMapping(value = "/settings", method = {org.springframework.web.bind.annotation.RequestMethod.PUT, org.springframework.web.bind.annotation.RequestMethod.POST})
    public ResponseEntity<ApiResponse<Void>> updateSettings(
            @RequestHeader(name = "X-User-Id", required = false) String userId,
            @RequestParam(required = false) Boolean transactionEnabled,
            @RequestParam(required = false) Boolean promoEnabled,
            @org.springframework.web.bind.annotation.RequestBody(required = false) Map<String, Object> body) {
        String uid = requireUser(userId);
        boolean tx = transactionEnabled != null ? transactionEnabled :
                (body != null && body.containsKey("transactionEnabled") ? Boolean.parseBoolean(String.valueOf(body.get("transactionEnabled"))) : true);
        boolean promo = promoEnabled != null ? promoEnabled :
                (body != null && body.containsKey("promoEnabled") ? Boolean.parseBoolean(String.valueOf(body.get("promoEnabled"))) : true);
        notificationService.updateSettings(uid, tx, promo);
        return ResponseEntity.ok(ApiResponse.success("Notification settings updated", null));
    }

    private String requireUser(String userId) {
        if (userId == null || userId.isBlank()) {
            throw new IllegalArgumentException("Missing trusted header X-User-Id");
        }
        return userId;
    }
}
