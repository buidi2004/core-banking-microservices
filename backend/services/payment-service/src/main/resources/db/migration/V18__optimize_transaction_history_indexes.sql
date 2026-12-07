-- ==============================================================================
-- MIGRATION V18: TỐI ƯU COMPOSITE INDEX CHO LỊCH SỬ GIAO DỊCH & CẢNH BÁO AML
-- Database: ewallet_payment_db
-- ==============================================================================

CREATE INDEX IF NOT EXISTS idx_transactions_source_created
    ON transactions (source_wallet_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_transactions_target_active_created
    ON transactions (target_wallet_id, created_at DESC)
    WHERE status <> 'REVERSED';

CREATE INDEX IF NOT EXISTS idx_transactions_amount_created
    ON transactions (amount, created_at DESC);
