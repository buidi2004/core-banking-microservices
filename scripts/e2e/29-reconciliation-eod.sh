#!/usr/bin/env bash
set -euo pipefail

RECON_URL="${RECON_URL:-http://localhost:8088}"
INTERNAL_KEY="${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}"
KAFKA_CONTAINER="${KAFKA_CONTAINER:-ewallet-kafka}"
BIZ_DATE="$(date -u +%Y-%m-%d)"
RUN_SUFFIX="$(date +%s)"
TX_OK="E2E-RECON-OK-${RUN_SUFFIX}"
TX_MISMATCH="E2E-RECON-MIS-${RUN_SUFFIX}"

echo "==> [1/6] Health, Readyz & Prometheus metrics (${RECON_URL})"
grep -q '"UP"' <<< "$(curl -fsS "${RECON_URL}/healthz")"
grep -q '"READY"' <<< "$(curl -fsS "${RECON_URL}/readyz")"
grep -q 'http_requests_received_total' <<< "$(curl -fsS "${RECON_URL}/metrics")"

echo "==> [2/6] Auth & RBAC enforcement (401 without auth, 403 for ROLE_CUSTOMER)"
code_unauth="$(curl -s -o /dev/null -w '%{http_code}' "${RECON_URL}/api/v1/reconciliation/runs")"
[[ "$code_unauth" == "401" ]] || { echo "Expected 401, got $code_unauth" >&2; exit 1; }

code_cust="$(curl -s -o /dev/null -w '%{http_code}' \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_CUSTOMER" \
  "${RECON_URL}/api/v1/reconciliation/runs")"
[[ "$code_cust" == "403" ]] || { echo "Expected 403, got $code_cust" >&2; exit 1; }

echo "==> [3/6] Publish transaction-lifecycle + journal-posted events to Kafka"
NOW_ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
EVT_L1="$(cat /proc/sys/kernel/random/uuid)"
EVT_L2="$(cat /proc/sys/kernel/random/uuid)"
EVT_J1="$(cat /proc/sys/kernel/random/uuid)"
EVT_J2="$(cat /proc/sys/kernel/random/uuid)"

{
  printf '%s\n' "{\"eventId\":\"${EVT_L1}\",\"traceId\":\"trace-${RUN_SUFFIX}\",\"timestamp\":\"${NOW_ISO}\",\"producerService\":\"payment-service\",\"topic\":\"banking.payment.transaction-lifecycle.v1\",\"payload\":{\"eventId\":\"${EVT_L1}\",\"transactionId\":\"${TX_OK}\",\"status\":\"SUCCESS\",\"amount\":250000,\"currency\":\"VND\",\"occurredAt\":\"${NOW_ISO}\"}}"
  printf '%s\n' "{\"eventId\":\"${EVT_L2}\",\"traceId\":\"trace-${RUN_SUFFIX}\",\"timestamp\":\"${NOW_ISO}\",\"producerService\":\"payment-service\",\"topic\":\"banking.payment.transaction-lifecycle.v1\",\"payload\":{\"eventId\":\"${EVT_L2}\",\"transactionId\":\"${TX_MISMATCH}\",\"status\":\"SUCCESS\",\"amount\":500000,\"currency\":\"VND\",\"occurredAt\":\"${NOW_ISO}\"}}"
} | docker exec -i "$KAFKA_CONTAINER" kafka-console-producer --bootstrap-server kafka:9092 --topic banking.payment.transaction-lifecycle.v1 >/dev/null

{
  printf '%s\n' "{\"eventId\":\"${EVT_J1}\",\"traceId\":\"trace-${RUN_SUFFIX}\",\"timestamp\":\"${NOW_ISO}\",\"producerService\":\"ledger-service\",\"topic\":\"banking.ledger.journal-posted.v1\",\"payload\":{\"journalEntryId\":\"JE-${TX_OK}\",\"transactionId\":\"${TX_OK}\",\"entryDate\":\"${BIZ_DATE}\",\"referenceNumber\":\"${EVT_L1}\",\"status\":\"POSTED\",\"currency\":\"VND\",\"totalAmount\":250000,\"postedAt\":\"${NOW_ISO}\",\"postings\":[{\"postingId\":\"p1\",\"accountId\":\"a1\",\"side\":\"DEBIT\",\"amount\":250000,\"currency\":\"VND\"},{\"postingId\":\"p2\",\"accountId\":\"a2\",\"side\":\"CREDIT\",\"amount\":250000,\"currency\":\"VND\"}]}}"
  printf '%s\n' "{\"eventId\":\"${EVT_J2}\",\"traceId\":\"trace-${RUN_SUFFIX}\",\"timestamp\":\"${NOW_ISO}\",\"producerService\":\"ledger-service\",\"topic\":\"banking.ledger.journal-posted.v1\",\"payload\":{\"journalEntryId\":\"JE-${TX_MISMATCH}\",\"transactionId\":\"${TX_MISMATCH}\",\"entryDate\":\"${BIZ_DATE}\",\"referenceNumber\":\"${EVT_L2}\",\"status\":\"POSTED\",\"currency\":\"VND\",\"totalAmount\":500000,\"postedAt\":\"${NOW_ISO}\",\"postings\":[{\"postingId\":\"p3\",\"accountId\":\"a1\",\"side\":\"DEBIT\",\"amount\":500000,\"currency\":\"VND\"},{\"postingId\":\"p4\",\"accountId\":\"a2\",\"side\":\"CREDIT\",\"amount\":500000,\"currency\":\"VND\"}]}}"
} | docker exec -i "$KAFKA_CONTAINER" kafka-console-producer --bootstrap-server kafka:9092 --topic banking.ledger.journal-posted.v1 >/dev/null

# Wait for consumer ingestion into ewallet_reconciliation_db
for _ in $(seq 1 20); do
  cnt="$(docker exec ewallet-postgres-polyglot psql -U reconciliation_db_user -d ewallet_reconciliation_db -tAc "SELECT count(*) FROM internal_transaction_records WHERE transaction_id IN ('${TX_OK}', '${TX_MISMATCH}') AND ledger_posted = true;")"
  if [[ "$cnt" == "2" ]]; then
    break
  fi
  sleep 0.5
done
[[ "$cnt" == "2" ]] || { echo "Timed out waiting for Kafka ingestion (count=$cnt)" >&2; exit 1; }

echo "==> [4/6] Import mock NAPAS statement (JSON)"
curl -fsS -X POST "${RECON_URL}/api/v1/reconciliation/statements/import" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -H "X-User-Id: e2e-ops" \
  -d "{
    \"partnerCode\":\"NAPAS_MOCK\",
    \"businessDate\":\"${BIZ_DATE}\",
    \"records\":[
      {\"externalRef\":\"EXT-OK-${RUN_SUFFIX}\",\"transactionId\":\"${TX_OK}\",\"amountVnd\":250000,\"currency\":\"VND\",\"status\":\"COMPLETED\",\"settledAt\":\"${NOW_ISO}\"},
      {\"externalRef\":\"EXT-MIS-${RUN_SUFFIX}\",\"transactionId\":\"${TX_MISMATCH}\",\"amountVnd\":490000,\"currency\":\"VND\",\"status\":\"COMPLETED\",\"settledAt\":\"${NOW_ISO}\"}
    ]
  }" | grep -q '"success":true'

echo "==> [5/6] Trigger dryRun=true and dryRun=false runs and verify identical SHA-256 report"
DRY_RESP="$(curl -fsS -X POST "${RECON_URL}/api/v1/reconciliation/runs" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d "{\"partnerCode\":\"NAPAS_MOCK\",\"businessDate\":\"${BIZ_DATE}\",\"dryRun\":true}")"
DRY_RUN_ID="$(echo "$DRY_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["runId"])')"
DRY_SHA="$(echo "$DRY_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["reportSha256"])')"

LIVE_RESP="$(curl -fsS -X POST "${RECON_URL}/api/v1/reconciliation/runs" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d "{\"partnerCode\":\"NAPAS_MOCK\",\"businessDate\":\"${BIZ_DATE}\",\"dryRun\":false}")"
LIVE_RUN_ID="$(echo "$LIVE_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["runId"])')"
LIVE_SHA="$(echo "$LIVE_RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["reportSha256"])')"

[[ "$DRY_SHA" == "$LIVE_SHA" ]] || { echo "Report SHA mismatch: $DRY_SHA vs $LIVE_SHA" >&2; exit 1; }

echo "==> [6/6] Resolve opened AMOUNT_MISMATCH break via ADJUST_DRY_RUN + RESOLVE"
BREAK_ID="$(curl -fsS -H "X-Internal-Key: ${INTERNAL_KEY}" -H "X-User-Role: ROLE_ADMIN" \
  "${RECON_URL}/api/v1/reconciliation/breaks?status=OPEN" | python3 -c "import json,sys; bs=json.load(sys.stdin)['data']; print(next(b['breakId'] for b in bs if b.get('transactionId')=='${TX_MISMATCH}'))")"

curl -fsS -X POST "${RECON_URL}/api/v1/reconciliation/breaks/${BREAK_ID}/resolve" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d '{"action":"ADJUST_DRY_RUN","owner":"ops-lead","resolutionNote":"Preview 10,000 VND fee variance"}' | grep -q 'DRY_RUN_ADJUSTMENT'

curl -fsS -X POST "${RECON_URL}/api/v1/reconciliation/breaks/${BREAK_ID}/resolve" \
  -H "Content-Type: application/json" \
  -H "X-Internal-Key: ${INTERNAL_KEY}" \
  -H "X-User-Role: ROLE_ADMIN" \
  -d '{"action":"RESOLVE","resolutionNote":"Confirmed clearing fee"}' | grep -q '"status":"RESOLVED"'

echo "E2E 29-reconciliation-eod PASSED (dryRun=${DRY_RUN_ID}, liveRun=${LIVE_RUN_ID}, sha=${LIVE_SHA})."
