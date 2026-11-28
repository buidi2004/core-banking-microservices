"""
Unit Tests for Multi-Query Retrieval (kỹ thuật RAG #4) & CRAG-lite Grading (kỹ thuật RAG #9)
- generate_query_variants: variant deterministic zero-LLM
- lexical_support / distinctive_content_tokens: chấm điểm lexical support
- AdvancedRAGEngine._merge_candidate_rows: corrective merge (giữ top-3 pool có-lọc)
- AdvancedRAGEngine._grade_retrieval: BAD/WEAK/GOOD theo lexical support
"""

import sys
import unittest
from pathlib import Path
from unittest import mock

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.vietnamese_nlp import (
    generate_query_variants,
    strip_vietnamese_accents,
    distinctive_content_tokens,
    lexical_support,
    lexical_signals
)
from app.config import settings
from app.rag_engine import AdvancedRAGEngine


def _row(parent_id: int, score: float, source_file: str = "01_test.md", content: str = "nội dung mẫu"):
    return {
        "parent_id": parent_id,
        "source_file": source_file,
        "heading": "heading",
        "parent_content": content,
        "score": score,
        "best_vec_distance": 0.1,
    }


class TestQueryVariants(unittest.TestCase):

    def test_variant_for_typo_phrase(self):
        # "bị trừ tiền" → tài liệu diễn đạt là "chuyển tiền bị treo"
        q = "bị trừ tiền nhưng chưa nhận được tiền làm gì"
        variants = generate_query_variants(q, 2)
        self.assertEqual(len(variants), 1)
        self.assertIn("chuyển tiền bị treo", variants[0])
        self.assertNotEqual(variants[0], q)

    def test_variant_max_limit(self):
        # Query khớp nhiều trigger → không vượt max_variants
        q = "bị lừa bị trừ tiền dư nợ vay tối đa bao nhiêu lãi trả góp hàng tháng"
        variants = generate_query_variants(q, 2)
        self.assertLessEqual(len(variants), 2)

    def test_no_variant_for_clean_query(self):
        # Câu hỏi đã dùng đúng thuật ngữ tài liệu → không sinh variant rác
        self.assertEqual(generate_query_variants("lãi suất tiết kiệm 12 tháng", 2), [])
        self.assertEqual(generate_query_variants("", 2), [])
        self.assertEqual(generate_query_variants("chuyển tiền Napas 247", 0), [])

    def test_variant_dedup_and_distinct(self):
        q = "bị trừ tiền rồi bị lừa"
        variants = generate_query_variants(q, 2)
        self.assertEqual(len(variants), len(set(variants)))
        for v in variants:
            self.assertNotEqual(v, q)


class TestLexicalSupport(unittest.TestCase):

    def test_distinctive_tokens_plain_unigrams(self):
        # distinctive_content_tokens chỉ là trích unigram >= 3 ký tự, bỏ dấu, lowercase
        toks = distinctive_content_tokens("Ngân Hàng Sen Hồng có bán bitcoin không")
        self.assertEqual(toks, ["ngan", "hang", "sen", "hong", "ban", "bitcoin", "khong"])

    def test_lexical_signals_include_bigrams(self):
        signals = lexical_signals("rút tiền ATM không thẻ")
        self.assertIn("rut tien", signals)
        self.assertIn("tien atm", signals)
        self.assertIn("atm", signals)

    def test_lexical_support_word_boundary(self):
        # "smart" chỉ khớp word-boundary: ghép "SmartOTP" (không tách từ) không được tính
        self.assertEqual(
            lexical_support("smart otp", ["SmartOTP là chữ ký số"]),
            0
        )
        # 3 tín hiệu khớp: unigram "smart", unigram "otp", bigram "smart otp"
        self.assertEqual(
            lexical_support("smart otp", ["Smart OTP bảo mật giao dịch"]),
            3
        )

    def test_lexical_support_accent_insensitive(self):
        # 7 tín hiệu khớp: 4 unigram (lai, suat, tiet, kiem) + 3 bigram
        # ("lai suat", "suat tiet", "tiet kiem") — bỏ dấu 2 phía khớp từng chữ
        self.assertEqual(
            lexical_support("lãi suất tiết kiệm", ["LAI SUAT TIET KIEM 12 THANG"]),
            7
        )

    def test_lexical_support_empty(self):
        self.assertEqual(lexical_support("", ["văn bản"]), 0)
        self.assertEqual(lexical_support("lãi suất", []), 0)


class TestCragMerge(unittest.TestCase):

    def setUp(self):
        self.engine = AdvancedRAGEngine.__new__(AdvancedRAGEngine)  # bỏ qua __init__ (DB/model)

    def test_merge_keeps_top3_primary_and_fills_from_extra(self):
        primary = [_row(1, 0.0328), _row(2, 0.0164), _row(3, 0.0161), _row(4, 0.0157)]
        extra = [_row(9, 0.0164), _row(10, 0.0159)]
        merged = self.engine._merge_candidate_rows(primary, [extra])
        self.assertEqual([r["parent_id"] for r in merged[:3]], [1, 2, 3])
        # slot 4 lấp từ pool mở rộng theo điểm: 9 (0.0164) > 4 (0.0157)
        self.assertEqual(merged[3]["parent_id"], 9)

    def test_merge_dedupes_parent_id_keeping_best_score(self):
        primary = [_row(1, 0.0164), _row(2, 0.0161), _row(3, 0.0159)]
        extra = [_row(1, 0.0164), _row(5, 0.0163)]
        merged = self.engine._merge_candidate_rows(primary, [extra])
        ids = [r["parent_id"] for r in merged]
        self.assertEqual(ids.count(1), 1)
        self.assertIn(5, ids)

    def test_merge_disabled_returns_primary(self):
        primary = [_row(1, 0.03), _row(2, 0.02), _row(3, 0.01), _row(4, 0.009)]
        with mock.patch.object(settings, "CRAG_ENABLED", False):
            merged = self.engine._merge_candidate_rows(primary, [[_row(9, 0.05)]])
        self.assertEqual([r["parent_id"] for r in merged], [1, 2, 3, 4])

    def test_merge_with_empty_pools(self):
        primary = [_row(1, 0.03), _row(2, 0.02), _row(3, 0.01), _row(4, 0.009)]
        merged = self.engine._merge_candidate_rows(primary, [[], []])
        self.assertEqual([r["parent_id"] for r in merged], [1, 2, 3, 4])


class TestCragGrading(unittest.TestCase):
    """_grade_retrieval chấm theo tín hiệu ĐẶC TRƯNG (freq corpus < ngưỡng) được hỗ trợ."""

    FREQ = {
        # từ/cặp siêu phổ biến trong KB ngân hàng → không đặc trưng
        "sen hong": 0.95, "ngan hang": 0.99, "hang sen": 0.9, "sen": 0.9, "hong": 0.9,
        "ngan": 0.92, "hang": 0.95, "co": 0.99, "khong": 0.99, "cua": 0.9,
        "lai suat": 0.15, "lai": 0.3, "suat": 0.15, "tiet kiem": 0.08, "tiet": 0.1,
        "kiem": 0.1, "ky han": 0.1, "han": 0.5, "thang": 0.6, "12": 0.4,
        "napas": 0.05, "bieu": 0.03, "phi": 0.85, "247": 0.1,
        "bieu phi": 0.02, "phi napas": 0.03, "napas 247": 0.08,
        "rut tien": 0.25, "tien atm": 0.06, "atm": 0.3, "the": 0.55, "visa": 0.12,
        "han muc": 0.18, "han muc chuyen": 0.04, "chuyen tien": 0.4,
        "du no": 0.09, "no vay": 0.07, "vay": 0.28, "toi da": 0.2,
    }

    def setUp(self):
        self.engine = AdvancedRAGEngine.__new__(AdvancedRAGEngine)
        self.engine._signal_freq = dict(self.FREQ)

    def test_grade_bad_without_rows(self):
        self.assertEqual(self.engine._grade_retrieval([], "lãi suất tiết kiệm"), "BAD")

    def test_grade_bad_for_adversarial_question(self):
        # Câu adversarial: tín hiệu đặc trưng duy nhất "bitcoin" không có trong ngữ cảnh;
        # "ngan hang"/"sen hong"/"hang sen" freq cao → không phải tín hiệu đặc trưng.
        rows = [_row(1, 0.0164, content="Ngân hàng Sen Hồng cung cấp ví điện tử và tài khoản thanh toán.")]
        self.assertEqual(
            self.engine._grade_retrieval(rows, "ngân hàng sen hồng có bán bitcoin không"),
            "BAD"
        )

    def test_grade_good_for_supported_context(self):
        rows = [_row(1, 0.0164, content="Lãi suất tiết kiệm kỳ hạn 12 tháng là 5.5%/năm, áp dụng cho sổ tiết kiệm online.")]
        self.assertEqual(
            self.engine._grade_retrieval(rows, "lãi suất tiết kiệm 12 tháng bao nhiêu"),
            "GOOD"
        )

    def test_grade_weak_for_single_distinctive_signal(self):
        rows = [_row(1, 0.0164, content="Napas hỗ trợ chuyển tiền nhanh giữa các ngân hàng.")]
        grade = self.engine._grade_retrieval(rows, "biểu phí napas 247")
        self.assertEqual(grade, "WEAK")

    def test_variant_rescue_grade(self):
        # Query gốc dùng từ không có trong KB ("limít") nhưng variant dùng đúng thuật ngữ
        # "hạn mức" → ngữ cảnh được coi là hỗ trợ, không từ chối nhầm.
        rows = [_row(1, 0.0164, content="Hạn mức chuyển tiền mỗi ngày áp dụng theo cấp độ định danh.")]
        grade = self.engine._grade_retrieval(
            rows, "limít chuyển tiền một ngày là bao nhiêu",
            query_variants=["hạn mức chuyển tiền một ngày là bao nhiêu"]
        )
        self.assertIn(grade, ("WEAK", "GOOD"))


if __name__ == "__main__":
    unittest.main(verbosity=2)
