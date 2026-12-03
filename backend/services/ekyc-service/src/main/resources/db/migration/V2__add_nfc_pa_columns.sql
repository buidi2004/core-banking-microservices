-- ============================================================================
-- EKYC SERVICE - V2__add_nfc_pa_columns.sql
-- Bổ sung cột & bảng audit cho ICAO 9303 Passive Authentication (CSCA -> DSC -> EF.SOD)
-- ============================================================================

ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_status VARCHAR(32);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_dsc_subject VARCHAR(512);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_csca_subject VARCHAR(512);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_dsc_fingerprint_sha256 VARCHAR(128);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_verified_dgs VARCHAR(255);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_error_code VARCHAR(64);
ALTER TABLE ekyc_applications ADD COLUMN IF NOT EXISTS pa_verified_at TIMESTAMP WITH TIME ZONE;

CREATE TABLE IF NOT EXISTS ekyc_nfc_pa_verifications (
    id VARCHAR(36) PRIMARY KEY,
    pa_status VARCHAR(32) NOT NULL,
    dsc_subject VARCHAR(512),
    csca_subject VARCHAR(512),
    dsc_serial VARCHAR(128),
    dsc_fingerprint_sha256 VARCHAR(128),
    sod_sha256 VARCHAR(128),
    digest_algorithm VARCHAR(32),
    verified_dgs VARCHAR(255),
    chip_photo_matched BOOLEAN,
    error_code VARCHAR(64),
    error_message TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ekyc_nfc_pa_status ON ekyc_nfc_pa_verifications(pa_status, created_at DESC);
