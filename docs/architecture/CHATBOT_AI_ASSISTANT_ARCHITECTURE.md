# Kiến Trúc Trợ Lý AI Chatbot (Chatbot-Service) — Từ Backend Đến Mobile

> Báo cáo tổng quan kiến trúc hệ thống chatbot RAG của Sen Hồng Bank: luồng dữ liệu từ
> Flutter mobile qua Gateway đến chatbot-service, pipeline RAG, tầng tri thức pgvector,
> và các điểm cấu hình vận hành. Số liệu trong tài liệu là kết quả **đo thực tế** trên
> eval harness 153 golden questions (`eval/run_eval.py`) và test E2E qua Gateway/tunnel.
> Cập nhật: 2026-11-28.

---

## 1. Bức tranh tổng thể

```mermaid
flowchart LR
    subgraph MOBILE["📱 Mobile Flutter"]
        A1["live_chat_screen.dart<br/>Dio POST /chat"]
        A2["AuthInterceptor<br/>Bearer JWT (SecureStorage)"]
    end

    subgraph EDGE["🌐 Edge"]
        G1["ngrok tunnel<br/>drove-bats-joyous.ngrok-free.dev"]
        G2["API Gateway :8080<br/>Route chatbot-service-chat<br/>JwtAuthenticationFilter<br/>+X-Internal-Key"]
    end

    subgraph CHAT["🤖 chatbot-service :8000 (FastAPI, GPU)"]
        D["Multi-Tier Dispatch<br/>L1 Guardrails → L1.5 Disambiguation<br/>→ L1.6 Long-query → L1.7 App Catalog<br/>→ L2 JeV Gatekeeper → L3 ReAct Agent<br/>→ Fallback RAG"]
        RAG["AdvancedRAGEngine<br/>Hybrid RRF + Multi-Query + CRAG-lite<br/>+ Semantic Cache"]
        LLM["Gemini flash-lite<br/>3-key failover, JSON mode"]
        EXT["_extractive_fallback_answer()<br/>QA thuần (không LLM)"]
    end

    subgraph DATA["🗄️ Tri thức & dữ liệu"]
        P1[("Postgres pgvector :5438<br/>parent_documents<br/>knowledge_chunks vector(384)<br/>semantic_cache, ingest_state")]
        M1["data/*.md — 63 file<br/>kiến thức ngân hàng VN"]
        SVC1["wallet/payment/identity/<br/>notification :808x"]
    end

    A1 --> A2 --> G1 --> G2 --> D
    D -->|nội bộ| SVC1
    D -->|fallback| RAG
    RAG --> P1
    M1 -.->|/admin/ingest| P1
    RAG --> LLM
    LLM -.->|failover| EXT
    RAG -.->|fallback_context| EXT
```

- **Mobile** (Flutter, Clean Architecture) gọi `POST {baseUrl}/chat` với JWT từ
  `AuthInterceptor` (FlutterSecureStorage).
- **Edge**: mặc định qua ngrok tunnel; trong mạng LAN dùng `http://10.0.2.2:8080` (emulator
  Android) hoặc `localhost:8080` (iOS Simulator). Gateway xác thực JWT rồi tiêm
  `X-Internal-Key` trước khi chuyển xuống chatbot-service.
- **chatbot-service** là service Python duy nhất trong hệ 7 microservices, chia sẻ GPU
  GTX 1650 với ekyc-ai-service.

---

## 2. Tầng Dispatch Multi-Tier (trước khi chạm RAG)

Câu hỏi đi qua các lớp chặn nhanh→chậm; **chỉ lớp cuối cùng mới chạy RAG**:

| Lớp | Chức năng | Chi phí | Ví dụ chặn |
|---|---|---|---|
| **L1 Security Guardrails** | Regex deterministic OTP/PIN/fraud | <1ms | "cho tôi OTP của bạn" → từ chối cứng |
| **L1.5 Disambiguation** | Rewrite đa lượt (đại từ "nó/đó/thẻ này"), hỏi lại câu mơ hồ | <1ms | "lãi suất của nó sao rồi" → nối ngữ cảnh lượt trước |
| **L1.6 Long-query** | Kịch bản canned cho câu hỏi dài đa ý định (~19 kịch bản) | <1ms | "so sánh kỳ hạn 12 vs 24 + rút trước hạn TT04" → trả lời có cấu trúc |
| **L1.7 App Catalog** | Danh mục tính năng app: hướng dẫn cách làm / lead action | <1ms | "cách khóa thẻ" → hướng dẫn theo màn hình app |
| **L2 JeV Gatekeeper** | Router "System One" zero-LLM; `DIVERT_INTERNAL_*` fetch dữ liệu thật từ microservice | <10ms | "kiểm tra số dư" → gọi wallet-service :8082 trả số dư thật |
| **L3 ReAct Agent** | Agent tool-calling (LlamaIndex-style loop): `get_account_summary`, `get_recent_transactions`, `calculate_interest`, `search_knowledge_base`… | 1 vòng LLM | "tính lãi 50 triệu 12 tháng" → tool `calculate_interest` |
| **Fallback RAG** | `AdvancedRAGEngine.query()` — pipeline đầy đủ bên dưới | ~1.5–3.5s | câu hỏi chính sách/tài liệu |

> Quy tắc trải nghiệm: câu hỏi nghiệp vụ tài liệu mới đến RAG; câu hỏi dữ liệu cá nhân/
> giao dịch được trả từ microservice nội bộ (đúng kiến trúc database-per-service, không
> join chéo DB).

---

## 3. Pipeline RAG — `AdvancedRAGEngine.query()`

```mermaid
sequenceDiagram
    participant Q as Câu hỏi (PII-tokenized)
    participant NLP as vietnamese_nlp
    participant E as e5-small (GPU)
    participant C as Semantic Cache (pgvector)
    participant S as Hybrid Search RRF (SQL)
    participant CR as CRAG-lite
    participant RR as Rerank (tùy chọn, GPU)
    participant P as Prompt Gemini

    Q->>NLP: normalize (NFC, sửa Telex, mở rộng viết tắt)
    NLP->>NLP: generate_query_variants (zero-LLM, ≤2)
    NLP->>E: embed batch [gốc + variants]
    Q->>C: truy vấn khi không có history (dist ≤ 0.040 + Anti-Collision + TTL 7 ngày)
    C-->>Q: hit → trả <10ms (phần lớn câu lặp)
    Q->>S: pool có-lọc (domain) + pool không-lọc + pool variants
    S->>CR: merge: giữ top-3 pool có-lọc, lấp slot từ pool gộp (RRF)
    CR->>CR: grade: tần suất corpus + entity-vắng → GOOD/WEAK/BAD
    CR-->>Q: BAD → từ chối trung thực (không gọi LLM)
    CR->>RR: (RERANK_ENABLED=true) chấm preview
    CR->>P: context đã compress + dedupe + rates SSOT + promo live + calc (chỉ khi có amount)
    P-->>Q: JSON {answer, quick_replies, suggested_action}
```

### 3.1 Ánh xạ 9 kỹ thuật RAG (theo tài liệu "9 kỹ thuật RAG nâng cao")

| # | Kỹ thuật | Trạng thái | Hiện thực |
|---|---|---|---|
| 1 | Reranking | ✅ Có, **mặc định TẮT** | Cross-encoder `BAAI/bge-reranker-base` trên preview; đo GPU 28/11: bật làm hit rate **tụt** 85.6% → 74.8–81.3% → tắt. Bật lại chỉ khi thay model multilingual mạnh hơn |
| 2 | Hybrid Search | ✅ | pgvector cosine + `tsvector` FTS (`immutable_unaccent` cho tiếng Việt) gộp RRF k=60 trong 1 SQL; HNSW + GIN + btree domain |
| 3 | Chunking | ✅ | Structure-aware: cắt heading `#{1,3}` → parent; bullet-aware / word-window 120 từ **overlap 20 từ (~17%)** |
| 4 | Multi-Query | ✅ | `generate_query_variants()` deterministic zero-LLM, accent-tolerant regex; embed batch 1 lượt; gộp RRF-of-RRF |
| 5 | Parent Document | ✅ | Tìm child `knowledge_chunks`, `GROUP BY parent` trả `parent_documents` (giữ bảng lãi suất/phí nguyên vẹn) |
| 6 | Context Compression | ✅ | Extractive token-overlap 800 ký tự/parent + **dedupe dòng trùng** giữa các block (giữ dòng bảng `\|`) |
| 7 | HyDE | ❌ Bỏ | Cần 1 vòng LLM trước retrieval — xung đột budget 7s; Multi-Query zero-LLM giải cùng bài toán recall |
| 8 | Self-RAG | ❌ Bỏ | Dispatch Multi-Tier (L1→L3) đã quyết định luồng trước khi tới RAG |
| 9 | CRAG-lite | ✅ | Corrective merge (pool không-lọc lấp slot sau top-3 pool có-lọc — sửa domain-filter bẫy) + grader zero-LLM "tự học từ corpus" |

### 3.2 CRAG Grader — chấm điểm không stoplist tay

- Xây lexicon tần suất corpus (lazy, rebuild sau ingest): signal (unigram ≥3 ký tự +
  bigram liền kề, bỏ dấu) → tỉ lệ parent chứa nó.
- Signal "đặc trưng" = freq < `CRAG_DISTINCTIVE_MAX_FREQ` (0.35). `"ngan hang"/"tai khoan"`
  freq≈1 tự loại; `bitcoin/iran/starlink` freq=0 là đặc trưng.
- **BAD** (→ từ chối trung thực, không gọi LLM): ngữ cảnh không hỗ trợ tín hiệu đặc trưng
  nào, HOẶC câu hỏi nhắc unigram freq=0 (≥4 ký tự) vắng hoàn toàn khỏi KB với hỗ trợ < 2.
- **WEAK** → hạ `confidence_score` xuống ≤0.75; **BAD** → ≤0.45 + `grounding_warnings`
  (mobile hiển thị mức tin cậy trung thực thay vì 0.99 cứng).

### 3.3 Robo-Advisor & dữ liệu động

- Khối "DỮ LIỆU TÍNH TOÁN TÀI CHÍNH (BẮT BUỘC SỬ DỤNG CHÍNH XÁC)" chỉ được inject khi
  câu hỏi **có số tiền cụ thể** (`extract_amount_from_text`: "50tr/50 triệu/1 tỷ/500k/…").
  Không có amount → LLM so sánh định tính từ tài liệu, không gán 200 triệu mặc định.
- Live vouchers từ notification-service được prepend khi câu hỏi khuyến mãi.
- `rate_config.py` là SSOT lãi suất (CASA, tiết kiệm theo kỳ hạn, vay) — inject vào prompt.

### 3.4 LLM & fallback

- Gemini `gemini-3.5-flash-lite` qua endpoint OpenAI-compatible; JSON mode
  (`{answer, quick_replies, suggested_action}`); temperature 0.1.
- Failover: 3 API keys xoay ngẫu nhiên, budget 7s, timeout từng call 4s.
- Sập LLM → `_extractive_fallback_answer()`: QA thuần không LLM (keyword canned + extractive
  theo block `##`/`- **Hỏi:`) — chatbot vẫn trả lời khi Gemini chết.
- Output qua `sanitize_and_validate_output` + whitelist route Flutter (`VALID_APP_ROUTES`).

---

## 4. Tầng tri thức — Ingestion & pgvector

```mermaid
flowchart TB
    F["data/*.md (63 file VN)"] -->|"POST /admin/ingest<br/>(force?) hoặc lifespan auto khi DB rỗng"| H["SHA-256 vs ingest_state<br/>→ chỉ nạp file đổi"]
    H --> P["Cắt heading #{1,3} → parent_documents<br/>(domain theo FILE_DOMAIN_MAP)"]
    P --> C["Child: bullet-block hoặc word-window<br/>120 từ + overlap 20 từ"]
    C --> B["Breadcrumb context<br/>passage: [Tài liệu > Mục > Hạng mục > phụ đề]"]
    B --> E["e5-small embed BATCH 32 (GPU VRAM)"]
    E --> D[("knowledge_chunks<br/>vector(384) HNSW + tsvector GIN<br/>+ btree domain")]
    D -.->|"TRUNCATE khi có file đổi"| SC[("semantic_cache")]
```

- **Bảng**: `parent_documents(id, source_file, heading, parent_content, domain)`,
  `knowledge_chunks(parent_id FK CASCADE, chunk_content, embedding vector(384), tsv_content
  GENERATED … STORED, domain)`, `semantic_cache(query_embedding vector(384), response_json,
  created_at)`, `ingest_state(source_file PK, content_hash, chunk_count)`.
- Hiện trạng: **845 child chunks / 63 file** sau re-ingest có overlap (trước: 784).
- Schema tạo idempotent trong code (`_init_db_schema`), không có migration SQL riêng.

---

## 5. GPU (GTX 1650 4GB)

- Dockerfile cài **torch CUDA (PyPI bundle cu13x)**; `EMBED_DEVICE/RERANK_DEVICE=auto` →
  `cuda` khi host có nvidia-container-toolkit, không thì tự về CPU (không crash).
- e5-small chạy trên VRAM (query embed + ingest batch encode); compose có GPU reservation
  giống ekyc-ai-service, `mem_limit: 3072m`.
- Reranker (khi bật) load lazy lên GPU; đo 28/11: 12×900 = **361ms**, 20×1500 = **1.1s**
  (so CPU cũ +6.7s). *Hiện tắt vì làm chất lượng tụt — xem §3.1.*

---

## 6. Hợp đồng API

| Endpoint | Auth | Mô tả |
|---|---|---|
| `POST /api/v1/chat` (cả `/chat`) | Gateway: JWT + `X-Internal-Key` (tiêm tự động) | Điểm chat chính; rate-limit 20 phút/user |
| `POST /admin/ingest?force=` | `X-Internal-Key` | Re-ingest tăng dần; `force=true` nạp lại toàn bộ |
| `GET /health` | không | `vector_db_ready`, `total_vectors`, `llm_configured`… |

**Request (đúng shape Flutter gửi)**

```json
{
  "question": "so sánh kỳ hạn tiết kiệm 6 và 12 tháng",
  "history": [{"role": "user", "content": "…"}, {"role": "assistant", "content": "…"}],
  "client_context": {"platform": "flutter_mobile", "current_screen": "/support/live-chat",
                     "app_version": "3.2.0", "timestamp": "2026-11-28T06:47:00Z"}
}
```

**Response — các field mobile tiêu thụ** (`live_chat_screen.dart`):
`answer, sources[], quick_replies[], suggested_action{type,label,route}, thought_process,
reasoning_steps[], thinking_duration_ms, confidence_score, grounding_warnings[], latency_ms`.
`route` được validate chống whitelist `VALID_APP_ROUTES` trước khi trả về mobile.

---

## 7. Số liệu đo được (eval 153 golden questions, thuần retrieval)

| Metric | Trước tối ưu | **Sau** | Ghi chú |
|---|---|---|---|
| Recall@4 | 67.6% | **70.0%** | |
| Hit rate@4 | 81.3% | **85.6%** | +6 câu ròng (12 gain / 6 loss nhờ CRAG merge) |
| MRR | 0.684 | **0.694** | |
| FINANCIAL_ADVISORY | 20% | **60%** | domain-filter bẫy đã sửa |
| CARDS | 60% | **80%** | |
| INSURANCE / PHI_HAN_MUC / ACCOUNT_OPENING_DOCS | 75–83% | **100%** | |
| No-info (adversarial) | retrieval luôn trả gì đó | **7.1% bị từ chối ở retrieval**, 0 false-refusal trên câu thật | phần còn lại nhờ prompt LLM từ chối |
| p95 retrieval | 13.4ms | **~23ms** | +1 SQL không-lọc + variants |
| Semantic cache | <10ms, không TTL | <10ms, **TTL 7 ngày** + anti-collision ý định | |

Kết quả nguyên nhân chính của +hit: **12/25 miss cũ là "domain-filter bẫy"** (file đúng đứng
top khi bỏ lọc nhưng bị filter loại) — CRAG merge lấp slot 4 từ pool gộp xử lý hết nhóm này.

---

## 8. Vận hành & cấu hình quan trọng

| Knob | Mặc định | Ý nghĩa |
|---|---|---|
| `TOP_K` | 4 | số parent vào context (mỗi parent ≤800 ký tự sau compress) |
| `MULTI_QUERY_ENABLED / _MAX_VARIANTS` | true / 2 | variant zero-LLM |
| `CRAG_ENABLED / CRAG_DISTINCTIVE_MAX_FREQ` | true / 0.35 | corrective merge + grader corpus-freq |
| `RERANK_ENABLED` | **false** | bật chỉ sau khi đo lại `eval/run_eval.py --rerank` (đo 28/11: làm tụt hit) |
| `RERANK_CANDIDATES / _PREVIEW_CHARS` | 12 / 900 | chỉ có tác dụng khi rerank bật (0.36s GPU) |
| `CHILD_CHUNK_OVERLAP_WORDS` | 20 | overlap word-window; đổi → phải re-ingest force |
| `SEMANTIC_CACHE_TTL_SECONDS` | 604800 | 0 = tắt TTL |
| `EMBED_DEVICE / RERANK_DEVICE` | auto | auto → cuda nếu có GPU |

**Quy tắc vận hành**
- Đổi tài liệu `data/*.md` → chỉ cần `POST /admin/ingest` (incremental theo content_hash,
  tự TRUNCATE semantic_cache). Đổi thuật toán chunking/embedding → `?force=true`.
- Re-ingest force mất ~2 phút cho 63 file (batch encode GPU).
- Câu hỏi qua eval **không tốn LLM** — dùng khi chỉnh ngưỡng: `docker compose exec
  chatbot-service python eval/run_eval.py --k 4 --domain on --crag on [--rerank] --json …`.
- Test suite: `python -m unittest` style, 13 file trong `tests/` (pytest chưa cài trong
  container — chạy qua bootstrap `sys.path` như các file test hiện có).
- Sau khi sửa code: `graphify update .` (quy tắc AGENTS.md).

---

## 9. Bảng đồ thành phần file (backend/services/chatbot-service)

| File | Vai trò |
|---|---|
| `app/rag_engine.py` | `AdvancedRAGEngine` — dispatch, RAG, CRAG, cache, ingest, LLM failover (~3.7k dòng) |
| `app/vietnamese_nlp.py` | Chuẩn hóa tiếng Việt, `generate_query_variants`, lexical signals/support, quick replies |
| `app/long_query_handler.py` | ~19 kịch bản canned câu dài (có guard dispute cho nhánh "hoàn tiền") |
| `app/banking_agent.py` | ReAct agent + tool `_search_knowledge_base` (có Multi-Query + CRAG) |
| `app/jev_system_one.py` | Gatekeeper zero-LLM định tuyến dữ liệu nội bộ |
| `app/financial_calculator.py` | Lãi kép/amortization + `extract_amount_from_text` |
| `app/rate_config.py` | SSOT lãi suất |
| `app/guardrails.py` | PII tokenize/detokenize, regex OTP/PIN/fraud |
| `app/main.py` | FastAPI: /chat, /admin/ingest, /health, rate-limit middleware |
| `eval/run_eval.py` + `eval/golden_questions.json` | Eval harness thuần retrieval (153 câu, 14 adversarial) |
| `mobile/lib/presentation/screens/support/live_chat_screen.dart` | UI chat Flutter — payload/response contract |

---

*Tài liệu sinh từ phiên tối ưu 28/11/2026: thêm Multi-Query + CRAG-lite, overlap chunking,
batch embed, cache TTL, GPU CUDA; đo và tắt rerank; sửa bug routing dispute và Robo-Advisor
gán amount mặc định. Sửa code xong nhớ `graphify update .`.*
