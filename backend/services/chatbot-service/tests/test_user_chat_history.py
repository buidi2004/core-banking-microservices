"""
Test lưu trữ & truy vấn lịch sử chat AI theo từng người dùng (thuần — mock DB):
- LearningStore: save_user_chat_turn, list_user_chat_sessions, get_user_chat_session_detail, delete_user_chat_session
- FastAPI handlers: list_chat_sessions, get_chat_session_detail, delete_chat_session (auth + 401/404 + ownership)

Chạy: python3 -m unittest tests.test_user_chat_history -v
"""

import sys
import unittest
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import MagicMock, patch

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.feedback_cleaner import hash_user_id  # noqa: E402
from app.learning_store import LearningStore  # noqa: E402

try:
    from fastapi import HTTPException  # noqa: E402
    from starlette.requests import Request  # noqa: E402
    from app.main import (  # noqa: E402
        delete_chat_session,
        get_chat_session_detail,
        list_chat_sessions,
    )
    _HAS_FASTAPI = True
except ImportError:
    HTTPException = Exception  # type: ignore
    Request = object  # type: ignore
    _HAS_FASTAPI = False


def _fake_request():
    return Request({"type": "http", "method": "GET", "path": "/api/v1/chat/sessions", "headers": []})


class TestLearningStoreChatHistory(unittest.TestCase):
    def test_save_user_chat_turn_skips_anonymous(self):
        mock_conn = MagicMock()
        store = LearningStore(lambda: mock_conn)
        self.assertIsNone(
            store.save_user_chat_turn(
                user_id=None,
                session_id="mobile-1",
                question="Xin chào",
                answer="Chào bạn",
            )
        )
        mock_conn.cursor.assert_not_called()

    def test_save_user_chat_turn_persists_session_and_message(self):
        mock_cursor = MagicMock()
        mock_conn = MagicMock()
        mock_conn.cursor.return_value.__enter__.return_value = mock_cursor
        store = LearningStore(lambda: mock_conn)

        msg_id = store.save_user_chat_turn(
            user_id="user-abc",
            session_id="mobile-sess-01",
            question="Biểu phí chuyển tiền Napas 247 là bao nhiêu?",
            answer="Miễn phí hoàn toàn 24/7 ạ.",
            interaction_id="00000000-0000-0000-0000-000000000010",
            sources=["bieu_phi.md"],
            quick_replies=["Hạn mức chuyển khoản"],
            suggested_action={"type": "NAVIGATE", "label": "Chuyển tiền", "route": "/transfer"},
            ui_cards=[{"type": "info", "title": "Napas 247"}],
            origin_screen="/home",
        )

        self.assertIsNotNone(msg_id)
        self.assertEqual(mock_cursor.execute.call_count, 2)
        first_sql, first_params = mock_cursor.execute.call_args_list[0][0]
        self.assertIn("INSERT INTO user_chat_sessions", first_sql)
        self.assertEqual(first_params[0], "mobile-sess-01")
        self.assertEqual(first_params[1], hash_user_id("user-abc"))

        second_sql, second_params = mock_cursor.execute.call_args_list[1][0]
        self.assertIn("INSERT INTO user_chat_messages", second_sql)
        self.assertEqual(second_params[1], "mobile-sess-01")
        self.assertEqual(second_params[4], "Biểu phí chuyển tiền Napas 247 là bao nhiêu?")

    def test_list_and_get_detail_and_delete(self):
        now = datetime(2026, 12, 8, 6, 0, 0, tzinfo=timezone.utc)
        mock_cursor = MagicMock()
        mock_cursor.fetchall.side_effect = [
            [("sess-1", "Kiểm tra số dư", "/home", 2, "Số dư khả dụng...", now, now)],
            [
                (
                    "11111111-1111-1111-1111-111111111111",
                    "22222222-2222-2222-2222-222222222222",
                    "Số dư ví tôi?",
                    "Số dư hiện tại là 5.000.000 VNĐ.",
                    [],
                    ["Lịch sử giao dịch"],
                    {"type": "NAVIGATE", "label": "Xem lịch sử", "route": "/history"},
                    [],
                    1,
                    now,
                )
            ],
        ]
        mock_cursor.fetchone.return_value = (
            "sess-1",
            "Kiểm tra số dư",
            "/home",
            2,
            "Số dư khả dụng...",
            now,
            now,
        )
        mock_cursor.rowcount = 1
        mock_conn = MagicMock()
        mock_conn.cursor.return_value.__enter__.return_value = mock_cursor
        store = LearningStore(lambda: mock_conn)

        sessions = store.list_user_chat_sessions("user-abc")
        self.assertEqual(len(sessions), 1)
        self.assertEqual(sessions[0]["session_id"], "sess-1")
        self.assertEqual(sessions[0]["message_count"], 2)

        detail = store.get_user_chat_session_detail("user-abc", "sess-1")
        self.assertIsNotNone(detail)
        self.assertEqual(detail["session"]["title"], "Kiểm tra số dư")
        self.assertEqual(len(detail["messages"]), 1)
        self.assertEqual(detail["messages"][0]["feedback"], 1)
        self.assertEqual(detail["messages"][0]["suggested_action"]["route"], "/history")

        self.assertTrue(store.delete_user_chat_session("user-abc", "sess-1"))


@unittest.skipUnless(_HAS_FASTAPI, "fastapi not installed in local python env")
class TestChatSessionEndpoints(unittest.TestCase):
    def test_requires_authenticated_user(self):
        with self.assertRaises(HTTPException) as ctx:
            list_chat_sessions(req_raw=_fake_request(), x_user_id=None, authorization=None, _auth=True)
        self.assertEqual(ctx.exception.status_code, 401)

        with self.assertRaises(HTTPException) as ctx2:
            get_chat_session_detail("s1", req_raw=_fake_request(), x_user_id=None, authorization=None, _auth=True)
        self.assertEqual(ctx2.exception.status_code, 401)

        with self.assertRaises(HTTPException) as ctx3:
            delete_chat_session("s1", req_raw=_fake_request(), x_user_id=None, authorization=None, _auth=True)
        self.assertEqual(ctx3.exception.status_code, 401)

    def test_endpoints_delegate_to_learning_store(self):
        sample_session = {
            "session_id": "mobile-100",
            "title": "Hỏi lãi suất",
            "origin_screen": "/home",
            "message_count": 1,
            "last_message_preview": "Lãi suất 6 tháng...",
            "created_at": "2026-12-08T06:00:00+00:00",
            "updated_at": "2026-12-08T06:00:00+00:00",
        }
        sample_msg = {
            "id": "m-1",
            "interaction_id": "i-1",
            "question": "Lãi suất tiết kiệm?",
            "answer": "Lãi suất 6 tháng là 5.2%/năm.",
            "sources": [],
            "quick_replies": [],
            "suggested_action": None,
            "ui_cards": [],
            "feedback": None,
            "created_at": "2026-12-08T06:00:00+00:00",
        }
        with patch("app.main.rag_engine.learning_store.list_user_chat_sessions", return_value=[sample_session]):
            res = list_chat_sessions(req_raw=_fake_request(), x_user_id="user-1", authorization=None, _auth=True)
            self.assertEqual(res.status, "OK")
            self.assertEqual(len(res.sessions), 1)
            self.assertEqual(res.sessions[0].session_id, "mobile-100")

        with patch("app.main.rag_engine.learning_store.get_user_chat_session_detail", return_value=None):
            with self.assertRaises(HTTPException) as not_found:
                get_chat_session_detail("missing", req_raw=_fake_request(), x_user_id="user-1", authorization=None, _auth=True)
            self.assertEqual(not_found.exception.status_code, 404)

        with patch(
            "app.main.rag_engine.learning_store.get_user_chat_session_detail",
            return_value={"session": sample_session, "messages": [sample_msg]},
        ):
            detail = get_chat_session_detail("mobile-100", req_raw=_fake_request(), x_user_id="user-1", authorization=None, _auth=True)
            self.assertEqual(detail.session.title, "Hỏi lãi suất")
            self.assertEqual(len(detail.messages), 1)

        with patch("app.main.rag_engine.learning_store.delete_user_chat_session", return_value=True):
            deleted = delete_chat_session("mobile-100", req_raw=_fake_request(), x_user_id="user-1", authorization=None, _auth=True)
            self.assertTrue(deleted.deleted)
            self.assertEqual(deleted.status, "OK")


if __name__ == "__main__":
    unittest.main(verbosity=2)
