package com.fintech.ekyc.dto;

import lombok.*;

import java.util.List;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SessionResponse {
    private String sessionId;
    private String nonce;
    private int ttlSeconds;
    @Builder.Default
    private String cryptoScheme = "RSA-OAEP-SHA256 + AES-256-GCM";
    @Builder.Default
    private List<String> challenges = List.of();
}
