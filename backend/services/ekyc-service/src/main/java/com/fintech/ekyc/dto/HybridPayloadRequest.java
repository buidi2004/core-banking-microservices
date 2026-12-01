package com.fintech.ekyc.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.*;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class HybridPayloadRequest {
    @NotBlank
    private String sessionId;
    @NotBlank
    private String nonce;
    @NotBlank
    private String wrappedKey;
    @NotBlank
    private String nonceB64;
    @NotBlank
    private String ciphertext;
}
