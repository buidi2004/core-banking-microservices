#!/usr/bin/env bash
set -euo pipefail

# One-time idempotent ETL: copy LoanContract + LoanScheduleItem from ewallet_payment_db (:5435)
# to ewallet_lending_db (:5439) for Strangler Fig migration (Phase P4).

PAYMENT_PG_CONTAINER="${PAYMENT_PG_CONTAINER:-ewallet-postgres-payment}"
POLYGLOT_PG_CONTAINER="${POLYGLOT_PG_CONTAINER:-ewallet-postgres-polyglot}"

echo "==> Exporting loan_contracts and loan_schedule_items from ${PAYMENT_PG_CONTAINER}..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

docker exec "$PAYMENT_PG_CONTAINER" psql -U payment_db_user -d ewallet_payment_db -c \
  "\copy (SELECT id, user_id, wallet_id, contract_number, product_type, product_name, principal_amount, annual_interest_rate, term_months, total_interest, total_repayment, remaining_principal, monthly_payment, purpose, status, approved_by, approved_at, reject_reason, disbursed_at, first_due_date, COALESCE(cic_group, 1), COALESCE(cic_group_name, 'Nhóm 1 - Nợ đủ tiêu chuẩn'), COALESCE(overdue_days, 0), COALESCE(risk_provision_amount, 0.00), COALESCE(created_at, NOW()), COALESCE(updated_at, NOW()) FROM loan_contracts) TO STDOUT WITH CSV" \
  > "${TMP_DIR}/loan_contracts.csv"

docker exec "$PAYMENT_PG_CONTAINER" psql -U payment_db_user -d ewallet_payment_db -c \
  "\copy (SELECT id, loan_contract_id, term_number, due_date, principal_amount, interest_amount, total_amount, remaining_balance, status, paid_date, COALESCE(created_at, NOW()), COALESCE(updated_at, NOW()) FROM loan_schedule_items) TO STDOUT WITH CSV" \
  > "${TMP_DIR}/loan_schedule_items.csv"

echo "==> Importing into ${POLYGLOT_PG_CONTAINER} (ewallet_lending_db) idempotently..."
docker cp "${TMP_DIR}/loan_contracts.csv" "${POLYGLOT_PG_CONTAINER}:/tmp/loan_contracts.csv"
docker cp "${TMP_DIR}/loan_schedule_items.csv" "${POLYGLOT_PG_CONTAINER}:/tmp/loan_schedule_items.csv"

docker exec -i "$POLYGLOT_PG_CONTAINER" psql -v ON_ERROR_STOP=1 -U lending_db_user -d ewallet_lending_db << 'SQL'
CREATE TEMP TABLE tmp_loan_contracts (
    id uuid,
    user_id varchar(64),
    wallet_id varchar(64),
    contract_number varchar(64),
    product_type varchar(50),
    product_name varchar(120),
    principal_amount numeric(19,2),
    annual_interest_rate numeric(5,2),
    term_months int,
    total_interest numeric(19,2),
    total_repayment numeric(19,2),
    remaining_principal numeric(19,2),
    monthly_payment numeric(19,2),
    purpose varchar(255),
    status varchar(32),
    approved_by varchar(80),
    approved_at timestamptz,
    reject_reason varchar(255),
    disbursed_at timestamptz,
    first_due_date date,
    cic_group int,
    cic_group_name varchar(120),
    overdue_days int,
    risk_provision_amount numeric(19,2),
    created_at timestamptz,
    updated_at timestamptz
);
\copy tmp_loan_contracts FROM '/tmp/loan_contracts.csv' WITH CSV;

INSERT INTO loan_contracts (
    id, user_id, wallet_id, contract_number, product_type, product_name,
    principal_amount, annual_interest_rate, term_months, total_interest,
    total_repayment, remaining_principal, monthly_payment, purpose, status,
    approved_by, approved_at, reject_reason, disbursed_at, first_due_date,
    cic_group, cic_group_name, overdue_days, risk_provision_amount,
    accrued_interest, late_penalty_amount, created_at, updated_at
)
SELECT
    id, user_id, wallet_id, contract_number, product_type, product_name,
    principal_amount, annual_interest_rate, term_months, total_interest,
    total_repayment, remaining_principal, monthly_payment, purpose, status,
    approved_by, approved_at, reject_reason, disbursed_at, first_due_date,
    cic_group, cic_group_name, overdue_days, risk_provision_amount,
    0, 0, created_at, updated_at
FROM tmp_loan_contracts
ON CONFLICT (contract_number) DO NOTHING;

CREATE TEMP TABLE tmp_loan_schedule_items (
    id uuid,
    loan_contract_id uuid,
    term_number int,
    due_date date,
    principal_amount numeric(19,2),
    interest_amount numeric(19,2),
    total_amount numeric(19,2),
    remaining_balance numeric(19,2),
    status varchar(20),
    paid_date date,
    created_at timestamptz,
    updated_at timestamptz
);
\copy tmp_loan_schedule_items FROM '/tmp/loan_schedule_items.csv' WITH CSV;

INSERT INTO loan_schedule_items (
    id, loan_contract_id, term_number, due_date,
    principal_amount, interest_amount, total_amount, remaining_balance,
    status, paid_date, created_at, updated_at
)
SELECT
    s.id, s.loan_contract_id, s.term_number, s.due_date,
    s.principal_amount, s.interest_amount, s.total_amount, s.remaining_balance,
    s.status, s.paid_date, s.created_at, s.updated_at
FROM tmp_loan_schedule_items s
WHERE EXISTS (SELECT 1 FROM loan_contracts c WHERE c.id = s.loan_contract_id)
ON CONFLICT (loan_contract_id, term_number) DO NOTHING;
SQL

docker exec "$POLYGLOT_PG_CONTAINER" rm -f /tmp/loan_contracts.csv /tmp/loan_schedule_items.csv
echo "Loan ETL migration completed cleanly."
