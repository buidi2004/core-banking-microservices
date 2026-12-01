package com.fintech.ekyc.dto;

import jakarta.validation.constraints.Size;
import lombok.*;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SessionRequest {
    @Size(max = 64)
    private String userId;

    @Size(max = 32)
    @Builder.Default
    private String purpose = "EKYC_ONBOARDING";
}
