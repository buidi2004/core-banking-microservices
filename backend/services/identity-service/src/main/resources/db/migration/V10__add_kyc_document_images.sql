-- ==============================================================================
-- MIGRATION V10: LƯU TRỮ ẢNH GIẤY TỜ CCCD / CHIP DG2 / SELFIE PHỤC VỤ ĐA THIẾT BỊ
-- Service: identity-service
-- ==============================================================================

CREATE TABLE IF NOT EXISTS user_kyc_images (
    user_id VARCHAR(36) PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    chip_photo_b64 TEXT,
    front_image_b64 TEXT,
    back_image_b64 TEXT,
    selfie_image_b64 TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
