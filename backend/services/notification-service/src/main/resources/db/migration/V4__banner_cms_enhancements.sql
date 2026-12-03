-- ============================================================================
-- NOTIFICATION SERVICE - V4__banner_cms_enhancements.sql
-- Mở rộng bảng promotions thành Banner CMS đầy đủ + bảng banner_media lưu ảnh upload
-- ============================================================================

ALTER TABLE promotions
    ADD COLUMN IF NOT EXISTS placement VARCHAR(30) NOT NULL DEFAULT 'ALL',
    ADD COLUMN IF NOT EXISTS display_order INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS category VARCHAR(50),
    ADD COLUMN IF NOT EXISTS badge_text VARCHAR(80),
    ADD COLUMN IF NOT EXISTS highlight_text VARCHAR(120) DEFAULT 'TỪ SEN HỒNG BANK',
    ADD COLUMN IF NOT EXISTS button_text VARCHAR(60),
    ADD COLUMN IF NOT EXISTS target_route VARCHAR(255),
    ADD COLUMN IF NOT EXISTS image_url TEXT,
    ADD COLUMN IF NOT EXISTS is_deleted BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP,
    ADD COLUMN IF NOT EXISTS created_by VARCHAR(64),
    ADD COLUMN IF NOT EXISTS updated_by VARCHAR(64);

-- Backfill dữ liệu từ rules_json cho các campaign hiện có
UPDATE promotions
SET
    category = COALESCE(NULLIF(category, ''), NULLIF(rules_json->>'category', ''), LOWER(type)),
    badge_text = COALESCE(NULLIF(badge_text, ''), NULLIF(rules_json->>'badge', ''), UPPER(type)),
    highlight_text = COALESCE(NULLIF(highlight_text, ''), 'TỪ SEN HỒNG BANK'),
    button_text = COALESCE(NULLIF(button_text, ''), NULLIF(rules_json->>'buttonText', ''), 'Khám phá'),
    target_route = COALESCE(NULLIF(target_route, ''), NULLIF(rules_json->>'route', ''), '/promotions'),
    image_url = COALESCE(
        NULLIF(image_url, ''),
        NULLIF(rules_json->>'imagePath', ''),
        CASE LOWER(COALESCE(NULLIF(rules_json->>'category', ''), type))
            WHEN 'deposit' THEN 'assets/images/banners/clean_visa_banner.png'
            WHEN 'referral' THEN 'assets/images/banners/vietnam_halong_bay.jpg'
            WHEN 'savings' THEN 'assets/images/banners/clean_stellar_banner.png'
            WHEN 'bills' THEN 'assets/images/banners/clean_jcb_banner.png'
            WHEN 'bill' THEN 'assets/images/banners/clean_jcb_banner.png'
            WHEN 'p2p' THEN 'assets/images/banners/vietnam_phu_quoc.jpg'
            WHEN 'transaction_count' THEN 'assets/images/banners/vietnam_phu_quoc.jpg'
            ELSE 'assets/images/banners/clean_visa_banner.png'
        END
    ),
    display_order = CASE
        WHEN display_order > 0 THEN display_order
        WHEN UPPER(type) = 'DEPOSIT' THEN 1
        WHEN UPPER(type) = 'REFERRAL' THEN 2
        WHEN UPPER(type) = 'SAVINGS' THEN 3
        WHEN UPPER(type) = 'BILL' THEN 4
        WHEN UPPER(type) = 'TRANSACTION_COUNT' THEN 5
        ELSE 10
    END
WHERE category IS NULL
   OR badge_text IS NULL
   OR button_text IS NULL
   OR target_route IS NULL
   OR image_url IS NULL
   OR display_order = 0;

CREATE INDEX IF NOT EXISTS idx_promotions_cms_active
    ON promotions (is_deleted, is_active, placement, display_order, start_date, end_date);

-- Bảng banner_media: lưu ảnh banner PNG/JPEG/WEBP upload từ Web Admin Portal
-- (Bền vững qua Docker rebuild vì không phụ thuộc filesystem tạm trong container)
CREATE TABLE IF NOT EXISTS banner_media (
    id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    file_name    VARCHAR(255) NOT NULL,
    content_type VARCHAR(50) NOT NULL,
    byte_size    BIGINT NOT NULL,
    sha256       VARCHAR(64) NOT NULL,
    data         BYTEA NOT NULL,
    created_by   VARCHAR(64),
    created_at   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);
