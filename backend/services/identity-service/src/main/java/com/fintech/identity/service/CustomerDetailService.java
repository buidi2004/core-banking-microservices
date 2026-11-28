package com.fintech.identity.service;

import com.fintech.identity.domain.entity.UserEntity;
import com.fintech.identity.dto.CustomerDetailResponse;
import com.fintech.identity.dto.UserProfileResponse;
import com.fintech.identity.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;

@Slf4j
@Service
@RequiredArgsConstructor
public class CustomerDetailService {

    private final UserService userService;
    private final UserRepository userRepository;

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
}
