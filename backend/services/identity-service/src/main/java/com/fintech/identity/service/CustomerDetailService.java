package com.fintech.identity.service;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.domain.entity.UserProfileEntity;
import com.fintech.identity.dto.CreateCustomerRequest;
import com.fintech.identity.dto.CustomerDetailResponse;
import com.fintech.identity.dto.UserProfileResponse;
import com.fintech.identity.messaging.IdentityEventPublisher;
import com.fintech.identity.repository.UserProfileRepository;
import com.fintech.identity.repository.UserRepository;
import com.fintech.wallet.domain.event.UserRegisteredEvent;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerDetailService {

    private final UserService userService;
    private final UserRepository userRepository;
    private final UserProfileRepository userProfileRepository;
    private final PasswordEncoder passwordEncoder;
    private final IdentityEventPublisher eventPublisher;

    /**
     * Lấy chi tiết khách hàng với kiểm soát quyền truy cập.
     *
     * @param requestingStaffId  ID của nhân viên yêu cầu (từ header X-User-Id)
     * @param requestingStaffRole Vai trò của nhân viên (từ header X-User-Role)
     * @param targetUserId       ID của khách hàng cần xem chi tiết
     * @return CustomerDetailResponse đầy đủ thông tin khách hàng
     * @throws SecurityException nếu nhân viên không có quyền xem khách hàng này
     * @throws IllegalArgumentException nếu không tìm thấy khách hàng
     */
    @Transactional(readOnly = true)
    public CustomerDetailResponse getCustomerDetail(String requestingStaffId, String requestingStaffRole, String targetUserId) {
        // Kiểm tra quyền truy cập trước khi lấy dữ liệu
        checkAccess(requestingStaffId, requestingStaffRole, targetUserId);

        UserProfileResponse profile = userService.getProfile(targetUserId);

        log.info("Staff {} ({}) xem chi tiết khách hàng {}", requestingStaffId, requestingStaffRole, targetUserId);

        return CustomerDetailResponse.builder()
                .userId(profile.getUserId())
                .phoneNumber(profile.getPhoneNumber())
                .fullName(profile.getFullName())
                .email(profile.getEmail())
                .role(profile.getRole())
                .status(profile.getStatus())
                .kycTier(profile.getKycTier())
                .avatarUrl(profile.getAvatarUrl())
                .dateOfBirth(profile.getDateOfBirth())
                .address(profile.getAddress())
                .gender(profile.getGender())
                .identityCardNumber(maskIdentityCard(profile.getIdentityCardNumber(), isTeller(requestingStaffRole)))
                .identityCardIssuedDate(profile.getIdentityCardIssuedDate())
                .identityCardIssuedPlace(profile.getIdentityCardIssuedPlace())
                .walletId(null)
                .accountNumber(null)
                .balance(null)
                .overdraftLimit(null)
                .branchName(null)
                .createdAt(profile.getCreatedAt())
                .updatedAt(profile.getUpdatedAt())
                .build();
    }

    /**
     * Kiểm tra quyền xem chi tiết khách hàng.
     * - MANAGER: xem tất cả khách hàng
     * - TELLER: chỉ xem khách hàng cùng chi nhánh (branchId trùng khớp)
     * - Các vai trò khác: từ chối
     */
    private void checkAccess(String requestingStaffId, String requestingStaffRole, String targetUserId) {
        String role = normalizeRole(requestingStaffRole);

        if ("MANAGER".equals(role) || "ADMIN".equals(role)) {
            // Manager/Admin có quyền xem tất cả
            return;
        }

        if ("TELLER".equals(role)) {
            // Teller chỉ được xem khách hàng cùng chi nhánh
            UserEntity staff = userRepository.findById(requestingStaffId)
                    .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy nhân viên yêu cầu: " + requestingStaffId));

            UserEntity target = userRepository.findById(targetUserId)
                    .orElseThrow(() -> new IllegalArgumentException("Không tìm thấy khách hàng với ID: " + targetUserId));

            String staffBranch = staff.getBranchId() != null ? staff.getBranchId().toUpperCase() : "";
            String targetBranch = target.getBranchId() != null ? target.getBranchId().toUpperCase() : "";

            if (!staffBranch.equals(targetBranch)) {
                throw new SecurityException("Nhân viên Teller chỉ được xem chi tiết khách hàng cùng chi nhánh (" + staffBranch + ")");
            }
            return;
        }

        throw new SecurityException("Vai trò " + requestingStaffRole + " không được phép xem chi tiết khách hàng");
    }

    private boolean isTeller(String role) {
        return "TELLER".equals(normalizeRole(role));
    }

    private String normalizeRole(String role) {
        if (role == null) return "";
        String r = role.toUpperCase();
        if (r.startsWith("ROLE_")) r = r.substring(5);
        return r;
    }

    /**
     * Teller chỉ xem được CCCD được mask (giữ 4 số cuối), Manager xem đầy đủ.
     */
    private String maskIdentityCard(String citizenId, boolean mask) {
        if (citizenId == null || citizenId.isBlank()) return null;
        if (!mask) return citizenId;
        if (citizenId.length() <= 4) return "****";
        return "****" + citizenId.substring(citizenId.length() - 4);
    }

    /**
     * Tạo mới tài khoản khách hàng từ Web Teller/Manager Portal và phát sự kiện tạo ví bất đồng bộ.
     */
    @Transactional
    public CustomerDetailResponse createCustomer(
            String requestingStaffId,
            String requestingStaffRole,
            String requestingStaffBranchId,
            CreateCustomerRequest request) {
        String role = normalizeRole(requestingStaffRole);
        if (!"TELLER".equals(role) && !"MANAGER".equals(role) && !"ADMIN".equals(role)) {
            throw new SecurityException("Vai trò " + requestingStaffRole + " không được phép tạo tài khoản khách hàng");
        }

        String phone = normalizePhoneNumber(request.getPhoneNumber());
        if (userRepository.existsByPhoneNumber(phone)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Số điện thoại " + phone + " đã tồn tại trong hệ thống.");
        }

        String email = request.getEmail().trim().toLowerCase();
        if (userRepository.existsByEmail(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email " + email + " đã được sử dụng bởi tài khoản khác.");
        }

        String citizenId = request.getIdentityCardNumber() != null && !request.getIdentityCardNumber().isBlank()
                ? request.getIdentityCardNumber().trim()
                : null;
        if (citizenId != null && userProfileRepository.findByIdentityCardNumber(citizenId).isPresent()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Số CCCD/CMND " + citizenId + " đã được liên kết với tài khoản khác.");
        }

        String branchId = resolveBranchIdForNewCustomer(role, requestingStaffId, requestingStaffBranchId, request.getBranchId());
        String requestedTier = request.getKycTier() != null ? request.getKycTier().trim().toUpperCase() : "UNVERIFIED";
        String kycTier = "TIER_1".equals(requestedTier) ? "TIER_1" : "UNVERIFIED";
        String rawPassword = (request.getPassword() != null && !request.getPassword().isBlank())
                ? request.getPassword().trim()
                : ("SH" + UUID.randomUUID().toString().replace("-", "").substring(0, 10));

        String userId = UUID.randomUUID().toString();
        UserEntity user = UserEntity.builder()
                .id(userId)
                .phoneNumber(phone)
                .fullName(request.getFullName().trim())
                .email(email)
                .passwordHash(passwordEncoder.encode(rawPassword))
                .role("ROLE_USER")
                .status("ACTIVE")
                .kycTier(kycTier)
                .branchId(branchId)
                .build();
        userRepository.save(user);

        UserProfileEntity profile = UserProfileEntity.builder()
                .id(UUID.randomUUID().toString())
                .userId(userId)
                .identityCardNumber(citizenId)
                .dateOfBirth(request.getDateOfBirth())
                .gender(request.getGender() != null && !request.getGender().isBlank() ? request.getGender().trim() : null)
                .address(request.getAddress() != null && !request.getAddress().isBlank() ? request.getAddress().trim() : null)
                .identityCardIssuedDate(request.getIdentityCardIssuedDate())
                .identityCardIssuedPlace(request.getIdentityCardIssuedPlace() != null && !request.getIdentityCardIssuedPlace().isBlank()
                        ? request.getIdentityCardIssuedPlace().trim()
                        : null)
                .build();
        userProfileRepository.save(profile);

        int initialTierLevel = "TIER_1".equals(kycTier) ? 1 : 0;
        eventPublisher.publishUserRegistered(UserRegisteredEvent.of(
                userId, phone, user.getFullName(), initialTierLevel, "VN"
        ));

        log.info("Staff {} ({}) tạo mới khách hàng userId={} phone={} branch={}",
                requestingStaffId, requestingStaffRole, userId, phone, branchId);

        return CustomerDetailResponse.builder()
                .userId(userId)
                .phoneNumber(phone)
                .fullName(user.getFullName())
                .email(email)
                .role(user.getRole())
                .status(user.getStatus())
                .kycTier(user.getKycTier())
                .dateOfBirth(profile.getDateOfBirth())
                .address(profile.getAddress())
                .gender(profile.getGender())
                .identityCardNumber(maskIdentityCard(citizenId, isTeller(requestingStaffRole)))
                .identityCardIssuedDate(profile.getIdentityCardIssuedDate())
                .identityCardIssuedPlace(profile.getIdentityCardIssuedPlace())
                .branchName(branchId)
                .createdAt(user.getCreatedAt())
                .updatedAt(user.getUpdatedAt())
                .build();
    }

    private String resolveBranchIdForNewCustomer(String role, String staffId, String headerBranch, String requestedBranch) {
        if ("TELLER".equals(role)) {
            if (headerBranch != null && !headerBranch.isBlank()) {
                return headerBranch.trim();
            }
            return userRepository.findById(staffId)
                    .map(UserEntity::getBranchId)
                    .filter(b -> b != null && !b.isBlank())
                    .orElse("BR_MAIN");
        }
        if (requestedBranch != null && !requestedBranch.isBlank()) {
            return requestedBranch.trim();
        }
        return "BR_MAIN";
    }

    private static String normalizePhoneNumber(String rawPhone) {
        if (rawPhone == null) return "";
        String clean = rawPhone.replaceAll("\\s+", "").trim();
        if (clean.startsWith("+84")) {
            return "0" + clean.substring(3);
        }
        if (clean.startsWith("84") && clean.length() == 11) {
            return "0" + clean.substring(2);
        }
        return clean;
    }
}
