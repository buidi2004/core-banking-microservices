import json
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest.mock import MagicMock, patch

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.deep_thinking_engine import deep_thinking_engine, verify_claims_against_context
from app.main import admin_approve_kb_draft, admin_draft_kb_from_weaknesses
from app.nlu_analyzer import ConversationMemoryManager, StructuredNLUAnalyzer
from app.rag_engine import AdvancedRAGEngine, rag_engine
from app.schemas import KbDocUpsertRequest, MessageItem


class TestStep4AndStep5(unittest.TestCase):
    def test_structured_nlu_llm_and_heuristic_fallback(self):
        mem = ConversationMemoryManager()
        analyzer = StructuredNLUAnalyzer(memory_manager=mem)

        # Clear simple query -> rule fast path (no LLM call needed)
        simple_res = analyzer.analyze("lãi suất 12 tháng", llm_clients={"k": MagicMock()})
        self.assertFalse(simple_res.used_llm)
        self.assertEqual(simple_res.domain, "SAVINGS")

        # Compound query -> structured LLM call splits sub_questions[]
        llm_resp = types.SimpleNamespace(
            choices=[
                types.SimpleNamespace(
                    message=types.SimpleNamespace(
                        content=json.dumps({
                            "intent": "POLICY_RAG",
                            "domain": "SAVINGS",
                            "slots": {"amount": 50000000, "term_months": 12, "product": "SAVINGS"},
                            "standalone_question": "So sánh lãi suất tiết kiệm 12 tháng và phí chuyển tiền Napas",
                            "sub_questions": [
                                "Lãi suất tiết kiệm online 12 tháng là bao nhiêu",
                                "Biểu phí chuyển tiền Napas 24/7 là bao nhiêu",
                            ],
                        })
                    )
                )
            ]
        )
        fake_client = MagicMock()
        fake_client.chat.completions.create.return_value = llm_resp

        res = analyzer.analyze(
            "Cho hỏi lãi suất tiết kiệm 50 triệu 12 tháng và phí chuyển tiền Napas ra sao",
            llm_clients={"k1": fake_client},
        )
        self.assertTrue(res.used_llm)
        self.assertEqual(res.intent, "POLICY_RAG")
        self.assertEqual(res.domain, "SAVINGS")
        self.assertTrue(res.is_compound)
        self.assertEqual(len(res.sub_questions), 2)
        self.assertEqual(res.slots["amount"], 50000000)

        # Fallback when LLM errors
        broken_client = MagicMock()
        broken_client.chat.completions.create.side_effect = RuntimeError("429 quota")
        fallback_res = analyzer.analyze(
            "Thế còn kỳ hạn đó thì sao?",
            history=[MessageItem(role="user", content="Gửi tiết kiệm 50 triệu 12 tháng")],
            llm_clients={"k1": broken_client},
        )
        self.assertFalse(fallback_res.used_llm)
        self.assertIn("50 triệu", fallback_res.standalone_question)
        self.assertEqual(fallback_res.slots.get("amount"), 50000000.0)

    def test_rolling_conversation_summary_and_entity_memory(self):
        mem = ConversationMemoryManager()
        mem.update_from_turn(
            session_id="sess-1",
            user_id="u-1",
            user_question="Tôi có 80 triệu muốn gửi tiết kiệm kỳ hạn 12 tháng",
            detected_domain="SAVINGS",
        )
        state = mem.get_state("sess-1", "u-1")
        self.assertEqual(state["turn_count"], 1)
        self.assertEqual(state["entities"]["amount"], 80000000.0)
        self.assertEqual(state["entities"]["term_months"], 12)
        self.assertEqual(state["entities"]["product"], "SAVINGS")

        analyzer = StructuredNLUAnalyzer(memory_manager=mem)
        res = analyzer.analyze("Còn gói đó rút trước hạn thì sao", session_id="sess-1", user_id="u-1")
        self.assertIn("80 triệu", res.standalone_question)
        self.assertEqual(res.entity_memory["term_months"], 12)

    def test_claim_level_verification_detects_supported_and_unsupported_claims(self):
        ctx = (
            "--- Tài liệu: Biểu Lãi Suất Tiết Kiệm (Kỳ hạn 12 tháng) ---\n"
            "Tiết kiệm online kỳ hạn 12 tháng có lãi suất 5.6%/năm, tối thiểu 1.000.000 VNĐ.\n"
            "Rút trước hạn hưởng lãi không kỳ hạn 0.2%/năm."
        )
        ok_rep = verify_claims_against_context(
            "Tiết kiệm online kỳ hạn 12 tháng hưởng lãi suất 5.6%/năm với số tiền tối thiểu 1.000.000 VNĐ.",
            ctx,
            provided_claims=[
                {"text": "Tiết kiệm online kỳ hạn 12 tháng hưởng lãi suất 5.6%/năm", "chunk_id": "05_tiet_kiem"}
            ],
        )
        self.assertEqual(len(ok_rep["unsupported_claims"]), 0)
        self.assertGreaterEqual(ok_rep["confidence_score"], 0.95)

        bad_rep = verify_claims_against_context(
            "Tiết kiệm online kỳ hạn 12 tháng hưởng lãi suất 9.9%/năm và tặng thưởng 5.000.000 VNĐ.",
            ctx,
        )
        self.assertGreaterEqual(len(bad_rep["unsupported_claims"]), 1)
        self.assertLess(bad_rep["confidence_score"], 0.90)
        self.assertTrue(bad_rep["grounding_warnings"])

        dt_res = deep_thinking_engine.analyze_and_reason(
            query="Lãi suất tiết kiệm 12 tháng",
            answer_text="Lãi suất 9.9%/năm và tặng 5.000.000 VNĐ.",
            retrieved_context=ctx,
        )
        self.assertTrue(dt_res["grounding_warnings"])

    def test_long_context_loader_and_model_cascade_order(self):
        fake_engine = object.__new__(AdvancedRAGEngine)
        fake_engine._domain_docs_cache = {}
        full_ctx, full_srcs = fake_engine._load_full_domain_context("LOANS")
        self.assertTrue(len(full_ctx) > 200)
        self.assertIn("04_vay_tieu_dung_quick_loan.md", full_srcs)

        called_models = []
        fake_engine.llm_model = "gemini-3.5-flash-lite"

        class _FakeClient:
            class chat:
                class completions:
                    @staticmethod
                    def create(**kwargs):
                        called_models.append(kwargs["model"])
                        if kwargs["model"] == "gemini-2.5-flash":
                            raise RuntimeError("cascade test fallback")
                        return types.SimpleNamespace(
                            choices=[
                                types.SimpleNamespace(
                                    message=types.SimpleNamespace(
                                        content=json.dumps({"answer": "Dạ trả lời chuẩn ạ.", "quick_replies": []})
                                    )
                                )
                            ]
                        )

        fake_engine.llm_clients = {"k1": _FakeClient()}
        fake_engine._safe_parse_llm_json = lambda s: json.loads(s)
        fake_engine._extractive_fallback_answer = lambda *a, **k: {"answer": "fallback"}

        parsed, is_ext = fake_engine._call_llm_with_failover(
            [{"role": "user", "content": "hi"}],
            preferred_model="gemini-2.5-flash",
        )
        self.assertFalse(is_ext)
        self.assertEqual(called_models[:2], ["gemini-2.5-flash", "gemini-3.5-flash-lite"])
        self.assertEqual(parsed["answer"], "Dạ trả lời chuẩn ạ.")

    def test_admin_weakness_draft_kb_and_approve_endpoints(self):
        fake_logs = [
            {"question_clean": "Chuyển tiền định kỳ hỗ trợ ngân hàng nào?"},
            {"question_clean": "Hủy lịch chuyển tiền tự động ở đâu?"},
        ]
        with patch.object(rag_engine.learning_store, "query_chat_logs", return_value=fake_logs):
            with patch.object(rag_engine, "llm_clients", {}):
                draft_res = admin_draft_kb_from_weaknesses(max_questions=5, _auth=True)
        self.assertEqual(draft_res["status"], "DRAFT_READY")
        self.assertIn("Chuyển tiền định kỳ", draft_res["content"])

        with tempfile.TemporaryDirectory() as tmpdir:
            with patch("app.main.settings.DATA_DIR", tmpdir):
                with patch.object(rag_engine, "ingest_documents", return_value=types.SimpleNamespace(model_dump=lambda: {"status": "SUCCESS", "chunks_created": 2})):
                    save_res = admin_approve_kb_draft(
                        KbDocUpsertRequest(
                            filename="57_test_draft.md",
                            content="# Test Draft KB\n## Chuyển tiền định kỳ\nMở ứng dụng > Chuyển tiền.",
                            auto_ingest=True,
                        ),
                        _auth=True,
                    )
            self.assertEqual(save_res["status"], "APPROVED_AND_INGESTED")
            self.assertTrue((Path(tmpdir) / "57_test_draft.md").exists())

    def test_rag_query_prompt_formatting_and_claims_capture(self):
        fake_engine = object.__new__(AdvancedRAGEngine)
        fake_engine.llm_model = "gemini-3.5-flash-lite"
        fake_engine.llm_clients = {"k1": MagicMock()}
        fake_engine.nlu_analyzer = StructuredNLUAnalyzer()
        fake_engine._domain_docs_cache = {}
        fake_engine._last_llm_claims = []
        fake_engine._last_retrieval_grade = "GOOD"
        fake_engine._last_rag_context = ""

        class _FakeEmb:
            def encode(self, texts, normalize_embeddings=True):
                import numpy as np
                return np.zeros((len(texts), 384), dtype=np.float32)

        fake_engine._get_embed_model = lambda: _FakeEmb()
        fake_engine._check_semantic_cache = lambda *a, **k: None
        fake_engine._save_semantic_cache = lambda *a, **k: None
        fake_engine._hybrid_search_rrf = lambda *a, **k: (
            "--- Tài liệu: Biểu Lãi Suất (12T) ---\nLãi suất 12 tháng là 5.6%/năm.",
            ["05_tiet_kiem_online_core_savings.md"],
        )
        fake_engine._call_llm_with_failover = lambda msgs, **k: (
            {
                "answer": "Dạ lãi suất tiết kiệm 12 tháng là **5.6%/năm** ạ.",
                "quick_replies": ["Mở sổ tiết kiệm"],
                "suggested_action": {"label": "Mở sổ tiết kiệm", "route": "/bills/savings"},
                "claims": [{"text": "Lãi suất 12 tháng là 5.6%/năm", "chunk_id": "05_tiet_kiem"}],
            },
            False,
        )

        out = fake_engine.query("Lãi suất tiết kiệm 12 tháng bao nhiêu?", session_id="s-prompt")
        self.assertIn("5.6%", out["answer"])
        self.assertEqual(len(fake_engine._last_llm_claims), 1)


if __name__ == "__main__":
    unittest.main()
