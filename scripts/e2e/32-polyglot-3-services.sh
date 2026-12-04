#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
FX_URL="${FX_URL:-http://localhost:8094}"
AML_URL="${AML_URL:-http://localhost:8095}"
LIFESTYLE_URL="${LIFESTYLE_URL:-http://localhost:8096}"
KAFKA_CONTAINER="${KAFKA_CONTAINER:-ewallet-kafka}"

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

get_wallet_col() {
  local col="$1"
  docker exec ewallet-postgres-wallet psql -U wallet_db_user -d ewallet_wallet_db -tAc \
    "SELECT ${col} FROM wallets WHERE id='${E2E_WALLET_ID}';" | tr -d '[:space:]'
}

echo "==> [1/7] Health checks on direct ports (:8094, :8095, :8096)"
grep -q '"database":"cockroachdb"' <<< "$(curl -fsS "${FX_URL}/healthz")"
grep -q '"database":"mongodb-7"' <<< "$(curl -fsS "${AML_URL}/healthz")"
grep -q '"database":"mariadb-11.4"' <<< "$(curl -fsS "${LIFESTYLE_URL}/healthz")"

echo "==> [2/7] Gateway public routes & JWT/RBAC enforcement via :8080"
grep -q '"USD"' <<< "$(curl -fsS "${GATEWAY_URL}/api/v1/fx/rates")"
grep -q '"VN-1823"' <<< "$(curl -fsS "${GATEWAY_URL}/api/v1/lifestyle/flights/deals")"
grep -q '"ST70K"' <<< "$(curl -fsS "${GATEWAY_URL}/api/v1/lifestyle/telco/packages")"

code_fx_401="$(curl -s -o /dev/null -w '%{http_code}' -X POST -H "Content-Type: application/json" -d '{"currency":"USD","foreignAmount":100}' "${GATEWAY_URL}/api/v1/fx/quotes")"
[[ "$code_fx_401" == "401" ]] || { echo "Expected 401 on /fx/quotes without JWT, got $code_fx_401" >&2; exit 1; }

code_aml_401="$(curl -s -o /dev/null -w '%{http_code}' "${GATEWAY_URL}/api/v1/aml/cases")"
[[ "$code_aml_401" == "401" ]] || { echo "Expected 401 on /aml/cases without JWT, got $code_aml_401" >&2; exit 1; }

code_aml_403="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/aml/cases")"
[[ "$code_aml_403" == "403" ]] || { echo "Expected 403 for ROLE_USER on /aml/cases, got $code_aml_403" >&2; exit 1; }

echo "==> [3/7] Seed dedicated E2E wallet (50,000,000 VND, ACTIVE)"
docker exec -i ewallet-postgres-wallet psql -v ON_ERROR_STOP=1 -U wallet_db_user -d ewallet_wallet_db << SQL
INSERT INTO wallets (id, user_id, balance, reserved_balance, currency, status, daily_limit, daily_spent, version, created_at, updated_at)
VALUES ('${E2E_WALLET_ID}', '${E2E_USER_ID}', 50000000, 0, 'VND', 'ACTIVE', 500000000, 0, 1, NOW(), NOW())
ON CONFLICT (id) DO UPDATE SET balance = 50000000, reserved_balance = 0, status = 'ACTIVE', daily_spent = 0, updated_at = NOW();
SQL

echo "==> [4/7] fx-remittance-service (TS + CockroachDB): Sanction block -> Quote -> SWIFT -> Admin Reject Auto-Refund"
code_sanction="$(curl -s -o /tmp/e2e_sanction.json -w '%{http_code}' -X POST "${GATEWAY_URL}/api/v1/remittance/swift" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-sanc-${RUN_SUFFIX}" \
  -d '{"currency":"USD","foreignAmount":100,"beneficiaryName":"VIKTOR PETROV","beneficiaryAccount":"DE89370400440532013000","swiftCode":"VTBRRUMM","bankName":"VTB Bank","countryCode":"RU","purpose":"FAMILY_SUPPORT"}')"
[[ "$code_sanction" == "422" ]] || { echo "Expected 422 AML_SANCTION_BLOCKED, got $code_sanction: $(cat /tmp/e2e_sanction.json)" >&2; exit 1; }
grep -q '"AML_SANCTION_BLOCKED"' /tmp/e2e_sanction.json
[[ "$(get_wallet_col balance)" == "50000000" ]] || { echo "Wallet balance changed after blocked SWIFT transfer!" >&2; exit 1; }

QUOTE_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/fx/quotes" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"currency":"USD","foreignAmount":100}')"
QUOTE_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$QUOTE_RESP")"
QUOTE_TOTAL="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["totalVnd"])' <<< "$QUOTE_RESP")"

SWIFT_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/remittance/swift" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-swift-${RUN_SUFFIX}" \
  -d "{\"quoteId\":\"${QUOTE_ID}\",\"currency\":\"USD\",\"foreignAmount\":100,\"beneficiaryName\":\"NGUYEN VAN NAM\",\"beneficiaryAccount\":\"DE89370400440532013000\",\"swiftCode\":\"DEUTDEFF\",\"bankName\":\"Deutsche Bank\",\"countryCode\":\"DE\",\"purpose\":\"STUDY_ABROAD\"}")"
TRANSFER_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$SWIFT_RESP")"
SWIFT_WALLET_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["walletTransactionId"])' <<< "$SWIFT_RESP")"
grep -q '"DEBITED"' <<< "$SWIFT_RESP"

EXPECTED_AFTER_SWIFT="$((50000000 - QUOTE_TOTAL))"
ACTUAL_AFTER_SWIFT="$(get_wallet_col balance)"
[[ "$ACTUAL_AFTER_SWIFT" == "$EXPECTED_AFTER_SWIFT" ]] || { echo "Expected wallet=${EXPECTED_AFTER_SWIFT}, got ${ACTUAL_AFTER_SWIFT}" >&2; exit 1; }

CRDB_CNT="$(docker exec ewallet-cockroach-remittance ./cockroach sql --insecure -d ewallet_remittance_db --format=tsv -e "SELECT count(*) FROM swift_transfers WHERE id='${TRANSFER_ID}' AND status IN ('DEBITED','TRANSMITTED');" | tail -n1 | tr -d '[:space:]')"
[[ "$CRDB_CNT" == "1" ]] || { echo "Expected 1 row in CockroachDB swift_transfers, got $CRDB_CNT" >&2; exit 1; }

REJECT_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/remittance/admin/swift/${TRANSFER_ID}/reject" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d '{"reason":"E2E reject auto-refund verification"}')"
grep -q '"REVERSED"' <<< "$REJECT_RESP"
[[ "$(get_wallet_col balance)" == "50000000" ]] || { echo "Expected wallet refunded to 50000000 after reject, got $(get_wallet_col balance)" >&2; exit 1; }

# PEP screening -> COMPLIANCE_HOLD in CockroachDB + auto-OPEN AML case in MongoDB
PEP_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/remittance/swift" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-pep-${RUN_SUFFIX}" \
  -d '{"currency":"USD","foreignAmount":50,"beneficiaryName":"ALEXEI VOLKOV","beneficiaryAccount":"DE89370400440532013000","swiftCode":"SABRRUMM","bankName":"Sberbank","countryCode":"RU","purpose":"FAMILY_SUPPORT"}')"
PEP_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$PEP_RESP")"
PEP_MT103="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["mt103Ref"])' <<< "$PEP_RESP")"
grep -q '"COMPLIANCE_HOLD"' <<< "$PEP_RESP"
pep_aml_cnt="$(docker exec ewallet-mongo-aml mongosh --quiet --eval "db.getSiblingDB('ewallet_aml_db').aml_cases.countDocuments({transactionId:'${PEP_MT103}',sourceChannel:'SWIFT_REMITTANCE'})" | tr -d '[:space:]')"
[[ "$pep_aml_cnt" == "1" ]] || { echo "Expected auto-created MongoDB AML case for PEP MT103 ${PEP_MT103}, got $pep_aml_cnt" >&2; exit 1; }
curl -fsS -X POST "${GATEWAY_URL}/api/v1/remittance/admin/swift/${PEP_ID}/reject" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d '{"reason":"Clean up PEP E2E transfer"}' | grep -q '"REVERSED"'
[[ "$(get_wallet_col balance)" == "50000000" ]] || { echo "Expected wallet=50000000 after PEP reject, got $(get_wallet_col balance)" >&2; exit 1; }

echo "==> [5/7] aml-compliance-service (Ruby + MongoDB 7 + Kafka): Case lifecycle + Wallet Freeze/Release + PCRT Event"
AML_CREATE_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/aml/cases" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d "{\"transactionId\":\"TX-AML-E2E-${RUN_SUFFIX}\",\"customerId\":\"${E2E_USER_ID}\",\"reason\":\"E2E high risk pattern\",\"slaHours\":24}")"
CASE_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])' <<< "$AML_CREATE_RESP")"

curl -fsS -X POST "${GATEWAY_URL}/api/v1/aml/cases/${CASE_ID}/assign" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d '{"assigneeId":"compliance-e2e","reason":"Take ownership"}' | grep -q '"ASSIGNED"'

curl -fsS -X POST "${GATEWAY_URL}/api/v1/aml/cases/${CASE_ID}/status" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d '{"status":"FROZEN","reason":"Freeze wallet E2E"}' | grep -q '"FROZEN"'
[[ "$(get_wallet_col status)" == "BLOCKED" ]] || { echo "Expected wallet BLOCKED after AML FROZEN, got $(get_wallet_col status)" >&2; exit 1; }

curl -fsS -X POST "${GATEWAY_URL}/api/v1/aml/cases/${CASE_ID}/status" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${MANAGER_JWT}" \
  -d '{"status":"RELEASED","reason":"Release wallet E2E"}' | grep -q '"RELEASED"'
[[ "$(get_wallet_col status)" == "ACTIVE" ]] || { echo "Expected wallet ACTIVE after AML RELEASED, got $(get_wallet_col status)" >&2; exit 1; }

# Verify Kafka consumer auto-case creation for >= 400M PCRT transaction
NOW_ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
PCRT_TX_ID="TX-KAFKA-PCRT-${RUN_SUFFIX}"
EVT_ID="$(cat /proc/sys/kernel/random/uuid)"
printf '%s\n' "{\"eventId\":\"${EVT_ID}\",\"traceId\":\"trace-${RUN_SUFFIX}\",\"timestamp\":\"${NOW_ISO}\",\"producerService\":\"payment-service\",\"topic\":\"banking.payment.transaction-lifecycle.v1\",\"payload\":{\"eventId\":\"${EVT_ID}\",\"transactionId\":\"${PCRT_TX_ID}\",\"sourceUserId\":\"${E2E_USER_ID}\",\"targetUserId\":\"u-receiver-1\",\"status\":\"SUCCESS\",\"amount\":450000000,\"currency\":\"VND\",\"type\":\"P2P_TRANSFER\"}}" \
  | docker exec -i "$KAFKA_CONTAINER" kafka-console-producer --bootstrap-server kafka:9092 --topic banking.payment.transaction-lifecycle.v1 >/dev/null

mongo_cnt="0"
for _ in $(seq 1 20); do
  mongo_cnt="$(docker exec ewallet-mongo-aml mongosh --quiet --eval "db.getSiblingDB('ewallet_aml_db').aml_cases.countDocuments({transactionId:'${PCRT_TX_ID}'})" | tr -d '[:space:]')"
  if [[ "$mongo_cnt" == "1" ]]; then
    break
  fi
  sleep 0.5
done
[[ "$mongo_cnt" == "1" ]] || { echo "Expected MongoDB aml_cases doc for Kafka PCRT event ${PCRT_TX_ID}, got $mongo_cnt" >&2; exit 1; }

# Rollback header X-Legacy-Aml: true must reach Java payment-service
legacy_code="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${MANAGER_JWT}" -H "X-Legacy-Aml: true" "${GATEWAY_URL}/api/v1/aml/cases")"
[[ "$legacy_code" == "200" ]] || { echo "Expected 200 for X-Legacy-Aml rollback route, got $legacy_code" >&2; exit 1; }

echo "==> [6/7] lifestyle-vas-service (PHP + MariaDB 11.4): BHXH quote -> Flight booking -> HMAC Webhook Auto-Refund"
curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/insurance/quote" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"serviceType":0,"monthlyIncome":3000000,"durationMonths":3,"subsidyRate":10}' | grep -q '"netAmountVnd":1881000'

FLIGHT_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/flights/book" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-flt-${RUN_SUFFIX}" \
  -d '{"sku":"VN-1823","addInsurance":true,"addExtraBaggage":false}')"
ORDER_CODE="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["orderCode"])' <<< "$FLIGHT_RESP")"
FLIGHT_WALLET_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["walletTransactionId"])' <<< "$FLIGHT_RESP")"
grep -q '"amountVnd":945000' <<< "$FLIGHT_RESP"
[[ "$(get_wallet_col balance)" == "49055000" ]] || { echo "Expected wallet=49055000 after flight book, got $(get_wallet_col balance)" >&2; exit 1; }

MARIADB_CNT="$(docker exec ewallet-mariadb-lifestyle mariadb -ulifestyle_db_user -p'LifestyleDb#Secure2026!' -D ewallet_lifestyle_db -N -s -e "SELECT count(*) FROM vas_orders WHERE order_code='${ORDER_CODE}' AND status='FULFILLED';" | tr -d '[:space:]')"
[[ "$MARIADB_CNT" == "1" ]] || { echo "Expected 1 FULFILLED row in MariaDB vas_orders, got $MARIADB_CNT" >&2; exit 1; }

code_vas_403="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/lifestyle/orders?all=true")"
[[ "$code_vas_403" == "403" ]] || { echo "Expected 403 for ROLE_USER on /lifestyle/orders?all=true, got $code_vas_403" >&2; exit 1; }
curl -fsS -H "Authorization: Bearer ${MANAGER_JWT}" "${GATEWAY_URL}/api/v1/lifestyle/orders?all=true" | grep -q "\"${ORDER_CODE}\""

WH_BODY="{\"eventId\":\"evt-e2e-${RUN_SUFFIX}\",\"orderCode\":\"${ORDER_CODE}\",\"status\":\"FAILED\",\"reason\":\"Airline ticket timeout\"}"
WH_SIG="$(python3 - "$WH_BODY" << 'PY'
import hashlib, hmac, sys
print("sha256=" + hmac.new(b"senhong-imedia-webhook-secret-2026", sys.argv[1].encode(), hashlib.sha256).hexdigest())
PY
)"
WH_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/webhooks/IMEDIA_FLIGHT" \
  -H "Content-Type: application/json" \
  -H "X-Partner-Signature: ${WH_SIG}" \
  -d "${WH_BODY}")"
grep -q '"REFUNDED"' <<< "$WH_RESP"
VAS_REFUND_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["refundTransactionId"])' <<< "$WH_RESP")"
[[ "$(get_wallet_col balance)" == "50000000" ]] || { echo "Expected wallet refunded to 50000000 after webhook FAILED, got $(get_wallet_col balance)" >&2; exit 1; }

# Verify exact Mobile payloads for DATA ST70K, TOPUP 50k, and GAMECARD 100k via Gateway
DATA_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/telco/orders" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-data-${RUN_SUFFIX}" \
  -d '{"orderType":"DATA","telco":"Viettel","phoneNumber":"0912345678","sku":"ST70K","packageCode":"ST70K","amountVnd":70000}')"
grep -q '"FULFILLED"' <<< "$DATA_RESP"
DATA_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["walletTransactionId"])' <<< "$DATA_RESP")"
DATA_AMT="$(python3 -c 'import json,sys; print(int(json.load(sys.stdin)["data"]["amountVnd"]))' <<< "$DATA_RESP")"

TOPUP_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/telco/orders" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-topup-${RUN_SUFFIX}" \
  -d '{"orderType":"TOPUP","telco":"Viettel","phoneNumber":"0912345678","sku":"TOPUP-50K","packageCode":"TOPUP-50K","amountVnd":50000}')"
grep -q '"FULFILLED"' <<< "$TOPUP_RESP"
TOPUP_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["walletTransactionId"])' <<< "$TOPUP_RESP")"
TOPUP_AMT="$(python3 -c 'import json,sys; print(int(json.load(sys.stdin)["data"]["amountVnd"]))' <<< "$TOPUP_RESP")"

GAME_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/lifestyle/gamecards/orders" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -H "X-Idempotency-Key: e2e-game-${RUN_SUFFIX}" \
  -d '{"orderType":"GAMECARD","telco":"Garena","publisher":"Garena","sku":"GARENA-100K","amountVnd":100000}')"
grep -q '"FULFILLED"' <<< "$GAME_RESP"
grep -q '"voucherPin"' <<< "$GAME_RESP"
GAME_TX_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["walletTransactionId"])' <<< "$GAME_RESP")"
GAME_AMT="$(python3 -c 'import json,sys; print(int(json.load(sys.stdin)["data"]["amountVnd"]))' <<< "$GAME_RESP")"

EXPECTED_BAL=$((50000000 - DATA_AMT - TOPUP_AMT - GAME_AMT))
[[ "$(get_wallet_col balance)" == "$EXPECTED_BAL" ]] || { echo "Expected wallet=${EXPECTED_BAL} after DATA+TOPUP+GAMECARD, got $(get_wallet_col balance)" >&2; exit 1; }

echo "==> [7/8] Async Outbox -> Double-Entry Ledger -> Reconciliation Kafka (ledger_posted=true)"
ledger_ok="0"
recon_ok="0"
for _ in $(seq 1 30); do
  ledger_ok="$(docker exec ewallet-postgres-ledger psql -U ledger_app_user -d ewallet_ledger_db -tAc "SELECT count(*) FROM journal_entries WHERE status='POSTED' AND transaction_id IN ('${SWIFT_WALLET_TX_ID}','${FLIGHT_WALLET_TX_ID}','${VAS_REFUND_TX_ID}','${DATA_TX_ID}','${TOPUP_TX_ID}','${GAME_TX_ID}');" | tr -d '[:space:]')"
  recon_ok="$(docker exec ewallet-postgres-polyglot psql -U reconciliation_db_user -d ewallet_reconciliation_db -tAc "SELECT count(*) FROM internal_transaction_records WHERE ledger_posted = true AND transaction_id IN ('${SWIFT_WALLET_TX_ID}','${FLIGHT_WALLET_TX_ID}','${VAS_REFUND_TX_ID}','${DATA_TX_ID}','${TOPUP_TX_ID}','${GAME_TX_ID}');" | tr -d '[:space:]')"
  if [[ "$ledger_ok" == "6" && "$recon_ok" == "6" ]]; then
    break
  fi
  sleep 0.5
done
[[ "$ledger_ok" == "6" ]] || { echo "Expected 6 POSTED journal entries in Ledger for SWIFT+VAS+REFUND+DATA+TOPUP+GAME, got $ledger_ok" >&2; exit 1; }
[[ "$recon_ok" == "6" ]] || { echo "Expected 6 ledger_posted=true records in Reconciliation DB, got $recon_ok" >&2; exit 1; }

echo "==> [8/8] Polyglot 3 Services E2E PASSED (fx=${TRANSFER_ID}, pepAml=${PEP_MT103}, aml=${CASE_ID}, kafka=${PCRT_TX_ID}, vas=${ORDER_CODE}, telcoGame=3/3, ledger=6/6, recon=6/6, finalBalance=${EXPECTED_BAL})."
