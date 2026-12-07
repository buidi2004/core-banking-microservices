import os
from pathlib import Path
from typing import Dict, List, Tuple

try:
    from pydantic_settings import BaseSettings
    class Settings(BaseSettings):
        DATABASE_URL: str = os.getenv(
            "DATABASE_URL",
            "postgresql://chatbot_db_user:ChatbotDb#Secure2025!@postgres-chatbot:5432/ewallet_chatbot_db"
        )
        WALLET_SERVICE_URL: str = os.getenv(
            "WALLET_SERVICE_URL",
            "http://wallet-service:8082"
        )
        PAYMENT_SERVICE_URL: str = os.getenv(
            "PAYMENT_SERVICE_URL",
            "http://payment-service:8083"
        )
        IDENTITY_SERVICE_URL: str = os.getenv(
            "IDENTITY_SERVICE_URL",
            "http://identity-service:8081"
        )
        NOTIFICATION_SERVICE_URL: str = os.getenv(
            "NOTIFICATION_SERVICE_URL",
            "http://notification-service:8085"
        )
        CARD_SERVICE_URL: str = os.getenv(
            "CARD_SERVICE_URL",
            "http://card-service:8087"
        )
        SAVINGS_SERVICE_URL: str = os.getenv(
            "SAVINGS_SERVICE_URL",
            "http://savings-wealth-service:8099"
        )
        LENDING_SERVICE_URL: str = os.getenv(
            "LENDING_SERVICE_URL",
            "http://lending-service:8089"
        )
        LLM_BASE_URL: str = os.getenv(
            "LLM_BASE_URL", 
            "https://generativelanguage.googleapis.com/v1beta/openai/"
        )
        LLM_API_KEY: str = os.getenv(
            "LLM_API_KEY", 
            os.getenv("GEMINI_API_KEY", os.getenv("OPENAI_API_KEY", ""))
        )
        LLM_BACKUP_API_KEY: str = os.getenv(
            "LLM_BACKUP_API_KEY", 
            ""
        )
        LLM_TERTIARY_API_KEY: str = os.getenv(
            "LLM_TERTIARY_API_KEY", 
            ""
        )
        LLM_MODEL: str = os.getenv("LLM_MODEL", "gemini-3.5-flash-lite")
        EMBED_DEVICE: str = os.getenv("EMBED_DEVICE", "auto")  # auto|cuda|cpu
        RERANK_DEVICE: str = os.getenv("RERANK_DEVICE", "auto")  # auto|cuda|cpu
        EMBED_MODEL: str = os.getenv("EMBED_MODEL", "intfloat/multilingual-e5-small")
        DATA_DIR: str = os.getenv(
            "DATA_DIR", 
            str(Path(__file__).resolve().parent.parent / "data")
        )
        TOP_K: int = int(os.getenv("TOP_K", "4"))
        # Ngưỡng từ chối theo khoảng cách vector: ĐO THỰC TẾ trên golden set — khoảng cách
        # câu adversarial (max 0.148) VÀ câu có nguồn (max 0.173) chồng lấn hoàn toàn,
        # không ngưỡng nào tách được → mặc định TẮT (0 = disabled), giữ env knob để thử nghiệm.
        MAX_DISTANCE: float = float(os.getenv("MAX_DISTANCE", "0.0"))
        # ===== RAG dữ liệu lớn: lọc domain + rerank cross-encoder =====
        # Bật rerank production: RERANK_ENABLED=true và nâng mem_limit chatbot-service
        # lên 2g trong docker-compose.yml (model bge-reranker-base ~1.1GB fp32 CPU).
        RERANK_ENABLED: bool = os.getenv("RERANK_ENABLED", "false").strip().lower() in ("1", "true", "yes", "on")
        RERANK_MODEL: str = os.getenv("RERANK_MODEL", "BAAI/bge-reranker-base")
        RERANK_CANDIDATES: int = int(os.getenv("RERANK_CANDIDATES", "20"))
        RERANK_MIN_SCORE: float = float(os.getenv("RERANK_MIN_SCORE", "-5.0"))
        # Rerank trên preview rút gọn thay vì toàn bộ parent_content: cross-encoder
        # max_length=512 token nên phần vượt preview gần như bị truncate sẵn — cắt
        # preview giảm mạnh chi phí CPU mà không mất tín hiệu chấm điểm đáng kể.
        RERANK_PREVIEW_CHARS: int = int(os.getenv("RERANK_PREVIEW_CHARS", "1500"))
        # Chỉ chạy rerank khi chênh lệch điểm RRF top-1 và top-2 nhỏ hơn ngưỡng (0 = luôn chạy)
        RERANK_SCORE_GAP_THRESHOLD: float = float(os.getenv("RERANK_SCORE_GAP_THRESHOLD", "0.008"))
        # Tách từ ghép tiếng Việt cho FTS tsvector ('simple' + compound tokens)
        VIETNAMESE_COMPOUND_FTS_ENABLED: bool = os.getenv("VIETNAMESE_COMPOUND_FTS_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        # Trọng số RRF (vector_weight, keyword_weight) theo domain — tune trên dev/heldout
        DOMAIN_RRF_WEIGHTS: Dict[str, Tuple[float, float]] = {
            "DEFAULT": (1.0, 1.0),
            "TRANSFER": (1.0, 1.0),
        }
        # ===== Multi-Query Retrieval (kỹ thuật RAG #4: một câu hỏi, nhiều góc nhìn) =====
        # Sinh query variant DETERMINISTIC (alias viết tắt + đồng nghĩa ngân hàng, zero-LLM)
        # rồi gộp kết quả theo RRF. MULTI_QUERY_MAX_VARIANTS = số variant tối đa thêm vào
        # (không tính query gốc). 0 variant sinh ra → pipeline chạy single-query như cũ.
        MULTI_QUERY_ENABLED: bool = os.getenv("MULTI_QUERY_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        MULTI_QUERY_MAX_VARIANTS: int = int(os.getenv("MULTI_QUERY_MAX_VARIANTS", "2"))
        # ===== CRAG-lite: Corrective RAG (kỹ thuật #9: Retrieve → Check → Correct → Answer) =====
        # Corrective merge: pool không-lọc lấp slot sau top-3 pool có-lọc (sửa domain-filter bẫy).
        # Grading (zero-LLM): câu hỏi chỉ bị chấm BAD khi nó có tín hiệu "đặc trưng" (token/bigram
        # xuất hiện trong < CRAG_DISTINCTIVE_MAX_FREQ số parent của KB — tự học từ corpus,
        # không cần stoplist tay) mà KHÔNG tín hiệu đặc trưng nào có trong ngữ cảnh.
        CRAG_ENABLED: bool = os.getenv("CRAG_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        CRAG_DISTINCTIVE_MAX_FREQ: float = float(os.getenv("CRAG_DISTINCTIVE_MAX_FREQ", "0.35"))
        # ===== Chunking (kỹ thuật #3): overlap giữa các child chunk word-window =====
        CHILD_CHUNK_OVERLAP_WORDS: int = int(os.getenv("CHILD_CHUNK_OVERLAP_WORDS", "20"))
        # ===== Khử trùng lặp retrieval (Cosine > 0.95 + MMR nhẹ) =====
        DEDUP_COSINE_THRESHOLD: float = float(os.getenv("DEDUP_COSINE_THRESHOLD", "0.95"))
        MMR_LAMBDA: float = float(os.getenv("MMR_LAMBDA", "0.88"))
        # ===== Semantic cache TTL (giây) — 0 = không TTL (giữ hành vi cũ) =====
        SEMANTIC_CACHE_TTL_SECONDS: int = int(os.getenv("SEMANTIC_CACHE_TTL_SECONDS", str(7 * 86400)))
        # Bước 4 & 5: Structured LLM NLU, Long-Context Escalation & Model Cascade
        STRUCTURED_NLU_ENABLED: bool = os.getenv("STRUCTURED_NLU_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        LONG_CONTEXT_ESCALATION_ENABLED: bool = os.getenv("LONG_CONTEXT_ESCALATION_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        MODEL_CASCADE_ENABLED: bool = os.getenv("MODEL_CASCADE_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        ESCALATION_LLM_MODEL: str = os.getenv("ESCALATION_LLM_MODEL", "gemini-2.5-flash")
        MAX_LONG_CONTEXT_CHARS: int = int(os.getenv("MAX_LONG_CONTEXT_CHARS", "45000"))
        # Production hardening: giới hạn tần suất chat theo user/IP (sliding window 60s)
        RATE_LIMIT_PER_MINUTE: int = int(os.getenv("RATE_LIMIT_PER_MINUTE", "20"))
        INTERNAL_API_KEY: str = os.getenv(
            "INTERNAL_API_KEY",
            "senhong-internal-chatbot-key-2026"
        )

        @property
        def api_keys(self) -> List[str]:
            keys: List[str] = []
            for k in [self.LLM_API_KEY, self.LLM_BACKUP_API_KEY, self.LLM_TERTIARY_API_KEY]:
                if k and k.strip() and k.strip() not in keys:
                    keys.append(k.strip())
            return keys

        class Config:
            env_file = ".env"
            extra = "ignore"
except ImportError:
    class Settings:
        DATABASE_URL: str = os.getenv(
            "DATABASE_URL",
            "postgresql://chatbot_db_user:ChatbotDb#Secure2025!@postgres-chatbot:5432/ewallet_chatbot_db"
        )
        WALLET_SERVICE_URL: str = os.getenv(
            "WALLET_SERVICE_URL",
            "http://wallet-service:8082"
        )
        PAYMENT_SERVICE_URL: str = os.getenv(
            "PAYMENT_SERVICE_URL",
            "http://payment-service:8083"
        )
        IDENTITY_SERVICE_URL: str = os.getenv(
            "IDENTITY_SERVICE_URL",
            "http://identity-service:8081"
        )
        NOTIFICATION_SERVICE_URL: str = os.getenv(
            "NOTIFICATION_SERVICE_URL",
            "http://notification-service:8085"
        )
        CARD_SERVICE_URL: str = os.getenv(
            "CARD_SERVICE_URL",
            "http://card-service:8087"
        )
        SAVINGS_SERVICE_URL: str = os.getenv(
            "SAVINGS_SERVICE_URL",
            "http://savings-wealth-service:8099"
        )
        LENDING_SERVICE_URL: str = os.getenv(
            "LENDING_SERVICE_URL",
            "http://lending-service:8089"
        )
        LLM_BASE_URL: str = os.getenv(
            "LLM_BASE_URL", 
            "https://generativelanguage.googleapis.com/v1beta/openai/"
        )
        LLM_API_KEY: str = os.getenv(
            "LLM_API_KEY", 
            os.getenv("GEMINI_API_KEY", os.getenv("OPENAI_API_KEY", ""))
        )
        LLM_BACKUP_API_KEY: str = os.getenv(
            "LLM_BACKUP_API_KEY", 
            ""
        )
        LLM_TERTIARY_API_KEY: str = os.getenv(
            "LLM_TERTIARY_API_KEY", 
            ""
        )
        LLM_MODEL: str = os.getenv("LLM_MODEL", "gemini-3.5-flash-lite")
        EMBED_DEVICE: str = os.getenv("EMBED_DEVICE", "auto")  # auto|cuda|cpu
        RERANK_DEVICE: str = os.getenv("RERANK_DEVICE", "auto")  # auto|cuda|cpu
        EMBED_MODEL: str = os.getenv("EMBED_MODEL", "intfloat/multilingual-e5-small")
        DATA_DIR: str = os.getenv(
            "DATA_DIR", 
            str(Path(__file__).resolve().parent.parent / "data")
        )
        TOP_K: int = int(os.getenv("TOP_K", "4"))
        # Ngưỡng từ chối theo khoảng cách vector: ĐO THỰC TẾ trên golden set — khoảng cách
        # câu adversarial (max 0.148) VÀ câu có nguồn (max 0.173) chồng lấn hoàn toàn,
        # không ngưỡng nào tách được → mặc định TẮT (0 = disabled), giữ env knob để thử nghiệm.
        MAX_DISTANCE: float = float(os.getenv("MAX_DISTANCE", "0.0"))
        # ===== RAG dữ liệu lớn: lọc domain + rerank cross-encoder =====
        # Bật rerank production: RERANK_ENABLED=true và nâng mem_limit chatbot-service
        # lên 2g trong docker-compose.yml (model bge-reranker-base ~1.1GB fp32 CPU).
        RERANK_ENABLED: bool = os.getenv("RERANK_ENABLED", "false").strip().lower() in ("1", "true", "yes", "on")
        RERANK_MODEL: str = os.getenv("RERANK_MODEL", "BAAI/bge-reranker-base")
        RERANK_CANDIDATES: int = int(os.getenv("RERANK_CANDIDATES", "20"))
        RERANK_MIN_SCORE: float = float(os.getenv("RERANK_MIN_SCORE", "-5.0"))
        RERANK_PREVIEW_CHARS: int = int(os.getenv("RERANK_PREVIEW_CHARS", "1500"))
        RERANK_SCORE_GAP_THRESHOLD: float = float(os.getenv("RERANK_SCORE_GAP_THRESHOLD", "0.008"))
        VIETNAMESE_COMPOUND_FTS_ENABLED: bool = os.getenv("VIETNAMESE_COMPOUND_FTS_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        DOMAIN_RRF_WEIGHTS: Dict[str, Tuple[float, float]] = {
            "DEFAULT": (1.0, 1.0),
            "TRANSFER": (1.0, 1.0),
        }
        MULTI_QUERY_ENABLED: bool = os.getenv("MULTI_QUERY_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        MULTI_QUERY_MAX_VARIANTS: int = int(os.getenv("MULTI_QUERY_MAX_VARIANTS", "2"))
        CRAG_ENABLED: bool = os.getenv("CRAG_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        CRAG_DISTINCTIVE_MAX_FREQ: float = float(os.getenv("CRAG_DISTINCTIVE_MAX_FREQ", "0.35"))
        CHILD_CHUNK_OVERLAP_WORDS: int = int(os.getenv("CHILD_CHUNK_OVERLAP_WORDS", "20"))
        DEDUP_COSINE_THRESHOLD: float = float(os.getenv("DEDUP_COSINE_THRESHOLD", "0.95"))
        MMR_LAMBDA: float = float(os.getenv("MMR_LAMBDA", "0.88"))
        SEMANTIC_CACHE_TTL_SECONDS: int = int(os.getenv("SEMANTIC_CACHE_TTL_SECONDS", str(7 * 86400)))
        # Bước 4 & 5: Structured LLM NLU, Long-Context Escalation & Model Cascade
        STRUCTURED_NLU_ENABLED: bool = os.getenv("STRUCTURED_NLU_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        LONG_CONTEXT_ESCALATION_ENABLED: bool = os.getenv("LONG_CONTEXT_ESCALATION_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        MODEL_CASCADE_ENABLED: bool = os.getenv("MODEL_CASCADE_ENABLED", "true").strip().lower() in ("1", "true", "yes", "on")
        ESCALATION_LLM_MODEL: str = os.getenv("ESCALATION_LLM_MODEL", "gemini-2.5-flash")
        MAX_LONG_CONTEXT_CHARS: int = int(os.getenv("MAX_LONG_CONTEXT_CHARS", "45000"))
        # Production hardening: giới hạn tần suất chat theo user/IP (sliding window 60s)
        RATE_LIMIT_PER_MINUTE: int = int(os.getenv("RATE_LIMIT_PER_MINUTE", "20"))
        INTERNAL_API_KEY: str = os.getenv(
            "INTERNAL_API_KEY", 
            "senhong-internal-chatbot-key-2026"
        )

        @property
        def api_keys(self) -> List[str]:
            keys: List[str] = []
            for k in [self.LLM_API_KEY, self.LLM_BACKUP_API_KEY, self.LLM_TERTIARY_API_KEY]:
                if k and k.strip() and k.strip() not in keys:
                    keys.append(k.strip())
            return keys

settings = Settings()
