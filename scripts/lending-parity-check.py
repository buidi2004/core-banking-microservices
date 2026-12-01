#!/usr/bin/env python3
"""Parity diff check between Java payment-service (:8083) and C# lending-service (:8089)."""

from __future__ import annotations

import argparse
import base64
import hashlib
import hmac
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path


def sign_pin_token(user_id: str, secret: str) -> str:
    def b64u(raw: bytes) -> str:
        return base64.urlsafe_b64encode(raw).decode("utf-8").rstrip("=")

    hdr = b64u(json.dumps({"alg": "HS256", "typ": "JWT"}, separators=(",", ":")).encode())
    payload = b64u(
        json.dumps(
            {
                "sub": user_id,
                "type": "PIN_TOKEN",
                "scope": "TRANSACTION_AUTH",
                "exp": int(time.time()) + 600,
            },
            separators=(",", ":"),
        ).encode()
    )
    sig = b64u(hmac.new(secret.encode("utf-8"), f"{hdr}.{payload}".encode(), hashlib.sha256).digest())
    return f"{hdr}.{payload}.{sig}"


def http_json(method: str, url: str, headers: dict[str, str], body: dict | None = None) -> tuple[int, dict]:
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    for k, v in headers.items():
        req.add_header(k, v)
    if data is not None:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        return err.code, json.loads(err.read().decode("utf-8"))


def resolve_jwt_secret() -> str:
    env_val = os.getenv("JWT_SECRET", "").strip()
    if env_val:
        return env_val
    dotenv = Path(__file__).resolve().parents[1] / ".env"
    if dotenv.exists():
        for line in dotenv.read_text(encoding="utf-8").splitlines():
            if line.startswith("JWT_SECRET="):
                val = line.split("=", 1)[1].strip()
                if val:
                    return val
    return "SuperSecretKeyForFintechWalletAppShouldBeAtLeast32BytesLong!"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--java-url", default="http://localhost:8083")
    parser.add_argument("--csharp-url", default="http://localhost:8089")
    parser.add_argument("--internal-key", default=os.getenv("INTERNAL_API_KEY", "senhong-internal-chatbot-key-2026"))
    parser.add_argument("--jwt-secret", default=resolve_jwt_secret())
    args = parser.parse_args()

    golden_path = Path(__file__).resolve().parents[1] / "contracts" / "golden" / "loans" / "loans_api_golden.v1.json"
    golden = json.loads(golden_path.read_text(encoding="utf-8"))

    # 1. Compare GET /api/v1/loans/products
    j_status, j_prod = http_json("GET", f"{args.java_url}/api/v1/loans/products", {})
    c_status, c_prod = http_json("GET", f"{args.csharp_url}/api/v1/loans/products", {})
    assert j_status == c_status == 200, f"products status mismatch: {j_status} vs {c_status}"
    assert j_prod["message"] == c_prod["message"] == golden["endpoints"][0]["expectedEnvelope"]["message"]
    assert j_prod["data"] == c_prod["data"], f"products diff:\nJava={j_prod['data']}\nC#={c_prod['data']}"
    print("[PARITY PASS] GET /api/v1/loans/products")

    # 2. Compare POST /api/v1/loans/apply (with real signed PIN token)
    user_id = "parity-user-1"
    pin_token = sign_pin_token(user_id, args.jwt_secret)
    apply_body = {
        "walletId": "wallet-parity-1",
        "productType": "VAY_TIEU_DUNG_NHANH",
        "amount": 15000000,
        "termMonths": 6,
        "purpose": "Parity check",
        "pinToken": pin_token,
    }
    headers = {"X-User-Id": user_id, "X-Internal-Key": args.internal_key}
    j_app_st, j_app = http_json("POST", f"{args.java_url}/api/v1/loans/apply", headers, apply_body)
    c_app_st, c_app = http_json("POST", f"{args.csharp_url}/api/v1/loans/apply", headers, apply_body)
    assert j_app_st == c_app_st == 200, f"apply status mismatch: {j_app_st} vs {c_app_st}"
    assert j_app["message"] == c_app["message"]

    ignore_fields = {"id", "contractNumber", "disbursedAt", "approvedAt"}
    for key in j_app["data"]:
        if key in ignore_fields:
            continue
        assert j_app["data"][key] == c_app["data"][key], f"apply field '{key}' mismatch: {j_app['data'][key]} vs {c_app['data'][key]}"
    print("[PARITY PASS] POST /api/v1/loans/apply")

    # 3. Compare unauthorized /approve (403 FORBIDDEN)
    j_forb_st, j_forb = http_json(
        "POST",
        f"{args.java_url}/api/v1/loans/{j_app['data']['id']}/approve",
        {"X-User-Id": "customer-1", "X-User-Roles": "ROLE_USER", "X-Internal-Key": args.internal_key},
    )
    c_forb_st, c_forb = http_json(
        "POST",
        f"{args.csharp_url}/api/v1/loans/{c_app['data']['id']}/approve",
        {"X-User-Id": "customer-1", "X-User-Roles": "ROLE_USER", "X-Internal-Key": args.internal_key},
    )
    assert j_forb_st == c_forb_st == 403
    assert j_forb["errorCode"] == c_forb["errorCode"] == "FORBIDDEN"
    print("[PARITY PASS] POST /api/v1/loans/{id}/approve (403 FORBIDDEN)")
    print("ALL LENDING PARITY CHECKS PASSED.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
