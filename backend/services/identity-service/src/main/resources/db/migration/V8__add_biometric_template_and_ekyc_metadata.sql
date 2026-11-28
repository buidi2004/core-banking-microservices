-- ==============================================================================
-- MIGRATION V8: BỔ SUNG BIOMETRIC FACE TEMPLATE & METADATA HẬU KIỂM eKYC
-- Service: identity-service
-- ==============================================================================

ALTER TABLE user_kycs ADD COLUMN IF NOT EXISTS liveness_score DOUBLE PRECISION;
ALTER TABLE user_kycs ADD COLUMN IF NOT EXISTS face_similarity DOUBLE PRECISION;
ALTER TABLE user_kycs ADD COLUMN IF NOT EXISTS ekyc_session_id VARCHAR(64);
ALTER TABLE user_kycs ADD COLUMN IF NOT EXISTS decision VARCHAR(32);

CREATE TABLE IF NOT EXISTS user_biometric_templates (
    user_id VARCHAR(36) PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    embedding_json TEXT NOT NULL,
    model_version VARCHAR(64) NOT NULL DEFAULT 'arcface-w600k-r50',
    source_session_id VARCHAR(64),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
