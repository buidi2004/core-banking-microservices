"""
Vòng lặp tự cải thiện HẰNG NGÀY (Phase 4 — Daily Safe Loop).

Chỉ cập nhật phần an toàn (không đụng weights LLM/Embedding):
1. Auto-FAQ / Semantic Cache Promotion: thăng hạng cặp hỏi-đáp có >= 3 👍 từ người dùng khác nhau,
   không dính spam/injection/refusal.
2. User Memory Update: cập nhật sở thích/ngữ cảnh an toàn (chủ đề quan tâm, kênh ưu tiên) vào `user_memories`.
3. Weakness Clustering: gọi `analyze_weaknesses()` để tạo báo cáo bổ sung tài liệu.
4. Safe Retrieval Parameter Tuning: điều chỉnh nhẹ `TOP_K` / `RERANK_MIN_SCORE` trong biên an toàn.
"""

import argparse
import sys
from pathlib import Path
from typing import Any, Dict, List

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.config import settings
from app.feedback_cleaner import detect_prompt_injection, mask_pii
from app.vietnamese_nlp import detect_query_topic
from scripts.analyze_weaknesses import analyze_weaknesses
from scripts.seed_synthetic_data import generate_daily_unanswerable_probes


def promote_good_faq_to_cache(
    rag_engine: Any,
    min_distinct_users: int = 3,
    days: int = 14,
) -> int:
    """Thăng hạng các câu hỏi-đáp được 👍 lặp lại bởi nhiều người dùng vào semantic_cache."""
    conn = rag_engine._get_db_connection()
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT question_clean,
                   MAX(answer) AS sample_answer,
                   COUNT(DISTINCT COALESCE(user_id_hash, session_id, id::text)) AS distinct_users
            FROM chat_logs
            WHERE feedback = 1
              AND is_spam = FALSE
              AND is_quarantined = FALSE
              AND is_refusal = FALSE
              AND crag_grade = 'GOOD'
              AND created_at >= NOW() - (%s * INTERVAL '1 day')
            GROUP BY question_clean
            HAVING COUNT(DISTINCT COALESCE(user_id_hash, session_id, id::text)) >= %s
            LIMIT 50;
            """,
            (days, min_distinct_users),
        )
        candidates = cur.fetchall()

    if not candidates:
        return 0

    embed_model = rag_engine._get_embed_model()
    promoted = 0
    for q_clean, ans, _ in candidates:
        is_inj, _ = detect_prompt_injection(q_clean)
        if is_inj or not q_clean or not ans:
            continue
        safe_q = mask_pii(q_clean)
        safe_ans = mask_pii(ans)
        q_vec = embed_model.encode([f"query: {safe_q}"], normalize_embeddings=True).tolist()[0]
        if rag_engine._check_semantic_cache(safe_q, q_vec) is None:
            rag_engine._save_semantic_cache(
                safe_q,
                q_vec,
                {
                    "answer": safe_ans,
                    "sources": ["FAQ Tự Động (Đã kiểm chứng 👍)"],
                    "quick_replies": [],
                    "suggested_action": None,
                    "confidence_score": 0.96,
                },
            )
            promoted += 1
    return promoted


def update_safe_user_memories(rag_engine: Any, days: int = 1) -> int:
    """Cập nhật bộ nhớ chủ đề quan tâm an toàn cho user từ log hợp lệ gần đây."""
    conn = rag_engine._get_db_connection()
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT user_id_hash, question_clean
            FROM chat_logs
            WHERE user_id_hash IS NOT NULL
              AND is_spam = FALSE
              AND is_quarantined = FALSE
              AND created_at >= NOW() - (%s * INTERVAL '1 day')
            ORDER BY created_at DESC
            LIMIT 500;
            """,
            (days,),
        )
        rows = cur.fetchall()

    updated = 0
    seen_users = set()
    for user_hash, q_clean in rows:
        if user_hash in seen_users:
            continue
        topic = detect_query_topic(q_clean or "")
        if topic and topic != "GENERAL_ACCOUNT":
            if rag_engine.learning_store.upsert_user_memory(
                user_id_hash=user_hash,
                memory_key="interest_topic",
                memory_value=topic,
                confidence=0.85,
                ttl_days=30,
            ):
                updated += 1
                seen_users.add(user_hash)
    return updated


def tune_retrieval_params_safely(rag_engine: Any, days: int = 1) -> Dict[str, Any]:
    """
    Điều chỉnh tham số retrieval trong biên an toàn dựa trên tỷ lệ refusal/follow-up.
    Biên an toàn:
    - TOP_K trong [3, 6]
    - CRAG_DISTINCTIVE_MAX_FREQ trong [0.25, 0.45]
    """
    conn = rag_engine._get_db_connection()
    with conn.cursor() as cur:
        cur.execute(
            """
            SELECT COUNT(*),
                   SUM(CASE WHEN is_refusal THEN 1 ELSE 0 END),
                   SUM(CASE WHEN feedback = -1 THEN 1 ELSE 0 END)
            FROM chat_logs
            WHERE is_spam = FALSE
              AND is_quarantined = FALSE
              AND created_at >= NOW() - (%s * INTERVAL '1 day');
            """,
            (days,),
        )
        row = cur.fetchone()
    total = int(row[0] or 0) if row else 0
    refusals = int(row[1] or 0) if row else 0

    current_cfg = rag_engine.learning_store.get_runtime_config()
    cur_top_k = int(current_cfg.get("TOP_K", settings.TOP_K))
    cur_crag_freq = float(current_cfg.get("CRAG_DISTINCTIVE_MAX_FREQ", settings.CRAG_DISTINCTIVE_MAX_FREQ))

    new_top_k = max(3, min(6, cur_top_k))
    new_crag_freq = max(0.25, min(0.45, cur_crag_freq))

    if total >= 20:
        refusal_rate = refusals / total
        if refusal_rate > 0.25 and new_top_k < 6:
            new_top_k += 1
        elif refusal_rate < 0.05 and new_top_k > 4:
            new_top_k -= 1

    rag_engine.learning_store.set_runtime_config("TOP_K", new_top_k)
    rag_engine.learning_store.set_runtime_config("CRAG_DISTINCTIVE_MAX_FREQ", round(new_crag_freq, 3))
    return {"TOP_K": new_top_k, "CRAG_DISTINCTIVE_MAX_FREQ": round(new_crag_freq, 3)}


def run_daily_learning(rag_engine: Any, daily_probe_count: int = 20) -> Dict[str, Any]:
    """Thực thi trọn vẹn vòng lặp hằng ngày (bao gồm tự sinh probe phân loại lỗi)."""
    probes = generate_daily_unanswerable_probes(rag_engine, count=daily_probe_count, run_live=False)
    promoted = promote_good_faq_to_cache(rag_engine)
    memories = update_safe_user_memories(rag_engine)
    weakness = analyze_weaknesses(rag_engine, days=7)
    tuned = tune_retrieval_params_safely(rag_engine, days=1)
    return {
        "daily_probes_generated": sum(probes.values()),
        "daily_probes_breakdown": probes,
        "promoted_faq_count": promoted,
        "updated_memories_count": memories,
        "weakness_clusters_count": len(weakness.get("clusters", [])),
        "tuned_params": tuned,
    }


def main():
    parser = argparse.ArgumentParser(description="Chạy vòng lặp tự cải thiện RAG hằng ngày")
    parser.parse_args()
    from app.rag_engine import rag_engine

    res = run_daily_learning(rag_engine)
    print(f"Daily Learning Summary: {res}")


if __name__ == "__main__":
    main()
