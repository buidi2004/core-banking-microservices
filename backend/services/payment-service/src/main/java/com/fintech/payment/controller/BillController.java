package com.fintech.payment.controller;

import com.fintech.payment.dto.*;
import com.fintech.payment.security.PinTokenValidator;
import com.fintech.payment.service.BillService;
import jakarta.validation.Valid;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@Slf4j
@RestController
@RequestMapping("/api/v1/bills")
public class BillController {

    private static final long QD2345_THRESHOLD = 10_000_000L;

    private final BillService billService;
    private final PinTokenValidator pinTokenValidator;

    public BillController(BillService billService) {
        this(billService, null);
    }

    @Autowired
    public BillController(BillService billService,
                          @Autowired(required = false) PinTokenValidator pinTokenValidator) {
        this.billService = billService;
        this.pinTokenValidator = pinTokenValidator;
    }

    @GetMapping("/lookup")
    public ResponseEntity<ApiResponse<BillLookupResponse>> lookup(
            @RequestParam(value = "type", required = false) String type,
            @RequestParam(value = "billType", required = false) String billType,
            @RequestParam(value = "customerCode", required = false) String customerCode,
            @RequestParam(value = "code", required = false) String code) {
        String effectiveType = type != null && !type.isBlank() ? type : billType;
        String effectiveCode = customerCode != null && !customerCode.isBlank() ? customerCode : code;
        if (effectiveType == null || effectiveCode == null) {
            return ResponseEntity.badRequest().body(ApiResponse.error("MISSING_PARAM", "Cần truyền type (hoặc billType) và customerCode (hoặc code)"));
        }
        BillLookupResponse res = billService.lookupBill(effectiveType, effectiveCode);
        return ResponseEntity.ok(ApiResponse.success("Thông tin hóa đơn cần thanh toán", res));
    }

    @PostMapping("/pay")
    public ResponseEntity<ApiResponse<BillPaymentResponse>> pay(
            @RequestHeader(value = "X-User-Id", defaultValue = "test-user") String userId,
            @RequestHeader(value = "X-Biometric-Token", required = false) String headerBiometricToken,
            @Valid @RequestBody BillPaymentRequest request) {
        if (request.getAmount() != null && request.getAmount().longValue() >= QD2345_THRESHOLD) {
            if (!hasValidBiometric(userId, request.getPinToken(), request.getBiometricToken(), headerBiometricToken)) {
                return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(ApiResponse.error(
                        "BIOMETRIC_AUTH_REQUIRED",
                        "Thanh toán hóa đơn từ 10.000.000 VND trở lên bắt buộc phải xác thực sinh trắc học khuôn mặt theo Quyết định 2345/QĐ-NHNN"
                ));
            }
        }
        BillPaymentResponse res = billService.payBill(userId, request);
        return ResponseEntity.ok(ApiResponse.success("Thanh toán hóa đơn thành công", res));
    }

    @PostMapping("/topup")
    public ResponseEntity<ApiResponse<PhoneTopupResponse>> topup(
            @RequestHeader(value = "X-User-Id", defaultValue = "test-user") String userId,
            @RequestHeader(value = "X-Biometric-Token", required = false) String headerBiometricToken,
            @Valid @RequestBody PhoneTopupRequest request) {
        if (request.getAmount() != null && request.getAmount().longValue() >= QD2345_THRESHOLD) {
            if (!hasValidBiometric(userId, request.getPinToken(), request.getBiometricToken(), headerBiometricToken)) {
                return ResponseEntity.status(HttpStatus.BAD_REQUEST).body(ApiResponse.error(
                        "BIOMETRIC_AUTH_REQUIRED",
                        "Giao dịch từ 10.000.000 VND trở lên bắt buộc phải xác thực sinh trắc học khuôn mặt theo Quyết định 2345/QĐ-NHNN"
                ));
            }
        }
        PhoneTopupResponse res = billService.topupPhone(userId, request);
        return ResponseEntity.ok(ApiResponse.success("Nạp tiền điện thoại thành công", res));
    }

    private boolean hasValidBiometric(String userId, String pinToken, String bodyBioToken, String headerBioToken) {
        if (pinTokenValidator == null) {
            return true;
        }
        String bioToken = (bodyBioToken != null && !bodyBioToken.isBlank()) ? bodyBioToken : headerBioToken;
        return (bioToken != null && !bioToken.isBlank() && pinTokenValidator.consumeBiometricToken(bioToken, userId))
                || (pinToken != null && !pinToken.isBlank()
                    && pinTokenValidator.isBiometricToken(pinToken)
                    && pinTokenValidator.consumeBiometricToken(pinToken, userId));
    }

    /**
     * Quản lý ủy thác trích nợ tự động hóa đơn (Auto-Debit Bill Subscriptions)
     */
    @PostMapping("/subscriptions")
    public ResponseEntity<ApiResponse<BillSubscriptionResponse>> createSubscription(
            @RequestHeader(value = "X-User-Id", defaultValue = "user-me") String userId,
            @Valid @RequestBody CreateBillSubscriptionRequest request) {
        BillSubscriptionResponse res = billService.createSubscription(userId, request);
        return ResponseEntity.ok(ApiResponse.success("Đăng ký trích nợ tự động hóa đơn thành công", res));
    }

    @GetMapping("/subscriptions")
    public ResponseEntity<ApiResponse<java.util.List<BillSubscriptionResponse>>> getMySubscriptions(
            @RequestHeader(value = "X-User-Id", defaultValue = "user-me") String userId) {
        java.util.List<BillSubscriptionResponse> list = billService.getUserSubscriptions(userId);
        return ResponseEntity.ok(ApiResponse.success("Danh sách ủy thác trích nợ tự động", list));
    }

    @DeleteMapping("/subscriptions/{id}")
    public ResponseEntity<ApiResponse<BillSubscriptionResponse>> cancelSubscription(
            @RequestHeader(value = "X-User-Id", defaultValue = "user-me") String userId,
            @PathVariable("id") java.util.UUID id) {
        BillSubscriptionResponse res = billService.cancelSubscription(id, userId);
        return ResponseEntity.ok(ApiResponse.success("Hủy ủy thác trích nợ tự động thành công", res));
    }

    @PostMapping("/subscriptions/execute-due")
    public ResponseEntity<ApiResponse<java.util.Map<String, Object>>> executeDue() {
        java.util.Map<String, Object> summary = billService.executeDueSubscriptions();
        return ResponseEntity.ok(ApiResponse.success("Quét và trích nợ tự động hóa đơn đến hạn", summary));
    }
}

