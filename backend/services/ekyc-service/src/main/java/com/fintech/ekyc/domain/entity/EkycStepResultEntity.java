package com.fintech.ekyc.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(name = "ekyc_step_results")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class EkycStepResultEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "session_id", length = 64, nullable = false)
    private String sessionId;

    @Column(name = "application_id", length = 36)
    private String applicationId;

    @Column(name = "step_type", length = 32, nullable = false)
    private String stepType;

    @Column(length = 32, nullable = false)
    private String status;

    @Column(name = "latency_ms")
    private Integer latencyMs;

    @Column(name = "raw_scores_json", columnDefinition = "TEXT")
    private String rawScoresJson;

    @Column(name = "model_versions_json", columnDefinition = "TEXT")
    private String modelVersionsJson;

    @Column(name = "error_code", length = 64)
    private String errorCode;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;
}
