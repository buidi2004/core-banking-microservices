package com.fintech.ekyc.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

@Entity
@Table(name = "ekyc_applications")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class EkycApplicationEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(name = "session_id", length = 64)
    private String sessionId;

    @Column(name = "document_type", length = 32, nullable = false)
    @Builder.Default
    private String documentType = "CHIP_ID_CARD";

    @Column(name = "document_number", length = 64, nullable = false)
    private String documentNumber;

    @Column(name = "document_number_hash", length = 128)
    private String documentNumberHash;

    @Column(name = "document_number_masked", length = 32)
    private String documentNumberMasked;

    @Column(name = "front_image_url", length = 255, nullable = false)
    private String frontImageUrl;

    @Column(name = "back_image_url", length = 255)
    private String backImageUrl;

    @Column(name = "face_image_url", length = 255, nullable = false)
    private String faceImageUrl;

    @Column(name = "front_object_key", length = 255)
    private String frontObjectKey;

    @Column(name = "back_object_key", length = 255)
    private String backObjectKey;

    @Column(name = "chip_object_key", length = 255)
    private String chipObjectKey;

    @Column(name = "selfie_object_key", length = 255)
    private String selfieObjectKey;

    @Column(name = "ocr_extracted_data", columnDefinition = "TEXT")
    private String ocrExtractedData;

    @Column(name = "nfc_data", columnDefinition = "TEXT")
    private String nfcData;

    @Column(name = "pa_status", length = 32)
    private String paStatus;

    @Column(name = "pa_dsc_subject", length = 512)
    private String paDscSubject;

    @Column(name = "pa_csca_subject", length = 512)
    private String paCscaSubject;

    @Column(name = "pa_dsc_fingerprint_sha256", length = 128)
    private String paDscFingerprintSha256;

    @Column(name = "pa_verified_dgs", length = 255)
    private String paVerifiedDgs;

    @Column(name = "pa_error_code", length = 64)
    private String paErrorCode;

    @Column(name = "pa_verified_at")
    private Instant paVerifiedAt;

    @Column(name = "verification_status", length = 20, nullable = false)
    @Builder.Default
    private String verificationStatus = "PENDING";

    @Column(length = 32)
    private String decision;

    @Column(name = "liveness_score")
    private Double livenessScore;

    @Column(name = "face_similarity")
    private Double faceSimilarity;

    @Column(name = "reject_reason", columnDefinition = "TEXT")
    private String rejectReason;

    @Column(name = "verified_by", length = 64)
    private String verifiedBy;

    @Column(name = "verified_at")
    private Instant verifiedAt;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private Instant updatedAt;
}
