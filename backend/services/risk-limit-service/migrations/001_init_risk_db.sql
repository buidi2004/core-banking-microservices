-- Migration 001: Risk & Limit Service schema (ewallet_risk_db)

CREATE TABLE IF NOT EXISTS limit_policies (
    id                      TEXT PRIMARY KEY,
    target_type             TEXT NOT NULL CHECK (target_type IN ('USER', 'KYC_TIER', 'CHANNEL', 'PRODUCT')),
    target_id               TEXT NOT NULL,
    per_transaction_limit   BIGINT NOT NULL CHECK (per_transaction_limit >= 0),
    daily_limit             BIGINT NOT NULL CHECK (daily_limit >= 0),
    monthly_limit           BIGINT NOT NULL CHECK (monthly_limit >= 0),
    updated_by              TEXT NOT NULL DEFAULT 'system',
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (target_type, target_id)
);

CREATE TABLE IF NOT EXISTS risk_rules (
    id              TEXT PRIMARY KEY,
    code            TEXT NOT NULL,
    name            TEXT NOT NULL,
    version         INT NOT NULL DEFAULT 1,
    priority        INT NOT NULL DEFAULT 100,
    action          TEXT NOT NULL CHECK (action IN ('APPROVE', 'REVIEW', 'BLOCK')),
    score_delta     INT NOT NULL DEFAULT 0,
    enabled         BOOLEAN NOT NULL DEFAULT TRUE,
    published       BOOLEAN NOT NULL DEFAULT FALSE,
    condition_json  JSONB NOT NULL,
    created_by      TEXT NOT NULL DEFAULT 'system',
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    published_at    TIMESTAMPTZ,
    UNIQUE (code, version)
);

CREATE INDEX IF NOT EXISTS idx_risk_rules_published
    ON risk_rules (published, enabled, priority)
    WHERE published = TRUE AND enabled = TRUE;

CREATE TABLE IF NOT EXISTS risk_decisions (
    decision_id             TEXT PRIMARY KEY,
    transaction_id          TEXT NOT NULL,
    trace_id                TEXT NOT NULL,
    user_id                 TEXT NOT NULL,
    wallet_id               TEXT NOT NULL DEFAULT '',
    amount_vnd              BIGINT NOT NULL,
    transaction_type        TEXT NOT NULL,
    channel                 TEXT NOT NULL,
    kyc_tier                TEXT NOT NULL,
    decision                TEXT NOT NULL CHECK (decision IN ('APPROVE', 'REVIEW', 'BLOCK')),
    score                   INT NOT NULL DEFAULT 0,
    rule_version            TEXT NOT NULL,
    reason_codes            JSONB NOT NULL DEFAULT '[]'::jsonb,
    shadow_mode             BOOLEAN NOT NULL DEFAULT FALSE,
    fail_open_applied       BOOLEAN NOT NULL DEFAULT FALSE,
    daily_remaining_vnd     BIGINT NOT NULL DEFAULT 0,
    monthly_remaining_vnd   BIGINT NOT NULL DEFAULT 0,
    evaluated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_risk_decisions_tx ON risk_decisions (transaction_id);
CREATE INDEX IF NOT EXISTS idx_risk_decisions_user_time ON risk_decisions (user_id, evaluated_at DESC);

CREATE TABLE IF NOT EXISTS processed_events (
    event_id        TEXT PRIMARY KEY,
    topic           TEXT NOT NULL,
    processed_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed default KYC Tier limits matching contracts/testdata/risk/risk_vectors.v1.json
INSERT INTO limit_policies (id, target_type, target_id, per_transaction_limit, daily_limit, monthly_limit, updated_by)
VALUES
    ('lim-kyc-tier1', 'KYC_TIER', 'TIER_1', 5000000,   10000000,  50000000,   'seed'),
    ('lim-kyc-tier2', 'KYC_TIER', 'TIER_2', 50000000,  50000000,  300000000,  'seed'),
    ('lim-kyc-tier3', 'KYC_TIER', 'TIER_3', 100000000, 200000000, 1000000000, 'seed')
ON CONFLICT (target_type, target_id) DO NOTHING;

-- Seed initial dynamic rules (data-driven, hot-reloadable via Redis)
INSERT INTO risk_rules (id, code, name, version, priority, action, score_delta, enabled, published, condition_json, created_by, published_at)
VALUES
    (
        'rule-vel-5m-v1',
        'VELOCITY_5M_EXCEEDED',
        'Flag high transaction frequency in 5-minute window',
        1,
        10,
        'REVIEW',
        55,
        TRUE,
        TRUE,
        '{"minTxCount5m": 5}'::jsonb,
        'seed',
        NOW()
    ),
    (
        'rule-untrusted-device-high-v1',
        'UNTRUSTED_DEVICE_HIGH_VALUE',
        'Review high-value transaction on untrusted device (>= 50% per-tx limit)',
        1,
        20,
        'REVIEW',
        60,
        TRUE,
        TRUE,
        '{"deviceTrusted": false, "minPerTxRatioPercent": 50}'::jsonb,
        'seed',
        NOW()
    )
ON CONFLICT (code, version) DO NOTHING;
