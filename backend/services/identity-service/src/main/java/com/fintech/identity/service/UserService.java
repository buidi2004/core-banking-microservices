package com.fintech.identity.service;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.dto.UpdateProfileRequest;
import com.fintech.identity.dto.UserProfileResponse;
import com.fintech.identity.repository.UserProfileRepository;
import com.fintech.identity.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class UserService {

    private final UserRepository userRepository;
    private final UserProfileRepository userProfileRepository;
    private final java.util.Map<String, CachedProfile> profileCache = new java.util.concurrent.ConcurrentHashMap<>();

    private record CachedProfile(UserProfileResponse response, long expiresAtMs) {}

    public void evictProfileCache(String userId) {
        if (userId != null) {
            profileCache.remove(userId);
        }
    }

    @Transactional(readOnly = true)
    public UserProfileResponse getProfile(String userId) {
        long now = System.currentTimeMillis();
        CachedProfile cached = profileCache.get(userId);
        if (cached != null && cached.expiresAtMs() > now) {
            return cached.response();
        }

        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        UserProfileEntity profile = userProfileRepository.findByUserId(userId)
                .orElse(null);

        UserProfileResponse response = mapToResponse(user, profile);
        if (profileCache.size() >= 10_000) {
            profileCache.clear();
        }
        profileCache.put(userId, new CachedProfile(response, now + 30_000L));
        return response;
    }

    @Transactional
    public UserProfileResponse updateProfile(String userId, UpdateProfileRequest request) {
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        if (request.getFullName() != null && !request.getFullName().isBlank()) {
            user.setFullName(request.getFullName().trim());
        }
        if (request.getEmail() != null && !request.getEmail().isBlank()) {
            String email = request.getEmail().trim();
            if (!email.equalsIgnoreCase(user.getEmail()) && userRepository.existsByEmail(email)) {
                throw new IllegalArgumentException("Email " + email + " đã được sử dụng bởi tài khoản khác.");
            }
            user.setEmail(email);
        }
        userRepository.save(user);

        UserProfileEntity profile = userProfileRepository.findByUserId(userId)
                .orElseGet(() -> UserProfileEntity.builder()
                        .id(UUID.randomUUID().toString())
                        .userId(userId)
                        .build());

        if (request.getAvatarUrl() != null) profile.setAvatarUrl(request.getAvatarUrl());
        if (request.getDateOfBirth() != null) profile.setDateOfBirth(request.getDateOfBirth());
        if (request.getAddress() != null) {
            String cleanAddr = sanitizeAddress(request.getAddress());
            if (cleanAddr != null) profile.setAddress(cleanAddr);
        }
        if (request.getGender() != null) {
            String normGender = normalizeGender(request.getGender());
            if (normGender != null) profile.setGender(normGender);
        }

        userProfileRepository.save(profile);
        evictProfileCache(userId);
        log.info("Cập nhật thông tin thành công cho userId={}", userId);

        return mapToResponse(user, profile);
    }

    @Transactional
    public void setAccountAlias(String userId, String alias) {
        UserEntity user = userRepository.findById(userId)
                .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy người dùng với ID: " + userId));

        if (alias.matches("^0[0-9]{8,11}$")) {
            throw new IllegalArgumentException("Biệt danh tài khoản không được có định dạng số điện thoại");
        }

        if (userRepository.findByPhoneNumber(alias).isPresent()) {
            throw new IllegalArgumentException("Biệt danh tài khoản không được trùng với số điện thoại đã tồn tại trong hệ thống");
        }

        if (userRepository.existsByAccountAlias(alias)) {
            UserEntity existing = userRepository.findByAccountAlias(alias).orElse(null);
            if (existing != null && !existing.getId().equals(userId)) {
                throw new IllegalArgumentException("Biệt danh tài khoản '" + alias + "' đã được sử dụng bởi người dùng khác");
            }
        }
        user.setAccountAlias(alias);
        userRepository.save(user);
        evictProfileCache(userId);
        log.info("Set account alias {} for userId={}", alias, userId);
    }

    private static String normalizeGender(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String lower = raw.trim().toLowerCase();
        if (lower.equals("nam") || lower.equals("m") || lower.equals("male")) return "MALE";
        if (lower.equals("nữ") || lower.equals("nu") || lower.equals("f") || lower.equals("female")) return "FEMALE";
        return "OTHER";
    }

    private static String sanitizeAddress(String raw) {
        if (raw == null || raw.isBlank()) return null;
        String cleaned = raw
                .replaceAll("(?i)[,;:|\\s]*\\b(?:c[óoôơ]\\s*g[iíì]?[áa]?\\s*t[rnh]{1,3}|c[óo]\\s*g[a-z]{2,6}\\s*d?\\s*\\d{1,2}/\\d{2}/\\d{4}|date\\s*of\\s*[a-z]{0,4}p[a-z]{1,4}y?).*$", "")
                .replaceAll("^[,;:|\\s]+|[,;:|\\s]+$", "")
                .replaceAll("\\s{2,}", " ")
                .trim();
        return cleaned.isEmpty() ? null : cleaned;
    }

    private UserProfileResponse mapToResponse(UserEntity user, UserProfileEntity profile) {
        return UserProfileResponse.builder()
                .userId(user.getId())
                .phoneNumber(user.getPhoneNumber())
                .accountAlias(user.getAccountAlias())
                .fullName(user.getFullName())
                .email(user.getEmail())
                .role(user.getRole())
                .status(user.getStatus())
                .kycTier(user.getKycTier())
                .createdAt(user.getCreatedAt())
                .updatedAt(user.getUpdatedAt())
                .avatarUrl(profile != null ? profile.getAvatarUrl() : null)
                .dateOfBirth(profile != null ? profile.getDateOfBirth() : null)
                .address(profile != null ? profile.getAddress() : null)
                .gender(profile != null ? profile.getGender() : null)
                .identityCardNumber(profile != null ? profile.getIdentityCardNumber() : null)
                .identityCardIssuedDate(profile != null ? profile.getIdentityCardIssuedDate() : null)
                .identityCardIssuedPlace(profile != null ? profile.getIdentityCardIssuedPlace() : null)
                .build();
    }
}
