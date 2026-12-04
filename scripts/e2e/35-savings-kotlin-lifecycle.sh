#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
SAVINGS_URL="${SAVINGS_URL:-http://localhost:8099}"

JWT_SECRET="${JWT_SECRET:-}"
if [[ -z "$JWT_SECRET" && -f "${ROOT_DIR}/.env" ]]; then
  JWT_SECRET="$(grep -E '^JWT_SECRET=' "${ROOT_DIR}/.env" | head -n1 | cut -d'=' -f2- || true)"
fi
JWT_SECRET="${JWT_SECRET:-SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}"

RUN_SUFFIX="$(date +%s)"
E2E_USER_ID="d4444444-4444-4444-4444-444444444444"
E2E_WALLET_ID="44444444-4444-4444-4444-444444444444"
MANAGER_USER_ID="m0000001-0000-0000-0000-000000000001"

sign_jwt() {
  local sub="$1"
  local role="$2"
  local name="$3"
  python3 - "$JWT_SECRET" "$sub" "$role" "$name" << 'PY'
import base64, hashlib, hmac, json, sys, time, uuid
secret, sub, role, name = sys.argv[1:5]
def b64u(b): return base64.urlsafe_b64encode(b).decode().rstrip('=')
now = int(time.time())
hdr = b64u(json.dumps({"alg": "HS256", "typ": "JWT"}, separators=(',', ':')).encode())
pl = b64u(json.dumps({
    "jti": str(uuid.uuid4()),
    "sub": sub,
    "phone": "0904444444",
    "role": role,
    "roles": [role],
    "kycTier": "VERIFIED",
    "name": name,
    "type": "ACCESS",
    "iat": now,
    "exp": now + 1800,
}, separators=(',', ':')).encode())
sig = b64u(hmac.new(secret.encode(), f"{hdr}.{pl}".encode(), hashlib.sha256).digest())
print(f"{hdr}.{pl}.{sig}")
PY
}

USER_JWT="$(sign_jwt "$E2E_USER_ID" "ROLE_USER" "Polyglot E2E User")"
MANAGER_JWT="$(sign_jwt "$MANAGER_USER_ID" "ROLE_MANAGER" "Manager Le Hoang C")"

get_wallet_balance() {
  docker exec ewallet-postgres-wallet psql -U wallet_db_user -d ewallet_wallet_db -tAc \
    "SELECT balance FROM wallets WHERE id='${E2E_WALLET_ID}';" | tr -d '[:space:]'
}

echo "==> [1/6] Direct health check on Kotlin savings-wealth-service (:8099)"
grep -q '"savings-wealth-service"' <<< "$(curl -fsS "${SAVINGS_URL}/healthz")"
grep -q '"kotlin"' <<< "$(curl -fsS "${SAVINGS_URL}/healthz")"

echo "==> [2/6] Gateway routes, RBAC, and X-Legacy-Savings rollback toggle"
grep -q '"TIET_KIEM_PHAT_LOC"' <<< "$(curl -fsS "${GATEWAY_URL}/api/v1/savings/products")"
grep -q '"TIET_KIEM_PHAT_LOC"' <<< "$(curl -fsS -H "X-Legacy-Savings: true" "${GATEWAY_URL}/api/v1/savings/products")"

code_401="$(curl -s -o /dev/null -w '%{http_code}' "${GATEWAY_URL}/api/v1/savings/accounts")"
[[ "$code_401" == "401" ]] || { echo "Expected 401 without JWT on /savings/accounts, got $code_401" >&2; exit 1; }

code_403="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/savings/admin/accounts")"
[[ "$code_403" == "403" ]] || { echo "Expected 403 for ROLE_USER on /savings/admin/accounts, got $code_403" >&2; exit 1; }

curl -fsS -H "Authorization: Bearer ${MANAGER_JWT}" "${GATEWAY_URL}/api/v1/savings/admin/accounts" | grep -q '"success":true'

echo "==> [3/6] Seed dedicated E2E wallet (50,000,000 VND, ACTIVE)"
docker exec -i ewallet-postgres-wallet psql -v ON_ERROR_STOP=1 -U wallet_db_user -d ewallet_wallet_db << SQL
INSERT INTO wallets (id, user_id, balance, reserved_balance, currency, status, daily_limit, daily_spent, version, created_at, updated_at)
VALUES ('${E2E_WALLET_ID}', '${E2E_USER_ID}', 50000000, 0, 'VND', 'ACTIVE', 500000000, 0, 1, NOW(), NOW())
ON CONFLICT (id) DO UPDATE SET balance = 50000000, reserved_balance = 0, status = 'ACTIVE', daily_spent = 0, updated_at = NOW();
SQL

echo "==> [4/6] Open Savings (10,000,000 VND) -> Partial Withdraw (3,000,000 VND) -> EOD Accrual -> Settle"
OPEN_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/savings/accounts" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-sav-open-${RUN_SUFFIX}" \
  -d "{\"walletId\":\"${E2E_WALLET_ID}\",\"productType\":\"TIET_KIEM_PHAT_LOC\",\"termMonths\":6,\"depositAmount\":10000000,\"rolloverType\":\"AUTO_ROLLOVER_ALL\"}")"
ACC_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$OPEN_RESP")"
ACC_NUM="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["accountNumber"])' <<< "$OPEN_RESP")"
grep -q '"ACTIVE"' <<< "$OPEN_RESP"
[[ "$(get_wallet_balance)" == "40000000" ]] || { echo "Expected wallet=40000000 after open savings, got $(get_wallet_balance)" >&2; exit 1; }

# Idempotency check: retrying same X-Idempotency-Key returns same savings ID without double debiting
RETRY_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/savings/accounts" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-sav-open-${RUN_SUFFIX}" \
  -d "{\"productType\":\"TIET_KIEM_PHAT_LOC\",\"termMonths\":6,\"depositAmount\":10000000,\"rolloverType\":\"AUTO_ROLLOVER_ALL\"}")"
RETRY_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$RETRY_RESP")"
[[ "$RETRY_ID" == "$ACC_ID" ]] || { echo "Expected idempotent retry to return ${ACC_ID}, got ${RETRY_ID}" >&2; exit 1; }
[[ "$(get_wallet_balance)" == "40000000" ]] || { echo "Expected wallet unchanged (40000000) after idempotent retry, got $(get_wallet_balance)" >&2; exit 1; }

# Verify clean downstream error message extraction (no escaped JSON wrapper)
ERR_BODY="$(curl -s -X POST "${GATEWAY_URL}/api/v1/savings/accounts" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"productType":"TIET_KIEM_PHAT_LOC","termMonths":6,"depositAmount":999999999999}')"
grep -qv '\\"errorCode\\"' <<< "$ERR_BODY" || { echo "Expected parsed clean error message, got escaped JSON: $ERR_BODY" >&2; exit 1; }

PARTIAL_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/savings/accounts/${ACC_ID}/withdraw-partial" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-sav-wdp-${RUN_SUFFIX}" \
  -d '{"withdrawAmount":3000000}')"
grep -q '"principalReturned":3000000' <<< "$PARTIAL_RESP"
AFTER_PARTIAL="$(get_wallet_balance)"
[[ "$AFTER_PARTIAL" -ge 43000000 ]] || { echo "Expected wallet>=43000000 after partial withdraw, got $AFTER_PARTIAL" >&2; exit 1; }

ACCRUE_RESP="$(curl -fsS -X POST -H "Authorization: Bearer ${MANAGER_JWT}" "${GATEWAY_URL}/api/v1/savings/admin/accrue-daily")"
PROCESSED="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["processedAccounts"])' <<< "$ACCRUE_RESP")"
[[ "$PROCESSED" -ge 1 ]] || { echo "Expected processedAccounts>=1, got $ACCRUE_RESP" >&2; exit 1; }

SETTLE_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/savings/accounts/${ACC_ID}/settle" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-sav-settle-${RUN_SUFFIX}" \
  -d '{}')"
grep -q '"principalReturned":7000000' <<< "$SETTLE_RESP"
AFTER_SETTLE="$(get_wallet_balance)"
[[ "$AFTER_SETTLE" -ge 50000000 ]] || { echo "Expected wallet>=50000000 after settle, got $AFTER_SETTLE" >&2; exit 1; }

echo "==> [5/6] Verify Postgres persistence in ewallet_savings_db"
SAV_CNT="$(docker exec ewallet-postgres-polyglot psql -U savings_db_user -d ewallet_savings_db -tAc "SELECT count(*) FROM savings_accounts WHERE id='${ACC_ID}' AND status='SETTLED' AND principal=7000000;" | tr -d '[:space:]')"
[[ "$SAV_CNT" == "1" ]] || { echo "Expected 1 SETTLED row in ewallet_savings_db, got $SAV_CNT" >&2; exit 1; }

echo "==> [6/6] Verify async Outbox -> Double-Entry Balanced Ledger in ewallet_ledger_db"
TX_IDS_SQL="$(docker exec ewallet-postgres-payment psql -U payment_db_user -d ewallet_payment_db -tAc "SELECT string_agg(quote_literal(id), ',') FROM transactions WHERE note LIKE '%${ACC_NUM}%';" | tr -d '[:space:]')"
[[ -n "$TX_IDS_SQL" ]] || { echo "Expected payment transactions referencing ${ACC_NUM}" >&2; exit 1; }

ledger_cnt="0"
for _ in $(seq 1 30); do
  ledger_cnt="$(docker exec ewallet-postgres-ledger psql -U ledger_app_user -d ewallet_ledger_db -tAc "SELECT count(*) FROM journal_entries WHERE status='POSTED' AND transaction_id IN (${TX_IDS_SQL});" | tr -d '[:space:]')"
  if [[ "$ledger_cnt" == "3" ]]; then
    break
  fi
  sleep 0.5
done
[[ "$ledger_cnt" == "3" ]] || { echo "Expected 3 POSTED journal_entries for ${ACC_NUM} (deposit, partial withdraw, settle), got $ledger_cnt" >&2; exit 1; }

IMBALANCE="$(docker exec ewallet-postgres-ledger psql -U ledger_app_user -d ewallet_ledger_db -tAc "SELECT COALESCE(SUM(CASE WHEN p.side='DEBIT' THEN p.amount ELSE -p.amount END), 0) FROM ledger_postings p JOIN journal_entries j ON p.journal_entry_id = j.id WHERE j.transaction_id IN (${TX_IDS_SQL});" | tr -d '[:space:]')"
[[ "$IMBALANCE" == "0" || "$IMBALANCE" == "0.00" ]] || { echo "Unbalanced ledger postings delta=$IMBALANCE for ${ACC_NUM}" >&2; exit 1; }

echo "PASS: 35-savings-kotlin-lifecycle E2E completed cleanly."
