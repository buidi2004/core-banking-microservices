ALTER TABLE savings_accounts
    ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(128);

CREATE UNIQUE INDEX IF NOT EXISTS uq_savings_idempotency_key
    ON savings_accounts(idempotency_key)
    WHERE idempotency_key IS NOT NULL;
