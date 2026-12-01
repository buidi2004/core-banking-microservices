-- ==============================================================================
-- MIGRATION V11: CHỈ MỤC TỐI ƯU HÓA TÌM KIẾM ĐỊNH DANH & PHIÊN ĐĂNG NHẬP
-- Database: ewallet_identity_db
-- ==============================================================================

-- 1. Functional index cho account_alias không phân biệt chữ hoa/thường
CREATE INDEX IF NOT EXISTS idx_users_lower_account_alias
    ON users (LOWER(account_alias));

-- 2. Prefix pattern index cho truy vấn LIKE 'identifier@%' trên LOWER(email)
CREATE INDEX IF NOT EXISTS idx_users_lower_email_pattern
    ON users (LOWER(email) text_pattern_ops);

-- 3. Composite index cho upsert user_sessions theo (user_id, device_id)
CREATE INDEX IF NOT EXISTS idx_sessions_user_device
    ON user_sessions (user_id, device_id);
