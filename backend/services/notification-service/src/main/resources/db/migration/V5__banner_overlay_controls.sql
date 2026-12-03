-- ============================================================================
-- NOTIFICATION SERVICE - V5__banner_overlay_controls.sql
-- Cho phép Admin tùy chỉnh độ mờ lớp phủ trắng/màu và tông chữ trên Banner
-- ============================================================================

ALTER TABLE promotions
    ADD COLUMN IF NOT EXISTS overlay_opacity INTEGER NOT NULL DEFAULT 45,
    ADD COLUMN IF NOT EXISTS overlay_color VARCHAR(20),
    ADD COLUMN IF NOT EXISTS text_tone VARCHAR(16) NOT NULL DEFAULT 'AUTO';

UPDATE promotions
SET
    overlay_opacity = COALESCE(overlay_opacity, 45),
    text_tone = COALESCE(NULLIF(text_tone, ''), 'AUTO')
WHERE overlay_opacity IS NULL
   OR text_tone IS NULL
   OR text_tone = '';
