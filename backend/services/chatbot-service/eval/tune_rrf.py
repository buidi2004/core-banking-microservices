"""
Tune trọng số RRF (vector_weight vs keyword_weight) theo từng domain trên tập DEV (70%).
Không chạm vào tập heldout (30%) để chống rò rỉ siêu tham số.

Chạy:
  python eval/tune_rrf.py --json eval/rrf_weights.json
"""

import argparse
import json
import sys
from pathlib import Path
from typing import Any, Dict, List, Tuple

EVAL_DIR = Path(__file__).resolve().parent
SERVICE_ROOT = EVAL_DIR.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.config import settings  # noqa: E402
from app.vietnamese_nlp import detect_query_topic, normalize_vietnamese_query, generate_query_variants  # noqa: E402
from eval.run_eval import load_golden, GENERAL_DOMAIN  # noqa: E402

WEIGHT_GRID: List[Tuple[float, float]] = [
    (1.0, 1.0),
    (1.4, 0.8),
    (1.6, 0.6),
    (0.8, 1.4),
    (0.6, 1.6),
    (1.8, 0.5),
]


def _score_domain_subset(
    rag_engine: Any,
    model: Any,
    items: List[Dict[str, Any]],
    vec_w: float,
    kw_w: float,
    k: int = 4,
    candidate_limit: int = 20,
) -> Tuple[float, float]:
    """Trả về (mean_recall, mean_mrr) cho tập câu hỏi với cặp (vec_w, kw_w) cố định."""
    recalls: List[float] = []
    mrrs: List[float] = []
    for item in items:
        if item.get("expect_no_info"):
            continue
        q = normalize_vietnamese_query(item["question"])
        variants = generate_query_variants(q, settings.MULTI_QUERY_MAX_VARIANTS) if settings.MULTI_QUERY_ENABLED else []
        texts = [f"query: {q}"] + [f"query: {v}" for v in variants]
        vecs = model.encode(texts, normalize_embeddings=True).tolist()
        vec = vecs[0]
        var_vecs = vecs[1:]
        detected = detect_query_topic(q)
        domain = detected if detected != GENERAL_DOMAIN else None

        rows = rag_engine._search_parent_rows(q, vec, candidate_limit, domain=domain, vec_weight=vec_w, kw_weight=kw_w)
        extra_pools = []
        if domain is not None:
            extra_pools.append(rag_engine._search_parent_rows(q, vec, candidate_limit, domain=None, vec_weight=vec_w, kw_weight=kw_w))
        for v, vv in zip(variants, var_vecs):
            extra_pools.append(rag_engine._search_parent_rows(v, vv, candidate_limit, domain=domain, vec_weight=vec_w, kw_weight=kw_w))
        rows = rag_engine._merge_candidate_rows(rows, extra_pools)
        if hasattr(rag_engine, "_deduplicate_and_mmr_rows"):
            rows = rag_engine._deduplicate_and_mmr_rows(rows, top_k=k)

        top_files = [r["source_file"] for r in rows[:k]]
        expected = item.get("expected_source_files") or []
        hits = [f for f in top_files if f in expected]
        recalls.append(len(set(hits)) / len(set(expected)) if expected else 0.0)
        rank = next((idx for idx, f in enumerate(top_files, 1) if f in expected), 0)
        mrrs.append(1.0 / rank if rank else 0.0)

    mean_rec = sum(recalls) / len(recalls) if recalls else 0.0
    mean_mrr = sum(mrrs) / len(mrrs) if mrrs else 0.0
    return round(mean_rec, 4), round(mean_mrr, 4)


def tune_rrf_per_domain(rag_engine: Any, model: Any, dev_items: List[Dict[str, Any]]) -> Dict[str, Any]:
    sourced = [q for q in dev_items if not q.get("expect_no_info")]

    # 1. Tìm trọng số global mặc định tốt nhất trên toàn bộ DEV
    best_default = (1.0, 1.0)
    best_default_score = (-1.0, -1.0)
    for vw, kw in WEIGHT_GRID:
        rec, mrr = _score_domain_subset(rag_engine, model, sourced, vw, kw)
        if (rec, mrr) > best_default_score:
            best_default_score = (rec, mrr)
            best_default = (vw, kw)

    # 2. Tune theo từng domain (chỉ override khi cải thiện rõ >= +0.01 trên DEV)
    by_domain: Dict[str, List[Dict[str, Any]]] = {}
    for q in sourced:
        by_domain.setdefault(q.get("expected_domain", GENERAL_DOMAIN), []).append(q)

    tuned: Dict[str, List[float]] = {"DEFAULT": [best_default[0], best_default[1]]}
    report: Dict[str, Any] = {
        "default_weights": list(best_default),
        "default_dev_recall_mrr": list(best_default_score),
        "per_domain": {},
    }

    for dom, items in sorted(by_domain.items()):
        base_rec, base_mrr = _score_domain_subset(rag_engine, model, items, best_default[0], best_default[1])
        best_w = best_default
        best_sc = (base_rec, base_mrr)
        for vw, kw in WEIGHT_GRID:
            if (vw, kw) == best_default:
                continue
            rec, mrr = _score_domain_subset(rag_engine, model, items, vw, kw)
            if (rec + 0.5 * mrr) > (best_sc[0] + 0.5 * best_sc[1]) + 0.01:
                best_sc = (rec, mrr)
                best_w = (vw, kw)
        if best_w != best_default:
            tuned[dom] = [best_w[0], best_w[1]]
        report["per_domain"][dom] = {
            "n": len(items),
            "base_recall_mrr": [base_rec, base_mrr],
            "chosen_weights": list(best_w),
            "chosen_recall_mrr": [best_sc[0], best_sc[1]],
        }

    report["weights_map"] = tuned
    return report


def main():
    parser = argparse.ArgumentParser(description="Tune trọng số RRF theo domain trên DEV split")
    parser.add_argument("--json", dest="json_path", default="eval/rrf_weights.json")
    args = parser.parse_args()

    from app.rag_engine import rag_engine  # noqa: E402

    dev_items = load_golden(EVAL_DIR / "golden_questions.json", split="dev")
    model = rag_engine._get_embed_model()
    print(f"Tuning RRF weights trên {len(dev_items)} câu DEV...")
    report = tune_rrf_per_domain(rag_engine, model, dev_items)

    out_path = Path(args.json_path)
    if not out_path.is_absolute():
        out_path = SERVICE_ROOT / out_path
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(report["weights_map"], ensure_ascii=False, indent=2))
    print(f"Đã lưu báo cáo tune RRF: {out_path}")


if __name__ == "__main__":
    main()
