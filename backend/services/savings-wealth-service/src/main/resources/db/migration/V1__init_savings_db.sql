CREATE TABLE IF NOT EXISTS savings_accounts (
    id UUID PRIMARY KEY,
    user_id VARCHAR(64) NOT NULL,
    wallet_id VARCHAR(64) NOT NULL,
    account_number VARCHAR(50) UNIQUE NOT NULL,
    product_type VARCHAR(50) NOT NULL,
    product_name VARCHAR(120) NOT NULL,
    principal NUMERIC(19, 2) NOT NULL,
    interest_rate NUMERIC(5, 2) NOT NULL,
    term_months INT NOT NULL,
    expected_interest NUMERIC(19, 2) NOT NULL,
    accrued_interest NUMERIC(19, 2) NOT NULL DEFAULT 0,
    rollover_type VARCHAR(40) NOT NULL DEFAULT 'AUTO_ROLLOVER_ALL',
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    start_date DATE NOT NULL,
    maturity_date DATE NOT NULL,
    settled_date TIMESTAMPTZ,
    settled_amount NUMERIC(19, 2),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_savings_user ON savings_accounts(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_savings_status ON savings_accounts(status);
