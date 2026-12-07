import asyncio
import json
import sys
import time
import types
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import MagicMock, patch

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.banking_agent import BankingReActAgent, BANKING_TOOLS
from app.jev_system_one import JevSystemOneGatekeeper
from app.learning_store import LearningStore
from app.main import chat_stream
from app.rag_engine import rag_engine
from app.schemas import ChatRequest, ChatResponse


class _FakeEmbedModel:
    def encode(self, texts, normalize_embeddings=True):
        import numpy as np
        if isinstance(texts, str):
            return np.zeros(384, dtype=np.float32)
        return np.zeros((len(texts), 384), dtype=np.float32)


class TestStep3AgentStreamingTransfer(unittest.TestCase):
    def setUp(self):
        self.learning_store = LearningStore(lambda: (_ for _ in ()).throw(RuntimeError("no db in unit test")))
        self.mock_rag = MagicMock()
        self.mock_rag.learning_store = self.learning_store
        self.mock_rag.llm_model = "gemini-test"
        self.mock_rag.llm_clients = {"k1": MagicMock()}
        self.mock_rag._get_embed_model.return_value = _FakeEmbedModel()
        self.mock_rag._safe_parse_llm_json.side_effect = lambda s: json.loads(s)
        self.mock_rag._fetch_user_wallet_balance.return_value = {
            "balance": 15_000_000.0,
            "currency": "VND",
            "status": "ACTIVE",
            "dailySpent": 1_500_000.0,
        }
        self.mock_rag._fetch_user_profile.return_value = {
            "fullName": "Nguyễn Minh An",
            "kycStatus": "LEVEL_2_EKYC",
        }
        self.mock_rag._fetch_user_cards.return_value = []
        self.mock_rag._fetch_user_beneficiaries.return_value = [
            {
                "id": "ben-1",
                "name": "Mẹ Yêu",
                "fullName": "Trần Thị Lan",
                "nickname": "Mẹ",
                "phoneNumber": "0901234567",
                "bankCode": "SENHONG",
                "accountNumber": "w-lan-1",
                "beneficiaryUserId": "u-lan-1",
                "beneficiaryWalletId": "w-lan-1",
            },
            {
                "id": "ben-2",
                "name": "Anh Tuấn",
                "fullName": "Lê Anh Tuấn",
                "nickname": "Tuấn Công Ty",
                "phoneNumber": "0912345678",
                "bankCode": "SENHONG",
                "accountNumber": "w-tuan-2",
                "beneficiaryUserId": "u-tuan-2",
                "beneficiaryWalletId": "w-tuan-2",
            },
        ]
        self.agent = BankingReActAgent(self.mock_rag)

    def test_spending_control_and_spending_breakdown_with_pie_chart(self):
        ctrl = self.agent.tool_executor._manage_spending_control(
            "user-1",
            {
                "action": "SET",
                "monthly_budget_vnd": 3_000_000,
                "daily_transfer_warn_vnd": 2_000_000,
                "category_name": "Ăn uống & Giải trí",
                "category_limit_vnd": 800_000,
            },
        )
        self.assertEqual(ctrl["status"], "UPDATED")
        self.assertTrue(ctrl["control"]["is_enabled"])
        self.assertEqual(ctrl["control"]["monthly_budget_vnd"], 3_000_000)

        now = datetime.now(timezone.utc)
        last_month = (now.replace(day=1) - timedelta(days=5))
        self.mock_rag._fetch_user_recent_transactions.return_value = [
            {
                "id": "tx-1",
                "type": "TRANSFER_OUT",
                "amount": 950_000,
                "description": "Thanh toán GrabFood cơm trưa và Highlands Coffee",
                "createdAt": now.isoformat(),
                "status": "COMPLETED",
            },
            {
                "id": "tx-2",
                "type": "BILL_PAYMENT",
                "amount": 1_200_000,
                "description": "Thanh toán hóa đơn tiền điện EVN tháng này",
                "createdAt": now.isoformat(),
                "status": "COMPLETED",
            },
            {
                "id": "tx-3",
                "type": "TRANSFER_OUT",
                "amount": 600_000,
                "description": "Mua sắm siêu thị WinMart",
                "createdAt": now.isoformat(),
                "status": "COMPLETED",
            },
            {
                "id": "tx-4",
                "type": "TRANSFER_OUT",
                "amount": 1_000_000,
                "description": "Chuyển tiền tháng trước",
                "createdAt": last_month.isoformat(),
                "status": "COMPLETED",
            },
        ]

        res = self.agent.tool_executor._spending_breakdown("user-1", "THIS_MONTH")
        self.assertEqual(res["status"], "SUCCESS")
        self.assertEqual(res["total_spent"], 2_750_000)
        self.assertEqual(res["prev_period_total"], 1_000_000)
        self.assertEqual(res["change_pct"], 175.0)
        self.assertTrue(res["budget_warnings"])
        ui_card = res["ui_card"]
        self.assertEqual(ui_card["type"], "spending_pie_chart")
        cat_names = [c["name"] for c in ui_card["categories"]]
        self.assertIn("Ăn uống & Giải trí", cat_names)
        self.assertIn("Hóa đơn & Tiện ích", cat_names)
        self.assertIn("Mua sắm & Tiêu dùng", cat_names)

    def test_prepare_transfer_saved_beneficiary_budget_warning_and_qd2345(self):
        self.agent.tool_executor._manage_spending_control(
            "user-1",
            {
                "action": "SET",
                "daily_transfer_warn_vnd": 1_800_000,
                "require_confirm_above_vnd": 400_000,
            },
        )
        res = self.agent.tool_executor._prepare_transfer_to_beneficiary(
            "user-1",
            "Mẹ",
            500_000,
            "Biếu mẹ ăn sáng",
        )
        self.assertEqual(res["status"], "READY_FOR_USER_CONFIRMATION")
        card = res["ui_card"]
        self.assertEqual(card["type"], "transfer_confirm_card")
        self.assertEqual(card["recipient_name"], "Trần Thị Lan")
        self.assertEqual(card["target_user_id"], "u-lan-1")
        self.assertEqual(card["target_wallet_id"], "w-lan-1")
        self.assertEqual(card["amount"], 500_000)
        self.assertTrue(card["require_pin"])
        self.assertFalse(card["require_biometric"])
        self.assertTrue(card["supports_fingerprint_and_face"])
        self.assertIsNotNone(card["budget_warning"])

        # >= 10M must require QD2345 biometric verification
        res_big = self.agent.tool_executor._prepare_transfer_to_beneficiary("user-1", "Tuấn", 10_000_000)
        self.assertEqual(res_big["status"], "READY_FOR_USER_CONFIRMATION")
        self.assertTrue(res_big["ui_card"]["require_biometric"])

        # Insufficient balance rejected cleanly without confirm card
        res_poor = self.agent.tool_executor._prepare_transfer_to_beneficiary("user-1", "Mẹ", 50_000_000)
        self.assertEqual(res_poor["status"], "INSUFFICIENT_BALANCE")
        self.assertNotIn("ui_card", res_poor)

    def test_simulate_goal_and_compare_products_cards(self):
        goal_res = self.agent.tool_executor._simulate_goal(120_000_000, 24, "Mua xe máy")
        self.assertEqual(goal_res["ui_card"]["type"], "goal_projection_card")
        self.assertGreater(goal_res["monthly_deposit_needed"], 0)

        cmp_res = self.agent.tool_executor._compare_products("SAVINGS_TERMS", 50_000_000, 12)
        self.assertEqual(cmp_res["ui_card"]["type"], "comparison_table_card")
        self.assertEqual(len(cmp_res["ui_card"]["rows"]), 4)
        self.assertEqual(self.agent.tool_executor._compare_products("SAVINGS_VS_CASA", 50_000_000, 12)["ui_card"]["type"], "comparison_table_card")
        self.assertEqual(self.agent.tool_executor._compare_products("LOAN_VS_SAVINGS", 50_000_000, 12)["ui_card"]["type"], "comparison_table_card")

    def test_parallel_tool_execution_in_agent_loop_and_asyncio_gather(self):
        def _slow_exec(name, args, user_id=None):
            time.sleep(0.15)
            return {
                "ok": True,
                "tool": name,
                "ui_card": {"type": "goal_projection_card", "title": name},
            }

        self.agent.tool_executor.execute_tool = _slow_exec

        # Step 1: 2 tool calls returned simultaneously
        tc1 = types.SimpleNamespace(
            id="call_1",
            function=types.SimpleNamespace(name="spending_breakdown", arguments='{"period":"THIS_MONTH"}'),
        )
        tc2 = types.SimpleNamespace(
            id="call_2",
            function=types.SimpleNamespace(name="get_financial_reminders", arguments="{}"),
        )
        msg1 = MagicMock()
        msg1.tool_calls = [tc1, tc2]
        msg1.model_dump.return_value = {"role": "assistant", "content": "", "tool_calls": []}

        # Step 2: Final answer
        msg2 = MagicMock()
        msg2.tool_calls = None
        msg2.content = json.dumps({
            "answer": "Em đã tổng hợp chi tiêu và nhắc nhở tài chính cho Quý khách ạ.",
            "quick_replies": ["Xem chi tiết"],
            "suggested_action": None,
        })

        resp1 = types.SimpleNamespace(choices=[types.SimpleNamespace(message=msg1)])
        resp2 = types.SimpleNamespace(choices=[types.SimpleNamespace(message=msg2)])
        self.agent._create_completion_with_failover = MagicMock(
            side_effect=[("k1", MagicMock(), resp1), ("k1", MagicMock(), resp2)]
        )

        t0 = time.time()
        chat_resp = self.agent.run_agent_loop("Xem chi tiêu và nhắc nhở của tôi", user_id="user-1")
        elapsed = time.time() - t0
        self.assertLess(elapsed, 0.28, f"Expected parallel execution < 0.28s, got {elapsed:.3f}s")
        self.assertEqual(len(chat_resp.ui_cards), 2)
        self.assertEqual(chat_resp.ui_cards[0]["title"], "spending_breakdown")

        # Also verify asyncio.gather helper
        t1 = time.time()
        async_res = asyncio.run(
            self.agent.execute_tools_parallel(
                [{"name": "tool_a", "arguments": {}}, {"name": "tool_b", "arguments": {}}],
                user_id="user-1",
            )
        )
        async_elapsed = time.time() - t1
        self.assertEqual(len(async_res), 2)
        self.assertLess(async_elapsed, 0.28)

    def test_jev_allows_spending_analysis_to_reach_agent(self):
        from app.app_feature_catalog import check_app_has_feature
        from app.long_query_handler import handle_comprehensive_long_query

        jev = JevSystemOneGatekeeper()
        decision = jev.evaluate("Phân tích chi tiêu ăn uống tháng này của tôi", _FakeEmbedModel(), user_id="user-1")
        self.assertNotEqual(decision.gate_action.name, "DIVERT_INTERNAL_TRANSACTIONS")
        self.assertIsNone(handle_comprehensive_long_query("Phân tích chi tiêu ăn uống tháng này"))
        ok_feat, _, msg_feat = check_app_has_feature("Ngân hàng Sen Hồng có hỗ trợ vay mua cổ phiếu crypto margin không?")
        self.assertFalse(ok_feat)
        self.assertIn("chưa hỗ trợ", msg_feat)

    def test_sse_chat_stream_endpoint(self):
        fake_resp = ChatResponse(
            interaction_id="00000000-0000-0000-0000-000000000001",
            answer="Em đã chuẩn bị lệnh chuyển tiền cho Mẹ và phân tích chi tiêu giúp Quý khách.",
            sources=["Hệ thống Chuyển tiền Giám sát AI Sen Hồng"],
            quick_replies=["Kiểm tra số dư"],
            route_branch="react_agent",
            ui_cards=[{"type": "spending_pie_chart", "title": "Phân tích chi tiêu"}],
        )
        fake_request = types.SimpleNamespace(headers={})

        async def _consume():
            with patch.object(rag_engine, "answer_query", return_value=fake_resp):
                streaming_resp = await chat_stream(
                    ChatRequest(question="Phân tích chi tiêu", user_id="u1"),
                    fake_request,
                    x_user_id="u1",
                    authorization=None,
                    _auth=True,
                )
                chunks = []
                async for item in streaming_resp.body_iterator:
                    chunks.append(item.decode("utf-8") if isinstance(item, bytes) else str(item))
                return streaming_resp, "".join(chunks)

        streaming_resp, raw_text = asyncio.run(_consume())
        self.assertIn("text/event-stream", streaming_resp.media_type)
        self.assertIn("event: status", raw_text)
        self.assertIn("event: delta", raw_text)
        self.assertIn("event: done", raw_text)
        self.assertIn("spending_pie_chart", raw_text)

    def test_banking_tools_include_step3_tools(self):
        tool_names = {t["function"]["name"] for t in BANKING_TOOLS}
        for required in (
            "spending_breakdown",
            "simulate_goal",
            "compare_products",
            "get_saved_beneficiaries",
            "prepare_transfer_to_beneficiary",
            "manage_spending_control",
        ):
            self.assertIn(required, tool_names)


if __name__ == "__main__":
    unittest.main()
