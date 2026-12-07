"""
Benchmark Embedding Models (Bước 5C):
So sánh hiệu năng truy xuất (Recall@4, Hit@4, MRR, Encode Latency) giữa các model
trên tập heldout ngay trên RAM bằng numpy (không làm hỏng schema pgvector hiện tại).

Chạy thử:
    python eval/benchmark_embeddings.py --split heldout
    python eval/benchmark_embeddings.py --split heldout --models intfloat/multilingual-e5-small intfloat/multilingual-e5-base
"""

import argparse
import json
import sys
import time
from pathlib import Path
from typing import Dict, List

import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parents[1]
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.rag_engine import AdvancedRAGEngine


def load_heldout_questions(split: str = "heldout") -> List[Dict]:
    path = SERVICE_ROOT / "eval" / "golden_questions.json"
    raw = json.loads(path.read_text(encoding="utf-8"))
    items = raw.get("questions", []) if isinstance(raw, dict) else raw
    if split == "all":
        return [q for q in items if not q.get("expect_no_info")]
    return [q for q in items if q.get("split") == split and not q.get("expect_no_info")]


def fetch_parent_corpus() -> List[Dict]:
    engine = AdvancedRAGEngine()
    conn = engine._get_db_connection()
    with conn.cursor() as cur:
        cur.execute("SELECT id, source_file, domain, heading, LEFT(parent_content, 1200) FROM parent_documents ORDER BY id;")
        rows = cur.fetchall()
    return [
        {"id": r[0], "source_file": r[1], "domain": r[2], "heading": r[3], "text": f"{r[3]}\n{r[4]}"}
        for r in rows
    ]


def evaluate_model(model_name: str, corpus: List[Dict], questions: List[Dict], top_k: int = 4) -> Dict:
    from app.onnx_embedder import OnnxEmbeddingModel

    t_load = time.time()
    emb_model = OnnxEmbeddingModel(model_name=model_name)
    load_s = time.time() - t_load

    prefix_pass = "passage: " if "e5" in model_name.lower() else ""
    prefix_q = "query: " if "e5" in model_name.lower() else ""

    passages = [f"{prefix_pass}{c['text']}" for c in corpus]
    t_enc_c = time.time()
    doc_vecs = np.asarray(emb_model.encode(passages, normalize_embeddings=True), dtype=np.float32)
    corpus_enc_s = time.time() - t_enc_c

    queries = [f"{prefix_q}{q['question']}" for q in questions]
    t_enc_q = time.time()
    q_vecs = np.asarray(emb_model.encode(queries, normalize_embeddings=True), dtype=np.float32)
    q_enc_ms = ((time.time() - t_enc_q) * 1000.0) / max(1, len(questions))

    sims = q_vecs @ doc_vecs.T
    recalls, hits, mrrs = [], [], []
    for idx, q in enumerate(questions):
        expected = set(q.get("expected_source_files") or [])
        if not expected:
            continue
        order = np.argsort(-sims[idx])
        top_files: List[str] = []
        for pos in order:
            sf = corpus[pos]["source_file"]
            if sf not in top_files:
                top_files.append(sf)
            if len(top_files) >= top_k:
                break
        matched = expected & set(top_files)
        recalls.append(len(matched) / len(expected))
        hits.append(1.0 if matched else 0.0)
        rr = 0.0
        for rank, sf in enumerate(top_files, 1):
            if sf in expected:
                rr = 1.0 / rank
                break
        mrrs.append(rr)

    return {
        "model": model_name,
        "dim": int(doc_vecs.shape[1]),
        "questions": len(recalls),
        "recall_at_k": round(float(np.mean(recalls)), 4),
        "hit_rate_at_k": round(float(np.mean(hits)), 4),
        "mrr": round(float(np.mean(mrrs)), 4),
        "load_seconds": round(load_s, 2),
        "corpus_encode_seconds": round(corpus_enc_s, 2),
        "avg_query_embed_ms": round(q_enc_ms, 2),
    }


def main():
    parser = argparse.ArgumentParser(description="Benchmark embedding models on heldout set")
    parser.add_argument("--split", default="heldout", choices=["dev", "heldout", "all"])
    parser.add_argument(
        "--models",
        nargs="+",
        default=["intfloat/multilingual-e5-small"],
        help="Danh sách model ID fastembed (ví dụ intfloat/multilingual-e5-small intfloat/multilingual-e5-base)",
    )
    parser.add_argument("--json", default=None)
    args = parser.parse_args()

    corpus = fetch_parent_corpus()
    questions = load_heldout_questions(args.split)
    print(f"Loaded {len(corpus)} parent docs and {len(questions)} questions ({args.split}).")

    results = []
    for m in args.models:
        try:
            res = evaluate_model(m, corpus, questions)
            results.append(res)
            print(json.dumps(res, ensure_ascii=False))
        except Exception as e:
            print(f"[SKIP] {m}: {e}")

    if args.json:
        out = Path(args.json)
        out.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()
