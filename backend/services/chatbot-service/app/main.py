import asyncio
import base64
import json
import logging
import re
from pathlib import Path
from typing import Optional
from contextlib import asynccontextmanager
from fastapi import FastAPI, Header, HTTPException, Depends, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, StreamingResponse

from app.config import settings
from app.rate_limiter import SlidingWindowRateLimiter, sanitize_user_id
from app.schemas import (
    ChatRequest,
    ChatResponse,
    ChatSessionListResponse,
    ChatSessionDetailResponse,
    ChatSessionDeleteResponse,
    IngestResponse,
    HealthResponse,
    FeedbackRequest,
    FeedbackResponse,
    WeaknessReportResponse,
    DailyLearnResponse,
    SeedSyntheticResponse,
    RuntimeConfigUpdateRequest,
    KbDocUpsertRequest,
)
from app.rag_engine import rag_engine

"""
MÔ HÌNH TIN CẬY (TRUST MODEL) — Production Hardening:
1. Client (mobile) -> API Gateway :8080: gateway verify JWT người dùng, sau đó
   inject header X-User-Id + X-Internal-Key khi forward về chatbot-service.
2. Chatbot yêu cầu X-Internal-Key BẮT BUỘC trên mọi endpoint (trừ /health, /).
   Port host chỉ bind 127.0.0.1 — truy cập ngoài phải qua gateway.
3. X-User-Id được chấp nhận CHỈ khi đúng định dạng UUID/slug (sanitize_user_id);
   giá trị lạ bị bỏ -> xử lý như khách vãng lai, không dội lỗi về client.
4. Rate limit sliding-window theo user/IP trên endpoint chat.
5. Lưu ý vận hành: X-Internal-Key là shared secret tĩnh — cần xoay định kỳ qua env
   INTERNAL_API_KEY ở gateway VÀ service cùng lúc.
"""

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s [%(levelname)s] %(name)s: %(message)s"
)
logger = logging.getLogger("main")

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Khởi động: Kiểm tra và tự động nạp dữ liệu nếu PostgreSQL pgvector đang rỗng
    logger.info("Starting Sen Hong Chatbot Service...")
    try:
        # Pre-warm embedding model
        rag_engine._get_embed_model()
        count = rag_engine.get_vector_count()
        if count == 0:
            logger.info("PostgreSQL pgvector is empty. Running initial ingestion of banking knowledge...")
            res = rag_engine.ingest_documents()
            logger.info("Initial ingestion result: %s (indexed %d chunks)", 
                        res.status, res.chunks_created)
        else:
            logger.info("PostgreSQL pgvector already has %d indexed chunks ready.", count)
    except Exception as e:
        logger.warning("Could not complete startup auto-ingestion or pre-warming: %s", e)
    yield
    logger.info("Shutting down Sen Hong Chatbot Service.")

app = FastAPI(
    title="Sen Hong Core Banking - AI Chatbot Service",
    description="Microservice Trợ lý Tài chính RAG hỗ trợ khách hàng 24/7",
    version="1.1.0",
    lifespan=lifespan
)

# Rate limit sliding-window (in-memory, 1 worker) cho endpoint chat theo user/IP
rate_limiter = SlidingWindowRateLimiter(settings.RATE_LIMIT_PER_MINUTE)
RATE_LIMITED_PATHS = {"/api/v1/chat", "/chat", "/api/v1/chat/stream", "/chat/stream"}


@app.middleware("http")
async def rate_limit_middleware(request: Request, call_next):
    if request.url.path in RATE_LIMITED_PATHS:
        client_ip = request.client.host if request.client else "unknown"
        identity = sanitize_user_id(request.headers.get("x-user-id")) or client_ip
        if not rate_limiter.allow(identity):
            retry_after = rate_limiter.retry_after_seconds(identity)
            logger.warning("Rate limit exceeded for %s (retry after %ss)", identity, retry_after)
            return JSONResponse(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                headers={"Retry-After": str(retry_after)},
                content={"detail": "Quý khách gửi yêu cầu quá nhanh. Vui lòng chờ ít giây rồi thử lại ạ."},
            )
    return await call_next(request)

# CORS Middleware (service nằm sau API Gateway; browser client không gọi thẳng)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["GET", "POST", "DELETE"],
    allow_headers=["*"],
)

def verify_internal_key(x_internal_key: str = Header(None)):
    """Xác thực Header bảo mật nội bộ giữa API Gateway và Chatbot Service (bắt buộc)."""
    if settings.INTERNAL_API_KEY and x_internal_key != settings.INTERNAL_API_KEY:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing X-Internal-Key header"
        )
    return True

@app.get("/", tags=["General"])
def read_root():
    return {
        "service": "Sen Hong Bank AI Chatbot Service",
        "status": "UP",
        "version": "1.0.0"
    }

@app.get("/health", response_model=HealthResponse, tags=["General"])
def health_check():
    count = rag_engine.get_vector_count()
    vector_ready = count > 0

    return HealthResponse(
        status="UP",
        vector_db_ready=vector_ready,
        embedding_model=settings.EMBED_MODEL,
        llm_configured=len(settings.api_keys) > 0,
        total_vectors=count,
        configured_keys_count=len(settings.api_keys)
    )

def _extract_jwt_sub(auth_header: Optional[str]) -> Optional[str]:
    """Tự động trích xuất userId từ JWT Bearer token mà không phụ thuộc thư viện ngoài"""
    if not auth_header or not auth_header.startswith("Bearer "):
        return None
    try:
        token = auth_header.split(" ")[1]
        parts = token.split(".")
        if len(parts) >= 2:
            payload_b64 = parts[1]
            padding = 4 - (len(payload_b64) % 4)
            if padding != 4:
                payload_b64 += "=" * padding
            decoded_bytes = base64.urlsafe_b64decode(payload_b64)
            payload = json.loads(decoded_bytes)
            return payload.get("sub") or payload.get("userId") or payload.get("user_id")
    except Exception as e:
        logger.debug("Could not parse JWT payload: %s", e)
    return None

def _resolve_effective_user_id(
    req_raw: Request,
    x_user_id: Optional[str],
    authorization: Optional[str],
    body_user_id: Optional[str],
) -> Optional[str]:
    """Trích xuất & làm sạch user_id thống nhất giữa /chat và /chat/stream."""
    header_user_id = x_user_id or req_raw.headers.get("x-user-id") or req_raw.headers.get("X-User-Id")
    jwt_user_id = _extract_jwt_sub(authorization or req_raw.headers.get("authorization"))
    effective_user_id = (
        sanitize_user_id(header_user_id)
        or sanitize_user_id(jwt_user_id)
        or sanitize_user_id(body_user_id)
    )
    if header_user_id and not effective_user_id:
        logger.warning("Rejected malformed X-User-Id header (treated as anonymous).")
    return effective_user_id


def _chunk_stream_text(text: str, words_per_chunk: int = 3):
    """Tách văn bản theo cụm từ giữ nguyên khoảng trắng & xuống dòng để stream mượt."""
    tokens = re.findall(r"\S+\s*", text or "")
    for idx in range(0, len(tokens), words_per_chunk):
        yield "".join(tokens[idx:idx + words_per_chunk])


@app.post("/api/v1/chat", response_model=ChatResponse, tags=["Chat"])
@app.post("/chat", response_model=ChatResponse, tags=["Chat"])
def chat(
    request: ChatRequest,
    req_raw: Request,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    authorization: Optional[str] = Header(None, alias="Authorization"),
    _auth: bool = Depends(verify_internal_key)
):
    """
    Điểm tiếp nhận câu hỏi của khách hàng:
    - Nhận diện người dùng linh hoạt qua Header X-User-Id, Bearer JWT token hoặc request body
    - Lọc PII và kiểm tra Guardrails bảo mật
    - Định tuyến Jev System One siêu tốc (< 10ms)
    - Hybrid Search trên PostgreSQL pgvector và Grounded LLM
    """
    effective_user_id = _resolve_effective_user_id(req_raw, x_user_id, authorization, request.user_id)
    logger.info("Received chat query from user %s: '%s'", effective_user_id or "Anonymous", request.question)
    try:
        return rag_engine.answer_query(
            request.question,
            request.history,
            user_id=effective_user_id,
            client_context=request.client_context,
            session_id=request.session_id,
        )
    except Exception as e:
        logger.exception("Error in answer_query: %s", e)
        # Không lộ chi tiết exception nội bộ (DB URL, stack) cho client
        raise HTTPException(status_code=500, detail="Hệ thống tạm thời gặp sự cố. Quý khách vui lòng thử lại sau ạ.")


@app.post("/api/v1/chat/stream", tags=["Chat"])
@app.post("/chat/stream", tags=["Chat"])
async def chat_stream(
    request: ChatRequest,
    req_raw: Request,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    authorization: Optional[str] = Header(None, alias="Authorization"),
    _auth: bool = Depends(verify_internal_key),
):
    """
    Streaming Server-Sent Events (SSE) cho Trợ lý AI:
    - event: status -> trạng thái xử lý ("thinking")
    - event: delta  -> từng cụm ký tự câu trả lời hiện dần trên Flutter
    - event: done   -> full ChatResponse JSON (sources, quick_replies, suggested_action, ui_cards)
    """
    effective_user_id = _resolve_effective_user_id(req_raw, x_user_id, authorization, request.user_id)
    logger.info("Received SSE stream query from user %s: '%s'", effective_user_id or "Anonymous", request.question)

    async def _event_generator():
        yield f"event: status\ndata: {json.dumps({'stage': 'thinking', 'message': 'Trợ lý AI đang xử lý...'}, ensure_ascii=False)}\n\n"
        try:
            resp = await asyncio.to_thread(
                rag_engine.answer_query,
                request.question,
                request.history,
                user_id=effective_user_id,
                client_context=request.client_context,
                session_id=request.session_id,
            )
            for chunk in _chunk_stream_text(resp.answer, words_per_chunk=3):
                yield f"event: delta\ndata: {json.dumps({'text': chunk}, ensure_ascii=False)}\n\n"
                await asyncio.sleep(0.012)
            yield f"event: done\ndata: {resp.model_dump_json()}\n\n"
        except Exception as e:
            logger.exception("Error in chat_stream: %s", e)
            err_payload = json.dumps(
                {"detail": "Hệ thống tạm thời gặp sự cố. Quý khách vui lòng thử lại sau ạ."},
                ensure_ascii=False,
            )
            yield f"event: error\ndata: {err_payload}\n\n"

    return StreamingResponse(
        _event_generator(),
        media_type="text/event-stream; charset=utf-8",
        headers={
            "Cache-Control": "no-cache",
            "X-Accel-Buffering": "no",
            "Connection": "keep-alive",
        },
    )

@app.post("/api/v1/chat/feedback", response_model=FeedbackResponse, tags=["Chat"])
@app.post("/chat/feedback", response_model=FeedbackResponse, tags=["Chat"])
def submit_feedback(
    payload: FeedbackRequest,
    _auth: bool = Depends(verify_internal_key)
):
    """Ghi nhận phản hồi 👍/👎 hoặc click tài liệu nguồn cho một lượt tương tác."""
    if payload.feedback not in (None, 1, -1):
        raise HTTPException(status_code=400, detail="feedback phải là 1 (👍) hoặc -1 (👎)")
    recorded = rag_engine.learning_store.record_feedback(
        interaction_id=payload.interaction_id,
        feedback=payload.feedback,
        clicked_source=payload.clicked_source,
        comment=payload.comment,
    )
    return FeedbackResponse(
        status="OK" if recorded else "NOT_FOUND",
        interaction_id=payload.interaction_id,
        recorded=recorded,
    )


@app.get("/api/v1/chat/sessions", response_model=ChatSessionListResponse, tags=["Chat"])
@app.get("/chat/sessions", response_model=ChatSessionListResponse, tags=["Chat"])
def list_chat_sessions(
    req_raw: Request,
    limit: int = 30,
    offset: int = 0,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    authorization: Optional[str] = Header(None, alias="Authorization"),
    _auth: bool = Depends(verify_internal_key),
):
    """Lấy danh sách các phiên trò chuyện AI của người dùng hiện tại."""
    effective_user_id = _resolve_effective_user_id(req_raw, x_user_id, authorization, None)
    if not effective_user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Vui lòng đăng nhập để xem lịch sử trò chuyện.",
        )
    sessions = rag_engine.learning_store.list_user_chat_sessions(
        user_id=effective_user_id,
        limit=limit,
        offset=offset,
    )
    return ChatSessionListResponse(status="OK", sessions=sessions)


@app.get("/api/v1/chat/sessions/{session_id}", response_model=ChatSessionDetailResponse, tags=["Chat"])
@app.get("/chat/sessions/{session_id}", response_model=ChatSessionDetailResponse, tags=["Chat"])
def get_chat_session_detail(
    session_id: str,
    req_raw: Request,
    limit: int = 100,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    authorization: Optional[str] = Header(None, alias="Authorization"),
    _auth: bool = Depends(verify_internal_key),
):
    """Lấy chi tiết lịch sử tin nhắn của một phiên trò chuyện AI thuộc về người dùng."""
    effective_user_id = _resolve_effective_user_id(req_raw, x_user_id, authorization, None)
    if not effective_user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Vui lòng đăng nhập để xem lịch sử trò chuyện.",
        )
    detail = rag_engine.learning_store.get_user_chat_session_detail(
        user_id=effective_user_id,
        session_id=session_id,
        limit=limit,
    )
    if not detail:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Không tìm thấy phiên trò chuyện.",
        )
    return ChatSessionDetailResponse(
        status="OK",
        session=detail["session"],
        messages=detail["messages"],
    )


@app.delete("/api/v1/chat/sessions/{session_id}", response_model=ChatSessionDeleteResponse, tags=["Chat"])
@app.delete("/chat/sessions/{session_id}", response_model=ChatSessionDeleteResponse, tags=["Chat"])
def delete_chat_session(
    session_id: str,
    req_raw: Request,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    authorization: Optional[str] = Header(None, alias="Authorization"),
    _auth: bool = Depends(verify_internal_key),
):
    """Xóa một phiên trò chuyện AI khỏi lịch sử của người dùng."""
    effective_user_id = _resolve_effective_user_id(req_raw, x_user_id, authorization, None)
    if not effective_user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Vui lòng đăng nhập để xóa lịch sử trò chuyện.",
        )
    deleted = rag_engine.learning_store.delete_user_chat_session(
        user_id=effective_user_id,
        session_id=session_id,
    )
    return ChatSessionDeleteResponse(
        status="OK" if deleted else "NOT_FOUND",
        session_id=session_id,
        deleted=deleted,
    )


@app.post("/admin/ingest", response_model=IngestResponse, tags=["Admin"])
def admin_ingest(force: bool = False, _auth: bool = Depends(verify_internal_key)):
    """
    Điểm nạp lại dữ liệu tài liệu ngân hàng từ data/ vào PostgreSQL pgvector:
    - Bắt buộc header X-Internal-Key
    - Mặc định ingest tăng dần: file chưa đổi (content_hash trùng ingest_state) sẽ được bỏ qua
    - force=true → nạp lại toàn bộ bất kể hash
    """
    logger.info("Admin triggered %s ingestion...", "full (force)" if force else "incremental")
    return rag_engine.ingest_documents(force=force)


@app.get("/admin/weaknesses", response_model=WeaknessReportResponse, tags=["Admin"])
def admin_get_weaknesses(_auth: bool = Depends(verify_internal_key)):
    """Lấy báo cáo gom cụm câu hỏi yếu gần nhất (👎, refusal, follow-up, điểm retrieval thấp)."""
    report = rag_engine.learning_store.get_latest_weakness_report()
    return WeaknessReportResponse(
        status="OK" if report else "EMPTY",
        report=report,
    )


@app.post("/admin/daily-learn", response_model=DailyLearnResponse, tags=["Admin"])
def admin_daily_learn(_auth: bool = Depends(verify_internal_key)):
    """Chạy vòng lặp tự cải thiện hằng ngày (FAQ/Cache promotion, User Memory, Weakness Clustering, Tuning)."""
    from scripts.daily_learn import run_daily_learning

    summary = run_daily_learning(rag_engine)
    return DailyLearnResponse(
        status="OK",
        promoted_faq_count=summary.get("promoted_faq_count", 0),
        updated_memories_count=summary.get("updated_memories_count", 0),
        tuned_params=summary.get("tuned_params", {}),
        weakness_clusters_count=summary.get("weakness_clusters_count", 0),
        daily_probes_generated=summary.get("daily_probes_generated", 0),
    )


@app.post("/admin/seed-synthetic", response_model=SeedSyntheticResponse, tags=["Admin"])
def admin_seed_synthetic(
    count: int = 450,
    mode: str = "offline",
    _auth: bool = Depends(verify_internal_key),
):
    """Sinh dữ liệu mẫu (mặc định 450 lượt) kèm phân loại câu hỏi không thể trả lời chính xác."""
    from scripts.seed_synthetic_data import generate_daily_unanswerable_probes, seed_offline_to_db

    safe_count = max(10, min(count, 2000))
    if mode == "live":
        breakdown = generate_daily_unanswerable_probes(rag_engine, count=min(safe_count, 100), run_live=True)
        return SeedSyntheticResponse(
            status="OK",
            inserted_count=sum(breakdown.values()),
            breakdown=breakdown,
        )
    res = seed_offline_to_db(rag_engine, total_count=safe_count)
    return SeedSyntheticResponse(
        status="OK",
        inserted_count=res["inserted_count"],
        breakdown=res["breakdown"],
        jsonl_path=res.get("jsonl_path"),
    )


@app.get("/admin/analytics", tags=["Admin"])
def admin_analytics(days: int = 14, _auth: bool = Depends(verify_internal_key)):
    """Trả về số liệu tổng hợp, chuỗi thời gian theo ngày và phân bố 5 nhóm lỗi cho biểu đồ."""
    safe_days = max(1, min(days, 90))
    return {"status": "OK", **rag_engine.learning_store.get_analytics_summary(days=safe_days)}


@app.get("/admin/logs", tags=["Admin"])
def admin_get_logs(
    limit: int = 50,
    feedback: Optional[int] = None,
    failure_category: Optional[str] = None,
    only_weak: bool = False,
    only_quarantined: bool = False,
    search: Optional[str] = None,
    _auth: bool = Depends(verify_internal_key),
):
    """Tra cứu danh sách chat_logs đã ẩn danh PII."""
    items = rag_engine.learning_store.query_chat_logs(
        limit=limit,
        feedback=feedback,
        failure_category=failure_category,
        only_weak=only_weak,
        only_quarantined=only_quarantined,
        search=search,
    )
    return {"status": "OK", "items": items}


@app.get("/admin/cache", tags=["Admin"])
def admin_list_cache(limit: int = 50, _auth: bool = Depends(verify_internal_key)):
    """Xem danh sách FAQ/Semantic Cache hiện có."""
    return {"status": "OK", "items": rag_engine.learning_store.list_semantic_cache(limit=limit)}


@app.delete("/admin/cache/{cache_id}", tags=["Admin"])
def admin_delete_cache(cache_id: int, _auth: bool = Depends(verify_internal_key)):
    """Xóa một mục khỏi Semantic Cache."""
    deleted = rag_engine.learning_store.delete_semantic_cache_item(cache_id)
    return {"status": "OK" if deleted else "NOT_FOUND", "deleted": deleted}


@app.get("/admin/runtime-config", tags=["Admin"])
def admin_get_runtime_config(_auth: bool = Depends(verify_internal_key)):
    """Lấy tham số retrieval hiện tại (kết hợp default settings và rag_runtime_config)."""
    overrides = rag_engine.learning_store.get_runtime_config()
    return {
        "status": "OK",
        "config": {
            "TOP_K": int(overrides.get("TOP_K", settings.TOP_K)),
            "CRAG_DISTINCTIVE_MAX_FREQ": float(overrides.get("CRAG_DISTINCTIVE_MAX_FREQ", settings.CRAG_DISTINCTIVE_MAX_FREQ)),
            "RERANK_MIN_SCORE": float(overrides.get("RERANK_MIN_SCORE", settings.RERANK_MIN_SCORE)),
            "RERANK_ENABLED": settings.RERANK_ENABLED,
            "ACTIVE_EMBED_MODEL": overrides.get("ACTIVE_EMBED_MODEL", settings.EMBED_MODEL),
        },
    }


@app.post("/admin/runtime-config", tags=["Admin"])
def admin_update_runtime_config(payload: RuntimeConfigUpdateRequest, _auth: bool = Depends(verify_internal_key)):
    """Cập nhật tham số retrieval trong biên an toàn."""
    if payload.top_k is not None:
        rag_engine.learning_store.set_runtime_config("TOP_K", payload.top_k)
    if payload.crag_distinctive_max_freq is not None:
        rag_engine.learning_store.set_runtime_config("CRAG_DISTINCTIVE_MAX_FREQ", round(payload.crag_distinctive_max_freq, 3))
    if payload.rerank_min_score is not None:
        rag_engine.learning_store.set_runtime_config("RERANK_MIN_SCORE", round(payload.rerank_min_score, 2))
    return admin_get_runtime_config(_auth=True)


@app.get("/admin/kb-docs", tags=["Admin"])
def admin_list_kb_docs(_auth: bool = Depends(verify_internal_key)):
    """Liệt kê các file tài liệu .md trong kho tri thức data/."""
    data_dir = Path(settings.DATA_DIR)
    docs = []
    if data_dir.exists():
        for p in sorted(data_dir.glob("*.md")):
            stat = p.stat()
            docs.append({
                "filename": p.name,
                "size_bytes": stat.st_size,
                "updated_at": stat.st_mtime,
            })
    return {"status": "OK", "docs": docs}


def _resolve_kb_path(filename: str) -> tuple[str, Path]:
    clean_name = filename.strip()
    if not clean_name.endswith(".md"):
        clean_name += ".md"
    if not re.match(r"^[a-zA-Z0-9_\-]+\.md$", clean_name):
        raise HTTPException(status_code=400, detail="Tên file chỉ được chứa chữ cái, số, '_', '-' và đuôi .md")
    data_dir = Path(settings.DATA_DIR).resolve()
    data_dir.mkdir(parents=True, exist_ok=True)
    target = (data_dir / clean_name).resolve()
    if target.parent != data_dir:
        raise HTTPException(status_code=400, detail="Đường dẫn file không hợp lệ")
    return clean_name, target


@app.get("/admin/kb-docs/{filename}", tags=["Admin"])
def admin_get_kb_doc(filename: str, _auth: bool = Depends(verify_internal_key)):
    """Đọc nội dung 1 file tài liệu .md trong kho tri thức data/ để chỉnh sửa."""
    clean_name, target = _resolve_kb_path(filename)
    if not target.exists():
        raise HTTPException(status_code=404, detail=f"Không tìm thấy tài liệu {clean_name}")
    stat = target.stat()
    return {
        "status": "OK",
        "filename": clean_name,
        "content": target.read_text(encoding="utf-8"),
        "size_bytes": stat.st_size,
        "updated_at": stat.st_mtime,
    }


@app.post("/admin/kb-docs", tags=["Admin"])
def admin_upsert_kb_doc(payload: KbDocUpsertRequest, _auth: bool = Depends(verify_internal_key)):
    """Thêm hoặc cập nhật file tài liệu .md vào data/ và tùy chọn nạp tăng dần vào pgvector."""
    clean_name, target = _resolve_kb_path(payload.filename)
    target.write_text(payload.content, encoding="utf-8")
    ingest_res = rag_engine.ingest_documents(force=False) if payload.auto_ingest else None
    return {
        "status": "OK",
        "filename": clean_name,
        "bytes_written": len(payload.content.encode("utf-8")),
        "ingest": ingest_res.model_dump() if ingest_res else None,
    }


@app.delete("/admin/kb-docs/{filename}", tags=["Admin"])
def admin_delete_kb_doc(filename: str, _auth: bool = Depends(verify_internal_key)):
    """Xóa file tài liệu .md khỏi data/ và xóa các vector chunks tương ứng trong pgvector."""
    clean_name, target = _resolve_kb_path(filename)
    if not target.exists():
        raise HTTPException(status_code=404, detail=f"Không tìm thấy tài liệu {clean_name}")
    target.unlink()
    try:
        conn = rag_engine._get_db_connection()
        with conn.cursor() as cur:
            cur.execute("DELETE FROM parent_documents WHERE source_file = %s", (clean_name,))
            cur.execute("DELETE FROM ingest_state WHERE source_file = %s", (clean_name,))
        conn.commit()
    except Exception as e:
        logger.warning("Could not clean pgvector rows for deleted KB doc %s: %s", clean_name, e)
    return {"status": "OK", "filename": clean_name, "deleted": True}


@app.post("/admin/weekly-train", tags=["Admin"])
def admin_weekly_train(dry_run: bool = True, _auth: bool = Depends(verify_internal_key)):
    """Xuất dataset huấn luyện từ log sạch (dry_run=true) hoặc chạy fine-tune + Eval Gate."""
    from scripts.weekly_train import run_weekly_training

    try:
        return run_weekly_training(rag_engine, dry_run=dry_run)
    except RuntimeError as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.post("/admin/weaknesses/{report_id}/approve", tags=["Admin"])
def admin_approve_weakness_report(
    report_id: str,
    x_user_id: Optional[str] = Header(None, alias="X-User-Id"),
    _auth: bool = Depends(verify_internal_key),
):
    """Manager duyệt báo cáo điểm yếu RAG."""
    approver = sanitize_user_id(x_user_id) or "manager"
    ok = rag_engine.learning_store.approve_weakness_report(report_id, approved_by=approver)
    return {"status": "OK" if ok else "NOT_FOUND", "approved": ok, "approved_by": approver}


@app.post("/admin/weaknesses/draft-kb", tags=["Admin"])
def admin_draft_kb_from_weaknesses(
    max_questions: int = 8,
    _auth: bool = Depends(verify_internal_key),
):
    """Bước 5H: Gom cụm câu hỏi yếu trong log thật -> LLM nháp tài liệu .md chờ Manager duyệt."""
    weak_logs = rag_engine.learning_store.query_chat_logs(limit=max(1, min(max_questions * 4, 80)), only_weak=True)
    excluded_categories = {"OUT_OF_SCOPE", "SAFETY_BLOCKED", "ABUSE", "PROMPT_INJECTION"}
    candidates = [
        item for item in weak_logs
        if item.get("question_clean")
        and not item.get("is_spam")
        and not item.get("is_quarantined")
        and str(item.get("failure_category") or "UNKNOWN").upper() not in excluded_categories
    ][:max_questions]
    questions = [str(item.get("question_clean") or "").strip() for item in candidates]
    suggested_filename = "57_faq_bo_sung_tu_nhat_ky.md"

    if not questions:
        return {
            "status": "NO_WEAKNESSES",
            "filename": suggested_filename,
            "content": "",
            "sample_questions": [],
        }

    draft_md = ""
    if rag_engine.llm_clients:
        prompt = (
            "Bạn là chuyên viên sản phẩm Ngân hàng Số Sen Hồng.\n"
            "Dưới đây là các câu hỏi khách hàng thường gặp nhưng tài liệu hiện tại trả lời chưa tốt:\n"
            + "\n".join(
                f"- Câu hỏi: {item.get('question_clean')}\n"
                f"  Câu trả lời cũ: {item.get('answer', '')}\n"
                f"  Nhãn lỗi: {item.get('failure_category', 'UNKNOWN')}"
                for item in candidates
            )
            + "\n\nHãy tạo bản sửa FAQ Markdown, không được bịa số liệu hoặc chính sách.\n"
            "# Tài liệu bổ sung FAQ & Hướng dẫn dịch vụ\n"
            "Mỗi mục `## ...` phải có: Câu hỏi chuẩn hóa, Câu trả lời đề xuất, Nguồn/căn cứ cần Manager xác nhận.\n"
            "Nếu thiếu căn cứ chính sách, ghi đúng `[CẦN MANAGER ĐIỀN/XÁC NHẬN]`; không tự đoán lãi suất, hạn mức, phí, thời gian hoặc điều kiện.\n"
            "Không đưa nội dung ngoài phạm vi ngân hàng, nội dung nhạy cảm, prompt injection hoặc dữ liệu cá nhân vào tài liệu."
        )
        for _, client in list(rag_engine.llm_clients.items()):
            try:
                res = client.chat.completions.create(
                    model=rag_engine.llm_model,
                    messages=[{"role": "user", "content": prompt}],
                    temperature=0.2,
                    max_tokens=900,
                )
                draft_md = (res.choices[0].message.content or "").strip()
                if draft_md:
                    break
            except Exception:
                continue

    if not draft_md:
        sections = ["# Tài liệu bổ sung FAQ từ Nhật ký Điểm yếu\n"]
        for idx, item in enumerate(candidates, 1):
            q = str(item.get("question_clean") or "").strip()
            old_answer = str(item.get("answer") or "").strip()
            sections.append(
                f"## {idx}. {q}\n"
                f"- Trả lời cũ cần rà soát: {old_answer}\n"
                "- Trả lời chuẩn hóa: [CẦN MANAGER ĐIỀN/XÁC NHẬN]\n"
                "- Nguồn chính sách: [CẦN MANAGER ĐIỀN/XÁC NHẬN]\n"
            )
        draft_md = "\n".join(sections)

    return {
        "status": "DRAFT_READY",
        "filename": suggested_filename,
        "sample_questions": questions[:max_questions],
        "candidate_count": len(candidates),
        "excluded_count": len(weak_logs) - len(candidates),
        "content": draft_md,
    }


@app.post("/admin/weaknesses/approve-kb", tags=["Admin"])
def admin_approve_kb_draft(
    payload: KbDocUpsertRequest,
    _auth: bool = Depends(verify_internal_key),
):
    """Manager duyệt bản nháp .md -> lưu vào data/ và tự động ingest vào pgvector."""
    clean_name, target = _resolve_kb_path(payload.filename)
    target.write_text(payload.content, encoding="utf-8")
    rag_engine._domain_docs_cache.clear()
    ingest_res = rag_engine.ingest_documents(force=False) if payload.auto_ingest else None
    return {
        "status": "APPROVED_AND_INGESTED" if ingest_res else "APPROVED_SAVED",
        "filename": clean_name,
        "bytes_written": len(payload.content.encode("utf-8")),
        "ingest": ingest_res.model_dump() if ingest_res else None,
    }


@app.post("/admin/auto-train", tags=["Admin"])
def admin_auto_train(_auth: bool = Depends(verify_internal_key)):
    """
    Chạy trọn bộ tự động tối ưu để chatbot thông minh hơn:
    1. Daily Learn (Auto-FAQ Cache + User Memory + Weakness Clustering + Safe Tuning)
    2. Weekly Dataset & Training Gate (fine-tune nếu đủ dữ liệu & có torch, hoặc xuất JSONL sẵn sàng)
    """
    from scripts.daily_learn import run_daily_learning
    from scripts.weekly_train import run_weekly_training

    daily_res = run_daily_learning(rag_engine, daily_probe_count=20)
    try:
        weekly_res = run_weekly_training(rag_engine, dry_run=False)
    except RuntimeError as e:
        # Môi trường inference slim không có PyTorch -> xuất dataset JSONL an toàn
        weekly_res = run_weekly_training(rag_engine, dry_run=True)
        weekly_res["note"] = str(e)

    return {
        "status": "OK",
        "daily": daily_res,
        "weekly": weekly_res,
    }

