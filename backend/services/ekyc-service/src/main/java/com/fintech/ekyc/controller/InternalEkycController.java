package com.fintech.ekyc.controller;

import com.fintech.ekyc.config.EkycProperties;
import com.fintech.ekyc.domain.repository.BiometricTemplateRepository;
import com.fintech.ekyc.domain.repository.EkycApplicationRepository;
import com.fintech.ekyc.domain.repository.EkycSessionRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.Map;

/**
 * Endpoint nội bộ để wallet-service / identity-service dọn dữ liệu eKYC khi xóa tài khoản.
 */
@Slf4j
@RestController
@RequestMapping("/api/v1/internal/ekyc")
@RequiredArgsConstructor
public class InternalEkycController {

    private final EkycProperties properties;
    private final EkycApplicationRepository applicationRepository;
    private final BiometricTemplateRepository biometricTemplateRepository;
    private final EkycSessionRepository sessionRepository;

    @DeleteMapping("/users/{userId}")
    @Transactional
    public ResponseEntity<Map<String, Object>> deleteByUserId(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String userId) {
        requireInternalKey(internalKey);
        long deletedTemplates = biometricTemplateRepository.deleteByUserId(userId);
        long deletedSessions = sessionRepository.deleteByUserId(userId);
        long deletedApplications = applicationRepository.deleteByUserId(userId);
        log.info("Đã xóa dữ liệu eKYC cho userId={}: applications={}, sessions={}, templates={}",
                userId, deletedApplications, deletedSessions, deletedTemplates);
        return ResponseEntity.ok(Map.of(
                "success", true,
                "userId", userId,
                "deletedApplications", deletedApplications,
                "deletedSessions", deletedSessions,
                "deletedTemplates", deletedTemplates
        ));
    }

    private void requireInternalKey(String supplied) {
        String expected = properties.getInternalApiKey();
        if (expected == null || expected.isBlank()) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "Cấu hình EKYC_INTERNAL_API_KEY chưa sẵn sàng");
        }
        if (supplied == null || !MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8),
                supplied.getBytes(StandardCharsets.UTF_8))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED,
                    "X-Internal-Key không hợp lệ");
        }
    }
}
