"""Điểm vào ai-inference-service — chạy đồng thời gRPC (:50051) và FastAPI (:8900) trên cùng warm ONNX pool."""
from __future__ import annotations

import logging
import re
import sys
import time
from contextlib import asynccontextmanager

import numpy as np
from fastapi import FastAPI

from .api.routes import init_engine, router
from .config import (
    DETECT_MODEL_VERSION,
    GRPC_PORT,
    HTTP_PORT,
    LIVENESS_MODEL_VERSION,
    LOG_LEVEL,
    OCR_MODEL_VERSION,
    RECOG_MODEL_VERSION,
    SERVICE_NAME,
    WARMUP_ON_STARTUP,
    model_paths,
)
from .grpc_server import create_grpc_server
from .services.face_pipeline import FacePipeline
from .services.inference_engine import InferenceEngine
from .services.metrics import InferenceMetricsRecorder
from .services.model_registry import ModelDescriptor, ModelRegistry, compute_sha256_short
from .services.ocr_pipeline import OcrPipeline


class _PiiRedactingFilter(logging.Filter):
    """Che chữ ký presigned URL hoặc dữ liệu nhạy cảm nếu vô tình xuất hiện trong log."""

    _QUERY_SECRET_RE = re.compile(r"(X-Amz-[A-Za-z0-9-]+)=[^&\s]+")

    def filter(self, record: logging.LogRecord) -> bool:
        if isinstance(record.msg, str):
            record.msg = self._QUERY_SECRET_RE.sub(r"\1=[REDACTED]", record.msg)
        return True


logging.basicConfig(
    level=LOG_LEVEL,
    format="%(asctime)s %(levelname)s [%(name)s] %(message)s",
    stream=sys.stdout,
)
for handler in logging.getLogger().handlers:
    handler.addFilter(_PiiRedactingFilter())

logger = logging.getLogger("ai.main")


def build_engine() -> InferenceEngine:
    det_path, rec_path, liv_path = model_paths()
    face_pipeline = FacePipeline()
    ocr_pipeline = OcrPipeline()

    if WARMUP_ON_STARTUP:
        dummy = np.zeros((640, 640, 3), dtype=np.uint8)
        t0 = time.perf_counter()
        face_pipeline.analyze(dummy)
        logger.info("Warm-up ONNX hoàn tất trong %.0f ms", (time.perf_counter() - t0) * 1000)

    descriptors = [
        ModelDescriptor(
            capability="face_detector",
            model_name=det_path.name,
            model_version=DETECT_MODEL_VERSION,
            model_sha256=compute_sha256_short(det_path),
            execution_provider=face_pipeline.provider_used,
        ),
        ModelDescriptor(
            capability="face_recognizer",
            model_name=rec_path.name,
            model_version=RECOG_MODEL_VERSION,
            model_sha256=compute_sha256_short(rec_path),
            execution_provider=face_pipeline.provider_used,
        ),
        ModelDescriptor(
            capability="liveness",
            model_name=liv_path.name,
            model_version=LIVENESS_MODEL_VERSION,
            model_sha256=compute_sha256_short(liv_path),
            execution_provider=face_pipeline.provider_used,
        ),
        ModelDescriptor(
            capability="ocr",
            model_name=ocr_pipeline.det_path.name,
            model_version=OCR_MODEL_VERSION,
            model_sha256=compute_sha256_short(ocr_pipeline.det_path) if ocr_pipeline.available else "unloaded",
            execution_provider=ocr_pipeline.provider_used,
        ),
    ]
    registry = ModelRegistry(descriptors)
    metrics = InferenceMetricsRecorder()
    return InferenceEngine(
        face_pipeline=face_pipeline,
        ocr_pipeline=ocr_pipeline,
        registry=registry,
        metrics=metrics,
    )


@asynccontextmanager
async def lifespan(_app: FastAPI):
    engine = build_engine()
    init_engine(engine)
    grpc_server = create_grpc_server(engine, port=GRPC_PORT)
    await grpc_server.start()
    logger.info(
        "%s ready (provider=%s, ocr=%s, grpc=:%d, http=:%d)",
        SERVICE_NAME,
        engine.face_pipeline.provider_used,
        engine.ocr_pipeline.available,
        GRPC_PORT,
        HTTP_PORT,
    )
    try:
        yield
    finally:
        await grpc_server.stop(grace=5)


app = FastAPI(
    title="Sen Hồng eKYC AI Inference Service",
    version="1.0.0",
    description="Stateless AI Inference (OCR, Face Match, Liveness) — Zero DB, Zero Disk Persistence.",
    lifespan=lifespan,
)
app.include_router(router)


if __name__ == "__main__":
    import uvicorn

    uvicorn.run(app, host="0.0.0.0", port=HTTP_PORT)
