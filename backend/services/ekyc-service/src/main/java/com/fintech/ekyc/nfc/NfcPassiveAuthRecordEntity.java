package com.fintech.ekyc.nfc;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(name = "ekyc_nfc_pa_verifications")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class NfcPassiveAuthRecordEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "pa_status", length = 32, nullable = false)
    private String paStatus;

    @Column(name = "dsc_subject", length = 512)
    private String dscSubject;

    @Column(name = "csca_subject", length = 512)
    private String cscaSubject;

    @Column(name = "dsc_serial", length = 128)
    private String dscSerial;

    @Column(name = "dsc_fingerprint_sha256", length = 128)
    private String dscFingerprintSha256;

    @Column(name = "sod_sha256", length = 128)
    private String sodSha256;

    @Column(name = "digest_algorithm", length = 32)
    private String digestAlgorithm;

    @Column(name = "verified_dgs", length = 255)
    private String verifiedDgs;

    @Column(name = "chip_photo_matched")
    private Boolean chipPhotoMatched;

    @Column(name = "error_code", length = 64)
    private String errorCode;

    @Column(name = "error_message", columnDefinition = "TEXT")
    private String errorMessage;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;
}
