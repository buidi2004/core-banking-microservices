-- ============================================================================
-- NOTIFICATION SERVICE - V3__optimize_notification_indexes.sql
-- Bổ sung chỉ mục composite, partial và JSONB để tăng tốc truy vấn màn Thông báo
-- ============================================================================

-- 1. Truy vấn phân trang theo (user_id, type) sắp xếp mới nhất trước
CREATE INDEX IF NOT EXISTS idx_notifications_user_type_created
    ON notifications (user_id, type, created_at DESC);

-- 2. Partial index siêu nhỏ cho đếm số thông báo chưa đọc (unread-count)
CREATE INDEX IF NOT EXISTS idx_notifications_unread_user
    ON notifications (user_id)
    WHERE is_read = FALSE;

-- 3. Expression index cho chống trùng & làm giàu thông báo theo (user_id, transactionId, status)
CREATE INDEX IF NOT EXISTS idx_notifications_user_tx_status
    ON notifications (user_id, (data_payload->>'transactionId'), (data_payload->>'status'), created_at DESC)
    WHERE data_payload ? 'transactionId';
