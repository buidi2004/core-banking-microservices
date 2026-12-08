package com.fintech.identity.controller;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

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
    private com.fintech.identity.service.UserService userService;

    @org.springframework.beans.factory.annotation.Autowired(required = false)
    void setUserService(com.fintech.identity.service.UserService userService) {
        this.userService = userService;
    }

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

    @PostMapping("/batch")
    public ResponseEntity<Map<String, Map<String, Object>>> byIdsBatch(
            @RequestBody(required = false) List<String> ids) {
        if (ids == null || ids.isEmpty()) {
            return ResponseEntity.ok(Map.of());
        }
        Map<String, Map<String, Object>> result = new LinkedHashMap<>();
        for (UserEntity user : userRepository.findAllById(ids)) {
            result.put(user.getId(), view(user));
        }
        return ResponseEntity.ok(result);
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

    /**
     * Đồng bộ trạng thái kycTier và thông tin CCCD đã xác thực từ ekyc-service sang identity-service.
     */
    @PostMapping("/{id}/kyc-sync")
    @org.springframework.transaction.annotation.Transactional
    public ResponseEntity<Map<String, Object>> syncKycOutcome(
            @RequestHeader(value = "X-Internal-Key", required = false) String internalKey,
            @PathVariable String id,
            @RequestBody Map<String, Object> body) {
        requireInternalKey(internalKey);
        UserEntity user = userRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Không tìm thấy người dùng: " + id));

        String docNum = body.get("documentNumber") != null ? String.valueOf(body.get("documentNumber")).trim() : "";
        if (!docNum.isEmpty()) {
            userProfileRepository.findByIdentityCardNumber(docNum).ifPresent(existing -> {
                if (!existing.getUserId().equals(id)) {
                    throw new ResponseStatusException(
                            HttpStatus.CONFLICT,
                            "Số CCCD/CMND đã được liên kết với một tài khoản khác"
                    );
                }
            });
        }

        String kycTier = body.get("kycTier") != null ? String.valueOf(body.get("kycTier")).trim() : null;
        if (kycTier != null && !kycTier.isBlank()) {
            user.setKycTier(kycTier);
        }

        UserProfileEntity profile = userProfileRepository.findByUserId(id)
                .orElseGet(() -> UserProfileEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(id)
                        .build());
        if (!docNum.isEmpty()) {
            profile.setIdentityCardNumber(docNum);
        }

        @SuppressWarnings("unchecked")
        Map<String, Object> nfcData = body.get("nfcData") instanceof Map<?, ?> m
                ? (Map<String, Object>) m
                : null;
        if (nfcData != null && !nfcData.isEmpty()) {
            String fullName = sanitizeFullName(asNonBlank(nfcData.get("fullName")));
            if (fullName != null) user.setFullName(fullName);
            LocalDate dob = parseFlexibleDate(asNonBlank(nfcData.get("dateOfBirth")));
            if (dob != null) profile.setDateOfBirth(dob);
            String gender = normalizeGender(asNonBlank(nfcData.get("gender")));
            if (gender != null) profile.setGender(gender);
            String addr = sanitizeAddress(asNonBlank(nfcData.get("placeOfResidence")));
            if (addr == null) addr = sanitizeAddress(asNonBlank(nfcData.get("placeOfOrigin")));
            if (addr != null) profile.setAddress(addr);
            LocalDate issueDate = parseFlexibleDate(asNonBlank(nfcData.get("issueDate")));
            if (issueDate != null) profile.setIdentityCardIssuedDate(issueDate);
            String authority = asNonBlank(nfcData.get("issuingAuthority"));
            if (authority != null) {
                profile.setIdentityCardIssuedPlace(authority.length() > 100 ? authority.substring(0, 100) : authority);
            }
        }

        userRepository.save(user);
        userProfileRepository.save(profile);
        if (userService != null) {
            userService.evictProfileCache(id);
        }
        return ResponseEntity.ok(view(user));
    }

    private static String asNonBlank(Object val) {
        if (val == null) return null;
        String s = String.valueOf(val).trim();
        return s.isEmpty() ? null : s;
    }

    /**
     * Loại bỏ nhãn OCR vô tình lọt vào fullName (ví dụ "Full nane, BÙI VĂN DĨ, Ngly sinh...").
     */
    private static String sanitizeFullName(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String cleaned = raw
                .replaceAll("(?i)\\b(?:họ,?\\s*chữ đệm và tên(?:\\s*khai sinh)?|họ và tên|full\\s*na[mnr]e)\\b[,:;\\s]*", " ")
                .replaceAll("(?i)[,|]?\\s*(?:ngày,?\\s*tháng,?\\s*năm\\s*sinh|ng[lày]*\\s*sinhi?|date\\s*of\\s*bi[rt]h).*$", "")
                .replaceAll("^[,;:|\\s]+|[,;:|\\s]+$", "")
                .replaceAll("\\s{2,}", " ")
                .trim();
        if (cleaned.length() < 2) return null;
        return cleaned.length() > 100 ? cleaned.substring(0, 100) : cleaned;
    }

    /**
     * Loại bỏ chuỗi hạn thẻ OCR bị dính vào cuối địa chỉ thường trú
     * (vd "Hiêp Hưng, Co gatn d06/10/2030", "Ap Mỹ Đông Bn, Date of rgpiry").
     */
    private static String sanitizeAddress(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String cleaned = raw
                .replaceAll("(?i)[,;:|\\s]*\\b(?:c[óoôơ]\\s*g[iíì]?[áa]?\\s*t[rnh]{1,3}|c[óo]\\s*g[a-z]{2,6}\\s*d?\\s*\\d{1,2}/\\d{2}/\\d{4}|date\\s*of\\s*[a-z]{0,4}p[a-z]{1,4}y?).*$", "")
                .replaceAll("^[,;:|\\s]+|[,;:|\\s]+$", "")
                .replaceAll("\\s{2,}", " ")
                .trim();
        return cleaned.isEmpty() ? null : cleaned;
    }

    private static LocalDate parseFlexibleDate(String raw) {
        if (raw == null || raw.isBlank()) return null;
        for (DateTimeFormatter fmt : List.of(
                DateTimeFormatter.ofPattern("dd/MM/yyyy"),
                DateTimeFormatter.ofPattern("dd-MM-yyyy"),
                DateTimeFormatter.ISO_LOCAL_DATE,
                DateTimeFormatter.ofPattern("yyyy/MM/dd"))) {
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
        if (lower.equals("nam") || lower.equals("m") || lower.equals("male")) return "MALE";
        if (lower.equals("nữ") || lower.equals("nu") || lower.equals("f") || lower.equals("female")) return "FEMALE";
        return "OTHER";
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
