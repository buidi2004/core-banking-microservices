-- ============================================================================
-- EKYC SERVICE - V3__biometric_gallery_and_dedup.sql
-- Gallery đa template mã hóa AES-GCM (phục vụ 1:N dedup) + nhãn hậu kiểm HITL
-- ============================================================================

CREATE TABLE IF NOT EXISTS biometric_template_gallery (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(64) NOT NULL,
    template_kind VARCHAR(32) NOT NULL,
    embedding_encrypted TEXT NOT NULL,
    quality_score DOUBLE PRECISION NOT NULL DEFAULT 1.0,
    model_name VARCHAR(64) NOT NULL,
    model_version VARCHAR(64) NOT NULL,
    model_sha256 VARCHAR(64),
    source_session_id VARCHAR(64),
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_bio_gallery_user_active
    ON biometric_template_gallery(user_id, active, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_bio_gallery_model_active
    ON biometric_template_gallery(model_version, active);

CREATE TABLE IF NOT EXISTS ekyc_review_labels (
    id VARCHAR(36) PRIMARY KEY,
    application_id VARCHAR(36) NOT NULL,
    session_id VARCHAR(64),
    user_id VARCHAR(64) NOT NULL,
    ai_decision VARCHAR(32),
    reviewer_decision VARCHAR(32) NOT NULL,
    reviewer_id VARCHAR(64) NOT NULL,
    reason TEXT,
    liveness_score DOUBLE PRECISION,
    face_similarity DOUBLE PRECISION,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_review_labels_app
    ON ekyc_review_labels(application_id, created_at DESC);
