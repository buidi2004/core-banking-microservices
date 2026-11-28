"""Điểm vào ekyc-ai-service — FastAPI + Uvicorn.

Chạy dev:  .venv/bin/uvicorn app.main:app --port 8900
Docker:    xem Dockerfile (Uvicorn worker, model warm-up lúc start).
"""
from __future__ import annotations

import logging
import time
import sys

from fastapi import FastAPI

from .api.routes import init_state, router
from .config import (
    BIOMETRIC_PROOF_SIGNING_KEY,
    INTERNAL_API_KEY,
    LOG_LEVEL,
    RSA_PRIVATE_KEY_PATH,
    REQUIRE_AUTH_HEADER,
    SERVICE_PORT,
    model_paths,
)
from .core.session_store import SessionStore
from .services.face_pipeline import FacePipeline

logging.basicConfig(
    level=LOG_LEVEL,
    format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    stream=sys.stdout,
)
logger = logging.getLogger("ekyc.main")

app = FastAPI(
    title="Sen Hồng eKYC AI Service",
    version="0.1.0",
    description="Anti-spoofing & Face Matching microservice — chuẩn ngân hàng, ONNX Runtime GPU (GTX 1650).",
)

pipeline_holder: dict[str, object] = {}


def _validate_security_configuration() -> None:
    if not REQUIRE_AUTH_HEADER:
        # Callback duyệt eKYC sang identity-service luôn bắt X-Internal-Key
        # (requireInternalKey từ chối khóa < 32 ký tự) — thiếu khóa cấu hình
        # nghĩa là mọi hồ sơ APPROVED sẽ bị downgrade REJECTED lúc chạy thật
        # và khách không bao giờ hoàn tất được đăng ký. Báo động rõ ở startup
        # để vận hành sửa trước khi nhận traffic.
        if len(INTERNAL_API_KEY) < 32:
            logger.critical(
                "EKYC_INTERNAL_API_KEY chưa cấu hình (<32 ký tự) — mọi callback duyệt "
                "eKYC sang identity-service sẽ bị 401 và khách hàng KHÔNG THỂ hoàn tất "
                "đăng ký. Vui lòng đặt biến môi trường EKYC_INTERNAL_API_KEY rồi khởi động lại."
            )
        return
    if len(INTERNAL_API_KEY) < 32:
        raise RuntimeError("EKYC_INTERNAL_API_KEY phải có tối thiểu 32 ký tự khi bật xác thực gateway")
    if len(BIOMETRIC_PROOF_SIGNING_KEY) < 32:
        raise RuntimeError("EKYC_PROOF_SIGNING_KEY phải có tối thiểu 32 ký tự khi bật xác thực gateway")


@app.on_event("startup")
def startup() -> None:
    _validate_security_configuration()
    det, rec, liv = model_paths()
    logger.info("Warm-up models: %s | %s | %s", det.name, rec.name, liv.name)
    pipeline = FacePipeline()  # providers từ config (CUDA ưu tiên)
    store = SessionStore()

    # Warm-up CUDA kernels để request đầu tiên không chịu cold-start ~700ms
    import numpy as np

    dummy = np.zeros((640, 640, 3), dtype=np.uint8)
    t0 = time.perf_counter()
    pipeline.analyze(dummy)
    logger.info("Warm-up CUDA hoàn tất trong %.0f ms", (time.perf_counter() - t0) * 1000)

    from .config import ONNX_PROVIDERS

    logger.info("Provider đã nạp: %s | Redis: %s", pipeline.provider_used, store.redis_backed)
    pipeline_holder["pipeline"] = pipeline
    pipeline_holder["store"] = store
    init_state(store, pipeline, RSA_PRIVATE_KEY_PATH)


app.include_router(router)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=SERVICE_PORT)
