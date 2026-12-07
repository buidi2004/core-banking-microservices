package com.fintech.ekyc.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(name = "biometric_template_gallery")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class BiometricTemplateGalleryEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(name = "template_kind", length = 32, nullable = false)
    private String templateKind;

    @Column(name = "embedding_encrypted", columnDefinition = "TEXT", nullable = false)
    private String embeddingEncrypted;

    @Column(name = "quality_score", nullable = false)
    @Builder.Default
    private double qualityScore = 1.0;

    @Column(name = "model_name", length = 64, nullable = false)
    private String modelName;

    @Column(name = "model_version", length = 64, nullable = false)
    private String modelVersion;

    @Column(name = "model_sha256", length = 64)
    private String modelSha256;

    @Column(name = "source_session_id", length = 64)
    private String sourceSessionId;

    @Column(nullable = false)
    @Builder.Default
    private boolean active = true;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;
}
