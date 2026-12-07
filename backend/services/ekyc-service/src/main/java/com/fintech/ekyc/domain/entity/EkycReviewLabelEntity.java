package com.fintech.ekyc.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(name = "ekyc_review_labels")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class EkycReviewLabelEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "application_id", length = 36, nullable = false)
    private String applicationId;

    @Column(name = "session_id", length = 64)
    private String sessionId;

    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(name = "ai_decision", length = 32)
    private String aiDecision;

    @Column(name = "reviewer_decision", length = 32, nullable = false)
    private String reviewerDecision;

    @Column(name = "reviewer_id", length = 64, nullable = false)
    private String reviewerId;

    @Column(columnDefinition = "TEXT")
    private String reason;

    @Column(name = "liveness_score")
    private Double livenessScore;

    @Column(name = "face_similarity")
    private Double faceSimilarity;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;
}
