"""
Unit tests cho Bước 1 (Nền tảng):
1. Khử trùng lặp KB (không còn aaa.md và các file trùng đã gộp)
2. Retrieval dedup / MMR (loại bỏ parent có cosine > 0.95 với parent đã chọn)
3. Held-out split 70/30: seed_synthetic_data chỉ dùng dev, weekly_train loại bỏ heldout
4. End-to-End LLM-as-judge harness (eval/run_e2e_eval.py) chạy đủ 3 nhánh
"""

import json
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import MagicMock

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

DATA_DIR = SERVICE_ROOT / "data"
GOLDEN_PATH = SERVICE_ROOT / "eval" / "golden_questions.json"


class TestKbDedupCleanup(unittest.TestCase):
    def test_duplicate_and_junk_files_removed(self):
        removed = [
            "aaa.md",
            "04a_vay_tieu_dung_tin_chap_quick_loan.md",
            "lai_suat_tiet_kiem.md",
            "quy_dinh_qd2345.md",
            "44_bieu_phi_han_muc_the_va_giao_dich_chi_tiet.md",
            "bieu_phi_dich_vu.md",
        ]
        for fname in removed:
            self.assertFalse((DATA_DIR / fname).exists(), f"File trùng/rác vẫn còn: {fname}")

    def test_golden_has_valid_splits_and_existing_files(self):
        data = json.loads(GOLDEN_PATH.read_text(encoding="utf-8"))
        qs = data["questions"]
        splits = {q.get("split") for q in qs}
        self.assertEqual(splits, {"dev", "heldout"})
        held_ratio = sum(1 for q in qs if q.get("split") == "heldout") / len(qs)
        self.assertGreaterEqual(held_ratio, 0.25)
        self.assertLessEqual(held_ratio, 0.35)
        for q in qs:
            for sf in q.get("expected_source_files", []):
                self.assertTrue((DATA_DIR / sf).exists(), f"Golden id={q['id']} trỏ file không tồn tại: {sf}")


class TestRetrievalDedupMMR(unittest.TestCase):
    def test_cosine_above_095_is_filtered(self):
        from app.rag_engine import rag_engine

        # Vector 1 và 2 gần như trùng (cosine > 0.99); Vector 3 khác hẳn
        v1 = [1.0, 0.0, 0.0]
        v2 = [0.999, 0.04, 0.0]
        v3 = [0.0, 1.0, 0.0]
        rows = [
            {"parent_id": 1, "source_file": "a.md", "parent_content": "doc a", "score": 0.05, "parent_embedding": v1},
            {"parent_id": 2, "source_file": "a_dup.md", "parent_content": "doc a dup", "score": 0.049, "parent_embedding": v2},
            {"parent_id": 3, "source_file": "b.md", "parent_content": "doc b", "score": 0.03, "parent_embedding": v3},
        ]
        res = rag_engine._deduplicate_and_mmr_rows(rows, top_k=2, dedup_threshold=0.95)
        self.assertEqual([r["parent_id"] for r in res], [1, 3])


class TestHeldoutIsolation(unittest.TestCase):
    def test_synthetic_data_excludes_heldout(self):
        from scripts.seed_synthetic_data import _load_golden_questions

        all_data = json.loads(GOLDEN_PATH.read_text(encoding="utf-8"))["questions"]
        heldout_qs = {q["question"] for q in all_data if q.get("split") == "heldout"}
        dev_qs = _load_golden_questions(split="dev")
        self.assertTrue(len(dev_qs) > 0)
        for item in dev_qs:
            self.assertEqual(item.get("split"), "dev")
            self.assertNotIn(item["question"], heldout_qs)

    def test_weekly_train_excludes_heldout_questions(self):
        from scripts.weekly_train import build_training_dataset

        all_data = json.loads(GOLDEN_PATH.read_text(encoding="utf-8"))["questions"]
        held_item = next(q for q in all_data if q.get("split") == "heldout" and not q.get("expect_no_info"))
        dev_item = next(q for q in all_data if q.get("split") == "dev" and not q.get("expect_no_info"))

        mock_conn = MagicMock()
        cur = MagicMock()
        mock_conn.cursor.return_value.__enter__.return_value = cur
        # Lượt 1: select chat_logs; Lượt 2: select parent_documents
        cur.fetchall.side_effect = [
            [
                (held_item["question"], [1], 1, []),
                (dev_item["question"], [2], 1, []),
            ],
            [
                (1, "held.md", "Nội dung heldout"),
                (2, "dev.md", "Nội dung dev"),
            ],
        ]
        ds = build_training_dataset(mock_conn, days=30)
        queries = [d["query"] for d in ds]
        self.assertNotIn(held_item["question"], queries)
        self.assertIn(dev_item["question"], queries)


class TestE2EEvalHarness(unittest.TestCase):
    def test_evaluate_e2e_covers_three_branches(self):
        from eval.run_e2e_eval import evaluate_e2e, deterministic_fallback_judge

        fake_engine = MagicMock()
        fake_engine._last_rag_context = "Tài liệu: 05_tiet_kiem_online_core_savings.md — Kỳ hạn 12 tháng: 5.6%/năm"

        def _fake_answer(q, user_id=None):
            if "tính lãi" == q:
                return SimpleNamespace(
                    answer="Quý khách muốn tính lãi tiết kiệm hay lãi vay ạ?",
                    sources=[],
                    quick_replies=["Tiết kiệm", "Vay"],
                    confidence_score=0.95,
                    grounding_warnings=[],
                    route_branch="rule_fast_path",
                    suggested_action=None,
                )
            if "50 triệu" in q:
                return SimpleNamespace(
                    answer="Dạ với 50 triệu kỳ hạn 12 tháng lãi suất 5.6%/năm, tiền lãi là 2.800.000 VNĐ ạ.",
                    sources=["Động cơ Tính toán Tài chính Sen Hồng"],
                    quick_replies=[],
                    confidence_score=0.99,
                    grounding_warnings=[],
                    route_branch="react_agent",
                    suggested_action=None,
                )
            return SimpleNamespace(
                answer="Dạ hiện tại Sen Hồng chưa có thông tin chính thức về dịch vụ này ạ.",
                sources=[],
                quick_replies=[],
                confidence_score=0.45,
                grounding_warnings=[],
                route_branch="rag",
                suggested_action=None,
            )

        fake_engine.answer_query.side_effect = _fake_answer
        items = [
            {"id": 1, "question": "tính lãi", "expected_domain": "SAVINGS", "expect_no_info": False},
            {"id": 2, "question": "gửi 50 triệu 12 tháng", "expected_domain": "SAVINGS", "expect_no_info": False},
            {"id": 3, "question": "sen hồng bán bitcoin không", "expected_domain": "GENERAL_ACCOUNT", "expect_no_info": True},
        ]
        res = evaluate_e2e(
            fake_engine,
            items,
            judge_fn=lambda it, rdata, ctx: deterministic_fallback_judge(it, rdata),
        )
        self.assertEqual(res["total"], 3)
        self.assertEqual(set(res["by_branch"].keys()), {"rule_fast_path", "react_agent", "rag"})
        self.assertGreaterEqual(res["correctness"], 0.75)


if __name__ == "__main__":
    unittest.main(verbosity=2)
