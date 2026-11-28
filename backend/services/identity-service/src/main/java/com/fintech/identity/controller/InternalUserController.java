package com.fintech.identity.controller;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.server.ResponseStatusException;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * API nội bộ service-to-service (wallet-service tra cứu chủ ví theo phone/userId).
 * Không route qua API Gateway cho client bên ngoài.
 */
@RestController
@RequestMapping("/api/v1/internal/users")
@RequiredArgsConstructor
public class InternalUserController {

    private final UserRepository userRepository;
    private final com.fintech.identity.repository.UserProfileRepository userProfileRepository;
    private final com.fintech.identity.repository.UserKycRepository userKycRepository;

    @Value("${ekyc.internal.api.key:}")
    private String expectedInternalKey;

    @GetMapping("/by-phone")
    public ResponseEntity<Map<String, Object>> byPhone(
            @RequestParam String phoneNumber) {
        String cleanPhone = normalizePhone(phoneNumber);
        return userRepository.findByPhoneNumber(cleanPhone)
                .or(() -> (cleanPhone != null && !cleanPhone.equals(phoneNumber)) ? userRepository.findByPhoneNumber(phoneNumber) : java.util.Optional.empty())
                .or(() -> userRepository.findByAccountAlias(phoneNumber.trim().toUpperCase()))
                .map(user -> ResponseEntity.ok(view(user)))
                .orElseGet(() -> ResponseEntity.status(404)
                        .body(Map.of("error", "USER_NOT_FOUND", "phoneNumber", phoneNumber)));
    }

    @GetMapping("/by-alias")
    public ResponseEntity<Map<String, Object>> byAlias(
            @RequestParam String alias) {
        return userRepository.findByAccountAlias(alias.trim().toUpperCase())
                .map(user -> ResponseEntity.ok(view(user)))
                .orElseGet(() -> ResponseEntity.status(404)
                        .body(Map.of("error", "USER_NOT_FOUND", "alias", alias)));
    }

    /**
     * Tra cứu người dùng theo số CCCD/CMND (hỗ trợ cả user_profiles.identity_card_number và user_kycs.document_number).
     */
    @GetMapping("/by-citizen-id")
    public ResponseEntity<Map<String, Object>> byCitizenId(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @RequestParam String citizenId) {
        requireInternalKey(internalKey);
        String cleanId = citizenId == null ? "" : citizenId.trim();
        if (cleanId.isEmpty()) {
            return ResponseEntity.badRequest().body(Map.of("error", "INVALID_CITIZEN_ID"));
        }
        return userProfileRepository.findByIdentityCardNumber(cleanId)
                .flatMap(profile -> userRepository.findById(profile.getUserId()))
                .or(() -> userKycRepository.findTopByDocumentNumberOrderByCreatedAtDesc(cleanId)
                        .flatMap(kyc -> userRepository.findById(kyc.getUserId())))
                .map(user -> {
                    Map<String, Object> response = view(user);
                    response.put("citizenId", cleanId);
                    return ResponseEntity.ok(response);
                })
                .orElseGet(() -> ResponseEntity.status(404)
                        .body(Map.of("error", "USER_NOT_FOUND", "citizenId", cleanId)));
    }

    private String normalizePhone(String raw) {
        if (raw == null) return null;
        String digits = raw.replaceAll("[^0-9]", "");
        if (digits.startsWith("84") && digits.length() == 11) {
            return "0" + digits.substring(2);
        }
        if (digits.length() == 9 && !digits.startsWith("0")) {
            return "0" + digits;
        }
        return digits.isEmpty() ? raw.trim() : digits;
    }

    @GetMapping("/{id}")
    public ResponseEntity<Map<String, Object>> byId(
            @PathVariable String id) {
        return userRepository.findById(id)
                .map(user -> ResponseEntity.ok(view(user)))
                .orElseGet(() -> ResponseEntity.status(404)
                        .body(Map.of("error", "USER_NOT_FOUND", "id", id)));
    }

    /**
     * Xoá toàn bộ hồ sơ người dùng (hard delete user + user_profile).
     * Gọi nội bộ từ wallet-service khi admin xoá tài khoản khách hàng.
     */
    @DeleteMapping("/{id}")
    @org.springframework.transaction.annotation.Transactional
    public ResponseEntity<Map<String, Object>> deleteUser(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String id) {
        requireInternalKey(internalKey);
        return userRepository.findById(id)
                .map(user -> {
                    // Xoá profile trước (FK)
                    userProfileRepository.findByUserId(id).ifPresent(userProfileRepository::delete);
                    // Xoá user
                    userRepository.delete(user);
                    return ResponseEntity.ok(Map.<String, Object>of(
                            "success", true,
                            "message", "Đã xoá toàn bộ hồ sơ người dùng: " + id
                    ));
                })
                .orElseGet(() -> ResponseEntity.status(404)
                        .body(Map.of("error", "USER_NOT_FOUND", "id", id)));
    }

    private void requireInternalKey(String suppliedKey) {
        if (expectedInternalKey == null || expectedInternalKey.length() < 32 || suppliedKey == null
                || !java.security.MessageDigest.isEqual(
                        expectedInternalKey.getBytes(java.nio.charset.StandardCharsets.UTF_8),
                        suppliedKey.getBytes(java.nio.charset.StandardCharsets.UTF_8))) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Internal service authentication required");
        }
    }

    private Map<String, Object> view(UserEntity user) {
        Map<String, Object> data = new LinkedHashMap<>();
        data.put("id", user.getId());
        data.put("phoneNumber", user.getPhoneNumber());
        data.put("accountAlias", user.getAccountAlias());
        data.put("fullName", user.getFullName());
        data.put("status", user.getStatus());
        data.put("kycTier", user.getKycTier());
        data.put("biometricPaymentEnabled", user.getBiometricPaymentEnabled() != null ? user.getBiometricPaymentEnabled() : Boolean.TRUE);
        data.put("biometricThresholdAmount", user.getBiometricThresholdAmount() != null ? user.getBiometricThresholdAmount() : 10_000_000L);
        return data;
    }
}
