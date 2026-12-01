package com.fintech.ekyc.dto;

import lombok.*;

import java.time.Instant;
import java.util.Map;

@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class KycResponse {

    private String id;
    private String userId;
    private String documentType;
    private String documentNumber;
    private String frontImageUrl;
    private String backImageUrl;
    private String faceImageUrl;
    private String verificationStatus;
    private String rejectReason;
    private String currentKycTier;
    private Double livenessScore;
    private Double faceSimilarity;
    private String ekycSessionId;
    private String decision;
    private Map<String, Object> ocrExtractedData;
    private String chipPhotoBase64;
    private Instant createdAt;
    private Instant verifiedAt;
}
