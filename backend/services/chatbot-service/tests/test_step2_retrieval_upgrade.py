"""
Unit tests cho Bước 2:
1. Tách từ ghép tiếng Việt cho FTS (segment_query_for_fts, build_fts_text)
2. Offline Doc2Query + Contextual Chunk enrichment (extract_sections, export_training_pairs)
3. Conditional reranker gap-gating (_should_rerank)
4. Tune RRF weights per domain trên dev split
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import MagicMock

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))


class TestVietnameseCompoundFTS(unittest.TestCase):
    def test_compound_tokens_extracted_and_query_segmented(self):
        from app.vietnamese_nlp import build_fts_text, segment_query_for_fts, extract_vietnamese_compound_tokens

        toks = extract_vietnamese_compound_tokens("Biểu lãi suất tiết kiệm online và thẻ tín dụng")
        self.assertIn("lai_suat", toks)
        self.assertIn("tiet_kiem", toks)
        self.assertIn("the_tin_dung", toks)

        fts = build_fts_text("Hạn mức chuyển tiền liên ngân hàng")
        self.assertIn("han_muc", fts)
        self.assertIn("chuyen_tien", fts)
        self.assertIn("lien_ngan_hang", fts)

        q_fts = segment_query_for_fts("lãi suất vay quick loan")
        self.assertIn("lai_suat", q_fts)
        self.assertIn("lãi suất vay quick loan", q_fts)


class TestOfflineEnrichment(unittest.TestCase):
    def test_extract_sections_and_export_pairs(self):
        from scripts.enrich_kb_offline import extract_sections_from_markdown, export_training_pairs, _heuristic_enrich_section

        with tempfile.TemporaryDirectory() as tmp:
            md = Path(tmp) / "sample.md"
            md.write_text("# Tài liệu mẫu\n\n## 1. Lãi suất\nLãi suất 12 tháng là 5.6%/năm.\n", encoding="utf-8")
            secs = extract_sections_from_markdown(md)
            self.assertEqual(len(secs), 1)
            self.assertEqual(secs[0]["heading"], "1. Lãi suất")

            cache = {secs[0]["hash"]: _heuristic_enrich_section(secs[0])}
            out_jsonl = Path(tmp) / "pairs.jsonl"
            cnt = export_training_pairs(secs, cache, out_path=out_jsonl)
            self.assertGreaterEqual(cnt, 3)
            lines = out_jsonl.read_text(encoding="utf-8").strip().splitlines()
            row = json.loads(lines[0])
            self.assertIn("query", row)
            self.assertIn("positive", row)


class TestConditionalRerankAndTune(unittest.TestCase):
    def test_should_rerank_gap_gating(self):
        from app.rag_engine import rag_engine
        from app.config import settings

        old_enabled = settings.RERANK_ENABLED
        old_gap = settings.RERANK_SCORE_GAP_THRESHOLD
        try:
            settings.RERANK_ENABLED = True
            settings.RERANK_SCORE_GAP_THRESHOLD = 0.008
            # Gap lớn -> bỏ qua rerank
            self.assertFalse(rag_engine._should_rerank([{"score": 0.032}, {"score": 0.015}]))
            # Gap nhỏ -> chạy rerank
            self.assertTrue(rag_engine._should_rerank([{"score": 0.032}, {"score": 0.029}]))
        finally:
            settings.RERANK_ENABLED = old_enabled
            settings.RERANK_SCORE_GAP_THRESHOLD = old_gap

    def test_tune_rrf_per_domain_smoke(self):
        from eval.tune_rrf import tune_rrf_per_domain

        fake_engine = MagicMock()
        fake_engine._search_parent_rows.return_value = [
            {"parent_id": 1, "source_file": "04_vay_tieu_dung_quick_loan.md", "parent_content": "vay", "score": 0.03}
        ]
        fake_engine._merge_candidate_rows.side_effect = lambda p, e: p
        fake_engine._deduplicate_and_mmr_rows.side_effect = lambda rows, top_k=4: rows[:top_k]

        fake_model = MagicMock()
        fake_model.encode.return_value = MagicMock(tolist=lambda: [[0.1, 0.2], [0.1, 0.2]])

        dev_items = [
            {
                "id": 1,
                "question": "điều kiện vay quick loan",
                "expected_domain": "LOANS",
                "expected_source_files": ["04_vay_tieu_dung_quick_loan.md"],
            }
        ]
        report = tune_rrf_per_domain(fake_engine, fake_model, dev_items)
        self.assertIn("DEFAULT", report["weights_map"])


if __name__ == "__main__":
    unittest.main(verbosity=2)
