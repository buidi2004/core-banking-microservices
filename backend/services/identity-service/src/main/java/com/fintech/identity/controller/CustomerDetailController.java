package com.fintech.identity.controller;

import com.fintech.identity.dto.ApiResponse;
import com.fintech.identity.dto.CustomerDetailResponse;
import com.fintech.identity.service.CustomerDetailService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

@Slf4j
@RestController
@RequestMapping("/api/v1/customers")
@RequiredArgsConstructor
public class CustomerDetailController {

    private final CustomerDetailService customerDetailService;

    /**
     * Lấy chi tiết thông tin khách hàng (hồ sơ + ví).
     *
     * Header yêu cầu:
     *  - X-User-Id: ID của nhân viên thực hiện yêu cầu (do API Gateway inject)
     *  - X-User-Role: Vai trò của nhân viên (ROLE_TELLER / ROLE_MANAGER / ROLE_ADMIN)
     *
     * Quyền truy cập:
     *  - MANAGER/ADMIN: xem tất cả khách hàng
     *  - TELLER: chỉ xem khách hàng cùng chi nhánh
     */
    @GetMapping("/{userId}/detail")
    public ResponseEntity<ApiResponse<CustomerDetailResponse>> getCustomerDetail(
            @RequestHeader(name = "X-User-Id") String requestingStaffId,
            @RequestHeader(name = "X-User-Role") String requestingStaffRole,
            @PathVariable String userId) {

        if (requestingStaffId == null || requestingStaffId.isBlank()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Thiếu header X-User-Id");
        }

        try {
            CustomerDetailResponse detail = customerDetailService.getCustomerDetail(
                    requestingStaffId, requestingStaffRole, userId);
            return ResponseEntity.ok(ApiResponse.ok(detail, "Lấy chi tiết khách hàng thành công"));
        } catch (SecurityException e) {
            log.warn("Truy cập từ chối: staffId={} role={} targetUserId={} reason={}",
                    requestingStaffId, requestingStaffRole, userId, e.getMessage());
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, e.getMessage());
        } catch (IllegalArgumentException e) {
            log.warn("Không tìm thấy khách hàng: userId={} reason={}", userId, e.getMessage());
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, e.getMessage());
        }
    }
}
