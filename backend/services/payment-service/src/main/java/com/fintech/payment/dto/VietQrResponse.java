package com.fintech.payment.dto;

import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class VietQrResponse {
    private String qrRaw;
    private String qrCodeString;
    private String qrString;
    private String qrCode;

    @JsonInclude(JsonInclude.Include.NON_NULL)
    private String qrDataUrl;

    private String bankBin;
    private String accountNumber;
    private BigDecimal amount;
    private String purpose;
}

