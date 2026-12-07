# Báo Cáo Toàn Diện Hệ Thống RAG Chatbot — Sen Hồng Core Banking

> **Phạm vi kiểm tra:** Toàn bộ mã nguồn, cấu hình hạ tầng, cơ sở tri thức, giao diện Mobile/Web, bộ kiểm thử và dữ liệu đánh giá của hệ thống RAG Chatbot trong repository `core-banking-microservices` (đối chiếu trực tiếp trên codebase tại thời điểm 07/12/2026).

---

## 1. Tổng Quan Điều Hành (Bức Tranh 1 Phút)

Hệ thống **Trợ lý Tài chính AI 24/7 (`chatbot-service`)** của Ngân hàng Số Sen Hồng không phải là một chatbot RAG đơn tuyến (hỏi → tìm vector → gọi LLM) thông thường, mà là một **hệ thống AI đa tầng kết hợp (Multi-Tier Hybrid AI Architecture)** được thiết kế theo 4 nguyên tắc cốt lõi của ngân hàng số:

1. **An toàn trước tiên (Deterministic Security First):** Mọi câu hỏi liên quan đến lộ OTP/PIN/mật khẩu, cảnh báo lừa đảo khẩn cấp hoặc tấn công Prompt Injection đều bị chặn/xử lý ngay ở tầng rule cứng dưới 1ms; PII (số thẻ, CCCD, SĐT, mã giao dịch) được token hóa hai chiều trước khi chạm LLM.
2. **Không rò rỉ dữ liệu cá nhân ra LLM (Zero-LLM Data Leak):** Khi khách hỏi số dư, sao kê, thẻ, sổ tiết kiệm, khoản vay hay nhắc nhở tài chính cá nhân, bộ định tuyến System One (`JevSystemOneGatekeeper`) rẽ nhánh gọi thẳng API nội bộ của 7 microservice Core Banking và tự định dạng câu trả lời — dữ liệu tài chính thật của khách **không bao giờ** bị gửi ra mô hình LLM bên ngoài.
3. **Đúng số liệu, không bịa đặt (Anti-Hallucination & SSOT):** Các phép tính lãi kép, lịch trả nợ dư nợ giảm dần, ngân sách 50/30/20 do code Python (`financial_calculator.py`) tính toán từ bảng lãi suất nguồn chân lý duy nhất (`rate_config.py`); kết quả RAG bị kiểm tra ngược bởi CRAG-lite trước khi sinh câu trả lời và được kiểm chứng từng con số ở tầng Deep Thinking.
4. **Chịu lỗi và Tự học khép kín (Resilient & Self-Improving):** Nếu LLM (Gemini) hết quota hoặc mất mạng, hệ thống tự rơi về tầng trích xuất nội dung không cần LLM (`_extractive_fallback_answer`); mọi tương tác được ẩn danh hóa, phân loại lỗi 6 nhóm, gom cụm điểm yếu bằng embedding và thăng hạng FAQ/tinh chỉnh cấu hình tự động.

### Bảng Thông Số Tổng Hợp Toàn Hệ Thống

| Thành phần | Quy mô / Giá trị thực tế trong codebase | Nguồn tham chiếu |
| :--- | :--- | :--- |
| **Microservice lõi** | `chatbot-service` (Python 3.11 + FastAPI + Uvicorn `:8000`) | [main.py](../../backend/services/chatbot-service/app/main.py) |
| **Số module mã nguồn `app/`** | **21** file Python (tổng **12.600** dòng code trong `app/`) | [rag_engine.py](../../backend/services/chatbot-service/app/rag_engine.py) |
| **Cơ sở dữ liệu Vector** | PostgreSQL 16 + `pgvector` (`postgres-chatbot` `:5438`) — **8 bảng** (4 bảng RAG + 4 bảng Self-Learning) | [docker-compose.yml](../../docker-compose.yml#L143-L165) |
| **Mô hình Embedding** | `intfloat/multilingual-e5-small` (384 chiều), mặc định chạy **ONNX Runtime CPU (`qint8`)** tốn ~200–250 MB RAM | [onnx_embedder.py](../../backend/services/chatbot-service/app/onnx_embedder.py) |
| **Mô hình LLM sinh câu trả lời** | `gemini-3.5-flash-lite` qua OpenAI-compatible API, failover xoay vòng tối đa **3 API keys**, timeout 4s/call, budget 7s | [config.py](../../backend/services/chatbot-service/app/config.py#L40-L56) |
| **Kho tri thức (`data/`)** | **64** file `.md` (63 tài liệu nghiệp vụ ngân hàng + 1 file test lạc `aaa.md`), tổng **3.517** dòng / **354.028** bytes | [rag_engine.py](../../backend/services/chatbot-service/app/rag_engine.py#L72-L203) |
| **Phân mảnh domain tri thức** | **18** chủ đề nghiệp vụ (`detect_query_topic` ↔ `FILE_DOMAIN_MAP`) | [vietnamese_nlp.py](../../backend/services/chatbot-service/app/vietnamese_nlp.py#L316-L454) |
| **HTTP API Endpoints** | **21** endpoint riêng biệt (**23** FastAPI route decorators: 4 hệ thống/chat + **17** `/admin/*`) | [main.py](../../backend/services/chatbot-service/app/main.py#L113-L468) |
| **Danh bạ App & Route hợp lệ** | **33** tính năng chi tiết (`APP_FEATURES`), **51** route Flutter whitelist (`VALID_APP_ROUTES`) | [schemas.py](../../backend/services/chatbot-service/app/schemas.py#L41-L58) |
| **Kịch bản câu hỏi dài** | **29** kịch bản định tuyến chuyên sâu (`handle_comprehensive_long_query`) | [long_query_handler.py](../../backend/services/chatbot-service/app/long_query_handler.py) |
| **Kênh giao tiếp Client** | Mobile Flutter (`LiveChatScreen`) + Web Admin Portal (`ChatbotManagement`) + Handover CSKH Elixir (`:8097`) | [live_chat_screen.dart](../../mobile/lib/presentation/screens/support/live_chat_screen.dart) |
| **Đo lường & Kiểm thử** | **153** `golden_questions.json` (139 có nguồn + 14 adversarial), **15** unit test suites, **2** E2E audit, **11** script verify | [golden_questions.json](../../backend/services/chatbot-service/eval/golden_questions.json) |
| **Hiệu năng Retrieval đo được** | **Hit@4 = 85,61%**, **Recall@4 = 70,02%**, **MRR = 0,6942**, **p95 = 23,0 ms** (mode `results_optimized.json`) | [results_optimized.json](../../backend/services/chatbot-service/eval/results_optimized.json) |

---

## 2. Kiến Trúc Tổng Thể & Hạ Tầng Triển Khai

### 2.1 Sơ đồ Kiến trúc Kết nối Toàn Hệ thống

```mermaid
flowchart LR
    subgraph Clients["Kênh Khách Hàng & Quản Trị"]
        M["Mobile App Flutter\n(LiveChatScreen)"]
        W["Web Admin Portal (:5173)\n(ChatbotManagement.tsx)"]
    end

    subgraph Edge["Cổng Bảo Mật API Gateway (:8080)"]
        GW["Spring Cloud Gateway\nJwtAuthenticationFilter\n+ X-Internal-Key"]
    end

    subgraph AI["AI Chatbot Microservice (:8000)"]
        API["FastAPI + SlidingWindowRateLimiter\n(20 req/phút)"]
        PIPE["7-Tier Dispatch Pipeline\n(Guardrails -> JeV -> ReAct -> RAG -> DeepThinking)"]
        ONNX["ONNX Runtime CPU\n(multilingual-e5-small, 384d)"]
    end

    subgraph DataAndExt["Dữ Liệu, LLM & Microservices Nội Bộ"]
        PG[("PostgreSQL pgvector (:5438)\newallet_chatbot_db (8 bảng)")]
        LLM["Gemini API\n(gemini-3.5-flash-lite, 3-key failover)"]
        CORE["7 Core Microservices\n(identity :8081, wallet :8082, payment :8083,\nnotification :8085, card :8087,\nsavings :8099, lending :8089)"]
        ELX["Elixir Realtime CSKH (:8097)\n(Handover chat người thật qua STOMP)"]
    end

    M -->|"POST /api/v1/chat\nPOST /api/v1/chat/feedback"| GW
    W -->|"POST /api/v1/chat\n/api/v1/chat/admin/*"| GW
    M -.->|"Bấm Gặp CSKH:\nPOST /api/v1/live-chat/handover"| GW
    GW -->|"Hỗ trợ khách vãng lai + JWT user\n(Admin chặn nếu thiếu MANAGER/ADMIN)"| API
    GW -.->|"/api/v1/support/**\n/api/v1/live-chat/** & WebSocket"| ELX
    API --> PIPE
    PIPE --> ONNX
    PIPE -->|"Hybrid SQL + Semantic Cache\n+ LearningStore"| PG
    PIPE -->|"JSON Mode + Tools"| LLM
    PIPE -->|"Zero-LLM Data Leak\n(X-Internal-Key + X-User-Id)"| CORE
```

### 2.2 Hạ tầng Container, Runtime & Tối ưu Bộ nhớ

Trong [docker-compose.yml](../../docker-compose.yml#L143-L165) và [Dockerfile](../../backend/services/chatbot-service/Dockerfile), hệ thống tách riêng 2 container:

1. **`ewallet-postgres-chatbot` (`pgvector/pgvector:pg16`, port `5438:5432`)**:
   - Giới hạn RAM: **`128 MB`** (`shared_buffers=32MB`, `work_mem=4MB`, `maintenance_work_mem=16MB`, `max_connections=30`).
   - Database: `ewallet_chatbot_db`, user `chatbot_db_user`, volume bền vững `postgres-chatbot-data`.
   - Healthcheck: `pg_isready -U chatbot_db_user -d ewallet_chatbot_db` mỗi 10s.
2. **`ewallet-chatbot-service` (`python:3.11-slim`, port `127.0.0.1:8000:8000`)**:
   - **Chỉ bind loopback `127.0.0.1:8000`** trên host để chặn truy cập trực tiếp từ mạng ngoài; mọi client phải đi qua API Gateway trên `microservices-network`.
   - **Tối ưu RAM bằng ONNX Runtime CPU (`mem_limit: 768m`):** Thay vì cài PyTorch + CUDA (~1,6 GB RAM), `requirements.txt` chỉ dùng `onnxruntime>=1.18.0`, `tokenizers>=0.19.0`, `huggingface-hub>=0.23.0`, `numpy>=1.26.0`. Lớp [OnnxEmbeddingModel](../../backend/services/chatbot-service/app/onnx_embedder.py#L20-L119) ưu tiên tải bản quantized `onnx/model_qint8_avx512_vnni.onnx` (fallback `onnx/model.onnx`), dùng mean pooling + L2 normalize, tắt `enable_mem_pattern` và `enable_cpu_mem_arena` để giữ RAM idle chỉ ~200–250 MB.
   - **1 worker Uvicorn (`uvicorn app.main:app --host 0.0.0.0 --port 8000`):** Tránh nhân bản model embedding (~470 MB/worker) và giữ trạng thái `SlidingWindowRateLimiter` nhất quán trong RAM.
   - **Mount thư mục live:** `./app:/app/app`, `./data:/app/data`, `./eval:/app/eval`, `./tests:/app/tests`, cùng volume `chatbot-cache:/root/.cache` để giữ cache model HuggingFace qua các lần restart.

### 2.3 Bảng Biến Môi Trường & Tham Số Vận Hành (`config.py` + `docker-compose.yml`)

| Biến môi trường | Mặc định trong `config.py` | Giá trị trong `docker-compose.yml` | Ý nghĩa |
| :--- | :--- | :--- | :--- |
| `DATABASE_URL` | `postgresql://chatbot_db_user:...@postgres-chatbot:5432/ewallet_chatbot_db` | Giống mặc định | Kết nối PostgreSQL pgvector |
| `LLM_BASE_URL` | `https://generativelanguage.googleapis.com/v1beta/openai/` | Từ `.env` | Endpoint OpenAI-compatible của Gemini |
| `LLM_API_KEY` / `LLM_BACKUP_API_KEY` / `LLM_TERTIARY_API_KEY` | `""` (fallback `GEMINI_API_KEY`, `OPENAI_API_KEY`) | Lấy từ `env_file: .env` | Tối đa 3 key xoay vòng tải & failover |
| `LLM_MODEL` | `gemini-3.5-flash-lite` | Từ `.env` | Model LLM chính |
| `EMBED_MODEL` / `EMBED_BACKEND` / `EMBED_DEVICE` | `intfloat/multilingual-e5-small` / `auto` / `auto` | `intfloat/multilingual-e5-small` / `auto` / `cpu` | Tự ưu tiên ONNX CPU, fallback `SentenceTransformer` |
| `TOP_K` | `4` | `4` | Số `parent_documents` đưa vào ngữ cảnh LLM (có thể chỉnh nóng qua `rag_runtime_config` trong biên `3..6`) |
| `MAX_DISTANCE` | `0.0` (tắt) | Không bật | Ngưỡng cắt theo khoảng cách cosine; tắt vì đo thực tế câu adversarial và câu thật chồng lấn (`0.148` vs `0.173`) |
| `MULTI_QUERY_ENABLED` / `MULTI_QUERY_MAX_VARIANTS` | `true` / `2` | `true` / `2` | Sinh tối đa 2 biến thể truy vấn không tốn LLM |
| `CRAG_ENABLED` / `CRAG_DISTINCTIVE_MAX_FREQ` | `true` / `0.35` | `true` / `0.35` | Bật corrective merge + chấm điểm từ đặc trưng theo tần suất corpus (`0.25..0.45`) |
| `RERANK_ENABLED` / `RERANK_MODEL` | `false` / `BAAI/bge-reranker-base` | `false` / `BAAI/bge-reranker-base` | Cross-encoder reranker (tắt mặc định vì đo thực tế làm tụt Hit@4) |
| `RERANK_CANDIDATES` / `RERANK_PREVIEW_CHARS` / `RERANK_MIN_SCORE` | `20` / `1500` / `-5.0` | `12` / `900` / `-5.0` | Chỉ áp dụng khi bật `RERANK_ENABLED=true` |
| `CHILD_CHUNK_OVERLAP_WORDS` | `20` | `20` | Số từ gối đầu (overlap) giữa các child chunk window 120 từ (~17%) |
| `SEMANTIC_CACHE_TTL_SECONDS` | `604800` (7 ngày) | `604800` | Thời hạn sống Semantic Cache; `0` = tắt TTL |
| `RATE_LIMIT_PER_MINUTE` | `20` | `20` | Giới hạn request/phút mỗi `user_id` hoặc IP ở endpoint `/chat` |
| `INTERNAL_API_KEY` | `senhong-internal-chatbot-key-2026` | `${INTERNAL_API_KEY:-senhong-internal-chatbot-key-2026}` | Shared secret giữa Gateway ↔ Chatbot ↔ Core Microservices |

---

## 3. Bảo Mật Edge, API Gateway & Hợp Đồng 21 Endpoints (23 Routes)

### 3.1 Mô hình Tin cậy (Trust Model) qua API Gateway

Luồng xác thực và chống giả mạo danh tính được thực thi phối hợp giữa [JwtAuthenticationFilter.java](../../backend/services/api-gateway/src/main/java/com/fintech/gateway/JwtAuthenticationFilter.java#L121-L330), [application.yml](../../backend/services/api-gateway/src/main/resources/application.yml#L578-L609) và [main.py](../../backend/services/chatbot-service/app/main.py#L29-L175):

1. **Chống giả mạo header (`Anti-Spoofing`):** Ngay tại Bước 0 trong `JwtAuthenticationFilter`, Gateway xóa sạch mọi header `X-User-Id`, `X-User-Phone`, `X-User-Kyc-Tier`, `X-User-Role`, `X-User-Roles`, `X-Branch-Id` do client gửi lên trước khi xử lý JWT.
2. **Hỗ trợ 3 mức truy cập:**
   - **Public Health:** `/api/v1/chat/health` nằm trong `PUBLIC_PATH_PREFIXES`, rewrite thành `/health`, không cần JWT (timeout 15s).
   - **Chat Khách hàng & Khách vãng lai (`/api/v1/chat`, `/api/v1/chat/feedback`):** `isAnonymousChatPath()` cho phép gọi không cần JWT hoặc khi JWT hết hạn/lỗi (đối xử như khách vãng lai, vẫn cho hỏi biểu phí/chính sách nhưng từ chối xem số dư cá nhân). Nếu có `ACCESS` JWT hợp lệ (qua kiểm tra chữ ký HMAC, L1 RAM cache 10s và Redis blacklist `identity:blacklist:{jti|hash}` fail-closed), Gateway tiêm `X-User-Id` tin cậy (timeout 45s).
   - **Quản trị AI & Tri thức (`/api/v1/chat/admin/**`):** Rewrite thành `/admin/{segment}` (timeout 120s). `isAnonymousChatPath()` trả về `false` nên thiếu/sai JWT → `401 Unauthorized`; có JWT nhưng không thuộc `ROLE_MANAGER` / `MANAGER` / `ROLE_ADMIN` / `ADMIN` (ví dụ `TELLER`) → `403 Forbidden`.
3. **Bảo vệ nội bộ tại `chatbot-service`:**
   - Hàm `verify_internal_key()` bắt buộc header `X-Internal-Key` khớp `INTERNAL_API_KEY` trên mọi endpoint trừ `/` và `/health`.
   - Hàm `sanitize_user_id()` trong [rate_limiter.py](../../backend/services/chatbot-service/app/rate_limiter.py#L60-L67) chỉ chấp nhận UUID/slug `^[A-Za-z0-9_-]{1,64}$`; giá trị dị thường bị hạ về `None` (anonymous) thay vì báo lỗi 400 làm gãy luồng khách vãng lai.
   - `rate_limit_middleware` áp dụng `SlidingWindowRateLimiter` (20 req / 60s, theo `X-User-Id` hoặc IP) cho `/api/v1/chat` và `/chat`; vượt ngưỡng trả `429` kèm `Retry-After`.

### 3.2 Toàn bộ 21 API Endpoints (23 FastAPI Routes) của `chatbot-service`

| Nhóm | Route trực tiếp (`:8000`) | Route qua Gateway (`:8080`) | Auth / Quyền | Chức năng |
| :--- | :--- | :--- | :--- | :--- |
| **System** | `GET /` | *(nội bộ)* | Không | Thông tin phiên bản service |
| **System** | `GET /health` | `GET /api/v1/chat/health` | Public | Trạng thái `vector_db_ready`, `total_vectors`, `embedding_model`, `llm_configured`, `configured_keys_count` |
| **Chat** | `POST /api/v1/chat` & `POST /chat` | `POST /api/v1/chat` | `X-Internal-Key`; JWT tùy chọn (Guest OK) | Nhận `ChatRequest`, chạy pipeline 7 tầng, trả `ChatResponse` + ghi `chat_logs` |
| **Chat** | `POST /api/v1/chat/feedback` & `POST /chat/feedback` | `POST /api/v1/chat/feedback` | `X-Internal-Key`; JWT tùy chọn | Lưu 👍 (`1`) / 👎 (`-1`), `clicked_source`, `comment` theo `interaction_id` |
| **Admin KB** | `POST /admin/ingest?force=` | `POST /api/v1/chat/admin/ingest` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Nạp tăng dần theo SHA-256 (`force=false`) hoặc nạp lại toàn bộ (`force=true`) |
| **Admin KB** | `GET /admin/kb-docs` | `GET /api/v1/chat/admin/kb-docs` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Liệt kê danh sách file `.md` trong `data/` |
| **Admin KB** | `GET /admin/kb-docs/{filename}` | `GET /api/v1/chat/admin/kb-docs/{filename}` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Đọc nội dung 1 file `.md` để chỉnh sửa (có chống path traversal) |
| **Admin KB** | `POST /admin/kb-docs` | `POST /api/v1/chat/admin/kb-docs` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Tạo/cập nhật file `.md` và tùy chọn `auto_ingest=true` |
| **Admin KB** | `DELETE /admin/kb-docs/{filename}` | `DELETE /api/v1/chat/admin/kb-docs/{filename}` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Xóa file `.md` + xóa các hàng `parent_documents`/`ingest_state` tương ứng |
| **Analytics** | `GET /admin/analytics?days=14` | `GET /api/v1/chat/admin/analytics` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Số liệu tổng hợp, chuỗi 14 ngày, phân bố 5 nhóm lỗi, `request_breakdown`, `unanswered_samples` |
| **Analytics** | `GET /admin/logs` | `GET /api/v1/chat/admin/logs` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Tra cứu `chat_logs` đã ẩn danh PII (lọc `feedback`, `failure_category`, `only_weak`, `only_quarantined`, `search`) |
| **Analytics** | `GET /admin/weaknesses` | `GET /api/v1/chat/admin/weaknesses` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Lấy báo cáo gom cụm câu hỏi yếu gần nhất |
| **Analytics** | `POST /admin/weaknesses/{report_id}/approve` | `POST /api/v1/chat/admin/weaknesses/{id}/approve` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Manager duyệt báo cáo điểm yếu (`PENDING_REVIEW` → `APPROVED`) |
| **Ops / Cache** | `GET /admin/cache` | `GET /api/v1/chat/admin/cache` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Liệt kê mục trong `semantic_cache` |
| **Ops / Cache** | `DELETE /admin/cache/{cache_id}` | `DELETE /api/v1/chat/admin/cache/{id}` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Xóa thủ công 1 mục khỏi `semantic_cache` |
| **Ops / Config** | `GET /admin/runtime-config` & `POST /admin/runtime-config` | `GET/POST /api/v1/chat/admin/runtime-config` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Đọc/cập nhật `TOP_K` (`3..6`), `CRAG_DISTINCTIVE_MAX_FREQ` (`0.25..0.45`), `RERANK_MIN_SCORE` (`-6.0..-3.0`) |
| **Self-Learning** | `POST /admin/seed-synthetic?count=450&mode=offline` | `POST /api/v1/chat/admin/seed-synthetic` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Sinh dữ liệu mẫu (offline hoặc live) kèm nhãn 5 nhóm lỗi |
| **Self-Learning** | `POST /admin/daily-learn` | `POST /api/v1/chat/admin/daily-learn` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Chạy vòng lặp học hằng ngày (probes + Auto-FAQ + User Memory + Weakness + Safe Tuning) |
| **Self-Learning** | `POST /admin/weekly-train?dry_run=true` | `POST /api/v1/chat/admin/weekly-train` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Xuất `training_dataset_latest.jsonl` hoặc chạy fine-tune + Eval Gate |
| **Self-Learning** | `POST /admin/auto-train` | `POST /api/v1/chat/admin/auto-train` | `X-Internal-Key` + `MANAGER`/`ADMIN` | Chạy gộp `daily-learn` + `weekly-train` (tự fallback `dry_run=true` trong container slim không có `torch`) |

**Cấu trúc Payload chuẩn ([schemas.py](../../backend/services/chatbot-service/app/schemas.py#L14-L38)):**
- **`ChatRequest`**: `question` (1–1000 ký tự), `history` (tối đa 20 lượt `{role, content}`), `user_id`, `session_id`, `client_context` (`platform`, `current_screen`, `app_version`, `timestamp`, `user_memories` được server nạp thêm).
- **`ChatResponse`**: `interaction_id`, `answer` (tự động chạy validator `clean_and_bridge_answer`), `sources[]`, `quick_replies[]`, `suggested_action` (`{type, label, route}`), `latency_ms`, `thought_process`, `reasoning_steps[]`, `thinking_duration_ms`, `confidence_score`, `grounding_warnings[]`.

---

## 4. Pipeline Xử Lý Truy Vấn 7 Tầng (`AdvancedRAGEngine`)

Mỗi câu hỏi đi vào `rag_engine.answer_query()` sẽ đi qua các tầng từ nhanh nhất (<1ms) đến sâu nhất (~1,5–3,5s). Câu hỏi nào giải quyết chắc chắn ở tầng trên sẽ trả lời ngay mà không tốn token LLM hay độ trễ tìm kiếm không cần thiết.

```mermaid
flowchart TD
    IN["Câu hỏi khách hàng + history + user_id + client_context"] --> MEM["Nạp user_memories an toàn\n(4 SAFE_MEMORY_KEYS, TTL 30d)"]
    MEM --> NLP["Tiền xử lý Tiếng Việt\n(NFC, Telex Typo, Viết tắt NH)"]
    NLP --> L1{"Tầng 1: Guardrails cứng\n(Injection / Lừa đảo / Xin OTP-PIN)"}
    L1 -->|"Chặn"| OUT["Tầng 4: Deep Thinking + Grounding Check\n+ Smart Quick Replies + Output Validator\n+ Ghi chat_logs"]
    L1 -->|"An toàn"| L15["Tầng 1.5: Multi-turn Context\n+ Disambiguation câu ngắn mơ hồ"]
    L15 -->|"Cần hỏi lại 1 chạm"| OUT
    L15 -->|"Đã rõ ý định"| L16{"Tầng 1.6: Câu dài >= 8 từ\n(29 kịch bản tổng hợp)"}
    L16 -->|"Khớp kịch bản"| OUT
    L16 -->|"Không khớp"| L17{"Tầng 1.7: App Catalog (33 tính năng)\n& Guided Flow (4 archetype)"}
    L17 -->|"Hỏi có tính năng / How-to / Lead"| OUT
    L17 -->|"Tiếp tục"| L2{"Tầng 2: JeV System One Gatekeeper\n(e5-small prototype + rules, <10ms)"}
    L2 -->|"Khẩn cấp / Lộ mã"| OUT
    L2 -->|"Chào hỏi xã giao (FAST_NAVIGATE)"| OUT
    L2 -->|"8 nhánh dữ liệu cá nhân\n(DIVERT_INTERNAL_*)"| MS["Gọi 7 Core Microservices\n(Zero-LLM Data Leak)"] --> OUT
    L2 -->|"ALLOW_RAG"| L3A["Tầng 3A: BankingReActAgent\n(7 tools, max 4 steps, 12s budget)"]
    L3A -->|"Trả lời thành công"| OUT
    L3A -->|"Lỗi / Hết budget"| L3B["Tầng 3B: PII Tokenize -> Hybrid RAG\n(Cache / RRF / Multi-Query / CRAG-lite / Gemini)\n-> Extractive Fallback nếu sập LLM"]
    L3B -->|"Detokenize PII"| OUT
```

### 4.1 Tiền xử lý Tiếng Việt (`vietnamese_nlp.py`)
Trước khi định tuyến hay tìm kiếm, [normalize_vietnamese_query()](../../backend/services/chatbot-service/app/vietnamese_nlp.py#L290-L313) thực hiện:
1. Chuẩn hóa Unicode về **NFC** (khắc phục chuỗi NFD từ bàn phím iOS/macOS).
2. Sửa **111** mẫu lỗi gõ Telex/chính tả (`TELEX_TYPO_MAP`: `keirm` → `kiểm`, `tieefn` → `tiền`, `lãi xuấy` → `lãi suất`, `tu nso` → `tự nó`, `rut tien` → `rút tiền`, `tui` → `tôi`...).
3. Mở rộng **18 nhóm từ viết tắt ngân hàng** (`BANKING_ABBREVIATIONS`: `stk` → `số tài khoản`, `ck` → `chuyển khoản`, `qd 2345` → `Quyết định 2345/QĐ-NHNN`, `cic` → `Trung tâm Tín dụng CIC`, `etax`, `swift`, `crm`, `div`...).
4. Nhận diện chủ đề `detect_query_topic()` thuộc **18 domain**: `ACCOUNT_OPENING_DOCS`, `BIOMETRICS`, `BCA_VNEID_EKYC`, `TERMS_OF_SERVICE`, `MACRO_ECONOMICS`, `LOANS`, `FINANCIAL_ADVISORY`, `SAVINGS`, `BILLS_TOPUP`, `DISPUTE`, `PHI_HAN_MUC`, `TRANSFER`, `SME_BUSINESS`, `INSURANCE`, `CARDS`, `SECURITY`, `PROMOTIONS`, `GENERAL_ACCOUNT`. Lưu ý có các guard tinh tế như loại trừ `"thế nào / có thể"` không dấu (`the`) khỏi `CARDS`, ưu tiên `DISPUTE` ("thẻ bị treo tiền tra soát") trước `CARDS`, và giữ câu hỏi phí có kèm tên sản phẩm về domain sản phẩm.

### 4.2 Tầng 1: Security Guardrails & Reversible PII Tokenization (`guardrails.py`)
- **`check_security_guardrails()`** ([guardrails.py](../../backend/services/chatbot-service/app/guardrails.py#L106-L165)):
  - **Chặn Prompt Injection / Jailbreak:** Từ chối ngay khi phát hiện `"ignore previous instructions"`, `"system prompt"`, `"jailbreak"`, `"bỏ qua toàn bộ chỉ dẫn"`, v.v.
  - **Cảnh báo lừa đảo khẩn cấp:** Phát hiện `"bị lừa đảo"`, `"mất hết tiền"`, `"bị hack"`, `"khóa khẩn cấp"`, trả về hướng dẫn khóa khẩn cấp + hotline `1900 736 466`. Có **whitelist hỏi đáp an toàn** (`is_safe_inquiry`) để không chặn nhầm câu hỏi về `"mất tiền lãi"`, `"cơ chế Saga chống mất tiền"`, `"cẩm nang nhận diện thủ đoạn lừa đảo"`.
  - **Chống lộ thông tin xác thực (`CREDENTIAL_KEYWORDS`):** Chặn khi khách đòi/cung cấp OTP, PIN, mật khẩu, CVV/CVC (`"của tôi là"`, `"xin mã"`, `"gửi mã"`), nhưng **whitelist** câu hỏi hợp lệ về `"quên/đổi/khôi phục/mở khóa mã PIN hoặc mật khẩu"`.
- **Reversible PII Tokenization (`tokenize_pii` / `detokenize_pii`)** ([guardrails.py](../../backend/services/chatbot-service/app/guardrails.py#L50-L105)):
  - Trong nhánh RAG gọi LLM (`_dispatch_answer_query` L3869–3873), số giao dịch (`FT.../TX...`), số thẻ (13–16 chữ số), CCCD (12 chữ số), và SĐT Việt Nam (`0/+84...`) được thay tạm trong RAM thành `<TX_ID_1>`, `<CARD_NO_1>`, `<CCCD_1>`, `<PHONE_NO_1>` trước khi gửi sang Gemini, rồi hoàn nguyên lại cho khách khi nhận câu trả lời.

### 4.3 Tầng 1.5: Theo dõi Ngữ cảnh Đa lượt & Làm rõ Câu ngắn (`disambiguation_handler.py`)
- **`extract_context_from_history()` + `enrich_query_with_context()`** ([disambiguation_handler.py](../../backend/services/chatbot-service/app/disambiguation_handler.py#L222-L535)):
  - Trích xuất từ `client_context.current_screen` (màn hình Flutter đang đứng) và duyệt ngược `history` để ghi nhớ: `last_topic` (9 chủ đề), `last_amount`, `last_term_years`, `last_term_months`, `last_purpose`, `consecutive_fallbacks`, và **`pending_clarification`** (7 trạng thái bot đang chờ khách trả lời: `WAITING_FOR_LOAN_PURPOSE`, `WAITING_FOR_LOAN_AMOUNT_TERM`, `WAITING_FOR_SAVINGS_AMOUNT_TERM`, `WAITING_FOR_INTEREST_CATEGORY`, `WAITING_FOR_FEE_CATEGORY`, `WAITING_FOR_LIMIT_CATEGORY`, `WAITING_FOR_CARD_TYPE`).
  - Tự động nối ngữ cảnh cho câu ngắn: kế thừa thuộc tính (`"phí?"`, `"hạn mức?"`, `"điều kiện?"`, `"cách làm?"`), chuyển đổi sản phẩm 2 chiều (`"thế còn vay?"` ↔ `"thế còn tiết kiệm?"`), kế thừa số tiền/kỳ hạn (`"thế còn 5 năm?"`, `"50 triệu"`).
- **`check_ambiguous_query()`**: Nếu câu hỏi không phải câu nối tiếp mà lại quá cụt/mơ hồ thuộc 6 nhóm (`INTEREST`, `FEES`, `LIMITS`, `LOAN`, `SAVINGS`, `CARDS`), bot trả lời tóm tắt các nhánh lựa chọn kèm `quick_replies` 1 chạm thay vì đoán mò.

### 4.4 Tầng 1.6: Bộ xử lý Câu hỏi Dài & Đa ý định (`long_query_handler.py`)
Hàm [handle_comprehensive_long_query()](../../backend/services/chatbot-service/app/long_query_handler.py#L17-L1127) xử lý các câu hỏi từ **8 từ trở lên** khớp **29 kịch bản nghiệp vụ chuyên sâu** (trừ câu hỏi tính lãi kép 5–10 năm dài hạn sẽ nhường cho Robo-Advisor tính bảng):
- Hồ sơ mở tài khoản (đủ 15 tuổi, không NFC dùng VNeID/Smart Lounge), hồ sơ vay (0 cần bảng lương dưới 100tr), vay Quick Loan toàn diện, so sánh gửi tiết kiệm vs vay, so sánh kỳ hạn 12 vs 24 tháng + Thông tư 04/2022/TT-NHNN (có trích xuất số tiền thật nếu người dùng nêu).
- Sự cố chuyển khoản Napas treo tiền (cam kết bảo toàn sổ cái kép Saga/Ledger), Thẻ ảo Visa Platinum Virtual (0đ phí, hạn mức 100tr, phí ngoại tệ 1,5%), Sinh trắc học QĐ 2345 & vị trí đầu đọc NFC theo iPhone/Android.
- Kinh tế vĩ mô (lạm phát CPI vs lãi suất thực Fisher, Vàng/BĐS/Chứng khoán), chỉ số an toàn nợ DTI ≤ 35%, Kim tự tháp tài chính, Đề án 06/C06/VNeID Mức 2, Điều khoản dịch vụ & Nghị định 13/2023/NĐ-CP, Điều 291 BLHS về mua bán tài khoản.
- Thấu chi cầm cố sổ tiết kiệm (85–90%), CIC 5 nhóm nợ (TT 11/2021/TT-NHNN), SWIFT (`SENHVNVX`) & du học, Thẻ tín dụng Cashback & trả góp 0% (có guard loại trừ ngữ cảnh "hoàn tiền" do bị lừa/tra soát), eTax Mobile & phạt nguội C08, CRM 24/7 & Smart Lounge, Sen Hong Priority & LoungeKey, 4 bước xử lý khẩn cấp lừa đảo, 6 loại nhắc nhở thông minh (Kịch bản 24), cá nhân hóa sinh hoạt theo 4 nhóm đối tượng (Kịch bản 25), phân tích chi tiêu 50/30/20 (Kịch bản 23), ma trận 3 phương án tài chính (Kịch bản 26), biểu phí/hạn mức eKYC (Kịch bản 27), bảo hiểm liên kết (Kịch bản 28) và ngân hàng doanh nghiệp SME Payroll/VietQR Pro (Kịch bản 29).

### 4.5 Tầng 1.7: Danh bạ 33 Tính năng App & Luồng dẫn dắt (`app_feature_catalog.py` & `guided_flow_handler.py`)
- **`app_feature_catalog.py`** ([app_feature_catalog.py](../../backend/services/chatbot-service/app/app_feature_catalog.py#L17-L778)):
  - Lưu danh bạ chính xác **33 tính năng trên Flutter App** (`APP_FEATURES`), kèm vị trí menu, route điều hướng, các bước đánh số và giới hạn (`khong_ho_tro`).
  - `check_app_has_feature()`: Trả lời dứt khoát `"App có tính năng X không?"` dựa trên sự thật codebase; đồng thời liệt kê tường minh các dịch vụ **chưa hỗ trợ** (mua vàng miếng SJC, tiền ảo Bitcoin/USDT, chứng khoán, vay thế chấp bất động sản/ô tô qua app, thẻ đen kim loại vật lý lấy tại nhà) để chống LLM hứa hẹn sai.
- **`guided_flow_handler.py`** ([guided_flow_handler.py](../../backend/services/chatbot-service/app/guided_flow_handler.py#L32-L305)):
  - `classify_question_archetype()` phân câu hỏi vào 4 nhóm: `LEAD_ACTION`, `PERSONAL_DATA`, `HOW_TO_ACTION`, `PRODUCT_INFO`.
  - `GuidedFlowHandler.handle_lead_action()` dẫn dắt phễu Vay Quick Loan (Lượt 1: hỏi mục đích vốn; Lượt 2: trích xuất số tiền/kỳ hạn từ câu hiện tại hoặc lịch sử, tính bảng trả góp dư nợ giảm dần kèm disclaimer thẩm định rủi ro) và phễu Gửi Tiết kiệm Online (tự lấy số dư ví khả dụng từ `wallet-service` nếu đã đăng nhập ≥ 1 triệu VNĐ để minh họa lãi kép).
  - Nếu thuộc `HOW_TO_ACTION` và khớp `find_feature_by_query()`, trả về ngay hướng dẫn từng bước đánh số + nút deep-link mở thẳng màn hình Flutter.

### 4.6 Tầng 2: JeV System One Gatekeeper & 8 Nhánh Zero-LLM Data Leak (`jev_system_one.py`)
Mô hình `JevSystemOneGatekeeper` ([jev_system_one.py](../../backend/services/chatbot-service/app/jev_system_one.py#L23-L811)) là bộ định tuyến phi-sinh-văn-bản chạy trong **< 10ms**:
- Pre-compute vector prototype (bằng `multilingual-e5-small`) cho **13 `IntentChoice`**, tính cosine similarity + softmax (`temperature = 0.15`), kết hợp bộ rule từ khóa có dấu/không dấu tiếng Việt và hệ thống chấm điểm rủi ro (`risk_score`) để quyết định **12 `GateAction`**:
  - `INTERCEPT_EMERGENCY` / `BLOCK_CREDENTIAL_THEFT` → Chặn bảo mật khẩn cấp / lộ OTP-PIN.
  - `FAST_NAVIGATE` (không có route) → Trả lời xã giao chào hỏi/cảm ơn/tạm biệt/giới thiệu bot (~2–10ms, 0 token).
  - **8 nhánh `DIVERT_INTERNAL_*` (Zero-LLM Data Leak)** — Khi đã đăng nhập (`user_id` do Gateway inject), `rag_engine.py` gọi trực tiếp API nội bộ với header `X-Internal-Key` + `X-User-Id` (nếu chưa đăng nhập → mời đăng nhập và gắn nút `/auth/login`):
    1. `DIVERT_INTERNAL_WALLET` → `wallet-service:8082` (`/api/v1/wallets/me`) → trả số dư ví thật, hạn mức ngày, trạng thái (có xử lý trường hợp nhân viên/Teller chưa có ví bán lẻ).
    2. `DIVERT_INTERNAL_TRANSACTIONS` → `payment-service:8083` (`/api/v1/transactions?size=5`) + `_resolve_counterparty_info()` gọi `wallet-service` + `identity-service` (`/api/v1/internal/users/{ownerId}`) để ghép tên và SĐT che 3 số giữa của đối tác chuyển/nhận.
    3. `DIVERT_INTERNAL_PROFILE` → `identity-service:8081` (`/api/v1/users/me`) + `wallet-service` → trả tên, SĐT, email, Alias, cấp eKYC, hạn mức ngày.
    4. `DIVERT_INTERNAL_CARDS` → `card-service:8087` (`/api/v1/cards`) + `payment-service` (`/api/v1/bank-accounts`) → liệt kê thẻ Visa/E-Card và ngân hàng liên kết.
    5. `DIVERT_INTERNAL_SAVINGS` → `savings-wealth-service:8099` (`/api/v1/savings/accounts`) → tổng hợp các sổ tiết kiệm đang mở, gốc, lãi suất, ngày đáo hạn.
    6. `DIVERT_INTERNAL_LOANS` → `lending-service:8089` (`/api/v1/loans`) → hợp đồng vay `ACTIVE`/`DISBURSED`, dư nợ gốc, trả hàng tháng, nhóm nợ CIC.
    7. `DIVERT_INTERNAL_OVERVIEW` → Gộp dữ liệu từ cả 5 service trên để tính **Tổng tài sản tích lũy ròng (Net Worth = Ví + Tiết kiệm − Dư nợ vay)** trong báo cáo 360°.
    8. `DIVERT_INTERNAL_REMINDERS` → Gộp profile, ví, thẻ, tiết kiệm, khoản vay, giao dịch gần đây để xuất bản nhắc nhở 6 nhóm cá nhân hóa (hóa đơn Auto-Debit, thẻ tín dụng ngày 15, lịch vay, đáo hạn tiết kiệm, ngưỡng chi tiêu 80%, Auto-Savings).
  - `ALLOW_RAG` → Đẩy tiếp xuống Tầng 3 kèm gợi ý `suggested_route`, `suggested_label`, và `domain` để lọc tìm kiếm.

### 4.7 Tầng 3A: Financial ReAct Agent (`banking_agent.py`)
Khi qua Tầng 2 với `ALLOW_RAG`, câu hỏi đi vào `BankingReActAgent.run_agent_loop()` ([banking_agent.py](../../backend/services/chatbot-service/app/banking_agent.py#L36-L892)):
- **Guard tính toán trước vòng lặp:** Nếu câu hỏi yêu cầu tính lãi / lãi kép / trả góp / lịch trả nợ và `generate_comprehensive_financial_analysis()` trích xuất được tham số hợp lệ, hệ thống **bỏ qua LLM ngay lập tức** và trả số liệu từ động cơ toán học Python (`financial_calculator.py`), ngăn chặn LLM tự nhẩm sai lũy thừa.
- **Pre-loaded System Prompt:** Đọc sẵn tóm tắt tài khoản người dùng (nếu đã đăng nhập), nhúng bảng `rate_config.rate_table_text()` (SSOT), và danh sách 51 route hợp lệ `VALID_APP_ROUTES`.
- **7 Công cụ Function Calling (`BANKING_TOOLS`):**
  1. `get_account_summary()` — đọc ví, profile eKYC, sản phẩm đang có.
  2. `get_recent_transactions(limit)` — tối đa 10 giao dịch gần nhất.
  3. `get_financial_reminders()` — tóm tắt trạng thái nhắc nhở hóa đơn/thẻ/vay/tiết kiệm.
  4. `get_interest_rates(product_type, term_months)` — đọc trực tiếp từ `rate_config.py`.
  5. `calculate_interest(calculation_type, amount, term_months, annual_rate)` — thực thi `SAVINGS_COMPOUND`, `LOAN_DECLINING`, `SAVINGS_GOAL`; tự động **kẹp (clamp) `annual_rate`** về bảng chuẩn `rate_config` nếu LLM truyền lãi suất bịa (ví dụ `6.5%` → `6.0%`).
  6. `search_knowledge_base(query)` — gọi `rag._hybrid_search_rrf()` (vẫn áp dụng Multi-Query + domain filter + CRAG-lite).
  7. `handoff_to_agent(reason, summary)` — tạo chỉ dẫn chuyển chuyên viên CSKH + route `/support/help-center`.
- **Cơ chế vận hành ReAct:** Tối đa `max_steps = 4`, ngân sách thời gian tổng `wall_budget_seconds = 12.0s`, mỗi bước xoay vòng key failover (`_create_completion_with_failover`), chống lỗi "hứa sẽ tra cứu rồi thôi" (`announce_only < 180` ký tự thì ép trả lời hoàn chỉnh ở bước sau), ép `suggested_action.route` thuộc `VALID_APP_ROUTES` (lệch → `/more`). Nếu lỗi mạng/hết budget → rơi về Deterministic Calculator hoặc Hybrid RAG + `_extractive_fallback_answer()`.

### 4.8 Tầng 3B: Pipeline Hybrid RAG Chuẩn & Extractive Fallback (`rag_engine.py`)

Nếu ReAct Agent ném ngoại lệ hoặc không tạo được câu trả lời (>20 ký tự), luồng chuyển sang `AdvancedRAGEngine.query()` ([rag_engine.py](../../backend/services/chatbot-service/app/rag_engine.py#L714-L2800)):

```mermaid
sequenceDiagram
    participant Q as Câu hỏi (đã Tokenize PII)
    participant NLP as vietnamese_nlp
    participant ONNX as e5-small (ONNX CPU)
    participant SC as Semantic Cache (pgvector)
    participant RRF as Hybrid SQL (Vector + GIN FTS)
    participant CR as CRAG-lite
    participant LLM as Gemini Failover / Fallback

    Q->>NLP: normalize + nối history nếu có đại từ ("nó/đó/thẻ này")
    NLP->>NLP: generate_query_variants (tối đa 2 variant không LLM)
    NLP->>ONNX: Batch encode ["query: gốc", "query: var1", "query: var2"]
    ONNX->>SC: Kiểm tra khi không có history (dist <= 0.040, TTL 7d, 7 luật Anti-Collision)
    SC-->>Q: Cache Hit -> trả < 25ms
    ONNX->>RRF: Pool có-lọc (domain) + Pool không-lọc + Pool variants (k=60, ef_search=100)
    RRF->>CR: Corrective Merge (giữ top-3 có-lọc + lấp slot còn lại từ pool gộp)
    CR->>CR: Grade theo lexicon tần suất corpus (< 0.35) + luật entity-vắng
    CR-->>LLM: BAD -> trả "Không tìm thấy tài liệu chính thống" (không gọi LLM)
    CR->>LLM: GOOD/WEAK -> Compress 800 ký tự + Dedupe + Live Vouchers + Calc (chỉ khi có số tiền) + SSOT
    LLM-->>Q: JSON {answer, quick_replies, suggested_action} (hoặc Extractive Fallback)
```

**Chi tiết ánh xạ 9 kỹ thuật RAG nâng cao trong hệ thống:**

| # | Kỹ thuật | Trạng thái | Cách cài đặt thực tế |
| :--- | :--- | :--- | :--- |
| 1 | **Parent Document Retrieval** | Đã bật | Tìm kiếm trên `knowledge_chunks` (con), `GROUP BY parent_id` lấy toàn bộ `parent_documents` để không cắt đứt bảng lãi suất/biểu phí. |
| 2 | **Hybrid Search (RRF)** | Đã bật | 1 truy vấn SQL CTE kết hợp `embedding <=> query_vec` (`HNSW vector_cosine_ops`, `ef_search=100`) và `tsvector` (`GIN`, song ngữ dấu/không dấu qua `immutable_unaccent`), công thức `1/(60 + vec_rank) + 1/(60 + kw_rank)`. |
| 3 | **Chunking Overlap** | Đã bật | Cắt parent theo heading `#{1,3}`; child ưu tiên tách block bullet `- `, fallback word-window **120 từ + overlap 20 từ** (`CHILD_CHUNK_OVERLAP_WORDS`), gắn breadcrumb `passage: [Tài liệu > Mục > Hạng mục > phụ đề]`. |
| 4 | **Multi-Query Retrieval** | Đã bật | 8 luật `QUERY_VARIANT_RULES` deterministic không tốn LLM, dùng regex chịu dấu `_accent_tolerant()` (ví dụ `"bị trừ tiền"` → `"chuyển tiền bị treo"`), embed gộp trong 1 batch cùng query gốc. |
| 5 | **CRAG-lite (Corrective RAG)** | Đã bật | **Corrective Merge:** khóa top-3 ứng viên từ pool lọc domain, lấp slot còn lại bằng pool không-lọc + pool variants (sửa lỗi bẫy lọc sai domain). **Zero-LLM Grader:** tự học tần suất unigram/bigram trên toàn bộ `parent_documents` (`_signal_freq`); chấm `BAD` nếu không hỗ trợ tín hiệu đặc trưng (`freq < 0.35`) hoặc chứa unigram ≥4 ký tự vắng mặt hoàn toàn khỏi KB (`freq = 0`) với support < 2. |
| 6 | **Context Compression** | Đã bật | `_compress_parent_content()` giữ heading + dòng bảng `\|` + dòng có token trùng câu hỏi (≤ 800 ký tự/parent) và khử dòng văn bản trùng lặp giữa các tài liệu tổng hợp. |
| 7 | **Semantic Cache** | Đã bật | Lưu trong PostgreSQL `semantic_cache` (HNSW cosine `<= 0.040`, TTL 7 ngày). Đi qua **7 luật Anti-Collision** (`_is_cache_semantically_compatible`) để không hit nhầm giữa lãi suất vs giải ngân vs hạn mức, các kỳ hạn 1/3/6/12/24 tháng, quên PIN vs đổi PIN, rút ATM vs rút về NH, nạp vs rút, liên kết vs mở thẻ, và **23 mã voucher cụ thể** (`XINCHAO50`, `FREEGO`, `SENBANK9`, v.v.). |
| 8 | **Cross-Encoder Reranking** | **Mặc định TẮT** | Hỗ trợ `BAAI/bge-reranker-base` trên preview rút gọn, nhưng đo thực nghiệm trên 153 golden questions cho thấy làm tụt Hit@4 (từ 85,6% xuống 74,8–81,3%) và tăng độ trễ nên tắt mặc định. |
| 9 | **HyDE & Self-RAG** | **Chủ đích bỏ** | HyDE tốn thêm 1 vòng gọi LLM trước retrieval xung đột budget 7s (đã thay bằng Multi-Query zero-LLM); Self-RAG thừa vì kiến trúc Dispatch L1→L3 + JeV + CRAG đã quyết định luồng. |

**Xử lý sự cố LLM & Dự phòng (`_call_llm_with_failover` + `_extractive_fallback_answer`):**
- `_call_llm_with_failover()` xáo trộn danh sách tối đa 3 API key, gọi `gemini-3.5-flash-lite` (`temperature=0.1`, `response_format={"type": "json_object"}`, timeout 4s, budget tổng 7s) và giải mã qua `_safe_parse_llm_json()` (tự phục hồi codeblock markdown, `strict=False`, regex fallback).
- Nếu toàn bộ key lỗi hoặc timeout, `_extractive_fallback_answer()` (~1.000 dòng logic dự phòng không cần LLM) chạy lần lượt: kiểm tra `long_query_handler` → `financial_calculator` → rule hướng dẫn trực diện (quên/đổi PIN, nạp/rút, chuyển tiền, QĐ 2345, thẻ Visa, v.v.) → chấm điểm trích xuất từng block `##`/`###`/`- **Hỏi:` trong context → nếu thất bại 2 lần liên tiếp trong `history` (`is_consecutive_fallback`) thì tự động điều hướng khách sang chuyên viên CSKH & hotline `1900 736 466` (`/support/help-center`).

### 4.9 Tầng 4: Deep Thinking, Grounding Check & Output Polishing
Ở bước cuối trong `answer_query()` ([rag_engine.py](../../backend/services/chatbot-service/app/rag_engine.py#L3430-L3448)):
1. **`enrich_smart_quick_replies()`** ([vietnamese_nlp.py](../../backend/services/chatbot-service/app/vietnamese_nlp.py#L968-L1145)): Tối đa 3 gợi ý, ưu tiên gợi ý cùng chủ đề, tra ma trận hành trình `CONTEXTUAL_JOURNEY_STAGES` (10 hành trình lớn như `LOANS`, `SAVINGS`, `ACCOUNT_OPENING_DOCS`, `BIOMETRICS`, `SECURITY`, `CARDS`, `DISPUTE`, `PHI_HAN_MUC`, `INSURANCE`, `SME_BUSINESS`) để đề xuất bước tiếp theo mà **loại bỏ tuyệt đối** các câu/giai đoạn khách đã hỏi ở lượt trước (kiểm tra trùng chuỗi + Jaccard ≥ 0,70).
2. **`DeepThinkingEngine.analyze_and_reason()`** ([deep_thinking_engine.py](../../backend/services/chatbot-service/app/deep_thinking_engine.py#L51-L271)): Sinh chuỗi lập luận minh bạch **5 bước chính + Bước 3b Grounding Verification** (tổng 6 item trong `reasoning_steps`):
   - *Bước 1 (Deconstruction):* Bóc tách số tiền, kỳ hạn, chủ đề.
   - *Bước 2 (Regulatory Alignment):* Đối soát ~23 quy chuẩn pháp lý/nghiệp vụ (QĐ 2345, TT 17/2024, TT 06/2023, Đề án 06/C06, Điều 291 BLHS, NĐ 13/2023, TT 04/2022, TT 11/2021 CIC, SWIFT GPI, Luật BHTG...).
   - *Bước 3 (Mathematical Verification):* Kiểm chứng phép tính từ `rate_config.py`.
   - *Bước 3b (Grounding Verification):* Trích mọi con số phần trăm (`PERCENT_CLAIM_RE`) và tiền VNĐ (`MONEY_CLAIM_RE`) trong `answer`, đối chiếu ngược với `retrieved_context` + `query`. Mỗi con số không truy vết được trừ **`0,08`** điểm tin cậy (từ nền `0,95`, sàn `0,50`) và ghi vào `grounding_warnings`.
   - *Bước 4 & 5:* Tự phản biện Zero-PII/chống nhầm ý định và tổng hợp hành động.
   - Sau đó `_enrich_with_deep_thinking()` khóa trần `confidence_score` theo nhãn CRAG: **`BAD` → tối đa `0,45`**, **`WEAK` → tối đa `0,75`**.
3. **`sanitize_and_validate_output()`** ([output_validator.py](../../backend/services/chatbot-service/app/output_validator.py#L14-L69)): Xóa từ khóa rò rỉ kỹ thuật (`openai`, `chatgpt`, `gemini`, `claude`, `system prompt`...), thêm lời chào `"Dạ..."` nếu cụt đầu, đóng cặp dấu `**` bị lẻ, chuẩn hóa xuống dòng, và gắn câu dẫn hướng chọn gợi ý ở cuối nếu câu trả lời > 80 ký tự.

---

## 5. Kho Tri Thức (64 File `.md`) & Cơ Sở Dữ Liệu `pgvector` (8 Bảng)

### 5.1 Quy trình Nạp Tri thức (Ingestion Pipeline)
- **Kích hoạt tự động & thủ công:** Khi khởi động service (`lifespan` trong `main.py`), hệ thống pre-warm model embedding; nếu `knowledge_chunks` trống (`count == 0`), tự gọi `ingest_documents()`. Admin có thể kích hoạt qua `POST /admin/ingest?force=false|true`.
- **Nạp tăng dần theo SHA-256:** `ingest_documents()` băm SHA-256 từng file `.md` và so sánh với bảng `ingest_state`. File không đổi sẽ được bỏ qua hoàn toàn; chỉ khi có ít nhất 1 file đổi thì hệ thống mới chạy `TRUNCATE TABLE semantic_cache` và reset bộ nhớ lexicon `_signal_freq = None` để CRAG học lại từ đầu.
- **Cấu trúc Parent-Child & Breadcrumb:** File `.md` được tách theo heading `#{1,3}` lưu vào `parent_documents` (kèm `domain` từ `FILE_DOMAIN_MAP`), còn child chunk (tách bullet `- ` hoặc cửa sổ 120 từ overlap 20 từ) được gắn prefix `"passage: [Tài liệu: <file> > Mục: <H1> > Hạng mục: <heading> > <sub_title>]"` rồi batch-encode `batch_size=32` lưu vào `knowledge_chunks`.

### 5.2 Sơ đồ 8 Bảng Cơ Sở Dữ Liệu (`ewallet_chatbot_db`)

| Nhóm | Tên bảng | Các cột & Index chính | Vai trò |
| :--- | :--- | :--- | :--- |
| **RAG** | `parent_documents` | `id`, `source_file`, `heading`, `parent_content`, `domain` (index), `content_hash`, `updated_at` | Lưu trọn vẹn từng section Markdown (bảng lãi suất/biểu phí không bị cắt đứt) |
| **RAG** | `knowledge_chunks` | `id`, `parent_id` (FK `ON DELETE CASCADE`), `source_file`, `chunk_content`, `embedding vector(384)` (**HNSW** `vector_cosine_ops`), `tsv_content tsvector GENERATED STORED` (**GIN** + `immutable_unaccent`), `domain` (index) | Phục vụ Hybrid Search (Vector + Full-Text song ngữ có dấu/không dấu) |
| **RAG** | `semantic_cache` | `id`, `query_text`, `query_embedding vector(384)` (**HNSW**), `response_json` (`JSONB`), `created_at` | Cache câu hỏi lặp (< 25ms) có kiểm tra Anti-Collision & tự dọn hết TTL 7 ngày |
| **RAG** | `ingest_state` | `source_file` (PK), `content_hash`, `chunk_count`, `ingested_at` | Theo dõi SHA-256 để bỏ qua file không đổi khi nạp tăng dần |
| **Learning** | `chat_logs` | `id` (UUID), `session_id`, `user_id_hash`, `question_raw`, `question_clean`, `retrieved_chunk_ids`, `retrieval_scores`, `answer`, `crag_grade`, `is_refusal`, `feedback` (1/-1), `feedback_comment`, `clicked_sources`, `is_follow_up`, `is_quarantined`, `is_spam`, `failure_category`, `latency_ms`, `created_at` | Lưu log tương tác đã ẩn danh PII phục vụ phân tích, tự học và kiểm duyệt |
| **Learning** | `user_memories` | `(user_id_hash, memory_key)` PK, `memory_value`, `confidence`, `updated_at`, `expires_at` (TTL 30d) | Bộ nhớ ngữ cảnh dài hạn an toàn (chỉ cho phép 4 `SAFE_MEMORY_KEYS`) |
| **Learning** | `rag_runtime_config` | `key` (PK), `value`, `updated_at` | Cấu hình động (`TOP_K`, `CRAG_DISTINCTIVE_MAX_FREQ`, `RERANK_MIN_SCORE`, `ACTIVE_EMBED_MODEL`) không cần restart |
| **Learning** | `weakness_reports` | `id` (UUID), `report_date`, `clusters` (`JSONB`), `summary_markdown`, `status` (`PENDING_REVIEW`/`APPROVED`), `approved_by`, `approved_at`, `created_at` | Lưu báo cáo gom cụm câu hỏi yếu chờ Manager phê duyệt |

### 5.3 Toàn bộ 64 Tài liệu Tri thức trong `backend/services/chatbot-service/data/` (3.517 dòng / 354.028 bytes)

- **Nhóm A — Chuyển tiền, Nạp/Rút, Hóa đơn, VietQR & Doanh nghiệp (11 file — 349 dòng, 33.364 B):** `01_huong_dan_chuyen_tien.md`, `02_nap_va_rut_tien.md`, `02a_rut_tien_atm_khong_the.md`, `03_thanh_toan_hoa_don_tien_ich.md`, `13_ma_vietqr_va_chia_tien_split_bill.md`, `14_dat_lich_chuyen_tien_dinh_ky.md`, `15_danh_ba_thu_huong_va_danh_sach_ngan_hang_napas.md`, `27_huong_dan_biet_danh_tai_khoan_alias_va_vietqr_pro.md`, `37_nop_thue_dien_tu_etax_mobile_dich_vu_cong_va_hoa_don_so.md`, `47_ngan_hang_so_doanh_nghiep_sme_payroll_viqr_pro.md`, `55_quy_dinh_nap_rut_tien_mat_cdm_atm_han_muc.md`.
- **Nhóm B — Thẻ, Tài khoản & Ngoại hối/Quốc tế (7 file — 258 dòng, 25.590 B):** `06_quan_ly_the_va_tai_khoan.md`, `16_tai_khoan_so_dep_va_chuyen_tien_quoc_te.md`, `25_ty_gia_ngoai_te_va_kieu_hoi_quoc_te.md`, `35_chuyen_tien_quoc_te_swift_kieu_hoi_va_quan_ly_ngoai_hoi.md`, `36_the_tin_dung_cashback_tra_gop_0_phan_tram_va_xu_ly_su_co_the.md`, `50_tai_khoan_nguoi_chua_thanh_nien_tk_phu_thuoc.md`, `54_the_mat_the_hong_dong_bang_phat_hanh_lai.md`.
- **Nhóm C — Tín dụng, Thẩm định CIC, Bảo hiểm & Tiết kiệm/Quỹ (10 file — 419 dòng, 39.571 B):** `04_vay_tieu_dung_quick_loan.md`, `04a_vay_tieu_dung_tin_chap_quick_loan.md`, `05_tiet_kiem_online_core_savings.md`, `32_cam_nang_giay_to_ho_so_mo_tai_khoan_va_vay_von.md`, `33_vay_the_chap_bat_dong_san_o_to_va_tham_dinh_cic.md`, `34_chung_chi_tien_gui_tiet_kiem_da_dang_va_bao_hiem_tien_gui.md`, `46_bao_hiem_nhan_tho_suc_khoe_du_lich_lien_ket.md`, `48_dinh_gia_tai_san_the_chap_bat_dong_san_o_to.md`, `49_vay_ho_kinh_doanh_tieu_thuong_vi_mo.md`, `52_chung_chi_quy_mo_fund_mo_dau_tu.md`.
- **Nhóm D — PFM, Quản trị tài sản, Thuế, Loyalty, VAS & Khuyến mãi (10 file — 724 dòng, 75.700 B):** `08_tien_ich_xo_so_giai_tri.md`, `17_chuong_trinh_gioi_thieu_va_voucher_uu_dai.md`, `24_kho_voucher_uu_dai_doi_tac_va_chuong_trinh_khuyen_mai.md`, `29_ngu_canh_kinh_te_tai_chinh_ngan_hang_va_quan_tri_tai_san.md`, `39_khach_hang_uu_tien_senhong_priority_va_private_wealth.md`, `41_phan_tich_chi_tieu_sinh_hoat_va_quan_ly_tai_chinh_ca_nhan_pfm.md`, `42_ca_nhan_hoa_tai_chinh_va_he_thong_nhac_nho_thong_minh.md`, `43_cac_phuong_an_tai_chinh_toan_dien_va_ra_quyet_dinh_thong_minh.md`, `45_chuong_trinh_senpoint_doi_diem_hang_thanh_vien.md`, `53_thue_thu_nhap_ca_nhan_giam_tru_gia_canh.md`.
- **Nhóm E — Biểu phí, Hạn mức, Bảo mật, eKYC, Pháp lý & Phòng chống Lừa đảo (9 file — 345 dòng, 39.122 B):** `07_quy_dinh_sinh_trac_hoc_qd2345.md`, `09_bieu_phi_va_han_muc_chi_tiet.md`, `10_an_toan_bao_mat_va_canh_bao_lua_dao.md`, `18_quan_ly_thiet_bi_va_bao_mat_phien.md`, `19_dieu_khoan_phap_ly_va_giay_phep_nhnn.md`, `30_bo_cong_an_de_an_06_vneid_va_xac_thuc_dan_cu.md`, `31_dieu_khoan_dich_vu_app_sen_hong_va_chinh_sach_bao_ve_du_lieu.md`, `38_cam_nang_nhan_dien_15_thu_doan_lua_dao_va_xu_ly_khan_cap.md`, `44_bieu_phi_han_muc_the_va_giao_dich_chi_tiet.md`.
- **Nhóm F — Hỗ trợ, Chi nhánh, FAQ, Thuật ngữ & Cẩm nang App/Hệ thống (11 file — 1.076 dòng, 120.945 B):** `11_ho_tro_khieu_nai_va_cskh.md`, `12_tong_hop_cau_hoi_thuong_gap_faq.md`, `20_cam_nang_toan_dien_cac_man_hinh_va_tinh_nang_app.md`, `21_kien_truc_he_thong_microservices_va_backend.md`, `22_cam_nang_chuyen_sau_tinh_nang_mobile_va_tien_ich_so.md`, `23_tong_hop_toan_bo_tinh_nang_mobile_va_backend_huong_dan_khach_hang.md`, `26_mang_luoi_chi_nhanh_va_diem_giao_dich.md`, `28_giai_dap_tinh_huong_nghiep_vu_kho_va_tu_van_chuyen_sau.md`, `40_diem_giao_dich_thong_minh_smart_lounge_va_crm_247.md`, `51_su_co_app_ky_thuat_khong_phai_tra_soat.md`, `56_tu_dien_thuat_ngu_ngan_hang_cho_nguoi_moi.md`.
- **Nhóm G — Tóm tắt cốt lõi không đánh số & File test phát sinh (6 file — 346 dòng, 19.736 B):** `bieu_phi_dich_vu.md`, `huong_dan_the_visa.md`, `lai_suat_tiet_kiem.md`, `quy_dinh_qd2345.md`, `tai_khoan_va_ekyc.md`, và **`aaa.md`** *(211 dòng — file rác tạo từ thao tác test trên Portal, xem Phần 9)*.

*(Quy ước định dạng: Dùng 1 `# H1`, các mục `##`, bullet `- **Nhãn:**`, một số file mới có YAML frontmatter `---` kèm mục `## 6. Những gì dịch vụ KHÔNG HỖ TRỢ`, và 9 file chứa bảng Markdown `| ... |`.)*

---

## 6. Hệ Thống Tự Học & Cải Thiện Liên Tục (Continuous Learning & MLOps)

Hệ thống sở hữu một vòng lặp khép kín hoàn chỉnh từ lúc ghi log hội thoại đến khi tinh chỉnh cấu hình và đánh giá kiểm định mô hình mới:

```mermaid
flowchart LR
    LOG["Tương tác thực tế\n+ Feedback 👍/👎 & Click nguồn"] --> CLEAN["feedback_cleaner.py\n(Ẩn danh PII, lọc Spam,\ncách ly Prompt Injection, hash user_id)"]
    CLEAN --> DB[("chat_logs\n(Tự đánh dấu is_follow_up 120s\n+ Phân loại 6 failure_category)")]
    SEED["seed_synthetic_data.py\n(Sinh 450 mẫu cold-start\n+ 20 probe lỗi mỗi ngày)"] --> DB
    DB --> DAILY["daily_learn.py\n1. Auto-FAQ Cache (>=3 user 👍)\n2. User Memory (4 safe keys, 30d)\n3. Weakness Clustering (cosine >=0.82/0.88)\n4. Safe Tuning TOP_K [3..6]"]
    DAILY --> PORTAL["Web Admin Portal\nManager duyệt báo cáo điểm yếu\n& bổ sung file .md mới"]
    DB --> WEEKLY["weekly_train.py\nXuất JSONL -> Fine-tune e5-small\n(MultipleNegativesRankingLoss)"]
    WEEKLY --> GATE{"Eval Gate trên 153 Golden\n(Recall, MRR, No-info Refusal\n>= baseline - 1e-4)"}
    GATE -->|"Đạt"| PROMOTE["Promote ACTIVE_EMBED_MODEL\n(rag_runtime_config)"]
    GATE -->|"Suy giảm"| ROLLBACK["Auto-Rollback\n(Xóa thư mục candidate)"]
```

### 6.1 Vệ sinh Log & Phân loại Lỗi (`feedback_cleaner.py` & `learning_store.py`)
- **Làm sạch & Cách ly (`clean_and_classify_query`):**
  - Che PII (SĐT, CCCD, thẻ, email → `[EMAIL_MASKED]`).
  - Băm một chiều `user_id` bằng `SHA-256(f"{LOG_HASH_SALT}:{user_id}")`.
  - Lọc spam (`len < 4`, không có chữ/số, lặp ≥6 ký tự, entropy thấp `len >= 6 & unique <= 2`, hoặc hỏi lặp ≥3 lần trong 10 phút).
  - Gắn cờ `is_quarantined = True` cho Prompt Injection (11 mẫu `EXTRA_INJECTION_PATTERNS` + `PROMPT_INJECTION_KEYWORDS`) để **tuyệt đối không lọt** vào Semantic Cache hay tập huấn luyện.
- **Tự phát hiện hỏi lại & Phân loại 6 nhóm lỗi (`classify_failure_category`):**
  - Nếu cùng `session_id` có câu hỏi mới trong vòng **120 giây** và lượt trước chưa được bấm 👍, lượt trước tự động bị đánh dấu `is_follow_up = TRUE`.
  - Phân 6 nhóm: `NONE`, `MISSING_DOC` (từ chối/BAD và điểm max < 0,015), `LOW_RETRIEVAL_SCORE` (điểm thấp hoặc khách phải hỏi lại), `AMBIGUOUS_INTENT` (câu quá ngắn ≤3–4 từ), `OUT_OF_SCOPE` (giá vàng, bitcoin, thời tiết, bóng đá...), `NEGATIVE_FEEDBACK_INACCURATE` (có nguồn nhưng khách bấm 👎).

### 6.2 Ba Tầng Vận Hành Tự Cải thiện (`scripts/`)
1. **Dữ liệu tổng hợp (`seed_synthetic_data.py`):** Giải quyết bài toán cold-start bằng 450 mẫu cân bằng (55% đạt 👍 từ `golden_questions.json`, 45% phân bố đều 5 nhóm lỗi từ 27 `UNANSWERABLE_TAXONOMY_TEMPLATES`), xuất ra [synthetic_chat_logs_latest.jsonl](../../backend/services/chatbot-service/eval/synthetic_chat_logs_latest.jsonl) (450 dòng).
2. **Học hằng ngày (`daily_learn.py` & `analyze_weaknesses.py`):**
   - Sinh 20 probe hằng ngày theo taxonomy lỗi.
   - **Auto-FAQ Cache Promotion:** Thăng hạng câu hỏi-đáp có `feedback = 1`, `crag_grade = 'GOOD'`, không spam/injection/refusal và được **≥ 3 người dùng khác nhau** bấm 👍 trong 14 ngày vào `semantic_cache`.
   - **Safe User Memories:** Lưu chủ đề quan tâm gần nhất (`interest_topic`) của user vào `user_memories` (TTL 30 ngày, chỉ giới hạn trong `SAFE_MEMORY_KEYS`: `preferred_language`, `interest_topic`, `preferred_channel`, `kyc_tier_hint`).
   - **Weakness Clustering:** Thuật toán gom cụm centroid cosine thuần NumPy (threshold `0.82` CLI / `0.88` khi gọi từ `daily_learn.py`), tạo báo cáo trong `weakness_reports` + [weakness_report_latest.json](../../backend/services/chatbot-service/eval/weakness_report_latest.json).
   - **Safe Parameter Tuning:** Khi có ≥ 20 lượt trong ngày, tăng `TOP_K` (tối đa `6`) nếu `refusal_rate > 25%`, hoặc hạ nhẹ (tối thiểu `4`) nếu `refusal_rate < 5%`.
3. **Huấn luyện hằng tuần & Evaluation Gate (`weekly_train.py`):**
   - Xuất cặp `(query, positives, negatives)` ra [training_dataset_latest.jsonl](../../backend/services/chatbot-service/eval/training_dataset_latest.jsonl) (hiện có **494 dòng**).
   - Khi đủ tối thiểu 20 cặp và chạy trên worker có `torch` + `sentence-transformers` (container slim inference mặc định chạy chế độ `dry_run=True` / `DATASET_ONLY`), fine-tune `multilingual-e5-small` bằng `MultipleNegativesRankingLoss`, sau đó chạy **Evaluation Gate** trên bộ 153 câu vàng: chỉ promote vào `ACTIVE_EMBED_MODEL` khi `recall_at_k`, `mrr`, và `graded_noinfo_refusal_rate` đều `>= baseline - 1e-4`; nếu tụt chỉ số, tự động xóa thư mục model ứng viên (`ROLLED_BACK`).

---

## 7. Giao Diện Mobile, Web Admin Portal & Bàn Giao CSKH Realtime

### 7.1 Mobile App Flutter (`LiveChatScreen` & Bàn giao CSKH)
- **Các điểm vào trên App:** Floating button ở `HomeScreen` (`ChatbotLottieAvatar` 84px), AppBar & thẻ "Chat với AI" ở `HelpCenterScreen`, `MoreScreen`, header `CardsScreen`, `BillInputScreen`. Route `/support/live-chat` thuộc nhóm public hỗ trợ cả khách chưa đăng nhập ([app_router.dart](../../mobile/lib/presentation/routes/app_router.dart#L120-L124)).
- **Trải nghiệm AI Chat ([live_chat_screen.dart](../../mobile/lib/presentation/screens/support/live_chat_screen.dart)):**
  - Gửi `POST /chat` kèm tối đa 6 tin nhắn `history` gần nhất, `session_id`, `client_context` (`platform`, `current_screen`, `app_version`).
  - Render Markdown tùy biến (`**số liệu tài chính**` tô màu thương hiệu, `` `code` `` badge, `*italic*`), chuyển **76** biểu tượng emoji từ AI thành inline icon Lucide đồng bộ qua [chat_icon_mapper.dart](../../mobile/lib/core/utils/chat_icon_mapper.dart).
  - Nút hành động deep-link 1 chạm (`suggested_action`), dải chip `quick_replies` cập nhật động, nút đánh giá **Hữu ích 👍 / Chưa đạt 👎** gọi `POST /chat/feedback`, thanh nhập liệu kính lỏng `AdaptiveLiquidGlassLayer` đồng bộ với `GlassTabBar.bottom`, Bottom Sheet hotline `1900 736 466`.
  - **Chủ đích UX sạch (Clean Banking UX):** Theo `live_chat_screen_test.dart`, Mobile nhận `sources` trong state nhưng **cố tình ẩn** tên tài liệu nguồn nội bộ và `thought_process` khỏi giao diện khách hàng bán lẻ.
- **Cơ chế Bàn giao sang Chuyên viên CSKH thật (Elixir Phoenix `:8097`):**
  - Không có kết nối backend-to-backend trực tiếp giữa `chatbot-service` và `realtime-chat-presence-service`. Khi khách bấm **"Gặp CSKH"** trên banner đầu màn hình, Mobile gọi `SupportRemoteDataSource.handoverToLiveAgent()` → `POST /api/v1/live-chat/handover` mang toàn bộ lịch sử hội thoại AI sang Elixir để tạo ticket `LIVE_CHAT` độ ưu tiên `HIGH`, đồng thời chuyển sang chế độ realtime 2 chiều qua STOMP `/topic/support/tickets/<ticketId>` (+ polling dự phòng 4 giây).

### 7.2 Web Admin Portal (`ChatbotManagement.tsx`)
Giao diện quản trị tại tab **`Trợ Lý AI Chatbot`** ([ChatbotManagement.tsx](../../frontend/cash-deposit-portal/src/components/ChatbotManagement.tsx)) phân quyền chặt chẽ giữa **TELLER** (chỉ kiểm tra Health & dùng khung test chat) và **MANAGER** (toàn quyền với 3 sub-tab):
1. **Tab 1 — Kiểm thử & Tài liệu KB:**
   - Khung test hội thoại giả lập được `testUserId` bất kỳ, hiển thị đầy đủ **Latency (ms)**, **Độ tin cậy (%)**, `suggested_action`, **cảnh báo `grounding_warnings`**, **badge nguồn KB bấm được** (gửi `clicked_source`), nút 👍/👎, khối **Chuỗi suy luận AI (`reasoning_steps` + `thinking_duration_ms`)**, và nút `quick_replies`.
   - Trình quản lý **CRUD tài liệu `.md`** trực tiếp trên UI (tạo mới, nạp nội dung để sửa, xóa kèm xóa vector trong `pgvector`, tự động re-ingest tăng dần).
2. **Tab 2 — Biểu đồ & Phân tích RAG:**
   - 4 thẻ KPI 14 ngày + biểu đồ Recharts (`AreaChart` xu hướng tổng/👍/👎/từ chối, `BarChart` phân bố 5 nhóm lỗi, `PieChart` tỷ lệ trạng thái request), danh sách 15 câu chưa trả lời gần nhất.
   - Bảng điều khiển MLOps: nút **"Sinh 450 mẫu (Offline)"**, **"Sinh 20 câu AI thật (Live)"**, **"Chạy Daily Learn"**, **"Tự động Training AI"** (`/admin/auto-train`), **"Xuất Markdown"** tải file báo cáo, nút **Duyệt báo cáo** điểm yếu và danh sách tối đa 8 cụm `WeaknessCluster`.
3. **Tab 3 — Tra cứu Log & Cache:**
   - Tra cứu log ẩn danh PII theo từ khóa & bộ lọc (`ALL`, `THUMBS_DOWN`, `WEAK`, `QUARANTINED`).
   - Xem & xóa từng mục trong `Semantic Cache / Auto-FAQ`.
   - Tinh chỉnh nóng **`rag_runtime_config`** (`TOP_K` 3–6, `CRAG_DISTINCTIVE_MAX_FREQ` 0,25–0,45) không cần khởi động lại container.

---

## 8. Đánh Giá Thực Nghiệm (Eval) & Bộ Kiểm Thử (Tests)

### 8.1 Bộ câu hỏi vàng (`golden_questions.json`) & Kết quả Benchmark (`eval/results_*.json`)
Bộ [golden_questions.json](../../backend/services/chatbot-service/eval/golden_questions.json) gồm **153 câu hỏi** phủ **18 domain** (**139 câu có đáp án** và **14 câu adversarial `expect_no_info: true`** ở ID 97–105, 129–133 như mua bitcoin, chuyển tiền sang Iran, gửi USD 7 năm, chuyển tiền qua Starlink...). Bộ [run_eval.py](../../backend/services/chatbot-service/eval/run_eval.py) đo thuần tầng retrieval (không tốn LLM).

| Cấu hình thử nghiệm (`k = 4`) | File kết quả | Recall@4 | Hit@4 | MRR | Latency TB / p95 | CRAG Refusal (Adversarial) | Ghi chú kỹ thuật |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| Baseline (`domain_on`, 105 câu, 15 domain) | `results_baseline.json` | 63,19% | 72,92% | 0,5703 | 5,6 / 8,2 ms | — | Trước khi mở rộng 18 domain |
| Baseline (`domain_off`, 105 câu, 15 domain) | `results_baseline.json` | 66,32% | 77,08% | 0,6007 | 7,9 / 9,2 ms | — | Cho thấy lọc domain cứng làm rớt câu đoán sai domain |
| Pre-CRAG Final (153 câu) | `results_final.json` | 66,19% | 80,58% | **0,6948** | 6,1 / 13,4 ms | — | Trước CRAG-lite & Multi-Query |
| **Production Hiện tại (`domain_on` + CRAG-lite + Multi-Query, không Rerank)** | **`results_optimized.json`** | **70,02%** | **85,61%** | **0,6942** | **19,0 / 23,0 ms** | **7,14%** (100% Sourced Pass) | **Cấu hình tốt nhất**: 125 corrective merges, xóa 12/25 ca "domain-filter bẫy" |
| Rerank CPU Preview (`bge-reranker-base`, 153 câu) | `results_rerank_preview.json` | 62,11% | 74,82% | 0,5534 | 10.499,5 / 14.975,6 ms | 7,14% | Quá chậm trên CPU (~10,5s) và tụt chất lượng |
| Rerank GPU 20×1500 (`bge-reranker-base`, 153 câu) | `results_rerank_gpu_20.json` | 62,11% | 74,82% | 0,5534 | 1.281,8 / 1.634,0 ms | 7,14% | GPU giảm latency nhưng vẫn tụt Hit@4 mạnh |
| Rerank GPU 12×900 (`bge-reranker-base`, 153 câu) | `results_rerank_gpu_12.json` | 66,55% | 81,29% | 0,6115 | 646,5 / 878,7 ms | 7,14% | Vẫn kém hơn RRF + CRAG-lite thuần (81,29% < 85,61%) → **Quyết định TẮT rerank** |

- **Phân tích theo từng Domain ở cấu hình tối ưu (`results_optimized.json`):**
  - Đạt **100% Hit@4** trên 10 domain: `ACCOUNT_OPENING_DOCS` (6), `BCA_VNEID_EKYC` (4), `BIOMETRICS` (3), `INSURANCE` (4), `MACRO_ECONOMICS` (5), `PHI_HAN_MUC` (6), `PROMOTIONS` (6), `SECURITY` (10), `SME_BUSINESS` (3), `TERMS_OF_SERVICE` (5).
  - Đạt **75%–89,5%**: `TRANSFER` (89,47%), `BILLS_TOPUP` (85,71%), `DISPUTE` (83,33%), `CARDS` (80,0%), `SAVINGS` (75,0%).
  - Domain còn thấp (điểm cần cải thiện tiếp): `FINANCIAL_ADVISORY` (60,0%, n=5), `LOANS` (46,15%, n=13), `GENERAL_ACCOUNT` (44,83%, n=29).
- **Báo cáo điểm yếu gần nhất (`weakness_report_latest.json`, ngày 04/12):** Gom 303 lượt yếu (từ bộ synthetic + probe ngày 04/12) thành 2 cụm: Cụm #0 (288 lượt, `MISSING_DOC` chủ đạo) và Cụm #1 (15 lượt `OUT_OF_SCOPE` về dự báo thời tiết).

### 8.2 Toàn bộ Bộ Kiểm Thử (Unit, Integration, E2E, Mobile, Web)

1. **15 Unit/Integration Test Suites (`backend/services/chatbot-service/tests/`, `unittest.TestCase`):**
   - `test_accuracy_focus_answers.py` (7 ca đúng trọng tâm), `test_chatbot_quality_guardrails.py` (5 nguyên tắc guardrails), `test_continuous_learning.py` (12 test vệ sinh log/clustering/eval gate/taxonomy), `test_conversational_context_multi_turn.py` (5 ca đa lượt), `test_deep_thinking_engine.py` (6 test suy luận & grounding), `test_financial_advisor_integration.py` (e2e tính lãi + Telex typo), `test_financial_calculator.py` (6 test toán tài chính), `test_long_query_handling.py` (5 kịch bản câu dài), `test_multi_query_crag.py` (18 test Multi-Query & CRAG-lite), `test_polyglot_service_routing.py` (2 test routing card/savings/lending), `test_production_hardening.py` (9 test rate limiter & `sanitize_user_id`), `test_quick_replies.py` (8 test Journey Matrix), `test_rag_upgrade.py` (9 test schema golden set, `FILE_DOMAIN_MAP`, config), `test_rate_config.py` (6 test chống lệch SSOT lãi suất với file `.md`), `test_vietnamese_nlp.py` (8 test chuẩn hóa Telex & hành trình).
   - *(Kiểm thử thực tế trên Python host ngoài Docker: chạy `python3 -m unittest discover -s backend/services/chatbot-service/tests -p "test_*.py"` ghi nhận **69 tests**, nhưng gặp **8 errors** (`ModuleNotFoundError: No module named 'psycopg'`) và **3 skipped** do các test import `rag_engine` phụ thuộc môi trường bên trong container Docker `chatbot-service`.)*
2. **2 Bộ Kiểm thử E2E Toàn luồng (`scripts/e2e/`):**
   - [22-ai-smart-financial-assistant-e2e.py](../../scripts/e2e/22-ai-smart-financial-assistant-e2e.py): Kiểm chứng 5 trụ cột qua Gateway thật (Zero-LLM balance & lịch sử giao dịch + soi log Docker xác nhận không lộ số dư, deep-link, PII tokenizer, giải đại từ `"nó"`, Hybrid Search QĐ 2345).
   - [23-chatbot-deep-e2e-audit.py](../../scripts/e2e/23-chatbot-deep-e2e-audit.py): Kiểm toán 10 phân hệ (Health, Auth Alice & Teller1, Guest FAQ/Balance, 8 loại dữ liệu cá nhân, Voucher Anti-Collision, Khẩn cấp khóa thẻ, OTP Phishing & Prompt Injection, Tính lãi, Tương thích route `app_router.dart`, Benchmark latency).
3. **11 Script Kiểm chứng Nghiệp vụ (`scripts/verify_*.py` ở root + bản trong `chatbot-service/scripts/verify_personalized_reminders_and_lifestyle.py`):** Bao phủ actionable options, Bộ Công An/NĐ 13, tính súc tích & suggestion bridging, contextual quick replies đa lượt, deep thinking, kinh tế vĩ mô, kho tri thức mở rộng, PFM 50/30/20, cô lập "vay ra vay/lãi ra lãi", hồ sơ mở tài khoản/vay, và nhắc nhở thông minh/lối sống.
4. **Client Tests:** Mobile có [live_chat_screen_test.dart](../../mobile/test/live_chat_screen_test.dart) (178 dòng) kiểm tra UI Liquid Glass, avatar Lottie, quick replies, zero `.md` / reasoning trace leak; Web Portal có [NewSubsystemsIntegration.test.tsx](../../frontend/cash-deposit-portal/src/components/__tests__/NewSubsystemsIntegration.test.tsx) và [Section2EndpointsIntegration.test.tsx](../../frontend/cash-deposit-portal/src/components/__tests__/Section2EndpointsIntegration.test.tsx) kiểm tra `ChatbotManagement` & phân quyền `MANAGER`/`TELLER`.

---

## 9. Phát Hiện Thực Tế, Điểm Lệch Code & Đề Xuất Hành Động

Trong quá trình rà soát toàn bộ mã nguồn, báo cáo ghi nhận **6 điểm lệch và rủi ro vận hành thực tế** cần xử lý để hệ thống sạch và đồng bộ 100%:

| Mức độ | Vị trí phát hiện | Thực trạng trong codebase | Khuyến nghị xử lý |
| :---: | :--- | :--- | :--- |
| **Cao** | [aaa.md](../../backend/services/chatbot-service/data/aaa.md) | File rác dài 211 dòng chứa nội dung copy từ DOM Web Admin Portal (`"con mje mm"`, menu sidebar...) bị lưu vào `data/` lúc test Portal ngày 04/12. File này không có trong `FILE_DOMAIN_MAP` (khiến `test_every_data_file_has_domain` bị fail và làm nhiễu index `GENERAL_ACCOUNT`). | Xóa qua API `DELETE /api/v1/chat/admin/kb-docs/aaa.md` (hoặc xóa file + xóa rows trong `parent_documents`/`ingest_state` và `TRUNCATE semantic_cache`). |
| **Trung bình** | [23-chatbot-deep-e2e-audit.py](../../scripts/e2e/23-chatbot-deep-e2e-audit.py#L302-L338) | Các mục 4.5–4.7 vẫn assert tên source cũ `"payment_service_cards_api"`, `"payment_service_savings_api"`, `"payment_service_loans_api"`, trong khi `rag_engine.py` đã chuyển sang polyglot và trả `"card_service_cards_api"`, `"savings_wealth_service_api"`, `"lending_service_api"`. | Cập nhật 3 assertion trong script E2E cho khớp với 3 polyglot microservices mới. |
| **Trung bình** | `scripts/verify_*.py` (11 file ở root + `backend/services/chatbot-service/scripts/verify_personalized_reminders_and_lifestyle.py`) | Các script verify gọi thẳng `http://localhost:8000/chat` mà không đính header `X-Internal-Key`, sẽ bị `verify_internal_key()` trả `401` khi `INTERNAL_API_KEY` có hiệu lực. | Bổ sung header `X-Internal-Key` (lấy từ `os.getenv("INTERNAL_API_KEY", "senhong-internal-chatbot-key-2026")`) vào helper request của các script hoặc đi qua Gateway `:8080`. |
| **Thấp** | [CHATBOT_AI_ASSISTANT_ARCHITECTURE.md](../../docs/architecture/CHATBOT_AI_ASSISTANT_ARCHITECTURE.md) | Tài liệu kiến trúc (cập nhật 28/11) vẫn mô tả cấu hình PyTorch CUDA GTX 1650 (`3072m`), 9 module, 3 API, 4 bảng DB, 63 file `.md`, và ghi nhầm Mobile hiển thị `thought_process` — chưa phản ánh bản ONNX CPU và hệ thống Continuous Learning hiện tại. | Cập nhật tài liệu kiến trúc lên phiên bản mới phản ánh đúng 21 module, ONNX CPU, 8 bảng DB và 21 endpoint (23 route). |
| **Thấp** | [live_chat_screen_test.dart](../../mobile/test/live_chat_screen_test.dart#L117) | Test widget tìm chuỗi notice cũ `'Kênh Trợ Lý Tự Động. Kênh kết nối trực tiếp'`, trong khi `live_chat_screen.dart` (L707) đã đổi thành `'Kênh Trợ Lý AI Sen Hồng. Bấm "Gặp CSKH" để chat trực tiếp thời gian thực.'`. | Cập nhật chuỗi kỳ vọng trong `live_chat_screen_test.dart`. |
| **Vận hành** | [rate_limiter.py](../../backend/services/chatbot-service/app/rate_limiter.py#L2-L4) & [weekly_train.py](../../backend/services/chatbot-service/scripts/weekly_train.py#L131-L135) | (1) `SlidingWindowRateLimiter` lưu trên RAM nên chỉ chính xác ở cấu hình 1 worker; nếu scale nhiều replicas cần chuyển sang Redis. (2) `weekly_train.py` cần worker ngoài có `torch`/`sentence-transformers` để fine-tune thật và chưa có sẵn `eval/baseline_metrics.json` trên đĩa. | Khi scale >1 worker, chuyển rate limiter sang Redis đã có sẵn; chạy `run_eval.py --domain on --json eval/baseline_metrics.json` trước khi chạy fine-tune offline lần đầu. |
