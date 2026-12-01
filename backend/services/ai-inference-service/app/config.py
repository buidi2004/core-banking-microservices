"""Cấu hình thuần túy cho ai-inference-service (stateless).

KHÔNG chứa kết nối DB, Redis, khóa RSA nghiệp vụ hay URL callback service khác.
Chỉ phục vụ nạp model ONNX, gRPC/HTTP inference, bảo vệ tải presigned URL và mTLS.
"""
from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
LEGACY_MODELS_DIR = BASE_DIR.parent / "ekyc-ai-service" / "models"


def _resolve_model_dir() -> Path:
    env_dir = os.getenv("AI_MODEL_DIR") or os.getenv("EKYC_MODEL_DIR")
    if env_dir:
        return Path(env_dir)
    local_dir = BASE_DIR / "models"
    if local_dir.exists():
        return local_dir
    if LEGACY_MODELS_DIR.exists():
        return LEGACY_MODELS_DIR
    return local_dir


# ---------------------------------------------------------------------------
# ONNX / GPU & Model Versioning
# ---------------------------------------------------------------------------

ONNX_PROVIDERS: list[str] = [
    p.strip()
    for p in os.getenv("AI_ONNX_PROVIDERS", os.getenv("EKYC_ONNX_PROVIDERS", "CUDAExecutionProvider,CPUExecutionProvider")).split(",")
    if p.strip()
]
GPU_MEM_LIMIT_MB = int(os.getenv("AI_GPU_MEM_LIMIT_MB", os.getenv("EKYC_GPU_MEM_LIMIT_MB", "3072")))

MODEL_DIR = _resolve_model_dir()
DETECT_MODEL = os.getenv("AI_DETECT_MODEL", "det_10g.onnx")
DETECT_MODEL_VERSION = os.getenv("AI_DETECT_MODEL_VERSION", "scrfd-10g@1.0.0")

RECOG_MODEL = os.getenv("AI_RECOG_MODEL", "w600k_r50.onnx")
RECOG_MODEL_VERSION = os.getenv("AI_RECOG_MODEL_VERSION", "arcface-w600k-r50@1.0.0")

LIVENESS_MODEL = os.getenv("AI_LIVENESS_MODEL", "minifasnet_v2.onnx")
LIVENESS_MODEL_VERSION = os.getenv("AI_LIVENESS_MODEL_VERSION", "minifasnet-v2+pad-l2@1.0.0")

OCR_DET_MODEL = os.getenv("AI_OCR_DET_MODEL", "ocr_det_vi.onnx")
OCR_REC_MODEL = os.getenv("AI_OCR_REC_MODEL", "ocr_rec_vi.onnx")
OCR_DICT_FILE = os.getenv("AI_OCR_DICT_FILE", "ocr_dict_vi.txt")
OCR_MODEL_VERSION = os.getenv("AI_OCR_MODEL_VERSION", "vn-cccd-ocr@1.0.0")

# Ngưỡng tham chiếu kỹ thuật trả kèm response (quyết định nghiệp vụ nằm ở ekyc-service)
FACE_MATCH_THRESHOLD = float(os.getenv("AI_FACE_MATCH_THRESHOLD", os.getenv("EKYC_FACE_MATCH_THRESHOLD", "0.42")))
LIVENESS_THRESHOLD = float(os.getenv("AI_LIVENESS_THRESHOLD", os.getenv("EKYC_LIVENESS_THRESHOLD", "0.60")))

# ---------------------------------------------------------------------------
# Truyền ảnh & bảo mật (Zero Persistence / SSRF / mTLS)
# ---------------------------------------------------------------------------

MAX_IMAGE_BYTES = int(os.getenv("AI_MAX_IMAGE_BYTES", str(6 * 1024 * 1024)))
MAX_IMAGE_PIXELS = int(os.getenv("AI_MAX_IMAGE_PIXELS", "10000000"))
MAX_IMAGE_DIM = int(os.getenv("AI_MAX_IMAGE_DIM", "4096"))
MEDIA_FETCH_TIMEOUT_SEC = float(os.getenv("AI_MEDIA_FETCH_TIMEOUT_SEC", "3.0"))

# Chỉ cho phép tải presigned URL từ MinIO/S3 nội bộ đã cấu hình
ALLOWED_MEDIA_URL_PREFIXES: tuple[str, ...] = tuple(
    p.strip()
    for p in os.getenv(
        "AI_ALLOWED_MEDIA_URL_PREFIXES",
        "http://minio:9000/ekyc-documents/,https://minio:9000/ekyc-documents/,http://localhost:9000/ekyc-documents/",
    ).split(",")
    if p.strip()
)

# ---------------------------------------------------------------------------
# Server & mTLS
# ---------------------------------------------------------------------------

SERVICE_NAME = "ai-inference-service"
GRPC_PORT = int(os.getenv("AI_GRPC_PORT", "50051"))
HTTP_PORT = int(os.getenv("AI_HTTP_PORT", "8900"))
GRPC_MAX_MESSAGE_BYTES = int(os.getenv("AI_GRPC_MAX_MESSAGE_BYTES", str(16 * 1024 * 1024)))
LOG_LEVEL = os.getenv("AI_LOG_LEVEL", "INFO")

MTLS_ENABLED = os.getenv("AI_MTLS_ENABLED", "false").lower() == "true"
TLS_CERT_PATH = Path(os.getenv("AI_TLS_CERT_PATH", str(BASE_DIR / "certs" / "server.crt")))
TLS_KEY_PATH = Path(os.getenv("AI_TLS_KEY_PATH", str(BASE_DIR / "certs" / "server.key")))
TLS_CLIENT_CA_PATH = Path(os.getenv("AI_TLS_CLIENT_CA_PATH", str(BASE_DIR / "certs" / "ca.crt")))
INTERNAL_SERVICE_TOKEN = os.getenv("AI_INTERNAL_SERVICE_TOKEN", "")
WARMUP_ON_STARTUP = os.getenv("AI_WARMUP_ON_STARTUP", "true").lower() == "true"


@lru_cache(maxsize=1)
def model_paths() -> tuple[Path, Path, Path]:
    """Đường dẫn tuyệt đối tới model detect, nhận dạng và anti-spoofing."""
    det = MODEL_DIR / DETECT_MODEL
    rec = MODEL_DIR / RECOG_MODEL
    liv = MODEL_DIR / LIVENESS_MODEL
    missing = [str(p) for p in (det, rec, liv) if not p.exists()]
    if missing:
        raise FileNotFoundError(f"Thiếu model ONNX: {missing}")
    return det, rec, liv
