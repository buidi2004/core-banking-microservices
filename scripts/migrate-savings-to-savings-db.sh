#!/usr/bin/env bash
set -euo pipefail

# Idempotent ETL: copy existing savings_accounts from ewallet_payment_db (:5435)
# to ewallet_savings_db (:5439) for Kotlin savings-wealth-service cutover.

PAYMENT_PG_CONTAINER="${PAYMENT_PG_CONTAINER:-ewallet-postgres-payment}"
POLYGLOT_PG_CONTAINER="${POLYGLOT_PG_CONTAINER:-ewallet-postgres-polyglot}"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Exporting savings_accounts from ${PAYMENT_PG_CONTAINER}..."
docker exec "$PAYMENT_PG_CONTAINER" psql -U payment_db_user -d ewallet_payment_db -c \
  "\copy (SELECT id, user_id, wallet_id, account_number, product_type, product_name, principal, interest_rate, term_months, expected_interest, COALESCE(accrued_interest, 0), COALESCE(rollover_type, 'AUTO_ROLLOVER_ALL'), status, start_date, maturity_date, settled_date, settled_amount, COALESCE(created_at, NOW()), COALESCE(updated_at, NOW()) FROM savings_accounts) TO STDOUT WITH CSV" \
  > "${TMP_DIR}/savings_accounts.csv"

ROW_COUNT="$(wc -l < "${TMP_DIR}/savings_accounts.csv" || echo 0)"
echo " -> Exported ${ROW_COUNT} savings_accounts rows."

if [[ "${ROW_COUNT}" -eq 0 ]]; then
  echo " -> No rows to migrate."
  exit 0
fi

docker cp "${TMP_DIR}/savings_accounts.csv" "${POLYGLOT_PG_CONTAINER}:/tmp/savings_accounts.csv"

docker exec -i "$POLYGLOT_PG_CONTAINER" psql -v ON_ERROR_STOP=1 -U savings_db_user -d ewallet_savings_db << 'SQL'
CREATE TEMP TABLE tmp_savings_accounts (
    id uuid,
    user_id varchar(64),
    wallet_id varchar(64),
    account_number varchar(50),
    product_type varchar(50),
    product_name varchar(120),
    principal numeric(19,2),
    interest_rate numeric(5,2),
    term_months int,
    expected_interest numeric(19,2),
    accrued_interest numeric(19,2),
    rollover_type varchar(40),
    status varchar(24),
    start_date date,
    maturity_date date,
    settled_date timestamptz,
    settled_amount numeric(19,2),
    created_at timestamptz,
    updated_at timestamptz
);
\copy tmp_savings_accounts FROM '/tmp/savings_accounts.csv' WITH CSV;

INSERT INTO savings_accounts (
    id, user_id, wallet_id, account_number, product_type, product_name,
    principal, interest_rate, term_months, expected_interest, accrued_interest,
    rollover_type, status, start_date, maturity_date, settled_date, settled_amount,
    created_at, updated_at
)
SELECT
    id, user_id, wallet_id, account_number, product_type, product_name,
    principal, interest_rate, term_months, expected_interest, accrued_interest,
    rollover_type, status, start_date, maturity_date, settled_date, settled_amount,
    created_at, updated_at
FROM tmp_savings_accounts
ON CONFLICT (account_number) DO NOTHING;

DROP TABLE tmp_savings_accounts;
SQL

echo "==> Migrated savings_accounts to ewallet_savings_db idempotently."
