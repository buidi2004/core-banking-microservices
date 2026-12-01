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
@Table(name = "ekyc_sessions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class EkycSessionEntity {

    @Id
    @Column(length = 64, nullable = false)
    private String id;

    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(length = 32, nullable = false)
    @Builder.Default
    private String purpose = "EKYC_ONBOARDING";

    @Column(length = 32, nullable = false)
    @Builder.Default
    private String status = "INITIATED";

    @Column(name = "current_step", length = 32, nullable = false)
    @Builder.Default
    private String currentStep = "SESSION_CREATED";

    @Column(name = "nonce_hash", length = 128, nullable = false)
    private String nonceHash;

    @Column(name = "challenges_csv", length = 255)
    private String challengesCsv;

    @Column(name = "device_id", length = 128)
    private String deviceId;

    @Column(nullable = false)
    @Builder.Default
    private boolean used = false;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private Instant updatedAt;
}
