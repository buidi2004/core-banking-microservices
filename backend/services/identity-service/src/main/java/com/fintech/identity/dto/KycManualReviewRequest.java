package com.fintech.identity.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.*;

import java.util.List;
import java.util.Map;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class KycManualReviewRequest {

    @NotBlank(message = "userId is required")
    private String userId;

    private String sessionId;
    private Double livenessScore;
    private Double similarity;
    private String documentNumber;
    private String reason;
    private List<Double> faceEmbedding;
    private Map<String, Object> nfcData;
    private String chipPhotoBase64;
    private String frontImageBase64;
    private String backImageBase64;
    private String selfieBase64;
}
