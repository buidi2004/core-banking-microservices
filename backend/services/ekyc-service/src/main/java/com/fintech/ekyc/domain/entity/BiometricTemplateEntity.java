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
@Table(name = "biometric_templates")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class BiometricTemplateEntity {

    @Id
    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(name = "embedding_json", columnDefinition = "TEXT", nullable = false)
    private String embeddingJson;

    @Column(name = "model_name", length = 64, nullable = false)
    @Builder.Default
    private String modelName = "w600k_r50.onnx";

    @Column(name = "model_version", length = 64, nullable = false)
    @Builder.Default
    private String modelVersion = "arcface-w600k-r50@1.0.0";

    @Column(name = "model_sha256", length = 64)
    private String modelSha256;

    @Column(name = "source_session_id", length = 64)
    private String sourceSessionId;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private Instant updatedAt;
}
