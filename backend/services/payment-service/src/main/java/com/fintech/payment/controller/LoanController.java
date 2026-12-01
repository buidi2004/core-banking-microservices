package com.fintech.payment.controller;

import com.fintech.payment.dto.*;
import com.fintech.payment.service.LoanService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

/**
 * @deprecated Đã chuyển sang {@code lending-service} (:8089) từ Giai đoạn 4.3 (giữ lại làm rollback fallback tạm thời).
 */
@Deprecated(since = "2.0", forRemoval = false)
@RestController
@RequestMapping("/api/v1/loans")
public class LoanController {

    private final LoanService loanService;

    public LoanController(LoanService loanService) {
        this.loanService = loanService;
    }

    @GetMapping("/products")
    public ResponseEntity<ApiResponse<List<LoanProductDto>>> getProducts() {
        List<LoanProductDto> products = loanService.getProducts();
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách gói vay thành công", products));
    }

    @PostMapping("/apply")
    public ResponseEntity<ApiResponse<LoanApplicationResponse>> applyLoan(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId,
            @Valid @RequestBody LoanApplicationRequest request) {
        LoanApplicationResponse response = loanService.applyLoan(userId, request);
        return ResponseEntity.ok(ApiResponse.success("Hồ sơ vay đã được tiếp nhận thành công và đang chờ cán bộ ngân hàng phê duyệt", response));
    }

    @GetMapping("/pending")
    public ResponseEntity<ApiResponse<List<LoanApplicationResponse>>> getPendingLoans() {
        List<LoanApplicationResponse> list = loanService.getPendingLoans();
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách hồ sơ vay chờ duyệt thành công", list));
    }

    @PostMapping("/{id}/approve")
    public ResponseEntity<ApiResponse<LoanApplicationResponse>> approveLoan(
            @PathVariable("id") String id,
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "teller1") String staffUsername,
            @RequestHeader(value = "X-User-Roles", required = false, defaultValue = "ROLE_TELLER") String staffRole) {
        LoanApplicationResponse response = loanService.approveLoan(id, staffUsername, staffRole);
        return ResponseEntity.ok(ApiResponse.success("Phê duyệt và giải ngân khoản vay thành công", response));
    }

    @PostMapping("/{id}/reject")
    public ResponseEntity<ApiResponse<LoanApplicationResponse>> rejectLoan(
            @PathVariable("id") String id,
            @RequestParam(value = "reason", required = false) String reason,
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "teller1") String staffUsername,
            @RequestHeader(value = "X-User-Roles", required = false, defaultValue = "ROLE_TELLER") String staffRole) {
        LoanApplicationResponse response = loanService.rejectLoan(id, staffUsername, staffRole, reason);
        return ResponseEntity.ok(ApiResponse.success("Từ chối hồ sơ vay thành công", response));
    }

    @GetMapping
    public ResponseEntity<ApiResponse<List<LoanApplicationResponse>>> getUserLoans(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId) {
        List<LoanApplicationResponse> list = loanService.getUserLoans(userId);
        return ResponseEntity.ok(ApiResponse.success("Lấy danh sách khoản vay thành công", list));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse<LoanApplicationResponse>> getLoanDetail(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId,
            @PathVariable("id") String id) {
        LoanApplicationResponse detail = loanService.getLoanDetail(id, userId);
        return ResponseEntity.ok(ApiResponse.success("Lấy chi tiết khoản vay thành công", detail));
    }

    @GetMapping("/{id}/schedule")
    public ResponseEntity<ApiResponse<LoanScheduleResponse>> getLoanSchedule(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId,
            @PathVariable("id") String id) {
        LoanScheduleResponse schedule = loanService.getLoanSchedule(id, userId);
        return ResponseEntity.ok(ApiResponse.success("Lấy lịch trả nợ thành công", schedule));
    }

    @PostMapping("/{id}/repay")
    public ResponseEntity<ApiResponse<LoanRepaymentResponse>> repayTerm(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId,
            @PathVariable("id") String id,
            @Valid @RequestBody LoanRepaymentRequest request) {
        LoanRepaymentResponse response = loanService.repayTerm(id, userId, request);
        return ResponseEntity.ok(ApiResponse.success(response.getMessage(), response));
    }

    @PostMapping("/{id}/settle")
    public ResponseEntity<ApiResponse<LoanRepaymentResponse>> settleLoanEarly(
            @RequestHeader(value = "X-User-Id", required = false, defaultValue = "user-me") String userId,
            @PathVariable("id") String id,
            @RequestBody(required = false) Map<String, String> body) {
        String pinToken = body != null ? body.get("pinToken") : null;
        LoanRepaymentResponse response = loanService.settleLoanEarly(id, userId, pinToken);
        return ResponseEntity.ok(ApiResponse.success(response.getMessage(), response));
    }

    /**
     * Báo cáo và chạy phân loại nợ 5 nhóm CIC theo Thông tư 11/2021/TT-NHNN
     */
    @PostMapping({"/admin/cic-classify", "/cic/classify"})
    public ResponseEntity<ApiResponse<CicDebtReportResponse>> classifyCicDebt() {
        CicDebtReportResponse report = loanService.classifyCicDebtGroups();
        return ResponseEntity.ok(ApiResponse.success("Phân loại nợ 5 nhóm CIC & trích lập dự phòng thành công", report));
    }

    @GetMapping({"/admin/cic-report", "/cic/report"})
    public ResponseEntity<ApiResponse<CicDebtReportResponse>> getCicReport() {
        CicDebtReportResponse report = loanService.classifyCicDebtGroups();
        return ResponseEntity.ok(ApiResponse.success("Báo cáo phân loại nợ 5 nhóm CIC (Thông tư 11/2021/TT-NHNN)", report));
    }
}

