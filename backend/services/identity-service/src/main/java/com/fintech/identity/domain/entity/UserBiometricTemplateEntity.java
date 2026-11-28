package com.fintech.identity.domain.entity;

import jakarta.persistence.*;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;
import org.hibernate.annotations.UpdateTimestamp;

import java.time.Instant;

/**
 * Lưu trữ vector đặc trưng khuôn mặt ArcFace 512-d đã xác thực từ eKYC
 * phục vụ đối chiếu 1:1 theo Quyết định 2345/QĐ-NHNN.
 */
@Entity
@Table(name = "user_biometric_templates")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class UserBiometricTemplateEntity {

    @Id
    @Column(name = "user_id", length = 36, nullable = false)
    private String userId;

    @Column(name = "embedding_json", columnDefinition = "TEXT", nullable = false)
    private String embeddingJson;

    @Column(name = "model_version", length = 64, nullable = false)
    @Builder.Default
    private String modelVersion = "arcface-w600k-r50";

    @Column(name = "source_session_id", length = 64)
    private String sourceSessionId;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;

    @UpdateTimestamp
    @Column(name = "updated_at")
    private Instant updatedAt;
}
