#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GATEWAY_URL="${GATEWAY_URL:-http://localhost:8080}"
REALTIME_URL="${REALTIME_URL:-http://localhost:8097}"
INTERNAL_API_KEY="${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}"

JWT_SECRET="${JWT_SECRET:-}"
if [[ -z "$JWT_SECRET" && -f "${ROOT_DIR}/.env" ]]; then
  JWT_SECRET="$(grep -E '^JWT_SECRET=' "${ROOT_DIR}/.env" | head -n1 | cut -d'=' -f2- || true)"
fi
JWT_SECRET="${JWT_SECRET:-SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!}"

RUN_SUFFIX="$(date +%s)"
E2E_USER_ID="e2e-rt-user-${RUN_SUFFIX}"
E2E_STAFF_ID="e2e-rt-cskh-${RUN_SUFFIX}"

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
    "phone": "0908889999",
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

USER_JWT="$(sign_jwt "$E2E_USER_ID" "ROLE_USER" "Khach Hang Live Chat")"
STAFF_JWT="$(sign_jwt "$E2E_STAFF_ID" "ROLE_MANAGER" "Chuyen Vien CSKH")"

echo "==> [1/6] Health & readiness check on Elixir realtime-chat-presence-service (:8097)"
grep -q '"realtime-chat-presence-service"' <<< "$(curl -fsS "${REALTIME_URL}/healthz")"
grep -q '"READY"' <<< "$(curl -fsS "${REALTIME_URL}/readyz")"

echo "==> [2/6] Gateway routes & RBAC checks (/api/v1/support/** and /api/v1/live-chat/**)"
grep -q 'Smart OTP' <<< "$(curl -fsS "${GATEWAY_URL}/api/v1/support/faq")"

code_401="$(curl -s -o /dev/null -w '%{http_code}' "${GATEWAY_URL}/api/v1/support/admin/tickets")"
[[ "$code_401" == "401" ]] || { echo "Expected 401 without JWT on /support/admin/tickets, got $code_401" >&2; exit 1; }

code_403="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${USER_JWT}" "${GATEWAY_URL}/api/v1/support/admin/tickets")"
[[ "$code_403" == "403" ]] || { echo "Expected 403 for ROLE_USER on /support/admin/tickets, got $code_403" >&2; exit 1; }

OTHER_USER_JWT="$(sign_jwt "e2e-other-${RUN_SUFFIX}" "ROLE_USER" "Unrelated User")"

echo "==> [3/6] AI Bot -> Live CSKH Handover + Assign CSKH Agent"
HANDOVER_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/live-chat/handover" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${USER_JWT}" \
  -d '{"subject":"Ho tro khoa the khan cap E2E","history":[{"role":"user","content":"Toi can gap nhan vien CSKH ngay"}]}')"
TICKET_ID="$(python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["ticket"]["id"])' <<< "$HANDOVER_RESP")"
grep -q '"LIVE_CHAT"' <<< "$HANDOVER_RESP"

ASSIGN_RESP="$(curl -fsS -X POST "${GATEWAY_URL}/api/v1/support/tickets/${TICKET_ID}/assign" \
  -H "Content-Type: application/json" \
  -H "Authorization: Bearer ${STAFF_JWT}" \
  -d "{\"agentId\":\"${E2E_STAFF_ID}\"}")"
grep -q '"IN_PROGRESS"' <<< "$ASSIGN_RESP"

code_idor_get="$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer ${OTHER_USER_JWT}" "${GATEWAY_URL}/api/v1/support/tickets/${TICKET_ID}")"
[[ "$code_idor_get" == "403" ]] || { echo "Expected 403 IDOR defense on ticket detail for other user, got $code_idor_get" >&2; exit 1; }
code_idor_post="$(curl -s -o /dev/null -w '%{http_code}' -X POST -H "Authorization: Bearer ${OTHER_USER_JWT}" "${GATEWAY_URL}/api/v1/support/tickets/${TICKET_ID}/messages?content=Hijack")"
[[ "$code_idor_post" == "403" ]] || { echo "Expected 403 IDOR defense on ticket post for other user, got $code_idor_post" >&2; exit 1; }

echo "==> [4/6] Distributed WebSocket E2E: STOMP (/ws-native) + LiveChat JSON (/ws-chat) + Presence + Internal Broadcast"
python3 - "$GATEWAY_URL" "$REALTIME_URL" "$TICKET_ID" "$USER_JWT" "$STAFF_JWT" "$E2E_USER_ID" "$E2E_STAFF_ID" "$INTERNAL_API_KEY" << 'PY'
import base64, hashlib, json, os, socket, struct, sys, urllib.parse, urllib.request

gw_url, rt_url, ticket_id, user_jwt, staff_jwt, user_id, staff_id, internal_key = sys.argv[1:9]

def ws_connect(base_http_url, path):
    u = urllib.parse.urlparse(base_http_url)
    host = u.hostname
    port = u.port or 80
    s = socket.create_connection((host, port), timeout=5)
    key = base64.b64encode(os.urandom(16)).decode()
    req = (
        f"GET {path} HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Upgrade: websocket\r\n"
        f"Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {key}\r\n"
        f"Sec-WebSocket-Version: 13\r\n\r\n"
    )
    s.sendall(req.encode())
    buf = b""
    while b"\r\n\r\n" not in buf:
        chunk = s.recv(4096)
        if not chunk:
            raise RuntimeError("EOF waiting WS upgrade")
        buf += chunk
    status_line = buf.split(b"\r\n", 1)[0].decode()
    assert "101" in status_line, f"WS upgrade failed on {path}: {status_line}"
    hdr_end = buf.index(b"\r\n\r\n") + 4
    return s, bytearray(buf[hdr_end:])

def ws_send_text(s, text):
    payload = text.encode("utf-8")
    mask = os.urandom(4)
    header = bytearray([0x81])
    length = len(payload)
    if length < 126:
        header.append(0x80 | length)
    elif length < 65536:
        header.append(0x80 | 126)
        header.extend(struct.pack("!H", length))
    else:
        header.append(0x80 | 127)
        header.extend(struct.pack("!Q", length))
    header.extend(mask)
    masked = bytes(b ^ mask[i % 4] for i, b in enumerate(payload))
    s.sendall(bytes(header) + masked)

def ws_recv_text(s, buf, timeout=5.0):
    s.settimeout(timeout)
    def need(n):
        while len(buf) < n:
            chunk = s.recv(4096)
            if not chunk:
                raise RuntimeError("WS closed")
            buf.extend(chunk)
    need(2)
    b1, b2 = buf[0], buf[1]
    idx = 2
    length = b2 & 0x7F
    if length == 126:
        need(idx + 2)
        length = struct.unpack("!H", buf[idx:idx+2])[0]
        idx += 2
    elif length == 127:
        need(idx + 8)
        length = struct.unpack("!Q", buf[idx:idx+8])[0]
        idx += 8
    if b2 & 0x80:
        need(idx + 4)
        mask = bytes(buf[idx:idx+4])
        idx += 4
        need(idx + length)
        data = bytes(buf[idx+i] ^ mask[i % 4] for i in range(length))
    else:
        need(idx + length)
        data = bytes(buf[idx:idx+length])
    del buf[:idx+length]
    opcode = b1 & 0x0F
    if opcode == 9:  # ping -> pong
        return ws_recv_text(s, buf, timeout)
    return data.decode("utf-8", errors="replace")

# 1. STOMP over WS via Gateway :8080 (/ws-native)
stomp_ws, stomp_buf = ws_connect(gw_url, "/ws-native")
ws_send_text(stomp_ws, "CONNECT\naccept-version:1.2,1.1\nhost:localhost\n\n\x00")
connected = ws_recv_text(stomp_ws, stomp_buf)
assert "CONNECTED" in connected, f"Expected STOMP CONNECTED, got {connected}"

ws_send_text(stomp_ws, "SUBSCRIBE\nid:sub-admin\ndestination:/topic/admin/notifications\nack:auto\n\n\x00")
ws_send_text(stomp_ws, "SUBSCRIBE\nid:sub-tx\ndestination:/topic/transactions\nack:auto\n\n\x00")

# 2. LiveChat JSON WS via Gateway :8080 (/ws-chat)
chat_ws, chat_buf = ws_connect(gw_url, f"/ws-chat?userId={staff_id}")
ws_send_text(chat_ws, json.dumps({"type": "auth", "userId": staff_id, "role": "ROLE_MANAGER"}))
auth_ack = json.loads(ws_recv_text(chat_ws, chat_buf))
assert auth_ack.get("type") == "auth:ok", f"Unexpected auth response: {auth_ack}"

ws_send_text(chat_ws, json.dumps({"type": "join", "ticketId": ticket_id, "userId": staff_id, "role": "ROLE_MANAGER"}))
joined = json.loads(ws_recv_text(chat_ws, chat_buf))
assert joined.get("type") == "joined", f"Unexpected join response: {joined}"

# 3. Check live Presence REST via Gateway
with urllib.request.urlopen(urllib.request.Request(f"{gw_url}/api/v1/live-chat/presence", headers={"Authorization": f"Bearer {staff_jwt}"})) as r:
    pres = json.loads(r.read().decode())
    users = pres["data"] if isinstance(pres["data"], list) else pres["data"].get("users", [])
    assert len(users) >= 2, f"Expected >=2 online sockets, got {pres}"

# 4. Customer posts message via REST -> push arrives on BOTH CSKH /ws-chat and admin STOMP /ws-native!
req = urllib.request.Request(
    f"{gw_url}/api/v1/support/tickets/{ticket_id}/messages?senderType=USER&content=E2E-Realtime-Ping",
    method="POST",
    headers={"Authorization": f"Bearer {user_jwt}"},
    data=b"",
)
with urllib.request.urlopen(req) as r:
    msg_resp = json.loads(r.read().decode())
    assert msg_resp["success"] is True

found_ws_chat = False
for _ in range(5):
    ev = json.loads(ws_recv_text(chat_ws, chat_buf))
    if ev.get("type") == "message:new" and ev["data"].get("content") == "E2E-Realtime-Ping":
        found_ws_chat = True
        break
assert found_ws_chat, "LiveChat WS did not receive message:new"

found_stomp = False
for _ in range(5):
    frame = ws_recv_text(stomp_ws, stomp_buf)
    if "E2E-Realtime-Ping" in frame and "/topic/admin/notifications" in frame:
        found_stomp = True
        break
assert found_stomp, "STOMP /ws-native did not receive LIVE_CHAT_MESSAGE"

# 5. Internal broadcast from Notification Service -> Elixir STOMP /topic/transactions
b_req = urllib.request.Request(
    f"{rt_url}/internal/v1/realtime/broadcast",
    method="POST",
    headers={"Content-Type": "application/json", "X-Internal-Key": internal_key},
    data=json.dumps({"topic": "/topic/transactions", "payload": {"type": "SAVINGS_DEPOSIT", "transactionId": "e2e-rt-tx-1", "amount": 5000000}}).encode(),
)
with urllib.request.urlopen(b_req) as r:
    assert json.loads(r.read().decode())["data"]["delivered"] is True

found_tx = False
for _ in range(5):
    frame = ws_recv_text(stomp_ws, stomp_buf)
    if "e2e-rt-tx-1" in frame and "/topic/transactions" in frame:
        found_tx = True
        break
assert found_tx, "STOMP /topic/transactions did not receive internal broadcast"

stomp_ws.close()
chat_ws.close()
print("WS_E2E_OK")
PY

echo "==> [5/6] Verify Postgres persistence in ewallet_realtime_db"
TKT_CNT="$(docker exec ewallet-postgres-polyglot psql -U realtime_db_user -d ewallet_realtime_db -tAc "SELECT count(*) FROM support_tickets WHERE id='${TICKET_ID}' AND status='IN_PROGRESS';" | tr -d '[:space:]')"
MSG_CNT="$(docker exec ewallet-postgres-polyglot psql -U realtime_db_user -d ewallet_realtime_db -tAc "SELECT count(*) FROM live_chat_messages WHERE ticket_id='${TICKET_ID}';" | tr -d '[:space:]')"
[[ "$TKT_CNT" == "1" ]] || { echo "Expected 1 ticket in ewallet_realtime_db, got $TKT_CNT" >&2; exit 1; }
[[ "$MSG_CNT" -ge 2 ]] || { echo "Expected >=2 messages in ewallet_realtime_db, got $MSG_CNT" >&2; exit 1; }

echo "==> [6/6] Verify Phoenix Channel /socket endpoint responds cleanly to WebSocket upgrade"
python3 - "$GATEWAY_URL" << 'PY'
import base64, os, socket, sys, urllib.parse
u = urllib.parse.urlparse(sys.argv[1])
s = socket.create_connection((u.hostname, u.port or 80), timeout=5)
key = base64.b64encode(os.urandom(16)).decode()
s.sendall(f"GET /socket/websocket?vsn=2.0.0 HTTP/1.1\r\nHost: {u.hostname}:{u.port or 80}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n".encode())
resp = s.recv(1024).decode(errors="replace")
assert "101" in resp.splitlines()[0], f"Expected 101 on Phoenix /socket/websocket, got {resp}"
s.close()
PY

echo "PASS: 33-realtime-elixir-chat E2E completed cleanly."
