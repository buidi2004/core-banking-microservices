-- Bổ sung hạn mức tối đa mỗi giao dịch (> 100 triệu theo KYC tier) và hạn mức kênh E-Com/ATM
ALTER TABLE wallets
    ADD COLUMN IF NOT EXISTS max_per_transaction BIGINT NOT NULL DEFAULT 100000000,
    ADD COLUMN IF NOT EXISTS ecom_daily_limit BIGINT NOT NULL DEFAULT 50000000,
    ADD COLUMN IF NOT EXISTS atm_daily_limit BIGINT NOT NULL DEFAULT 50000000;
