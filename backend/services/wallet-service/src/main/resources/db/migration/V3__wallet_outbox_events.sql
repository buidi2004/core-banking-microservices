-- ============================================================================
-- WALLET CORE SERVICE - V3__wallet_outbox_events.sql
-- Mẫu Transactional Outbox (cùng bố cục với outbox_events của payment-service).
--
-- Nghiệp vụ:
--  - Sự kiện cần phát lên Kafka được ghi trong CÙNG transaction DB với thay đổi
--    nghiệp vụ của ví, để không bao giờ mất sự kiện khi broker lỗi tạm thời.
--  - Trường hợp sử dụng: đóng tài khoản còn số dư → event ACCOUNT_CLOSURE để
--    Ledger hạch toán Nợ TK tiền gửi khách / Có TK treo chờ (suspense).
--  - WalletOutboxRelay quét status = 'PENDING' và publish; lỗi thì giữ PENDING thử lại.
-- ============================================================================

CREATE TABLE IF NOT EXISTS outbox_events (
    id VARCHAR(36) PRIMARY KEY,              -- đồng thời là eventId của KafkaEventEnvelope (ổn định qua mỗi lần retry)
    aggregate_type VARCHAR(50) NOT NULL,     -- WALLET
    aggregate_id VARCHAR(36) NOT NULL,       -- Wallet ID
    event_type VARCHAR(100) NOT NULL,        -- ACCOUNT_CLOSURE
    payload JSONB NOT NULL,                  -- WalletBalanceChangedPayload
    status VARCHAR(20) NOT NULL DEFAULT 'PENDING', -- PENDING, PUBLISHED
    retry_count INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    published_at TIMESTAMP WITH TIME ZONE
);

CREATE INDEX IF NOT EXISTS idx_wallet_outbox_status_created ON outbox_events(status, created_at);
