package com.fintech.ekyc.dto;

import lombok.*;

import java.util.Map;

/**
 * Payload đồng bộ dữ liệu đọc từ Chip CCCD (NFC) / OCR mặt trước-sau lên hệ thống
 * trước khi hoàn tất xác thực khuôn mặt (Bước 3).
 *
 * Bảo mật QĐ 2345: endpoint này KHÔNG bao giờ tự cấp kycTier=VERIFIED hay verificationStatus=APPROVED;
 * chỉ lưu hồ sơ trạng thái CHIP_CAPTURED cùng ảnh giấy tờ/DG2 và đồng bộ thông tin nhân thân CCCD
 * sang identity-service để Teller/Manager Portal nhìn thấy đầy đủ.
 */
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class KycNfcSyncRequest {

    private String documentNumber;
    private Map<String, Object> nfcData;
    private String chipPhotoBase64;
    private String frontImageBase64;
    private String backImageBase64;
}
