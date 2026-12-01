-- ============================================================================
-- EKYC SERVICE - V1__init_ekyc_db.sql
-- Database: ewallet_ekyc_db (duy nhất sở hữu dữ liệu nghiệp vụ & audit eKYC)
-- ============================================================================

CREATE TABLE IF NOT EXISTS ekyc_sessions (
    id VARCHAR(64) PRIMARY KEY,
    user_id VARCHAR(64) NOT NULL,
    purpose VARCHAR(32) NOT NULL DEFAULT 'EKYC_ONBOARDING',
    status VARCHAR(32) NOT NULL DEFAULT 'INITIATED',
    current_step VARCHAR(32) NOT NULL DEFAULT 'SESSION_CREATED',
    nonce_hash VARCHAR(128) NOT NULL,
    challenges_csv VARCHAR(255),
    device_id VARCHAR(128),
    used BOOLEAN NOT NULL DEFAULT FALSE,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_sessions_user ON ekyc_sessions(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS ekyc_applications (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(64) NOT NULL,
    session_id VARCHAR(64),
    document_type VARCHAR(32) NOT NULL DEFAULT 'CHIP_ID_CARD',
    document_number VARCHAR(64) NOT NULL,
    document_number_hash VARCHAR(128),
    document_number_masked VARCHAR(32),
    front_image_url VARCHAR(255) NOT NULL,
    back_image_url VARCHAR(255),
    face_image_url VARCHAR(255) NOT NULL,
    front_object_key VARCHAR(255),
    back_object_key VARCHAR(255),
    chip_object_key VARCHAR(255),
    selfie_object_key VARCHAR(255),
    ocr_extracted_data TEXT,
    nfc_data TEXT,
    verification_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    decision VARCHAR(32),
    liveness_score DOUBLE PRECISION,
    face_similarity DOUBLE PRECISION,
    reject_reason TEXT,
    verified_by VARCHAR(64),
    verified_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_apps_user ON ekyc_applications(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_ekyc_apps_status ON ekyc_applications(verification_status);
CREATE INDEX IF NOT EXISTS idx_ekyc_apps_doc_num ON ekyc_applications(document_number);

CREATE TABLE IF NOT EXISTS ekyc_step_results (
    id VARCHAR(36) PRIMARY KEY,
    session_id VARCHAR(64) NOT NULL,
    application_id VARCHAR(36),
    step_type VARCHAR(32) NOT NULL,
    status VARCHAR(32) NOT NULL,
    latency_ms INTEGER,
    raw_scores_json TEXT,
    model_versions_json TEXT,
    error_code VARCHAR(64),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_steps_session ON ekyc_step_results(session_id, created_at);

CREATE TABLE IF NOT EXISTS biometric_templates (
    user_id VARCHAR(64) PRIMARY KEY,
    embedding_json TEXT NOT NULL,
    model_name VARCHAR(64) NOT NULL DEFAULT 'w600k_r50.onnx',
    model_version VARCHAR(64) NOT NULL DEFAULT 'arcface-w600k-r50@1.0.0',
    model_sha256 VARCHAR(64),
    source_session_id VARCHAR(64),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS ekyc_audit_logs (
    id VARCHAR(36) PRIMARY KEY,
    session_id VARCHAR(64),
    application_id VARCHAR(36),
    user_id VARCHAR(64) NOT NULL,
    actor_id VARCHAR(64) NOT NULL,
    actor_role VARCHAR(32),
    action VARCHAR(64) NOT NULL,
    details_json TEXT,
    model_versions_json TEXT,
    ip_address VARCHAR(64),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_audit_user ON ekyc_audit_logs(user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS ekyc_outbox_events (
    id VARCHAR(36) PRIMARY KEY,
    aggregate_id VARCHAR(64) NOT NULL,
    event_type VARCHAR(64) NOT NULL,
    topic VARCHAR(128) NOT NULL,
    payload_json TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    retry_count INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    sent_at TIMESTAMP WITH TIME ZONE
);

CREATE INDEX IF NOT EXISTS idx_ekyc_outbox_pending ON ekyc_outbox_events(status, created_at);
