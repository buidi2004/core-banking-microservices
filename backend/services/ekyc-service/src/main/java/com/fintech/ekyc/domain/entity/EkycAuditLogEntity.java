package com.fintech.ekyc.domain.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.*;
import org.hibernate.annotations.CreationTimestamp;

import java.time.Instant;

@Entity
@Table(name = "ekyc_audit_logs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class EkycAuditLogEntity {

    @Id
    @Column(length = 36, nullable = false)
    private String id;

    @Column(name = "session_id", length = 64)
    private String sessionId;

    @Column(name = "application_id", length = 36)
    private String applicationId;

    @Column(name = "user_id", length = 64, nullable = false)
    private String userId;

    @Column(name = "actor_id", length = 64, nullable = false)
    private String actorId;

    @Column(name = "actor_role", length = 32)
    private String actorRole;

    @Column(length = 64, nullable = false)
    private String action;

    @Column(name = "details_json", columnDefinition = "TEXT")
    private String detailsJson;

    @Column(name = "model_versions_json", columnDefinition = "TEXT")
    private String modelVersionsJson;

    @Column(name = "ip_address", length = 64)
    private String ipAddress;

    @CreationTimestamp
    @Column(name = "created_at", updatable = false)
    private Instant createdAt;
}
