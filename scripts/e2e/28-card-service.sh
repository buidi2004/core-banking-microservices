#!/usr/bin/env bash
set -euo pipefail

CARD_URL="${CARD_URL:-http://localhost:8087}"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
INTERNAL_KEY="${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

JWT_SECRET="${JWT_SECRET:-}"
if [[ -z "$JWT_SECRET" && -f "${ROOT_DIR}/.env" ]]; then
  JWT_SECRET="$(grep -E '^JWT_SECRET=' "${ROOT_DIR}/.env" | head -n1 | cut -d'=' -f2- || true)"
fi
JWT_SECRET="${JWT_SECRET:-SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}"

E2E_USER_ID="c4444444-4444-4444-4444-444444444444"

echo "==> [1/6] Health, Readyz & Metrics (${CARD_URL})"
grep -q '"UP"' <<< "$(curl -fsS "${CARD_URL}/healthz")"
grep -q '"READY"' <<< "$(curl -fsS "${CARD_URL}/readyz")"
grep -q 'go_goroutines' <<< "$(curl -fsS "${CARD_URL}/metrics")"

echo "==> [2/6] Auth & Admin RBAC checks (401 without auth, 403 for ROLE_USER on /admin)"
code_unauth="$(curl -s -o /dev/null -w '%{http_code}' "${CARD_URL}/api/v1/cards")"
[[ "$code_unauth" == "401" ]] || { echo "Expected 401, got $code_unauth" >&2; exit 1; }

code_cust_adm="$(curl -s -o /dev/null -w '%{http_code}' \
  -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Roles: ROLE_USER" \
  "${CARD_URL}/api/v1/cards/admin")"
[[ "$code_cust_adm" == "403" ]] || { echo "Expected 403 for customer /admin, got $code_cust_adm" >&2; exit 1; }

USER_JWT="$(python3 - << PY
import base64, hashlib, hmac, json, time
def b64u(b): return base64.urlsafe_b64encode(b).decode().rstrip('=')
hdr = b64u(json.dumps({"alg":"HS256","typ":"JWT"}, separators=(',',':')).encode())
pl = b64u(json.dumps({"sub":"${E2E_USER_ID}","type":"ACCESS","role":"ROLE_USER","roles":["ROLE_USER"],"kycTier":"VERIFIED","jti":f"card-{int(time.time()*1000)}","exp":int(time.time())+300}, separators=(',',':')).encode())
sig = b64u(hmac.new("${JWT_SECRET}".encode(), f"{hdr}.{pl}".encode(), hashlib.sha256).digest())
print(f"{hdr}.{pl}.{sig}")
PY
)"

echo "==> [3/6] Gateway default /api/v1/cards -> card-service:8087 (starter pack) + X-Legacy-Cards rollback check"
gw_cards="$(curl -fsS -D - -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/cards")"
grep -q '"SEN HỒNG VISA SIGNATURE"' <<< "$gw_cards"
grep -qi 'X-Trace-Id:' <<< "$gw_cards"

legacy_hdrs="$(curl -fsS -D - -H "Authorization: Bearer ${USER_JWT}" -H "X-Legacy-Cards: true" "${GATEWAY_URL}/api/v1/cards")"
grep -q '"success":true' <<< "$legacy_hdrs"

echo "==> [4/6] Issue physical DEBIT card via Gateway, update status & settings"
ISSUE_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/cards/issue" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "Content-Type: application/json" \
  -d '{"type":"DEBIT","physical":true,"deliveryAddress":"123 Vo Van Tan, Q3"}')"
CARD_ID="$(echo "$ISSUE_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])')"

curl -fsS -X PATCH "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/status" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "Content-Type: application/json" \
  -d '{"status":"FROZEN"}' | grep -q '"status":"LOCKED"'

curl -fsS -X PATCH "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/status" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "Content-Type: application/json" \
  -d '{"status":"ACTIVE"}' | grep -q '"status":"ACTIVE"'

curl -fsS -X PUT "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/settings" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "Content-Type: application/json" \
  -d '{"onlinePayment":true,"intlPayment":false,"contactless":true,"atmWithdraw":true,"limit":10000000}' | grep -q '"available":10000000'

echo "==> [5/6] ISO 8583 authorization switch (POS 00, International blocked 57, Insufficient limit 51) + idempotency"
IDEM_AUTH="e2e-card-auth-${CARD_ID}"
for _ in 1 2; do
  auth_ok="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/authorize" \
    -H "Authorization: Bearer ${USER_JWT}" \
    -H "X-Idempotency-Key: ${IDEM_AUTH}" \
    -H "Content-Type: application/json" \
    -d '{"amountVnd":1500000,"currency":"VND","channel":"POS","merchantId":"M-001","mcc":"5411","stan":"111222","rrn":"RRN111222"}')"
  grep -q '"isoResponseCode":"00"' <<< "$auth_ok"
  grep -q '"availableLimitAfterVnd":8500000' <<< "$auth_ok"
done

auth_intl="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/authorize" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-card-intl-${CARD_ID}" \
  -H "Content-Type: application/json" \
  -d '{"amountVnd":100000,"currency":"VND","channel":"ECOM","international":true,"stan":"111223","rrn":"RRN111223"}')"
grep -q '"isoResponseCode":"57"' <<< "$auth_intl"

auth_lim="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/cards/${CARD_ID}/authorize" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-card-lim-${CARD_ID}" \
  -H "Content-Type: application/json" \
  -d '{"amountVnd":9000000,"currency":"VND","channel":"POS","stan":"111224","rrn":"RRN111224"}')"
grep -q '"isoResponseCode":"51"' <<< "$auth_lim"

echo "==> [6/6] Staff /admin card directory check"
curl -fsS -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Roles: ROLE_TELLER" \
  "${CARD_URL}/api/v1/cards/admin" | grep -q "$CARD_ID"

echo "E2E 28-card-service PASSED (cardId=${CARD_ID})."
