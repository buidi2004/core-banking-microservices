#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
CRYPTO_URL="${CRYPTO_URL:-http://localhost:8098}"

JWT_SECRET="${JWT_SECRET:-}"
if [[ -z "$JWT_SECRET" && -f "${ROOT_DIR}/.env" ]]; then
  JWT_SECRET="$(grep -E '^JWT_SECRET=' "${ROOT_DIR}/.env" | head -n1 | cut -d'=' -f2- || true)"
fi
JWT_SECRET="${JWT_SECRET:-SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}"

RUN_SUFFIX="$(date +%s)"
E2E_USER_ID="e2e-crypto-${RUN_SUFFIX}"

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
    "phone": "0907778888",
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

USER_JWT="$(sign_jwt "$E2E_USER_ID" "ROLE_USER" "Nguyen Van Ky So")"

echo "==> [1/6] Direct health check on Rust crypto-signing-otp-service (:8098)"
grep -q '"crypto-signing-otp-service"' <<< "$(curl -fsS "${CRYPTO_URL}/healthz")"
grep -q '"rust"' <<< "$(curl -fsS "${CRYPTO_URL}/healthz")"

echo "==> [2/6] Gateway JWT enforcement & Smart OTP enrollment"
code_401="$(curl -s -o /dev/null -w '%{http_code}' "${GATEWAY_URL}/api/v1/crypto/smart-otp/status")"
[[ "$code_401" == "401" ]] || { echo "Expected 401 without JWT on /crypto/smart-otp/status, got $code_401" >&2; exit 1; }

grep -q '"activated":false' <<< "$(curl -fsS -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/crypto/smart-otp/status")"

ACT_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/activate" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"smartOtpPin":"123456","deviceName":"iPhone 16 Pro HSM","signerName":"NGUYEN VAN KY SO","biometricBinding":true}')"
grep -q '"activated":true' <<< "$ACT_RESP"
PUB_KEY="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["publicKeyBase64"])' <<< "$ACT_RESP")"
CERT_SERIAL="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["certificateSerial"])' <<< "$ACT_RESP")"
[[ -n "$PUB_KEY" && "$CERT_SERIAL" == SHB-PKI-* ]] || { echo "Invalid PKI activation payload: $ACT_RESP" >&2; exit 1; }

echo "==> [3/6] Time Sync -> OCRA TOTP Generate -> Verify -> Redis Replay 409 Block"
grep -q '"serverEpochMs"' <<< "$(curl -fsS -X POST -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/crypto/smart-otp/sync")"

GEN_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/generate" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"smartOtpPin":"123456","transactionChallenge":"TX-E2E-1"}')"
OTP_CODE="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["otpCode"])' <<< "$GEN_RESP")"
[[ "${#OTP_CODE}" == "6" ]] || { echo "Expected 6-digit OTP, got $OTP_CODE" >&2; exit 1; }

curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/verify" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d "{\"otpCode\":\"${OTP_CODE}\",\"transactionChallenge\":\"TX-E2E-1\"}" | grep -q '"valid":true'

REPLAY_CODE="$(curl -s -o /tmp/e2e_otp_replay.json -w '%{http_code}' -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/verify" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d "{\"otpCode\":\"${OTP_CODE}\",\"transactionChallenge\":\"TX-E2E-1\"}")"
[[ "$REPLAY_CODE" == "409" ]] || { echo "Expected 409 OTP_ALREADY_USED replay block, got $REPLAY_CODE" >&2; exit 1; }
grep -q 'OTP_ALREADY_USED' /tmp/e2e_otp_replay.json

echo "==> [4/6] Change Smart OTP PIN"
curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/change-pin" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"oldPin":"123456","newPin":"654321"}' | grep -q '"updated":true'

OLD_PIN_CODE="$(curl -s -o /dev/null -w '%{http_code}' -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/generate" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"smartOtpPin":"123456","biometricVerified":false}')"
[[ "$OLD_PIN_CODE" == "403" ]] || { echo "Expected 403 for old Smart OTP PIN, got $OLD_PIN_CODE" >&2; exit 1; }

curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/smart-otp/generate" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"smartOtpPin":"654321","biometricVerified":false}' | grep -q '"otpCode"'

echo "==> [5/6] Ed25519 PKI Sign, Verify, Tamper Detection & Signed PDF Receipt"
SIGN_PAYLOAD="SHB_TX_DOC|${E2E_USER_ID}|5000000|VND"
SIGN_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/pki/sign" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d "{\"entityType\":\"PKI_ATTESTATION\",\"entityId\":\"DOC-${RUN_SUFFIX}\",\"title\":\"Chung tu E2E\",\"payloadText\":\"${SIGN_PAYLOAD}\",\"amountVnd\":5000000}")"
SIG_B64="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["signatureBase64"])' <<< "$SIGN_RESP")"

curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/pki/verify" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d "{\"payloadText\":\"${SIGN_PAYLOAD}\",\"signatureBase64\":\"${SIG_B64}\",\"publicKeyBase64\":\"${PUB_KEY}\"}" | grep -q '"valid":true'

curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/pki/verify" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d "{\"payloadText\":\"${SIGN_PAYLOAD}_TAMPERED\",\"signatureBase64\":\"${SIG_B64}\",\"publicKeyBase64\":\"${PUB_KEY}\"}" | grep -q '"valid":false'

RECEIPT_TX_ID="tx-receipt-${RUN_SUFFIX}"
curl -fsS -X POST "${GATEWAY_URL}/api/v1/crypto/receipts/${RECEIPT_TX_ID}/sign" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"transactionCode":"SHB2026E2E","amountVnd":250000,"txType":"TRANSFER","note":"Bien lai E2E"}' | grep -q '"pdfSizeBytes"'

curl -fsS -H "Authorization: Bearer ${USER_JWT}" \
  "${GATEWAY_URL}/api/v1/crypto/receipts/${RECEIPT_TX_ID}/signed.pdf" -o /tmp/e2e_signed_receipt.pdf
head -c 8 /tmp/e2e_signed_receipt.pdf | grep -q '^%PDF-1.4'

echo "==> [6/6] Verify Postgres persistence in ewallet_crypto_db"
ENR_CNT="$(docker exec ewallet-postgres-polyglot psql -U crypto_db_user -d ewallet_crypto_db -tAc "SELECT count(*) FROM smart_otp_enrollments WHERE user_id='${E2E_USER_ID}';" | tr -d '[:space:]')"
LOG_CNT="$(docker exec ewallet-postgres-polyglot psql -U crypto_db_user -d ewallet_crypto_db -tAc "SELECT count(*) FROM signing_logs WHERE user_id='${E2E_USER_ID}';" | tr -d '[:space:]')"
[[ "$ENR_CNT" == "1" ]] || { echo "Expected 1 enrollment row, got $ENR_CNT" >&2; exit 1; }
[[ "$LOG_CNT" -ge 2 ]] || { echo "Expected >=2 signing_logs rows, got $LOG_CNT" >&2; exit 1; }

echo "PASS: 34-crypto-rust-otp-signing E2E completed cleanly."
