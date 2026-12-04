package com.fintech.payment.dto;

import com.fasterxml.jackson.annotation.JsonAlias;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VietQrDecodeRequest {
    @JsonAlias({"qrCode", "code", "vietQr"})
    private String qrString;
    private String qrText;

    public String getQrString() {
        if (qrString != null && !qrString.isBlank()) {
            return qrString;
        }
        return qrText;
    }

    public static String resolveRaw(VietQrDecodeRequest request, String... queryCandidates) {
        if (request != null && request.getQrString() != null && !request.getQrString().isBlank()) {
            return request.getQrString();
        }
        if (queryCandidates != null) {
            for (String candidate : queryCandidates) {
                if (candidate != null && !candidate.isBlank()) {
                    return candidate;
                }
            }
        }
        return null;
    }
}

