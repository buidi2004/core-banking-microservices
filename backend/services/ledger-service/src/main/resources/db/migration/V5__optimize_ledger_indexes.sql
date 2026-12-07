-- ============================================================================
-- LEDGER SERVICE - V5__optimize_ledger_indexes.sql
-- Tối ưu index cho truy vấn tổng hợp sổ cái & prefix tài khoản 1011 / 4211
-- ============================================================================

CREATE INDEX IF NOT EXISTS idx_ledger_accounts_code_pattern
    ON ledger_accounts (code text_pattern_ops);

CREATE INDEX IF NOT EXISTS idx_ledger_postings_side_amount_account
    ON ledger_postings (side) INCLUDE (amount, account_id);
