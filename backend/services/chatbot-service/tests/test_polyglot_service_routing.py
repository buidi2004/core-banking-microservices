import unittest
from types import SimpleNamespace
from unittest.mock import patch, MagicMock

from app.config import settings
from app.rag_engine import AdvancedRAGEngine


class TestChatbotPolyglotServiceRouting(unittest.TestCase):
    def test_settings_point_cards_savings_loans_to_dedicated_microservices(self):
        self.assertIn("card-service:8087", settings.CARD_SERVICE_URL)
        self.assertIn("savings-wealth-service:8099", settings.SAVINGS_SERVICE_URL)
        self.assertIn("lending-service:8089", settings.LENDING_SERVICE_URL)

    def test_fetch_helpers_call_dedicated_microservices_with_internal_headers(self):
        engine = object.__new__(AdvancedRAGEngine)
        calls = []

        def fake_get(url, headers=None, timeout=None):
            calls.append((url, headers))
            resp = MagicMock()
            resp.status_code = 200
            resp.json.return_value = {"data": [{"ok": True}]}
            return resp

        with patch("app.rag_engine.requests.get", side_effect=fake_get):
            cards = engine._fetch_user_cards("user-123")
            savings = engine._fetch_user_savings("user-123")
            loans = engine._fetch_user_loans("user-123")

        self.assertEqual(len(cards), 1)
        self.assertEqual(len(savings), 1)
        self.assertEqual(len(loans), 1)
        self.assertEqual(calls[0][0], f"{settings.CARD_SERVICE_URL}/api/v1/cards")
        self.assertEqual(calls[1][0], f"{settings.SAVINGS_SERVICE_URL}/api/v1/savings/accounts")
        self.assertEqual(calls[2][0], f"{settings.LENDING_SERVICE_URL}/api/v1/loans")
        for _, hdrs in calls:
            self.assertEqual(hdrs.get("X-User-Id"), "user-123")
            self.assertEqual(hdrs.get("X-Internal-Key"), settings.INTERNAL_API_KEY)
