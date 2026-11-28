from __future__ import annotations

import sys
import unittest
from pathlib import Path
from unittest.mock import patch

SERVICE_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SERVICE_ROOT))

from app.api import routes  # noqa: E402
from app.core.session_store import SessionRateLimitError, SessionStore  # noqa: E402
from app.main import _validate_security_configuration  # noqa: E402
from app.services.metrics import EkycMetricsRecorder  # noqa: E402


class ProductionHardeningTests(unittest.TestCase):
    def test_metrics_rejects_missing_gateway_key_when_auth_is_enabled(self):
        with patch.object(routes, "REQUIRE_AUTH_HEADER", True), patch.object(
            routes, "INTERNAL_API_KEY", "k" * 32
        ):
            with self.assertRaises(routes.HTTPException) as ctx:
                routes.get_metrics(gateway_key=None)
        self.assertEqual(ctx.exception.status_code, 401)

    def test_metrics_accepts_gateway_key_without_biometric_scores(self):
        recorder = EkycMetricsRecorder()
        recorder.record_verify(
            decision="APPROVED",
            latency_ms=127,
            error_code=None,
            auto_approved=True,
        )
        with patch.object(routes, "REQUIRE_AUTH_HEADER", True), patch.object(
            routes, "INTERNAL_API_KEY", "k" * 32
        ), patch.object(routes, "metrics", recorder):
            result = routes.get_metrics(gateway_key="k" * 32)
        self.assertEqual(result["latencyMs"]["p50"], 127)
        self.assertNotIn("biometrics", result)

    def test_production_auth_fails_fast_without_strong_gateway_secret(self):
        with patch("app.main.REQUIRE_AUTH_HEADER", True), patch(
            "app.main.INTERNAL_API_KEY", "short"
        ), patch("app.main.BIOMETRIC_PROOF_SIGNING_KEY", "p" * 32):
            with self.assertRaisesRegex(RuntimeError, "EKYC_INTERNAL_API_KEY"):
                _validate_security_configuration()

    def test_production_auth_fails_fast_without_proof_signing_secret(self):
        with patch("app.main.REQUIRE_AUTH_HEADER", True), patch(
            "app.main.INTERNAL_API_KEY", "k" * 32
        ), patch("app.main.BIOMETRIC_PROOF_SIGNING_KEY", "short"):
            with self.assertRaisesRegex(RuntimeError, "EKYC_PROOF_SIGNING_KEY"):
                _validate_security_configuration()

    def test_failed_biometric_attempts_use_bounded_cooldown_not_account_lock(self):
        store = SessionStore(redis_url="redis://127.0.0.1:6399/15", allow_inmemory_fallback=True)
        with patch("app.core.session_store.time.time", return_value=100.0):
            store.record_failure("user-123456")
            store.check_rate_limit("user-123456")
            store.record_failure("user-123456")
            with self.assertRaises(SessionRateLimitError) as ctx:
                store.check_rate_limit("user-123456")
        self.assertEqual(ctx.exception.retry_after, 1)

        with patch("app.core.session_store.time.time", return_value=101.0):
            store.check_rate_limit("user-123456")
            for _ in range(10):
                store.record_failure("user-123456")
        with patch("app.core.session_store.time.time", return_value=131.0):
            store.check_rate_limit("user-123456")

    def test_backoff_is_returned_as_retry_after_without_account_lock(self):
        rate_limited_store = type(
            "RateLimitedStore",
            (),
            {
                "get_challenges": lambda self, session_id: [],
                "validate_and_consume": lambda self, *args, **kwargs: "user-123456",
                "check_rate_limit": lambda self, user_id: (_ for _ in ()).throw(SessionRateLimitError(8)),
            },
        )()
        with patch.object(routes, "session_store", rate_limited_store, create=True):
            with self.assertRaises(routes.HTTPException) as ctx:
                routes._decrypt_and_consume_session(
                    routes.HybridPayload(
                        sessionId="session-1",
                        nonce="nonce",
                        wrappedKey="unused",
                        nonceB64="unused",
                        ciphertext="unused",
                    ),
                    x_user_id="user-123456",
                )
        self.assertEqual(ctx.exception.status_code, 429)
        self.assertEqual(ctx.exception.headers["Retry-After"], "8")


if __name__ == "__main__":
    unittest.main()
