"""
Pipeline huấn luyện HẰNG TUẦN & Cổng kiểm định tự động Rollback (Phase 5).

1. Dataset Builder: Tạo cặp (query, positive_chunk, hard_negatives) từ log được 👍 hoặc click nguồn,
   và hard negatives từ log bị 👎 (đã lọc spam & prompt injection).
2. Fine-tune Embedding (`intfloat/multilingual-e5-small`) hoặc Reranker (`BAAI/bge-reranker-base`)
   bằng `sentence-transformers` (chạy ở job offline / GPU có cài `sentence-transformers`).
3. Evaluation Gate & Auto-Rollback: Chạy trên bộ cố định `eval/golden_questions.json` (153 câu).
   Nếu Recall@K, MRR, và graded_noinfo_refusal_rate >= baseline -> Promote; ngược lại -> Auto-Rollback.
"""

import argparse
import json
import shutil
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))


def _load_heldout_normalized_questions() -> set:
    """Tải tập câu hỏi held-out (30%) để lọc chống rò rỉ dữ liệu khỏi tập huấn luyện."""
    path = SERVICE_ROOT / "eval" / "golden_questions.json"
    if not path.exists():
        return set()
    try:
        from app.vietnamese_nlp import strip_vietnamese_accents
        data = json.loads(path.read_text(encoding="utf-8"))
        out = set()
        for q in data.get("questions", []):
            if q.get("split") == "heldout":
                norm = " ".join(strip_vietnamese_accents(q.get("question", "")).lower().split())
                if norm:
                    out.add(norm)
        return out
    except Exception:
        return set()


def build_training_dataset(conn: Any, days: int = 30) -> List[Dict[str, Any]]:
    """
    Trích xuất tập cặp (query, positive_texts, negative_texts) từ `chat_logs` + `parent_documents`.
    Chỉ dùng log sạch (`is_spam = FALSE AND is_quarantined = FALSE`) và loại bỏ câu trùng tập held-out.
    """
    heldout_set = _load_heldout_normalized_questions()
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT question_clean, retrieved_chunk_ids, feedback, clicked_sources
            FROM chat_logs
            WHERE is_spam = FALSE
              AND is_quarantined = FALSE
              AND created_at >= NOW() - (%s * INTERVAL '1 day')
              AND (feedback IN (1, -1) OR jsonb_array_length(clicked_sources) > 0)
            ORDER BY created_at DESC
            LIMIT 2000;
            """,
            (days,),
        )
        rows = cur.fetchall()

    if not rows:
        return []

    all_doc_ids = set()
    parsed_rows = []
    for q_clean, chunk_ids_raw, fb, clicked_raw in rows:
        chunk_ids = chunk_ids_raw if isinstance(chunk_ids_raw, list) else json.loads(chunk_ids_raw or "[]")
        clicked = clicked_raw if isinstance(clicked_raw, list) else json.loads(clicked_raw or "[]")
        for cid in chunk_ids:
            if isinstance(cid, int):
                all_doc_ids.add(cid)
        parsed_rows.append((q_clean, chunk_ids, fb, clicked))

    doc_map: Dict[int, Dict[str, str]] = {}
    if all_doc_ids:
        with conn.cursor() as cur:
            cur.execute(
                "SELECT id, source_file, parent_content FROM parent_documents WHERE id = ANY(%s);",
                (list(all_doc_ids),),
            )
            for did, sfile, content in cur.fetchall():
                doc_map[int(did)] = {"source_file": sfile, "content": content[:1500]}

    dataset: List[Dict[str, Any]] = []
    try:
        from app.vietnamese_nlp import strip_vietnamese_accents as _strip_acc
    except Exception:
        _strip_acc = lambda s: s.lower()

    for q_clean, chunk_ids, fb, clicked in parsed_rows:
        if not q_clean or not chunk_ids:
            continue
        q_norm = " ".join(_strip_acc(q_clean).lower().split())
        if heldout_set and q_norm in heldout_set:
            continue
        positives: List[str] = []
        negatives: List[str] = []

        if clicked:
            for cid in chunk_ids:
                doc = doc_map.get(int(cid)) if isinstance(cid, int) else None
                if doc and doc["source_file"] in clicked:
                    positives.append(doc["content"])
                elif doc:
                    negatives.append(doc["content"])
        elif fb == 1:
            first_doc = doc_map.get(int(chunk_ids[0])) if isinstance(chunk_ids[0], int) else None
            if first_doc:
                positives.append(first_doc["content"])
        elif fb == -1:
            for cid in chunk_ids[:2]:
                doc = doc_map.get(int(cid)) if isinstance(cid, int) else None
                if doc:
                    negatives.append(doc["content"])

        if positives:
            dataset.append({
                "query": q_clean,
                "positives": positives,
                "negatives": negatives,
            })
    return dataset


def evaluate_gate(
    candidate_metrics: Dict[str, Any],
    baseline_metrics: Dict[str, Any],
    tolerance: float = 1e-4,
) -> Tuple[bool, List[str]]:
    """
    Kiểm tra điều kiện deploy model/config mới trên bộ golden 153 câu.
    Trả về (passed, failure_reasons).
    """
    reasons: List[str] = []
    for metric in ("recall_at_k", "mrr", "graded_noinfo_refusal_rate"):
        cand_val = float(candidate_metrics.get(metric, 0.0))
        base_val = float(baseline_metrics.get(metric, 0.0))
        if cand_val < base_val - tolerance:
            reasons.append(f"{metric}: candidate={cand_val:.4f} < baseline={base_val:.4f}")
    return len(reasons) == 0, reasons


def fine_tune_bi_encoder(
    dataset: List[Dict[str, Any]],
    base_model_name: str,
    output_dir: Path,
    epochs: int = 1,
    batch_size: int = 16,
) -> bool:
    """Fine-tune embedding model bằng `sentence-transformers` (chạy ở job có PyTorch)."""
    try:
        from sentence_transformers import InputExample, SentenceTransformer, losses
        from torch.utils.data import DataLoader
    except ImportError as exc:
        raise RuntimeError(
            "Thiếu `sentence-transformers` / `torch` trong môi trường slim inference. "
            "Hãy chạy script này trên worker huấn luyện có GPU/PyTorch."
        ) from exc

    examples: List[Any] = []
    for item in dataset:
        q = f"query: {item['query']}"
        for pos in item["positives"]:
            examples.append(InputExample(texts=[q, f"passage: {pos}"]))

    if not examples:
        return False

    model = SentenceTransformer(base_model_name)
    loader = DataLoader(examples, shuffle=True, batch_size=batch_size)
    loss = losses.MultipleNegativesRankingLoss(model=model)
    output_dir.mkdir(parents=True, exist_ok=True)
    model.fit(train_objectives=[(loader, loss)], epochs=epochs, warmup_steps=max(1, len(loader) // 10))
    model.save(str(output_dir))
    return True


def run_weekly_training(
    rag_engine: Any,
    days: int = 30,
    min_pairs: int = 20,
    dry_run: bool = False,
) -> Dict[str, Any]:
    """Chạy pipeline tạo dataset, fine-tune (nếu đủ dữ liệu) và Evaluation Gate + Auto-Rollback."""
    conn = rag_engine._get_db_connection()
    dataset = build_training_dataset(conn, days=days)

    dataset_path = SERVICE_ROOT / "eval" / "training_dataset_latest.jsonl"
    dataset_path.parent.mkdir(parents=True, exist_ok=True)
    with open(dataset_path, "w", encoding="utf-8") as f:
        for row in dataset:
            f.write(json.dumps(row, ensure_ascii=False) + "\n")

    if dry_run or len(dataset) < min_pairs:
        return {
            "status": "DATASET_ONLY",
            "pairs_count": len(dataset),
            "dataset_path": str(dataset_path),
            "promoted": False,
            "reason": "dry_run" if dry_run else f"Chưa đủ {min_pairs} cặp huấn luyện (hiện có {len(dataset)})",
        }

    version_tag = datetime.now(timezone.utc).strftime("embed-v%Y%m%d")
    candidate_dir = SERVICE_ROOT / "models" / version_tag
    trained = fine_tune_bi_encoder(dataset, rag_engine.embed_model_name, candidate_dir)
    if not trained:
        return {"status": "SKIPPED", "pairs_count": len(dataset), "promoted": False}

    # Evaluation Gate trên tập heldout (30% golden không dùng cho sinh dữ liệu/train)
    from eval.run_eval import evaluate_mode, load_golden
    from sentence_transformers import SentenceTransformer

    golden_heldout = load_golden(SERVICE_ROOT / "eval" / "golden_questions.json", split="heldout")
    baseline_path = SERVICE_ROOT / "eval" / "baseline_metrics_heldout.json"
    if baseline_path.exists():
        baseline_metrics = json.loads(baseline_path.read_text(encoding="utf-8"))
    else:
        baseline_metrics = evaluate_mode(rag_engine, rag_engine._get_embed_model(), golden_heldout, k=4, use_domain_filter=True, candidate_limit=20)
        baseline_path.write_text(json.dumps(baseline_metrics, ensure_ascii=False, indent=2), encoding="utf-8")

    cand_model = SentenceTransformer(str(candidate_dir))
    candidate_metrics = evaluate_mode(rag_engine, cand_model, golden_heldout, k=4, use_domain_filter=True, candidate_limit=20)
    passed, reasons = evaluate_gate(candidate_metrics, baseline_metrics)

    if passed:
        rag_engine.learning_store.set_runtime_config("ACTIVE_EMBED_MODEL", str(candidate_dir))
        baseline_path.write_text(json.dumps(candidate_metrics, ensure_ascii=False, indent=2), encoding="utf-8")
        return {
            "status": "PROMOTED",
            "pairs_count": len(dataset),
            "model_dir": str(candidate_dir),
            "promoted": True,
            "metrics": candidate_metrics,
        }

    # Auto-Rollback
    shutil.rmtree(candidate_dir, ignore_errors=True)
    return {
        "status": "ROLLED_BACK",
        "pairs_count": len(dataset),
        "promoted": False,
        "reasons": reasons,
    }


def main():
    parser = argparse.ArgumentParser(description="Huấn luyện RAG hằng tuần + Evaluation Gate")
    parser.add_argument("--days", type=int, default=30)
    parser.add_argument("--min-pairs", type=int, default=20)
    parser.add_argument("--dry-run", action="store_true", help="Chỉ xuất dataset JSONL, không fine-tune")
    args = parser.parse_args()

    from app.rag_engine import rag_engine

    res = run_weekly_training(rag_engine, days=args.days, min_pairs=args.min_pairs, dry_run=args.dry_run)
    print(json.dumps(res, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
