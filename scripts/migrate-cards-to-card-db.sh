#!/usr/bin/env bash
set -euo pipefail

# One-time idempotent ETL: copy existing cards from ewallet_payment_db (:5435)
# into ewallet_card_db (:5439) for Strangler Fig cutover to Go card-service (:8087).

PAYMENT_PG_CONTAINER="${PAYMENT_PG_CONTAINER:-ewallet-postgres-payment}"
POLYGLOT_PG_CONTAINER="${POLYGLOT_PG_CONTAINER:-ewallet-postgres-polyglot}"

echo "==> Exporting cards from ${PAYMENT_PG_CONTAINER}..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

docker exec "$PAYMENT_PG_CONTAINER" psql -U payment_db_user -d ewallet_payment_db -c \
  "\copy (SELECT id, user_id, card_number, masked_number, card_holder, card_type, card_tier, scheme, expiry_date, cvv, ROUND(credit_limit)::bigint, ROUND(available_limit)::bigint, status, color_scheme, COALESCE(is_physical, false), delivery_address, COALESCE(online_payment, true), COALESCE(intl_payment, true), COALESCE(contactless, true), COALESCE(atm_withdraw, true), COALESCE(created_at, NOW()), COALESCE(updated_at, NOW()) FROM cards) TO STDOUT WITH CSV" \
  > "${TMP_DIR}/cards.csv"

echo "==> Importing cards into ${POLYGLOT_PG_CONTAINER} (ewallet_card_db) idempotently..."
docker cp "${TMP_DIR}/cards.csv" "${POLYGLOT_PG_CONTAINER}:/tmp/cards.csv"

docker exec -i "$POLYGLOT_PG_CONTAINER" psql -v ON_ERROR_STOP=1 -U card_db_user -d ewallet_card_db << 'SQL'
CREATE TEMP TABLE tmp_cards (
    id TEXT,
    user_id TEXT,
    card_number TEXT,
    masked_number TEXT,
    card_holder TEXT,
    card_type TEXT,
    card_tier TEXT,
    scheme TEXT,
    expiry_date TEXT,
    cvv TEXT,
    credit_limit BIGINT,
    available_limit BIGINT,
    status TEXT,
    color_scheme TEXT,
    is_physical BOOLEAN,
    delivery_address TEXT,
    online_payment BOOLEAN,
    intl_payment BOOLEAN,
    contactless BOOLEAN,
    atm_withdraw BOOLEAN,
    created_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ
);
\copy tmp_cards FROM '/tmp/cards.csv' WITH CSV;

INSERT INTO cards (
    id, user_id, card_number, masked_number, card_holder, card_type, card_tier, scheme,
    expiry_date, cvv, credit_limit, available_limit, status, color_scheme, is_physical,
    delivery_address, online_payment, intl_payment, contactless, atm_withdraw, created_at, updated_at
)
SELECT
    id, user_id, card_number, masked_number, card_holder, LOWER(card_type), card_tier, UPPER(scheme),
    expiry_date, cvv, credit_limit, available_limit, UPPER(status), color_scheme, is_physical,
    delivery_address, online_payment, intl_payment, contactless, atm_withdraw, created_at, updated_at
FROM tmp_cards
ON CONFLICT (card_number) DO NOTHING;

SELECT count(*) AS total_cards_in_card_db FROM cards;
SQL

echo "Card DB migration complete."
