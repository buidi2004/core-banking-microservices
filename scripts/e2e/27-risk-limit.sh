#!/usr/bin/env bash
set -euo pipefail

RISK_URL="${RISK_URL:-http://localhost:8086}"
INTERNAL_KEY="${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}"

echo "==> [1/6] Health & Readyz (${RISK_URL})"
curl -fsS "${RISK_URL}/healthz" | grep -q '"UP"'
curl -fsS "${RISK_URL}/readyz" | grep -q '"READY"'

echo "==> [2/6] Auth/RBAC rejection checks (401 without key, 403 for ROLE_CUSTOMER)"
code_unauth="$(curl -s -o /dev/null -w '%{http_code}' "${RISK_URL}/api/v1/risk/rules")"
[[ "$code_unauth" == "401" ]] || { echo "Expected 401, got $code_unauth" >&2; exit 1; }

code_cust="$(curl -s -o /dev/null -w '%{http_code}' \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_CUSTOMER" \
  "${RISK_URL}/api/v1/risk/rules")"
[[ "$code_cust" == "403" ]] || { echo "Expected 403, got $code_cust" >&2; exit 1; }

echo "==> [3/6] Evaluate APPROVE & fail-closed BLOCK boundary"
resp_ok="$(curl -fsS -X POST "${RISK_URL}/api/v1/risk/evaluate" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d '{"transactionId":"e2e-risk-1","userId":"e2e-user-1","amountVnd":1500000,"transactionType":"TRANSFER","channel":"APP","kycTier":"TIER_2"}')"
echo "$resp_ok" | grep -q '"decision":"APPROVE"'

resp_blk="$(curl -fsS -X POST "${RISK_URL}/api/v1/risk/evaluate" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d '{"transactionId":"e2e-risk-2","userId":"e2e-user-1","amountVnd":60000000,"transactionType":"TRANSFER","channel":"APP","kycTier":"TIER_2"}')"
echo "$resp_blk" | grep -q '"decision":"BLOCK"'

echo "==> [4/6] Hot-reload dynamic rule publish"
E2E_RULE_VER="${E2E_RULE_VER:-$(( $(date +%s) % 1000000 ))}"
rule_resp="$(curl -fsS -X POST "${RISK_URL}/api/v1/risk/rules" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d "{\"code\":\"E2E_HIGH_ECOM\",\"name\":\"E2E block ecom >= 3M\",\"version\":${E2E_RULE_VER},\"priority\":1,\"action\":\"BLOCK\",\"scoreDelta\":95,\"condition\":{\"minAmountVnd\":3000000,\"channels\":[\"CARD_ECOM\"]}}")"
rule_id="$(echo "$rule_resp" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])')"
curl -fsS -X POST "${RISK_URL}/api/v1/risk/rules/${rule_id}/publish" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" >/dev/null

resp_dyn="$(curl -fsS -X POST "${RISK_URL}/api/v1/risk/evaluate" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d '{"transactionId":"e2e-risk-3","userId":"e2e-user-1","amountVnd":3500000,"transactionType":"TRANSFER","channel":"CARD_ECOM","kycTier":"TIER_2"}')"
echo "$resp_dyn" | grep -q '"E2E_HIGH_ECOM"'

echo "==> [5/6] Verify audit trail persisted"
audit_resp="$(curl -fsS -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Role: ROLE_ADMIN" \
  "${RISK_URL}/api/v1/risk/decisions?transactionId=e2e-risk-3")"
echo "$audit_resp" | grep -q '"e2e-risk-3"'

echo "==> [6/6] Prometheus metrics endpoint"
curl -fsS "${RISK_URL}/metrics" | grep -q 'go_goroutines'

echo "E2E 27-risk-limit PASSED."
