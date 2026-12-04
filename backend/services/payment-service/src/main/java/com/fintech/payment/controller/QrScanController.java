package com.fintech.payment.controller;

import com.fintech.payment.dto.ApiResponse;
import com.fintech.payment.dto.VietQrDecodeRequest;
import com.fintech.payment.dto.VietQrDecodeResponse;
import com.fintech.payment.service.VietQrService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/payments/qr")
@RequiredArgsConstructor
public class QrScanController {

    private final VietQrService vietQrService;

    @PostMapping("/scan")
    public ResponseEntity<ApiResponse<VietQrDecodeResponse>> scanQr(
            @RequestBody(required = false) VietQrDecodeRequest request,
            @RequestParam(required = false) String qrString,
            @RequestParam(required = false) String qrText,
            @RequestParam(required = false) String qrCode,
            @RequestParam(required = false) String code) {
        String raw = VietQrDecodeRequest.resolveRaw(request, qrString, qrText, qrCode, code);
        if (raw == null || raw.isBlank()) {
            return ResponseEntity.badRequest().body(ApiResponse.<VietQrDecodeResponse>builder()
                    .success(false)
                    .message("Thiếu chuỗi mã QR")
                    .build());
        }
        VietQrDecodeResponse response = vietQrService.scanQrPayload(raw);
        return ResponseEntity.ok(ApiResponse.<VietQrDecodeResponse>builder()
                .success(true)
                .message("Quét mã QR thành công")
                .data(response)
                .build());
    }
}
