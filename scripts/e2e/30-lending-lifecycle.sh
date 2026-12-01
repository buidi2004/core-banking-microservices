#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LENDING_URL="${LENDING_URL:-http://localhost:8089}"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
INTERNAL_KEY="${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}"

# Load JWT_SECRET from .env if present
JWT_SECRET="${JWT_SECRET:-}"
if [[ -z "$JWT_SECRET" && -f "${ROOT_DIR}/.env" ]]; then
  JWT_SECRET="$(grep -E '^JWT_SECRET=' "${ROOT_DIR}/.env" | head -n1 | cut -d'=' -f2- || true)"
fi
JWT_SECRET="${JWT_SECRET:-SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}"

E2E_USER_ID="c3333333-3333-3333-3333-333333333333"
E2E_WALLET_ID="33333333-3333-3333-3333-333333333333"

echo "==> [1/7] Health, Readyz, Metrics & Public /products (${LENDING_URL})"
grep -q '"UP"' <<< "$(curl -fsS "${LENDING_URL}/healthz")"
grep -q '"READY"' <<< "$(curl -fsS "${LENDING_URL}/readyz")"
grep -q 'http_requests_received_total' <<< "$(curl -fsS "${LENDING_URL}/metrics")"
grep -q 'VAY_TIEU_DUNG_NHANH' <<< "$(curl -fsS "${LENDING_URL}/api/v1/loans/products")"

echo "==> [2/7] Gateway default cutover route /api/v1/loans/** -> lending-service:8089 (without X-Canary)"
gw_headers="$(curl -fsS -D - "${GATEWAY_URL}/api/v1/loans/products")"
grep -q 'VAY_THAU_CHI' <<< "$gw_headers"
grep -qi 'Server: Kestrel' <<< "$gw_headers"
code_gw_unauth="$(curl -s -o /dev/null -w '%{http_code}' "${GATEWAY_URL}/api/v1/loans")"
[[ "$code_gw_unauth" == "401" ]] || { echo "Expected 401 from Gateway default /api/v1/loans without JWT, got $code_gw_unauth" >&2; exit 1; }
legacy_headers="$(curl -fsS -D - -H "X-Legacy-Loans: true" "${GATEWAY_URL}/api/v1/loans/products")"
if grep -qi 'Server: Kestrel' <<< "$legacy_headers"; then
  echo "Expected X-Legacy-Loans rollback route to hit Java payment-service, got Kestrel" >&2
  exit 1
fi

echo "==> [3/7] Auth & RBAC enforcement (401 without auth)"
code_unauth="$(curl -s -o /dev/null -w '%{http_code}' "${LENDING_URL}/api/v1/loans")"
[[ "$code_unauth" == "401" ]] || { echo "Expected 401, got $code_unauth" >&2; exit 1; }

echo "==> [4/7] Seed dedicated E2E wallet in ewallet_wallet_db (initial balance 5,000,000 VND)"
docker exec -i ewallet-postgres-wallet psql -v ON_ERROR_STOP=1 -U wallet_db_user -d ewallet_wallet_db << SQL
INSERT INTO wallets (id, user_id, balance, reserved_balance, currency, status, daily_limit, daily_spent, version, created_at, updated_at)
VALUES ('${E2E_WALLET_ID}', '${E2E_USER_ID}', 5000000, 0, 'VND', 'ACTIVE', 500000000, 0, 1, NOW(), NOW())
ON CONFLICT (id) DO UPDATE SET balance = 5000000, reserved_balance = 0, status = 'ACTIVE', updated_at = NOW();
SQL

PIN_TOKEN="$(python3 - << PY
import base64, hashlib, hmac, json, time
def b64u(b): return base64.urlsafe_b64encode(b).decode().rstrip('=')
hdr = b64u(json.dumps({"alg":"HS256","typ":"JWT"}, separators=(',',':')).encode())
pl = b64u(json.dumps({"sub":"${E2E_USER_ID}","type":"PIN_TOKEN","scope":"TRANSACTION_AUTH","exp":int(time.time())+600}, separators=(',',':')).encode())
sig = b64u(hmac.new("${JWT_SECRET}".encode(), f"{hdr}.{pl}".encode(), hashlib.sha256).digest())
print(f"{hdr}.{pl}.{sig}")
PY
)"

echo "==> [5/7] Apply 15M / 6M loan & verify RBAC/Maker-Checker 403s"
APPLY_RESP="$(curl -fsS -X POST "${LENDING_URL}/api/v1/loans/apply" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Id: ${E2E_USER_ID}" \
  -d "{\"walletId\":\"${E2E_WALLET_ID}\",\"productType\":\"VAY_TIEU_DUNG_NHANH\",\"amount\":15000000,\"termMonths\":6,\"purpose\":\"E2E Loan\",\"pinToken\":\"${PIN_TOKEN}\"}")"
LOAN_ID="$(echo "$APPLY_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])')"

code_cust="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
  -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Id: cust-1" -H "X-User-Roles: ROLE_USER" \
  "${LENDING_URL}/api/v1/loans/${LOAN_ID}/approve")"
[[ "$code_cust" == "403" ]] || { echo "Expected 403 for ROLE_USER, got $code_cust" >&2; exit 1; }

code_self="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
  -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Id: ${E2E_USER_ID}" -H "X-User-Roles: ROLE_TELLER" \
  "${LENDING_URL}/api/v1/loans/${LOAN_ID}/approve")"
[[ "$code_self" == "403" ]] || { echo "Expected 403 Maker-Checker self-approve, got $code_self" >&2; exit 1; }

echo "==> [6/7] Teller approves -> payment-service disburses +15,000,000 VND to wallet"
curl -fsS -X POST "${LENDING_URL}/api/v1/loans/${LOAN_ID}/approve" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Id: teller1" \
  -H "X-User-Roles: ROLE_TELLER" | grep -q '"status":"DISBURSED"'

BAL_AFTER_DISB="$(docker exec ewallet-postgres-wallet psql -U wallet_db_user -d ewallet_wallet_db -tAc "SELECT balance FROM wallets WHERE id='${E2E_WALLET_ID}';")"
[[ "$BAL_AFTER_DISB" == "20000000" ]] || { echo "Expected wallet balance 20000000 after disburse, got $BAL_AFTER_DISB" >&2; exit 1; }

echo "==> [7/7] Idempotent term 1 repay (2,680,000) + early settle (12,625,000) + CIC report"
IDEM_REPAY="e2e-repay-${LOAN_ID}"
for _ in 1 2; do
  curl -fsS -X POST "${LENDING_URL}/api/v1/loans/${LOAN_ID}/repay" \
    -H "Content-Type: application/json" \
    -H "X-Internal-Key: ${INTERNAL_KEY}" \
    -H "X-User-Id: ${E2E_USER_ID}" \
    -H "X-Idempotency-Key: ${IDEM_REPAY}" \
    -d "{\"termNumber\":1,\"pinToken\":\"${PIN_TOKEN}\"}" | grep -q '"status":"PAID"'
done

BAL_AFTER_REPAY="$(docker exec ewallet-postgres-wallet psql -U wallet_db_user -d ewallet_wallet_db -tAc "SELECT balance FROM wallets WHERE id='${E2E_WALLET_ID}';")"
[[ "$BAL_AFTER_REPAY" == "17320000" ]] || { echo "Expected wallet balance 17320000 after idempotent repay, got $BAL_AFTER_REPAY" >&2; exit 1; }

curl -fsS -X POST "${LENDING_URL}/api/v1/loans/${LOAN_ID}/settle" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Id: ${E2E_USER_ID}" \
  -d "{\"pinToken\":\"${PIN_TOKEN}\"}" | grep -q '"status":"SETTLED"'

BAL_AFTER_SETTLE="$(docker exec ewallet-postgres-wallet psql -U wallet_db_user -d ewallet_wallet_db -tAc "SELECT balance FROM wallets WHERE id='${E2E_WALLET_ID}';")"
[[ "$BAL_AFTER_SETTLE" == "4695000" ]] || { echo "Expected wallet balance 4695000 after early settle, got $BAL_AFTER_SETTLE" >&2; exit 1; }

curl -fsS -X POST "${LENDING_URL}/api/v1/loans/admin/cic-classify" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Roles: ROLE_MANAGER" | grep -q '"totalLoans"'

echo "==> [8/8] Dual-run Java vs C# schedule comparison log & Prometheus metric check"
grep -q 'LENDING_DUAL_RUN_MATCH' <<< "$(docker logs --since 5m ewallet-lending-service 2>&1)"
grep -q 'lending_dual_run_comparisons_total{result="match",product_type="VAY_TIEU_DUNG_NHANH"}' <<< "$(curl -fsS "${LENDING_URL}/metrics")"

echo "E2E 30-lending-lifecycle PASSED (loanId=${LOAN_ID}, finalBalance=${BAL_AFTER_SETTLE}, dualRun=MATCH)."
