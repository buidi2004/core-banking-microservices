"""
Lưu trữ log tương tác RAG, phản hồi người dùng (👍/👎), bộ nhớ người dùng an toàn,
cấu hình retrieval động và báo cáo điểm yếu (Phase 1, 3, 4).
"""

import json
import logging
import uuid
from datetime import datetime, timedelta, timezone
from typing import Any, Callable, Dict, List, Optional

from app.feedback_cleaner import anonymize_text, clean_and_classify_query, hash_user_id

logger = logging.getLogger("learning_store")

REFUSAL_MARKERS = (
    "chưa có thông tin",
    "không có thông tin",
    "không tìm thấy thông tin",
    "chưa tìm thấy thông tin",
    "xin lỗi, tôi không biết",
    "tôi chưa rõ",
    "ngoài phạm vi",
    "liên hệ tổng đài",
)

SAFE_MEMORY_KEYS = frozenset({
    "preferred_language",
    "interest_topic",
    "preferred_channel",
    "kyc_tier_hint",
})


def detect_is_refusal(answer: str, crag_grade: Optional[str] = None) -> bool:
    """Nhận diện câu trả lời dạng 'không biết' / từ chối hoặc CRAG chấm BAD."""
    if crag_grade == "BAD":
        return True
    lower = (answer or "").lower()
    return any(marker in lower for marker in REFUSAL_MARKERS)


def classify_failure_category(
    *,
    is_refusal: bool,
    crag_grade: Optional[str],
    feedback: Optional[int],
    is_follow_up: bool,
    retrieval_scores: Optional[List[float]],
    question: str,
) -> str:
    """
    Phân loại nguyên nhân bot không thể trả lời chính xác cho người dùng:
    - NONE: Trả lời đạt yêu cầu
    - MISSING_DOC: Bot từ chối / CRAG BAD và không có tài liệu khớp
    - LOW_RETRIEVAL_SCORE: Điểm truy xuất thấp hoặc khách phải hỏi lại
    - AMBIGUOUS_INTENT: Câu hỏi quá ngắn/mơ hồ
    - OUT_OF_SCOPE: Câu hỏi ngoài phạm vi ngân hàng
    - NEGATIVE_FEEDBACK_INACCURATE: Có nguồn nhưng khách vẫn bấm 👎
    """
    lower_q = (question or "").strip().lower()
    out_of_scope_hints = ("giá vàng", "bitcoin", "usdt", "thời tiết", "nấu ăn", "bóng đá", "xem phim")
    if any(h in lower_q for h in out_of_scope_hints):
        return "OUT_OF_SCOPE"

    scores = [float(s) for s in (retrieval_scores or [])]
    max_score = max(scores, default=0.0)
    word_count = len(lower_q.split())

    if is_refusal or crag_grade == "BAD":
        if word_count <= 3:
            return "AMBIGUOUS_INTENT"
        if not scores or max_score < 0.015:
            return "MISSING_DOC"
        return "LOW_RETRIEVAL_SCORE"

    if feedback == -1:
        if not scores or max_score < 0.015:
            return "MISSING_DOC"
        return "NEGATIVE_FEEDBACK_INACCURATE"

    if is_follow_up:
        if word_count <= 4:
            return "AMBIGUOUS_INTENT"
        return "LOW_RETRIEVAL_SCORE"

    return "NONE"


class LearningStore:
    """Lớp truy cập PostgreSQL cho vòng lặp tự cải thiện RAG."""

    def __init__(self, get_conn_fn: Callable[[], Any]):
        self._get_conn = get_conn_fn
        self._spending_controls_mem: Dict[str, Dict[str, Any]] = {}

    def init_schema(self) -> None:
        """Khởi tạo các bảng chat_logs, user_memories, rag_runtime_config, weakness_reports."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute("""
                    CREATE TABLE IF NOT EXISTS chat_logs (
                        id UUID PRIMARY KEY,
                        session_id VARCHAR(128),
                        user_id_hash VARCHAR(64),
                        question_raw TEXT NOT NULL,
                        question_clean TEXT NOT NULL,
                        retrieved_chunk_ids JSONB NOT NULL DEFAULT '[]'::jsonb,
                        retrieval_scores JSONB NOT NULL DEFAULT '[]'::jsonb,
                        answer TEXT NOT NULL,
                        crag_grade VARCHAR(16) NOT NULL DEFAULT 'GOOD',
                        is_refusal BOOLEAN NOT NULL DEFAULT FALSE,
                        feedback SMALLINT,
                        feedback_comment TEXT,
                        clicked_sources JSONB NOT NULL DEFAULT '[]'::jsonb,
                        is_follow_up BOOLEAN NOT NULL DEFAULT FALSE,
                        is_quarantined BOOLEAN NOT NULL DEFAULT FALSE,
                        is_spam BOOLEAN NOT NULL DEFAULT FALSE,
                        failure_category VARCHAR(48) NOT NULL DEFAULT 'NONE',
                        latency_ms DOUBLE PRECISION NOT NULL DEFAULT 0.0,
                        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                    );
                """)
                cur.execute("""
                    ALTER TABLE chat_logs
                    ADD COLUMN IF NOT EXISTS failure_category VARCHAR(48) NOT NULL DEFAULT 'NONE';
                """)
                cur.execute("""
                    CREATE INDEX IF NOT EXISTS idx_chat_logs_session_created
                    ON chat_logs (session_id, created_at DESC);
                """)
                cur.execute("""
                    CREATE INDEX IF NOT EXISTS idx_chat_logs_feedback_created
                    ON chat_logs (feedback, created_at DESC);
                """)
                cur.execute("""
                    CREATE INDEX IF NOT EXISTS idx_chat_logs_user_hash
                    ON chat_logs (user_id_hash, created_at DESC);
                """)

                cur.execute("""
                    CREATE TABLE IF NOT EXISTS user_memories (
                        user_id_hash VARCHAR(64) NOT NULL,
                        memory_key VARCHAR(64) NOT NULL,
                        memory_value TEXT NOT NULL,
                        confidence DOUBLE PRECISION NOT NULL DEFAULT 0.8,
                        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
                        expires_at TIMESTAMPTZ NOT NULL,
                        PRIMARY KEY (user_id_hash, memory_key)
                    );
                """)

                cur.execute("""
                    CREATE TABLE IF NOT EXISTS rag_runtime_config (
                        key VARCHAR(64) PRIMARY KEY,
                        value TEXT NOT NULL,
                        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                    );
                """)

                cur.execute("""
                    CREATE TABLE IF NOT EXISTS weakness_reports (
                        id UUID PRIMARY KEY,
                        report_date DATE NOT NULL DEFAULT CURRENT_DATE,
                        clusters JSONB NOT NULL DEFAULT '[]'::jsonb,
                        summary_markdown TEXT NOT NULL DEFAULT '',
                        status VARCHAR(32) NOT NULL DEFAULT 'PENDING_REVIEW',
                        approved_by VARCHAR(128),
                        approved_at TIMESTAMPTZ,
                        created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                    );
                """)
                cur.execute("""
                    ALTER TABLE weakness_reports
                    ADD COLUMN IF NOT EXISTS status VARCHAR(32) NOT NULL DEFAULT 'PENDING_REVIEW',
                    ADD COLUMN IF NOT EXISTS approved_by VARCHAR(128),
                    ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ;
                """)

                cur.execute("""
                    CREATE TABLE IF NOT EXISTS user_spending_controls (
                        user_id_hash VARCHAR(64) PRIMARY KEY,
                        monthly_budget_vnd BIGINT NOT NULL DEFAULT 0,
                        daily_transfer_warn_vnd BIGINT NOT NULL DEFAULT 0,
                        category_limits_json JSONB NOT NULL DEFAULT '{}'::jsonb,
                        require_confirm_above_vnd BIGINT NOT NULL DEFAULT 0,
                        is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
                        updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
                    );
                """)
            logger.info("LearningStore schema (chat_logs, user_memories, rag_runtime_config, weakness_reports, user_spending_controls) ready.")
        except Exception as e:
            logger.warning("LearningStore init_schema notice: %s", e)

    def log_interaction(
        self,
        question: str,
        answer: str,
        retrieved_chunk_ids: Optional[List[int]] = None,
        retrieval_scores: Optional[List[float]] = None,
        crag_grade: str = "GOOD",
        latency_ms: float = 0.0,
        user_id: Optional[str] = None,
        session_id: Optional[str] = None,
    ) -> Optional[str]:
        """Ghi log tương tác và tự động đánh dấu is_follow_up cho lượt liền trước nếu hỏi lại trong 120s."""
        interaction_id = str(uuid.uuid4())
        user_hash = hash_user_id(user_id)
        eff_session = (session_id or "").strip() or (f"u:{user_hash[:16]}" if user_hash else None)

        try:
            conn = self._get_conn()
            recent_questions: List[str] = []
            if eff_session:
                with conn.cursor() as cur:
                    cur.execute(
                        """
                        SELECT question_raw FROM chat_logs
                        WHERE session_id = %s AND created_at >= NOW() - INTERVAL '10 minutes'
                        ORDER BY created_at DESC LIMIT 5;
                        """,
                        (eff_session,),
                    )
                    recent_questions = [r[0] for r in cur.fetchall()]

            cleaned = clean_and_classify_query(question, recent_questions=recent_questions)
            ans_clean = anonymize_text(answer or "")
            is_refusal = detect_is_refusal(answer, crag_grade=crag_grade)
            failure_cat = classify_failure_category(
                is_refusal=is_refusal,
                crag_grade=crag_grade,
                feedback=None,
                is_follow_up=False,
                retrieval_scores=retrieval_scores,
                question=cleaned.question_clean,
            )

            with conn.cursor() as cur:
                # Nếu cùng phiên có câu hỏi trước đó trong 120s và chưa được 👍 -> đánh dấu is_follow_up = TRUE
                if eff_session and not cleaned.is_spam and not cleaned.is_quarantined:
                    cur.execute(
                        """
                        UPDATE chat_logs
                        SET is_follow_up = TRUE,
                            failure_category = CASE
                                WHEN failure_category = 'NONE' THEN 'LOW_RETRIEVAL_SCORE'
                                ELSE failure_category
                            END
                        WHERE id = (
                            SELECT id FROM chat_logs
                            WHERE session_id = %s
                              AND created_at >= NOW() - INTERVAL '120 seconds'
                              AND (feedback IS NULL OR feedback != 1)
                              AND is_spam = FALSE
                            ORDER BY created_at DESC
                            LIMIT 1
                        );
                        """,
                        (eff_session,),
                    )

                cur.execute(
                    """
                    INSERT INTO chat_logs (
                        id, session_id, user_id_hash, question_raw, question_clean,
                        retrieved_chunk_ids, retrieval_scores, answer, crag_grade,
                        is_refusal, is_quarantined, is_spam, failure_category, latency_ms
                    ) VALUES (
                        %s, %s, %s, %s, %s,
                        %s::jsonb, %s::jsonb, %s, %s,
                        %s, %s, %s, %s, %s
                    );
                    """,
                    (
                        interaction_id,
                        eff_session,
                        user_hash,
                        anonymize_text(question),
                        cleaned.question_clean,
                        json.dumps(retrieved_chunk_ids or []),
                        json.dumps([round(float(s), 4) for s in (retrieval_scores or [])]),
                        ans_clean,
                        crag_grade or "GOOD",
                        is_refusal,
                        cleaned.is_quarantined,
                        cleaned.is_spam,
                        failure_cat,
                        float(latency_ms or 0.0),
                    ),
                )
            return interaction_id
        except Exception as e:
            logger.warning("Failed to log interaction: %s", e)
            return interaction_id

    def record_feedback(
        self,
        interaction_id: str,
        feedback: Optional[int] = None,
        clicked_source: Optional[str] = None,
        comment: Optional[str] = None,
    ) -> bool:
        """Cập nhật 👍 (1) / 👎 (-1) hoặc nguồn được click cho một interaction_id."""
        if feedback not in (None, 1, -1):
            raise ValueError("feedback must be 1, -1, or None")
        try:
            uuid.UUID(str(interaction_id))
        except ValueError:
            return False

        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                if clicked_source:
                    cur.execute(
                        """
                        UPDATE chat_logs
                        SET feedback = COALESCE(%s, feedback),
                            feedback_comment = COALESCE(%s, feedback_comment),
                            failure_category = CASE
                                WHEN %s = -1 AND failure_category = 'NONE' THEN 'NEGATIVE_FEEDBACK_INACCURATE'
                                WHEN %s = 1 AND failure_category = 'NEGATIVE_FEEDBACK_INACCURATE' THEN 'NONE'
                                ELSE failure_category
                            END,
                            clicked_sources = CASE
                                WHEN NOT (clicked_sources @> %s::jsonb)
                                THEN clicked_sources || %s::jsonb
                                ELSE clicked_sources
                            END
                        WHERE id = %s;
                        """,
                        (
                            feedback,
                            anonymize_text(comment) if comment else None,
                            feedback,
                            feedback,
                            json.dumps([clicked_source]),
                            json.dumps([clicked_source]),
                            interaction_id,
                        ),
                    )
                else:
                    cur.execute(
                        """
                        UPDATE chat_logs
                        SET feedback = COALESCE(%s, feedback),
                            feedback_comment = COALESCE(%s, feedback_comment),
                            failure_category = CASE
                                WHEN %s = -1 AND failure_category = 'NONE' THEN 'NEGATIVE_FEEDBACK_INACCURATE'
                                WHEN %s = 1 AND failure_category = 'NEGATIVE_FEEDBACK_INACCURATE' THEN 'NONE'
                                ELSE failure_category
                            END
                        WHERE id = %s;
                        """,
                        (
                            feedback,
                            anonymize_text(comment) if comment else None,
                            feedback,
                            feedback,
                            interaction_id,
                        ),
                    )
                return cur.rowcount > 0
        except Exception as e:
            logger.warning("Failed to record feedback for %s: %s", interaction_id, e)
            return False

    def get_user_memories(self, user_id: Optional[str]) -> Dict[str, str]:
        """Lấy bộ nhớ ngữ cảnh an toàn (chưa hết hạn) của user."""
        user_hash = hash_user_id(user_id)
        if not user_hash:
            return {}
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT memory_key, memory_value
                    FROM user_memories
                    WHERE user_id_hash = %s AND expires_at > NOW()
                    ORDER BY updated_at DESC;
                    """,
                    (user_hash,),
                )
                return {row[0]: row[1] for row in cur.fetchall() if row[0] in SAFE_MEMORY_KEYS}
        except Exception as e:
            logger.debug("Could not fetch user_memories: %s", e)
            return {}

    def upsert_user_memory(
        self,
        user_id_hash: str,
        memory_key: str,
        memory_value: str,
        confidence: float = 0.85,
        ttl_days: int = 30,
    ) -> bool:
        """Lưu/cập nhật sở thích người dùng an toàn (chỉ cho phép SAFE_MEMORY_KEYS)."""
        if not user_id_hash or memory_key not in SAFE_MEMORY_KEYS:
            return False
        safe_val = anonymize_text(memory_value)[:200]
        expires_at = datetime.now(timezone.utc) + timedelta(days=ttl_days)
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO user_memories (user_id_hash, memory_key, memory_value, confidence, updated_at, expires_at)
                    VALUES (%s, %s, %s, %s, NOW(), %s)
                    ON CONFLICT (user_id_hash, memory_key)
                    DO UPDATE SET memory_value = EXCLUDED.memory_value,
                                  confidence = EXCLUDED.confidence,
                                  updated_at = NOW(),
                                  expires_at = EXCLUDED.expires_at;
                    """,
                    (user_id_hash, memory_key, safe_val, float(confidence), expires_at),
                )
            return True
        except Exception as e:
            logger.warning("Could not upsert user_memory: %s", e)
            return False

    def get_runtime_config(self) -> Dict[str, str]:
        """Đọc các tham số retrieval được tối ưu hằng ngày."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute("SELECT key, value FROM rag_runtime_config;")
                return {row[0]: row[1] for row in cur.fetchall()}
        except Exception as e:
            logger.debug("Could not fetch rag_runtime_config: %s", e)
            return {}

    def set_runtime_config(self, key: str, value: Any) -> bool:
        """Cập nhật một tham số retrieval động."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO rag_runtime_config (key, value, updated_at)
                    VALUES (%s, %s, NOW())
                    ON CONFLICT (key)
                    DO UPDATE SET value = EXCLUDED.value, updated_at = NOW();
                    """,
                    (key, str(value)),
                )
            return True
        except Exception as e:
            logger.warning("Could not set runtime config %s: %s", key, e)
            return False

    def save_weakness_report(self, clusters: List[Dict[str, Any]], summary_markdown: str) -> Optional[str]:
        """Lưu báo cáo gom cụm câu hỏi yếu."""
        report_id = str(uuid.uuid4())
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO weakness_reports (id, report_date, clusters, summary_markdown)
                    VALUES (%s, CURRENT_DATE, %s::jsonb, %s);
                    """,
                    (report_id, json.dumps(clusters, ensure_ascii=False), summary_markdown),
                )
            return report_id
        except Exception as e:
            logger.warning("Could not save weakness report: %s", e)
            return None

    def get_latest_weakness_report(self) -> Optional[Dict[str, Any]]:
        """Lấy báo cáo điểm yếu gần nhất cho Teller/Admin Portal."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id::text, report_date::text, clusters, summary_markdown,
                           COALESCE(status, 'PENDING_REVIEW'), approved_by, approved_at::text, created_at::text
                    FROM weakness_reports
                    ORDER BY created_at DESC
                    LIMIT 1;
                    """
                )
                row = cur.fetchone()
                if not row:
                    return None
                return {
                    "id": row[0],
                    "report_date": row[1],
                    "clusters": row[2] if isinstance(row[2], list) else json.loads(row[2] or "[]"),
                    "summary_markdown": row[3],
                    "status": row[4],
                    "approved_by": row[5],
                    "approved_at": row[6],
                    "created_at": row[7],
                }
        except Exception as e:
            logger.warning("Could not fetch latest weakness report: %s", e)
            return None

    def approve_weakness_report(self, report_id: str, approved_by: str) -> bool:
        """Đánh dấu báo cáo điểm yếu đã được Manager kiểm duyệt."""
        try:
            uuid.UUID(str(report_id))
        except ValueError:
            return False
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    UPDATE weakness_reports
                    SET status = 'APPROVED',
                        approved_by = %s,
                        approved_at = NOW()
                    WHERE id = %s;
                    """,
                    (approved_by[:120], report_id),
                )
                return cur.rowcount > 0
        except Exception as e:
            logger.warning("Could not approve weakness report %s: %s", report_id, e)
            return False

    def get_analytics_summary(self, days: int = 14) -> Dict[str, Any]:
        """Tổng hợp số liệu & chuỗi thời gian cho biểu đồ phân tích chatbot."""
        empty = {
            "totals": {
                "total_logs": 0,
                "thumbs_up": 0,
                "thumbs_down": 0,
                "refusal_count": 0,
                "follow_up_count": 0,
                "quarantined_count": 0,
                "spam_count": 0,
                "avg_latency_ms": 0.0,
                "satisfaction_rate": 0.0,
                "semantic_cache_count": 0,
                "training_pairs_ready": 0,
            },
            "daily_series": [],
            "failure_breakdown": [],
            "request_breakdown": [],
            "unanswered_samples": [],
        }
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT
                        COUNT(*) AS total_logs,
                        COALESCE(SUM(CASE WHEN feedback = 1 THEN 1 ELSE 0 END), 0) AS thumbs_up,
                        COALESCE(SUM(CASE WHEN feedback = -1 THEN 1 ELSE 0 END), 0) AS thumbs_down,
                        COALESCE(SUM(CASE WHEN is_refusal THEN 1 ELSE 0 END), 0) AS refusal_count,
                        COALESCE(SUM(CASE WHEN is_follow_up THEN 1 ELSE 0 END), 0) AS follow_up_count,
                        COALESCE(SUM(CASE WHEN is_quarantined THEN 1 ELSE 0 END), 0) AS quarantined_count,
                        COALESCE(SUM(CASE WHEN is_spam THEN 1 ELSE 0 END), 0) AS spam_count,
                        COALESCE(AVG(latency_ms), 0.0) AS avg_latency_ms,
                        COALESCE(SUM(CASE WHEN is_spam = FALSE AND is_quarantined = FALSE AND (feedback IN (1, -1) OR jsonb_array_length(clicked_sources) > 0) THEN 1 ELSE 0 END), 0) AS training_pairs_ready
                    FROM chat_logs
                    WHERE created_at >= NOW() - (%s * INTERVAL '1 day');
                    """,
                    (days,),
                )
                row = cur.fetchone()
                total_logs = int(row[0] or 0) if row else 0
                thumbs_up = int(row[1] or 0) if row else 0
                thumbs_down = int(row[2] or 0) if row else 0
                fb_total = thumbs_up + thumbs_down
                satisfaction = round((thumbs_up / fb_total) * 100.0, 1) if fb_total > 0 else 0.0

                cur.execute("SELECT COUNT(*) FROM semantic_cache;")
                cache_row = cur.fetchone()
                cache_count = int(cache_row[0] or 0) if cache_row else 0

                cur.execute(
                    """
                    SELECT
                        TO_CHAR(DATE(created_at), 'YYYY-MM-DD') AS day,
                        COUNT(*) AS total,
                        COALESCE(SUM(CASE WHEN feedback = 1 THEN 1 ELSE 0 END), 0) AS thumbs_up,
                        COALESCE(SUM(CASE WHEN feedback = -1 THEN 1 ELSE 0 END), 0) AS thumbs_down,
                        COALESCE(SUM(CASE WHEN is_refusal THEN 1 ELSE 0 END), 0) AS refusal_count,
                        COALESCE(SUM(CASE WHEN is_follow_up THEN 1 ELSE 0 END), 0) AS follow_up_count,
                        ROUND(COALESCE(AVG(latency_ms), 0.0)::numeric, 1) AS avg_latency_ms
                    FROM chat_logs
                    WHERE created_at >= NOW() - (%s * INTERVAL '1 day')
                    GROUP BY DATE(created_at)
                    ORDER BY DATE(created_at) ASC;
                    """,
                    (days,),
                )
                daily_series = [
                    {
                        "date": r[0],
                        "total": int(r[1]),
                        "thumbs_up": int(r[2]),
                        "thumbs_down": int(r[3]),
                        "refusal_count": int(r[4]),
                        "follow_up_count": int(r[5]),
                        "avg_latency_ms": float(r[6] or 0.0),
                    }
                    for r in cur.fetchall()
                ]

                cur.execute(
                    """
                    SELECT failure_category, COUNT(*)
                    FROM chat_logs
                    WHERE created_at >= NOW() - (%s * INTERVAL '1 day')
                      AND failure_category IS NOT NULL
                      AND failure_category != 'NONE'
                    GROUP BY failure_category
                    ORDER BY COUNT(*) DESC;
                    """,
                    (days,),
                )
                failure_breakdown = [
                    {"category": r[0], "count": int(r[1])}
                    for r in cur.fetchall()
                ]

                refusal_cnt = int(row[3] or 0) if row else 0
                followup_cnt = int(row[4] or 0) if row else 0
                cur.execute(
                    """
                    SELECT
                        COALESCE(SUM(CASE WHEN is_quarantined OR is_spam THEN 1 ELSE 0 END), 0) AS blocked_cnt,
                        COALESCE(SUM(CASE WHEN NOT (is_quarantined OR is_spam) AND is_refusal THEN 1 ELSE 0 END), 0) AS refusal_only_cnt,
                        COALESCE(SUM(CASE WHEN NOT (is_quarantined OR is_spam) AND NOT is_refusal AND (is_follow_up OR feedback = -1) THEN 1 ELSE 0 END), 0) AS followup_neg_cnt,
                        COALESCE(SUM(CASE WHEN NOT (is_quarantined OR is_spam) AND NOT is_refusal AND NOT is_follow_up AND COALESCE(feedback, 0) != -1 THEN 1 ELSE 0 END), 0) AS good_cnt
                    FROM chat_logs
                    WHERE created_at >= NOW() - (%s * INTERVAL '1 day');
                    """,
                    (days,),
                )
                rb_row = cur.fetchone()
                blocked_cnt = int(rb_row[0] or 0) if rb_row else 0
                refusal_only_cnt = int(rb_row[1] or 0) if rb_row else 0
                followup_neg_cnt = int(rb_row[2] or 0) if rb_row else 0
                answered_good_cnt = int(rb_row[3] or 0) if rb_row else 0
                request_breakdown = [
                    {"name": "Trả lời đạt", "value": answered_good_cnt, "color": "#10b981"},
                    {"name": "Bot từ chối", "value": refusal_only_cnt, "color": "#f59e0b"},
                    {"name": "Khách hỏi lại / 👎", "value": followup_neg_cnt, "color": "#6366f1"},
                    {"name": "Chặn Spam/Injection", "value": blocked_cnt, "color": "#ef4444"},
                ]

                cur.execute(
                    """
                    SELECT id::text, question_clean, failure_category, is_refusal, is_follow_up,
                           feedback, created_at::text
                    FROM chat_logs
                    WHERE is_spam = FALSE
                      AND is_quarantined = FALSE
                      AND created_at >= NOW() - (%s * INTERVAL '1 day')
                      AND (is_refusal = TRUE OR feedback = -1 OR failure_category != 'NONE')
                    ORDER BY created_at DESC
                    LIMIT 15;
                    """,
                    (days,),
                )
                unanswered_samples = [
                    {
                        "id": u[0],
                        "question": u[1],
                        "failure_category": u[2],
                        "is_refusal": bool(u[3]),
                        "is_follow_up": bool(u[4]),
                        "feedback": u[5],
                        "created_at": u[6],
                    }
                    for u in cur.fetchall()
                ]

                return {
                    "totals": {
                        "total_logs": total_logs,
                        "thumbs_up": thumbs_up,
                        "thumbs_down": thumbs_down,
                        "refusal_count": refusal_cnt,
                        "follow_up_count": followup_cnt,
                        "quarantined_count": int(row[5] or 0) if row else 0,
                        "spam_count": int(row[6] or 0) if row else 0,
                        "avg_latency_ms": round(float(row[7] or 0.0), 1) if row else 0.0,
                        "satisfaction_rate": satisfaction,
                        "semantic_cache_count": cache_count,
                        "training_pairs_ready": int(row[8] or 0) if row else 0,
                    },
                    "daily_series": daily_series,
                    "failure_breakdown": failure_breakdown,
                    "request_breakdown": request_breakdown,
                    "unanswered_samples": unanswered_samples,
                }
        except Exception as e:
            logger.warning("Could not compute analytics summary: %s", e)
            return empty

    def query_chat_logs(
        self,
        limit: int = 50,
        feedback: Optional[int] = None,
        failure_category: Optional[str] = None,
        only_weak: bool = False,
        only_quarantined: bool = False,
        search: Optional[str] = None,
    ) -> List[Dict[str, Any]]:
        """Truy vấn danh sách chat_logs đã ẩn danh cho bảng kiểm duyệt."""
        try:
            conn = self._get_conn()
            clauses = ["1=1"]
            params: List[Any] = []
            if feedback in (1, -1):
                clauses.append("feedback = %s")
                params.append(feedback)
            if failure_category and failure_category != "ALL":
                clauses.append("failure_category = %s")
                params.append(failure_category)
            if only_weak:
                clauses.append("(feedback = -1 OR is_refusal = TRUE OR is_follow_up = TRUE)")
            if only_quarantined:
                clauses.append("is_quarantined = TRUE")
            if search and search.strip():
                clauses.append("(question_clean ILIKE %s OR answer ILIKE %s)")
                like_q = f"%{search.strip()}%"
                params.extend([like_q, like_q])

            params.append(max(1, min(limit, 200)))
            sql = f"""
                SELECT id::text, question_clean, answer, feedback, is_refusal,
                       is_follow_up, is_quarantined, is_spam, failure_category,
                       retrieval_scores, clicked_sources, latency_ms, created_at::text
                FROM chat_logs
                WHERE {' AND '.join(clauses)}
                ORDER BY created_at DESC
                LIMIT %s;
            """
            with conn.cursor() as cur:
                cur.execute(sql, tuple(params))
                rows = cur.fetchall()
            return [
                {
                    "id": r[0],
                    "question_clean": r[1],
                    "answer": r[2],
                    "feedback": r[3],
                    "is_refusal": bool(r[4]),
                    "is_follow_up": bool(r[5]),
                    "is_quarantined": bool(r[6]),
                    "is_spam": bool(r[7]),
                    "failure_category": r[8],
                    "retrieval_scores": r[9] if isinstance(r[9], list) else json.loads(r[9] or "[]"),
                    "clicked_sources": r[10] if isinstance(r[10], list) else json.loads(r[10] or "[]"),
                    "latency_ms": float(r[11] or 0.0),
                    "created_at": r[12],
                }
                for r in rows
            ]
        except Exception as e:
            logger.warning("Could not query chat_logs: %s", e)
            return []

    def list_semantic_cache(self, limit: int = 50) -> List[Dict[str, Any]]:
        """Liệt kê các cặp FAQ đã lưu trong semantic_cache."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT id, query_text, response_json, created_at::text
                    FROM semantic_cache
                    ORDER BY created_at DESC
                    LIMIT %s;
                    """,
                    (max(1, min(limit, 200)),),
                )
                rows = cur.fetchall()
            items = []
            for r in rows:
                resp = r[2] if isinstance(r[2], dict) else json.loads(r[2] or "{}")
                items.append({
                    "id": int(r[0]),
                    "query_text": r[1],
                    "answer": resp.get("answer", ""),
                    "sources": resp.get("sources", []),
                    "created_at": r[3],
                })
            return items
        except Exception as e:
            logger.warning("Could not list semantic_cache: %s", e)
            return []

    def delete_semantic_cache_item(self, cache_id: int) -> bool:
        """Xóa một mục khỏi semantic_cache khi tài liệu thay đổi."""
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute("DELETE FROM semantic_cache WHERE id = %s;", (cache_id,))
                return cur.rowcount > 0
        except Exception as e:
            logger.warning("Could not delete semantic_cache %s: %s", cache_id, e)
            return False

    # ------------------------------------------------------------------
    # Kiểm soát chi tiêu do người dùng giám sát (AI Budget Guardrails)
    # ------------------------------------------------------------------

    def get_spending_control(self, user_id: str) -> Dict[str, Any]:
        """Lấy cấu hình ngân sách & ngưỡng cảnh báo chi tiêu của người dùng."""
        default_ctrl: Dict[str, Any] = {
            "monthly_budget_vnd": 0,
            "daily_transfer_warn_vnd": 0,
            "category_limits": {},
            "require_confirm_above_vnd": 0,
            "is_enabled": False,
            "updated_at": None,
        }
        if not user_id:
            return default_ctrl
        u_hash = hash_user_id(user_id)
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    SELECT monthly_budget_vnd, daily_transfer_warn_vnd,
                           category_limits_json, require_confirm_above_vnd,
                           is_enabled, updated_at::text
                    FROM user_spending_controls
                    WHERE user_id_hash = %s;
                    """,
                    (u_hash,),
                )
                row = cur.fetchone()
            if not row:
                return dict(self._spending_controls_mem.get(u_hash, default_ctrl))
            cats = row[2] if isinstance(row[2], dict) else json.loads(row[2] or "{}")
            return {
                "monthly_budget_vnd": int(row[0] or 0),
                "daily_transfer_warn_vnd": int(row[1] or 0),
                "category_limits": {str(k): int(v) for k, v in cats.items()},
                "require_confirm_above_vnd": int(row[3] or 0),
                "is_enabled": bool(row[4]),
                "updated_at": row[5],
            }
        except Exception as e:
            logger.warning("Could not read user_spending_controls (%s), using memory fallback.", e)
            return dict(self._spending_controls_mem.get(u_hash, default_ctrl))

    def upsert_spending_control(
        self,
        user_id: str,
        *,
        monthly_budget_vnd: Optional[int] = None,
        daily_transfer_warn_vnd: Optional[int] = None,
        category_limits: Optional[Dict[str, int]] = None,
        require_confirm_above_vnd: Optional[int] = None,
        is_enabled: Optional[bool] = None,
    ) -> Dict[str, Any]:
        """Cập nhật cấu hình giám sát chi tiêu (chỉ áp dụng khi user yêu cầu)."""
        if not user_id:
            return {"error": "Chưa đăng nhập"}
        current = self.get_spending_control(user_id)
        merged_cats = dict(current.get("category_limits") or {})
        if category_limits:
            for k, v in category_limits.items():
                if v is not None:
                    merged_cats[str(k)] = max(0, int(v))

        next_monthly = int(monthly_budget_vnd) if monthly_budget_vnd is not None else int(current.get("monthly_budget_vnd", 0))
        next_daily = int(daily_transfer_warn_vnd) if daily_transfer_warn_vnd is not None else int(current.get("daily_transfer_warn_vnd", 0))
        next_confirm = int(require_confirm_above_vnd) if require_confirm_above_vnd is not None else int(current.get("require_confirm_above_vnd", 0))
        next_enabled = bool(is_enabled) if is_enabled is not None else True

        result = {
            "monthly_budget_vnd": max(0, next_monthly),
            "daily_transfer_warn_vnd": max(0, next_daily),
            "category_limits": merged_cats,
            "require_confirm_above_vnd": max(0, next_confirm),
            "is_enabled": next_enabled,
            "updated_at": datetime.now(timezone.utc).isoformat(),
        }
        u_hash = hash_user_id(user_id)
        self._spending_controls_mem[u_hash] = result
        try:
            conn = self._get_conn()
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO user_spending_controls (
                        user_id_hash, monthly_budget_vnd, daily_transfer_warn_vnd,
                        category_limits_json, require_confirm_above_vnd, is_enabled, updated_at
                    )
                    VALUES (%s, %s, %s, %s::jsonb, %s, %s, NOW())
                    ON CONFLICT (user_id_hash) DO UPDATE SET
                        monthly_budget_vnd = EXCLUDED.monthly_budget_vnd,
                        daily_transfer_warn_vnd = EXCLUDED.daily_transfer_warn_vnd,
                        category_limits_json = EXCLUDED.category_limits_json,
                        require_confirm_above_vnd = EXCLUDED.require_confirm_above_vnd,
                        is_enabled = EXCLUDED.is_enabled,
                        updated_at = NOW();
                    """,
                    (
                        u_hash,
                        result["monthly_budget_vnd"],
                        result["daily_transfer_warn_vnd"],
                        json.dumps(result["category_limits"], ensure_ascii=False),
                        result["require_confirm_above_vnd"],
                        result["is_enabled"],
                    ),
                )
        except Exception as e:
            logger.warning("Could not persist user_spending_controls (%s), kept in memory.", e)
        return result
