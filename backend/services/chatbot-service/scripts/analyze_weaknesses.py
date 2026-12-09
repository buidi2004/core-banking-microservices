"""
Phát hiện điểm yếu RAG & gom cụm câu hỏi bằng Embedding (Phase 3).

Gom các log có dấu hiệu chưa đạt:
- feedback = -1 (👎)
- is_refusal = TRUE (bot trả lời "không biết" / từ chối)
- is_follow_up = TRUE (người dùng hỏi lại ngay sau đó)
- Điểm truy xuất thấp (max(retrieval_scores) < threshold)

Dùng `intfloat/multilingual-e5-small` để embed và gom cụm theo cosine similarity (>= 0.82),
xuất báo cáo "Nên bổ sung tài liệu về chủ đề X" cho đội vận hành.
"""

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional

import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parent.parent
NON_KB_CATEGORIES = {"OUT_OF_SCOPE", "SAFETY_BLOCKED", "ABUSE", "PROMPT_INJECTION"}
DATE_SUFFIX_RE = re.compile(r"\\s*\\(\\d{1,2}/\\d{1,2}\\)\\s*$")


def normalize_question(text: str) -> str:
    """Bỏ hậu tố ngày/test data và chuẩn hóa khoảng trắng trước khi gom cụm."""
    value = DATE_SUFFIX_RE.sub("", (text or "").strip())
    return re.sub(r"\\s+", " ", value).strip()


def is_kb_candidate(record: Dict[str, Any]) -> bool:
    """Chỉ đưa lỗi nghiệp vụ/RAG vào đề xuất KB, không đưa safety hoặc OOS."""
    category = str(record.get("failure_category") or "UNKNOWN").upper()
    if category in NON_KB_CATEGORIES:
        return False
    return bool(
        record.get("feedback") == -1
        or record.get("is_refusal")
        or record.get("is_follow_up")
        or record.get("low_retrieval")
    )
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))


def cluster_weak_questions(
    records: List[Dict[str, Any]],
    embeddings: np.ndarray,
    similarity_threshold: float = 0.82,
) -> List[Dict[str, Any]]:
    """
    Gom cụm câu hỏi yếu bằng centroid cosine similarity (thuật toán thuần NumPy, không phụ thuộc sklearn).
    `embeddings` phải là ma trận (N, D) đã L2-normalize.
    """
    if not records or len(records) == 0:
        return []

    clusters: List[Dict[str, Any]] = []
    centroids: List[np.ndarray] = []

    for idx, rec in enumerate(records):
        vec = embeddings[idx]
        norm = np.linalg.norm(vec)
        if norm > 0:
            vec = vec / norm

        best_c = -1
        best_sim = -1.0
        for c_idx, centroid in enumerate(centroids):
            sim = float(np.dot(vec, centroid))
            if sim > best_sim:
                best_sim = sim
                best_c = c_idx

        if best_c >= 0 and best_sim >= similarity_threshold:
            cl = clusters[best_c]
            cl["items"].append(rec)
            n = len(cl["items"])
            updated = centroids[best_c] * ((n - 1) / n) + vec * (1.0 / n)
            u_norm = np.linalg.norm(updated)
            centroids[best_c] = updated / u_norm if u_norm > 0 else updated
        else:
            clusters.append({"items": [rec]})
            centroids.append(vec.copy())

    formatted: List[Dict[str, Any]] = []
    clusters.sort(key=lambda c: len(c["items"]), reverse=True)
    for cid, cl in enumerate(clusters):
        items = cl["items"]
        neg_cnt = sum(1 for x in items if x.get("feedback") == -1)
        ref_cnt = sum(1 for x in items if x.get("is_refusal"))
        fup_cnt = sum(1 for x in items if x.get("is_follow_up"))
        cat_counts: Dict[str, int] = {}
        for x in items:
            fc = x.get("failure_category") or "UNKNOWN"
            cat_counts[fc] = cat_counts.get(fc, 0) + 1
        primary_category = max(cat_counts.items(), key=lambda kv: kv[1])[0] if cat_counts else "UNKNOWN"
        samples = []
        seen_q = set()
        for x in items:
            q = normalize_question(x.get("question_clean") or "")
            if q and q.lower() not in seen_q:
                seen_q.add(q.lower())
                samples.append(q)
            if len(samples) >= 5:
                break
        topic_sample = samples[0] if samples else "Chủ đề chưa xác định"
        issue_count = sum(
            1 for x in items
            if x.get("feedback") == -1
            or x.get("is_refusal")
            or x.get("is_follow_up")
            or x.get("low_retrieval")
        )
        recommendation = (
            f"Phát hiện {issue_count} lượt lỗi về '{topic_sample[:80]}' "
            f"({neg_cnt} 👎, {ref_cnt} từ chối, {fup_cnt} hỏi lại) — "
            f"Nên bổ sung/làm rõ tài liệu sau khi Manager duyệt."
        )
        formatted.append({
            "cluster_id": cid,
            "topic_sample": topic_sample[:120],
            "primary_category": primary_category,
            "category_breakdown": cat_counts,
            "count": len(items),
            "issue_count": issue_count,
            "negative_feedback_count": neg_cnt,
            "refusal_count": ref_cnt,
            "follow_up_count": fup_cnt,
            "sample_questions": samples,
            "recommendation": recommendation,
        })
    return formatted


def render_weakness_markdown(clusters: List[Dict[str, Any]], days: int = 7) -> str:
    """Sinh báo cáo Markdown tóm tắt các cụm điểm yếu."""
    if not clusters:
        return f"## Báo cáo Điểm yếu RAG ({days} ngày qua)\n\nKhông phát hiện cụm câu hỏi yếu đáng kể."
    lines = [f"## Báo cáo Điểm yếu RAG ({days} ngày qua)", ""]
    for c in clusters[:15]:
        lines.append(
            f"- **Cụm #{c['cluster_id'] + 1} ({c['count']} lượt)**: `{c['topic_sample']}` "
            f"(👎 {c['negative_feedback_count']} | Từ chối {c['refusal_count']} | Hỏi lại {c['follow_up_count']})"
        )
        lines.append(f"  - Đề xuất: {c['recommendation']}")
    return "\n".join(lines)


def fetch_weak_logs(conn: Any, days: int = 7, low_score_threshold: float = 0.015) -> List[Dict[str, Any]]:
    """Truy vấn các log yếu hợp lệ (đã lọc spam & prompt injection)."""
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT id::text, question_clean, feedback, is_refusal, is_follow_up, retrieval_scores, failure_category
            FROM chat_logs
            WHERE is_spam = FALSE
              AND is_quarantined = FALSE
              AND created_at >= NOW() - (%s * INTERVAL '1 day')
              AND (
                    feedback = -1
                 OR is_refusal = TRUE
                 OR is_follow_up = TRUE
                 OR jsonb_array_length(retrieval_scores) = 0
              )
            ORDER BY created_at DESC
            LIMIT 1000;
            """,
            (days,),
        )
        rows = cur.fetchall()

    results: List[Dict[str, Any]] = []
    for row in rows:
        scores = row[5] if isinstance(row[5], list) else json.loads(row[5] or "[]")
        max_score = max((float(s) for s in scores), default=0.0)
        category = str(row[6] or "UNKNOWN").upper()
        # Empty retrieval is common for deterministic/tool answers; it is not
        # evidence of a weak answer unless the interaction has an error signal.
        explicit_signal = row[2] == -1 or bool(row[3]) or bool(row[4])
        low_retrieval = bool(scores) and max_score < low_score_threshold and (
            explicit_signal or category == "LOW_RETRIEVAL_SCORE"
        )
        record = {
            "id": row[0],
            "question_clean": normalize_question(row[1]),
            "feedback": row[2],
            "is_refusal": bool(row[3]),
            "is_follow_up": bool(row[4]),
            "max_score": max_score,
            "low_retrieval": low_retrieval,
            "failure_category": category,
        }
        if (explicit_signal or low_retrieval) and is_kb_candidate(record):
            results.append(record)
    return results


def analyze_weaknesses(
    rag_engine: Any,
    days: int = 7,
    similarity_threshold: float = 0.88,
    embed_fn: Optional[Callable[[List[str]], np.ndarray]] = None,
) -> Dict[str, Any]:
    """Chạy toàn bộ pipeline phát hiện điểm yếu, lưu DB và xuất file JSON."""
    conn = rag_engine._get_db_connection()
    records = fetch_weak_logs(conn, days=days)
    if not records:
        md = render_weakness_markdown([], days=days)
        rag_engine.learning_store.save_weakness_report([], md)
        return {"clusters": [], "summary_markdown": md, "total_weak_logs": 0}

    texts = [f"query: {r['question_clean']}" for r in records]
    if embed_fn is not None:
        vecs = np.asarray(embed_fn(texts), dtype=np.float32)
    else:
        model = rag_engine._get_embed_model()
        vecs = np.asarray(model.encode(texts, normalize_embeddings=True), dtype=np.float32)

    clusters = cluster_weak_questions(records, vecs, similarity_threshold=similarity_threshold)
    md = render_weakness_markdown(clusters, days=days)
    report_id = rag_engine.learning_store.save_weakness_report(clusters, md)

    out_path = SERVICE_ROOT / "eval" / "weakness_report_latest.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"report_id": report_id, "days": days, "clusters": clusters}, f, ensure_ascii=False, indent=2)

    return {
        "report_id": report_id,
        "total_weak_logs": len(records),
        "clusters": clusters,
        "summary_markdown": md,
    }


def main():
    parser = argparse.ArgumentParser(description="Phân tích điểm yếu RAG từ chat_logs")
    parser.add_argument("--days", type=int, default=7, help="Số ngày log gần nhất")
    parser.add_argument("--threshold", type=float, default=0.82, help="Ngưỡng cosine similarity gom cụm")
    args = parser.parse_args()

    from app.rag_engine import rag_engine

    result = analyze_weaknesses(rag_engine, days=args.days, similarity_threshold=args.threshold)
    print(result["summary_markdown"])


if __name__ == "__main__":
    main()
