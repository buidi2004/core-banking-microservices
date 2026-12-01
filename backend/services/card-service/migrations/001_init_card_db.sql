-- Migration 001: Card Service schema (ewallet_card_db)

CREATE TABLE IF NOT EXISTS cards (
    id                TEXT PRIMARY KEY,
    user_id           TEXT NOT NULL,
    card_number       TEXT NOT NULL UNIQUE,
    masked_number     TEXT NOT NULL,
    card_holder       TEXT NOT NULL,
    card_type         TEXT NOT NULL CHECK (card_type IN ('credit', 'debit', 'virtual')),
    card_tier         TEXT NOT NULL,
    scheme            TEXT NOT NULL CHECK (scheme IN ('VISA', 'NAPAS')),
    expiry_date       TEXT NOT NULL,
    cvv               TEXT NOT NULL,
    credit_limit      BIGINT NOT NULL CHECK (credit_limit >= 0),
    available_limit   BIGINT NOT NULL CHECK (available_limit >= 0),
    status            TEXT NOT NULL DEFAULT 'ACTIVE',
    color_scheme      TEXT NOT NULL,
    is_physical       BOOLEAN NOT NULL DEFAULT FALSE,
    delivery_address  TEXT,
    online_payment    BOOLEAN NOT NULL DEFAULT TRUE,
    intl_payment      BOOLEAN NOT NULL DEFAULT TRUE,
    contactless       BOOLEAN NOT NULL DEFAULT TRUE,
    atm_withdraw      BOOLEAN NOT NULL DEFAULT TRUE,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_cards_user_id ON cards (user_id, created_at ASC);

CREATE TABLE IF NOT EXISTS card_authorizations (
    id                    TEXT PRIMARY KEY,
    idempotency_key       TEXT UNIQUE,
    trace_id              TEXT NOT NULL DEFAULT '',
    card_id               TEXT NOT NULL REFERENCES cards(id) ON DELETE CASCADE,
    user_id               TEXT NOT NULL,
    mti                   TEXT NOT NULL,
    processing_code       TEXT NOT NULL DEFAULT '000000',
    amount_vnd            BIGINT NOT NULL CHECK (amount_vnd >= 0),
    currency              TEXT NOT NULL DEFAULT 'VND',
    channel               TEXT NOT NULL,
    merchant_id           TEXT,
    mcc                   TEXT,
    stan                  TEXT NOT NULL,
    rrn                   TEXT NOT NULL,
    approved              BOOLEAN NOT NULL,
    iso_response_code     TEXT NOT NULL,
    auth_code             TEXT,
    decline_reason        TEXT,
    wallet_reservation_id TEXT,
    reversed              BOOLEAN NOT NULL DEFAULT FALSE,
    created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_card_auth_card ON card_authorizations (card_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_card_auth_rrn_stan ON card_authorizations (card_id, rrn, stan);
