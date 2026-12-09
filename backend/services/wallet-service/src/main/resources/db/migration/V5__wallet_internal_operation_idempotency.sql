CREATE TABLE IF NOT EXISTS wallet_internal_operations (
    idempotency_key VARCHAR(255) PRIMARY KEY,
    wallet_id VARCHAR(36) NOT NULL,
    operation_type VARCHAR(16) NOT NULL,
    transaction_id VARCHAR(100) NOT NULL,
    amount BIGINT NOT NULL,
    operation_status VARCHAR(16) NOT NULL,
    balance_after BIGINT
);

CREATE INDEX IF NOT EXISTS idx_wallet_internal_operations_transaction
    ON wallet_internal_operations(transaction_id);
