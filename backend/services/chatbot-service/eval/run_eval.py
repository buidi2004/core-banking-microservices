"""
Bộ Đánh Giá RAG Trên Golden Questions (Evaluation Harness — thuần retrieval, KHÔNG gọi LLM)

Đo lường trên eval/golden_questions.json:
- Recall@K   : tỉ lệ câu hỏi có ≥1 file mong đợi xuất hiện trong top-K parent documents
- MRR        : Mean Reciprocal Rank (xếp hạng của file đúng đầu tiên)
- Domain route accuracy: detect_query_topic() đoán đúng domain vàng của câu hỏi
- No-info FP : với câu adversarial (expect_no_info), tỉ lệ mà retrieval vẫn trả kết quả
              (false positive — retrieval không đủ "chắt lọc" để từ chối)
- CRAG-lite  : mô phỏng corrective merge (pool không-lọc + variant Multi-Query) và
              grading lexical support của production:
              + graded_noinfo_refusal_rate: % câu adversarial bị chấm BAD → từ chối (càng cao càng tốt)
              + graded_sourced_pass_rate   : % câu có nguồn KHÔNG bị chấm nhầm BAD (càng cao càng tốt)
              + corrective_merges          : số câu có thêm ứng viên từ pool mở rộng

So sánh: domain-filter ON (production) vs OFF (baseline), tùy chọn --domain on|off|both.
Nếu bật RERANK_ENABLED=true, thêm bảng so sánh thứ hạng trước/sau rerank.

Chạy trong container (cần DB + model):
    docker compose exec chatbot-service python eval/run_eval.py
    docker compose exec chatbot-service python eval/run_eval.py --k 4 --domain both --json eval/results.json
"""

import argparse
import json
import statistics
import sys
import time
from pathlib import Path

EVAL_DIR = Path(__file__).resolve().parent
SERVICE_ROOT = EVAL_DIR.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.vietnamese_nlp import detect_query_topic, normalize_vietnamese_query, generate_query_variants  # noqa: E402
from app.config import settings as rag_engine_settings  # noqa: E402

GENERAL_DOMAIN = "GENERAL_ACCOUNT"


def load_golden(path: Path, split: str = "all") -> list:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    questions = data.get("questions", [])
    if not questions:
        raise SystemExit(f"Golden set rỗng: {path}")
    if split and split != "all":
        questions = [q for q in questions if q.get("split", "dev") == split]
        if not questions:
            raise SystemExit(f"Không có câu hỏi nào trong split='{split}': {path}")
    return questions


def evaluate_mode(
    rag_engine,
    model,
    golden: list,
    k: int,
    use_domain_filter: bool,
    candidate_limit: int,
    apply_threshold: bool = False,
    apply_rerank: bool = False,
    apply_crag: bool = True,
    apply_dedup: bool = True
) -> dict:
    """Chạy 1 lượt đánh giá với cấu hình domain-filter/ngưỡng/rerank/crag/dedup cố định."""
    recall_items = []
    mrr_items = []
    latencies = []
    domain_total = 0
    domain_correct = 0
    noinfo_total = 0
    noinfo_fp = 0
    per_domain = {}
    empty_results = 0
    threshold_rejects = 0
    graded_noinfo_total = 0
    graded_noinfo_refused = 0
    graded_sourced_total = 0
    graded_sourced_passed = 0
    corrective_merges = 0
    missed_questions = []

    for item in golden:
        question = normalize_vietnamese_query(item["question"])
        # Multi-Query (kỹ thuật #4): variant deterministic, embed GỘP batch như production
        variants = generate_query_variants(question, rag_engine_settings.MULTI_QUERY_MAX_VARIANTS) \
            if apply_crag and rag_engine_settings.MULTI_QUERY_ENABLED else []
        texts = [f"query: {question}"] + [f"query: {v}" for v in variants]
        vecs = model.encode(texts, normalize_embeddings=True).tolist()
        vec = vecs[0]
        variant_vecs = vecs[1:]
        detected = detect_query_topic(question)

        # Production: chỉ lọc khi detect ra domain cụ thể (khác GENERAL_ACCOUNT)
        domain = detected if (use_domain_filter and detected != GENERAL_DOMAIN) else None

        start = time.time()
        rows = rag_engine._search_parent_rows(question, vec, candidate_limit=candidate_limit, domain=domain)

        # CRAG-lite (kỹ thuật #9): corrective merge + grading như production
        if apply_crag:
            extra_pools = []
            if domain is not None:
                extra_pools.append(rag_engine._search_parent_rows(
                    question, vec, candidate_limit=candidate_limit, domain=None))
            for v, vv in zip(variants, variant_vecs):
                extra_pools.append(rag_engine._search_parent_rows(
                    v, vv, candidate_limit=candidate_limit, domain=domain))
            rows_before = len(rows)
            rows = rag_engine._merge_candidate_rows(rows, extra_pools)
            if rows and len(rows) > rows_before and domain is not None:
                corrective_merges += 1
            if rag_engine._grade_retrieval(rows, question, variants) == "BAD":
                rows = []

        # Mô phỏng ngưỡng MAX_DISTANCE của production (_hybrid_search_rrf)
        if apply_threshold and rows:
            best_dist = rows[0].get("best_vec_distance")
            if best_dist is not None and best_dist > rag_engine_settings.MAX_DISTANCE:
                rows = []

        # Mô phỏng rerank cross-encoder của production (nếu bật, có gap-gating)
        if apply_rerank and rows and getattr(rag_engine_settings, "RERANK_ENABLED", False):
            if getattr(rag_engine, "_should_rerank", None) is None or rag_engine._should_rerank(rows):
                rows = rag_engine._rerank_parent_rows(question, rows)

        if apply_dedup and rows and hasattr(rag_engine, "_deduplicate_and_mmr_rows"):
            rows = rag_engine._deduplicate_and_mmr_rows(rows, top_k=k)

        if apply_threshold and not rows and rag_engine._search_parent_rows(
            question, vec, candidate_limit=candidate_limit, domain=domain
        ):
            threshold_rejects += 1
        latencies.append((time.time() - start) * 1000)

        top_files = [r["source_file"] for r in rows[:k]]
        expected = item.get("expected_source_files") or []
        expected_domain = item.get("expected_domain", GENERAL_DOMAIN)

        # Độ chính xác định tuyến domain của detect_query_topic (không phụ thuộc filter)
        domain_total += 1
        if detected == expected_domain:
            domain_correct += 1

        if item.get("expect_no_info"):
            noinfo_total += 1
            graded_noinfo_total += 1
            if top_files:
                noinfo_fp += 1
            else:
                graded_noinfo_refused += 1
            continue

        # Chỉ thống kê hit rate theo domain cho các câu CÓ nguồn (tránh câu adversarial
        # GENERAL_ACCOUNT kéo tụt giả tạo hit rate của domain GENERAL_ACCOUNT).
        d_stat = per_domain.setdefault(expected_domain, {"n": 0, "hit": 0})
        d_stat["n"] += 1

        graded_sourced_total += 1
        if top_files:
            graded_sourced_passed += 1

        if not top_files:
            empty_results += 1
            recall_items.append(0.0)
            mrr_items.append(0.0)
            missed_questions.append({
                "id": item.get("id"),
                "question": item["question"],
                "expected_domain": expected_domain,
                "detected_domain": detected,
                "expected_source_files": expected,
                "got_files": [],
                "reason": "empty_or_crag_bad",
            })
            continue

        hits = [f for f in top_files if f in expected]
        recall = len(set(hits)) / len(set(expected)) if expected else 0.0
        recall_items.append(recall)

        first_rank = 0
        for rank, fname in enumerate(top_files, start=1):
            if fname in expected:
                first_rank = rank
                break
        mrr_items.append(1.0 / first_rank if first_rank else 0.0)

        if first_rank:
            d_stat["hit"] += 1
        else:
            missed_questions.append({
                "id": item.get("id"),
                "question": item["question"],
                "expected_domain": expected_domain,
                "detected_domain": detected,
                "expected_source_files": expected,
                "got_files": top_files,
                "reason": "miss_top_k",
            })

    def _mean(values):
        return round(statistics.mean(values), 4) if values else 0.0

    return {
        "mode": "domain_on" if use_domain_filter else "domain_off",
        "k": k,
        "recall_at_k": _mean(recall_items),
        "hit_rate_at_k": _mean([1.0 if r > 0 else 0.0 for r in recall_items]),
        "mrr": _mean(mrr_items),
        "avg_latency_ms": round(statistics.mean(latencies), 1) if latencies else 0.0,
        "p95_latency_ms": round(sorted(latencies)[int(len(latencies) * 0.95) - 1], 1) if len(latencies) >= 20 else 0.0,
        "domain_route_accuracy": round(domain_correct / domain_total, 4) if domain_total else 0.0,
        "no_info_false_positive_rate": round(noinfo_fp / noinfo_total, 4) if noinfo_total else 0.0,
        "graded_noinfo_refusal_rate": round(graded_noinfo_refused / graded_noinfo_total, 4) if graded_noinfo_total else 0.0,
        "graded_sourced_pass_rate": round(graded_sourced_passed / graded_sourced_total, 4) if graded_sourced_total else 0.0,
        "corrective_merges": corrective_merges,
        "empty_results": empty_results,
        "threshold_rejects": threshold_rejects,
        "per_domain_hit_rate": {
            d: {"n": s["n"], "hit_rate": round(s["hit"] / s["n"], 4)}
            for d, s in sorted(per_domain.items())
        },
        "missed_questions": missed_questions[:40],
    }


def main():
    parser = argparse.ArgumentParser(description="Đánh giá RAG trên golden questions (thuần retrieval)")
    parser.add_argument("--k", type=int, default=4, help="K cho Recall@K (mặc định 4 = settings.TOP_K)")
    parser.add_argument("--domain", choices=["on", "off", "both"], default="both",
                        help="So sánh domain filter on/off (mặc định both)")
    parser.add_argument("--split", choices=["all", "dev", "heldout"], default="all",
                        help="Chọn tập câu hỏi đánh giá: all, dev (70%), hoặc heldout (30%)")
    parser.add_argument("--candidates", type=int, default=20, help="Số ứng viên parent tối đa cho mỗi câu")
    parser.add_argument("--threshold", choices=["on", "off"], default="on",
                        help="Mô phỏng ngưỡng MAX_DISTANCE của production (mặc định on)")
    parser.add_argument("--rerank", action="store_true",
                        help="Mô phỏng rerank cross-encoder (chỉ chạy khi RERANK_ENABLED=true)")
    parser.add_argument("--rerank-always", action="store_true",
                        help="Ép rerank mọi câu (bỏ qua RERANK_SCORE_GAP_THRESHOLD để benchmark)")
    parser.add_argument("--crag", choices=["on", "off"], default="on",
                        help="Mô phỏng CRAG-lite corrective merge + grading của production (mặc định on)")
    parser.add_argument("--dedup", choices=["on", "off"], default="on",
                        help="Bật/tắt khử trùng lặp cosine > 0.95 + MMR (mặc định on)")
    parser.add_argument("--limit", type=int, default=0, help="Chạy N câu đầu tiên (0 = toàn bộ, để debug nhanh)")
    parser.add_argument("--json", dest="json_path", default="", help="Ghi kết quả ra file JSON")
    parser.add_argument("--compare", dest="compare_path", default="", help="So sánh với baseline JSON; exit code 2 nếu suy giảm")
    args = parser.parse_args()

    from app.rag_engine import rag_engine  # noqa: E402  (import sau sys.path)

    golden = load_golden(EVAL_DIR / "golden_questions.json", split=args.split)
    if args.limit > 0:
        golden = golden[: args.limit]

    model = rag_engine._get_embed_model()
    print(f"Golden set ({args.split}): {len(golden)} câu | K={args.k} | candidates={args.candidates}")
    cfg = __import__('app.config', fromlist=['settings']).settings
    if args.rerank_always:
        cfg.RERANK_SCORE_GAP_THRESHOLD = 0.0
    print(f"RERANK_ENABLED={getattr(cfg, 'RERANK_ENABLED', False)} | CRAG={args.crag} | "
          f"DEDUP={args.dedup} | MULTI_QUERY_ENABLED={getattr(cfg, 'MULTI_QUERY_ENABLED', False)}\n")

    apply_threshold = args.threshold == "on"
    apply_crag = args.crag == "on"
    apply_dedup = args.dedup == "on"
    modes = {"on": True, "off": False} if args.domain == "both" else {"on": True} if args.domain == "on" else {"off": False}
    results = []
    for use_filter in modes.values():
        suffix = (f" | threshold={'ON' if apply_threshold else 'OFF'}"
                  f" | rerank={'ON' if args.rerank else 'OFF'} | crag={'ON' if apply_crag else 'OFF'} | dedup={'ON' if apply_dedup else 'OFF'}")
        print(f"--- Đang chạy mode domain_filter={'ON' if use_filter else 'OFF'}{suffix} ---")
        res = evaluate_mode(
            rag_engine, model, golden, args.k, use_filter, args.candidates,
            apply_threshold=apply_threshold, apply_rerank=args.rerank,
            apply_crag=apply_crag, apply_dedup=apply_dedup
        )
        res["split"] = args.split
        results.append(res)

    for res in results:
        print(f"\n===== KẾT QUẢ [{res['mode']}] =====")
        print(f"Recall@{res['k']}            : {res['recall_at_k']:.2%}")
        print(f"Hit rate@{res['k']}          : {res['hit_rate_at_k']:.2%}")
        print(f"MRR          : {res['mrr']:.4f}")
        print(f"Latency tb/p95: {res['avg_latency_ms']}ms / {res['p95_latency_ms']}ms")
        print(f"Domain route accuracy: {res['domain_route_accuracy']:.2%}")
        print(f"No-info FP rate (càng thấp càng tốt): {res['no_info_false_positive_rate']:.2%}")
        print(f"CRAG: adversarial bị chấm BAD (refusal): {res['graded_noinfo_refusal_rate']:.2%} | "
              f"sourced không bị chấm nhầm BAD: {res['graded_sourced_pass_rate']:.2%} | "
              f"corrective merges: {res['corrective_merges']}")
        print(f"Số câu trả rỗng (không retrieval): {res['empty_results']} | Bị ngưỡng MAX_DISTANCE chặn: {res['threshold_rejects']}")
        print("Hit rate theo domain:")
        for d, s in res["per_domain_hit_rate"].items():
            print(f"  - {d:22s} {s['hit_rate']:6.2%} ({s['n']} câu)")

    if len(results) == 2:
        delta = results[0]["recall_at_k"] - results[1]["recall_at_k"]
        direction = "TĂNG" if delta > 0 else ("GIẢM" if delta < 0 else "KHÔNG ĐỔI")
        print(f"\n>>> Domain filter làm Recall@{args.k} {direction}: {delta:+.2%}")

    if args.json_path:
        out = Path(args.json_path)
        out.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"\nĐã ghi kết quả: {out}")

    if args.compare_path and results:
        base_data = json.loads(Path(args.compare_path).read_text(encoding="utf-8"))
        base = base_data[0] if isinstance(base_data, list) else base_data
        cand = results[0]
        checks = [
            ("recall_at_k", cand["recall_at_k"] >= base["recall_at_k"] - 1e-4),
            ("mrr", cand["mrr"] >= base["mrr"] - 1e-4),
            ("graded_noinfo_refusal_rate", cand["graded_noinfo_refusal_rate"] >= base["graded_noinfo_refusal_rate"] - 1e-4),
        ]
        failed = [name for name, ok in checks if not ok]
        if failed:
            print(f"\n[EVAL GATE FAILED] Suy giảm chỉ số: {', '.join(failed)} -> AUTO ROLLBACK!")
            sys.exit(2)
        print("\n[EVAL GATE PASSED] Tất cả chỉ số >= baseline -> Đủ điều kiện deploy!")


if __name__ == "__main__":
    main()
