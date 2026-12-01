"""Endpoint HTTP nội bộ cho health/metrics và inference fallback của ai-inference-service.

KHÔNG route qua API Gateway; không có endpoint session/RSA/callback nghiệp vụ.
"""
from __future__ import annotations

import base64
import hmac

from fastapi import APIRouter, Header, HTTPException
from pydantic import BaseModel, Field

from ..config import INTERNAL_SERVICE_TOKEN, SERVICE_NAME
from ..services.inference_engine import ImageSourceInput, InferenceEngine
from ..services.media_loader import MediaValidationError

router = APIRouter(prefix="/internal/v1")

engine: InferenceEngine | None = None


def init_engine(inf_engine: InferenceEngine) -> None:
    global engine
    engine = inf_engine


def _require_internal_token(supplied: str | None) -> None:
    if not INTERNAL_SERVICE_TOKEN:
        return
    if not supplied or not hmac.compare_digest(INTERNAL_SERVICE_TOKEN, supplied):
        raise HTTPException(status_code=401, detail="Unauthorized internal AI call")


def _require_engine() -> InferenceEngine:
    if engine is None:
        raise HTTPException(status_code=503, detail="AI inference engine warming up")
    return engine


class HttpImageInput(BaseModel):
    rawBase64: str | None = None
    presignedUrl: str | None = None
    sha256: str | None = None

    def to_source(self) -> ImageSourceInput:
        if self.rawBase64:
            try:
                raw = base64.b64decode(self.rawBase64)
            except Exception as exc:
                raise HTTPException(status_code=400, detail="rawBase64 không hợp lệ") from exc
            return ImageSourceInput(raw_bytes=raw, sha256=self.sha256)
        if self.presignedUrl:
            return ImageSourceInput(presigned_url=self.presignedUrl, sha256=self.sha256)
        raise HTTPException(status_code=400, detail="Thiếu rawBase64 hoặc presignedUrl")


class HttpLivenessRequest(BaseModel):
    requestId: str = Field(default="")
    selfie: HttpImageInput
    auxFrames: list[HttpImageInput] = Field(default_factory=list, max_length=3)
    issuedChallenges: list[str] = Field(default_factory=list)
    checkQuality: bool = True


class HttpMatchFaceRequest(BaseModel):
    requestId: str = Field(default="")
    selfie: HttpImageInput
    referenceImage: HttpImageInput | None = None
    referenceEmbedding: list[float] | None = None
    auxFrames: list[HttpImageInput] = Field(default_factory=list, max_length=3)
    returnSelfieEmbedding: bool = False
    returnFusedEmbedding: bool = False


class HttpOcrRequest(BaseModel):
    requestId: str = Field(default="")
    frontImage: HttpImageInput | None = None
    backImage: HttpImageInput | None = None
    documentType: str = "CCCD_VN"


@router.get("/health")
def health():
    if engine is None:
        return {"service": SERVICE_NAME, "status": "STARTING"}
    return {
        "service": SERVICE_NAME,
        "status": "UP",
        "executionProvider": engine.face_pipeline.provider_used,
        "ocrAvailable": engine.ocr_pipeline.available,
        "models": [d.to_dict() for d in engine.registry.all()],
    }


@router.get("/ready")
def ready():
    eng = _require_engine()
    return {
        "service": SERVICE_NAME,
        "ready": True,
        "executionProvider": eng.face_pipeline.provider_used,
    }


@router.get("/metrics")
def get_metrics(x_internal_service_token: str | None = Header(default=None, alias="X-Internal-Service-Token")):
    _require_internal_token(x_internal_service_token)
    eng = _require_engine()
    return {"service": SERVICE_NAME, **eng.metrics.snapshot()}


@router.post("/infer/liveness")
def infer_liveness(
    body: HttpLivenessRequest,
    x_internal_service_token: str | None = Header(default=None, alias="X-Internal-Service-Token"),
):
    _require_internal_token(x_internal_service_token)
    eng = _require_engine()
    try:
        return eng.check_liveness(
            request_id=body.requestId,
            selfie_src=body.selfie.to_source(),
            aux_srcs=[f.to_source() for f in body.auxFrames],
            issued_challenges=body.issuedChallenges,
            check_quality=body.checkQuality,
        )
    except MediaValidationError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/infer/face-match")
def infer_face_match(
    body: HttpMatchFaceRequest,
    x_internal_service_token: str | None = Header(default=None, alias="X-Internal-Service-Token"),
):
    _require_internal_token(x_internal_service_token)
    eng = _require_engine()
    try:
        return eng.match_face(
            request_id=body.requestId,
            selfie_src=body.selfie.to_source(),
            reference_src=body.referenceImage.to_source() if body.referenceImage else None,
            reference_embedding=body.referenceEmbedding,
            aux_srcs=[f.to_source() for f in body.auxFrames],
            return_selfie_embedding=body.returnSelfieEmbedding,
            return_fused_embedding=body.returnFusedEmbedding,
        )
    except (MediaValidationError, ValueError) as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/infer/ocr")
def infer_ocr(
    body: HttpOcrRequest,
    x_internal_service_token: str | None = Header(default=None, alias="X-Internal-Service-Token"),
):
    _require_internal_token(x_internal_service_token)
    eng = _require_engine()
    try:
        return eng.ocr_document(
            request_id=body.requestId,
            front_src=body.frontImage.to_source() if body.frontImage else None,
            back_src=body.backImage.to_source() if body.backImage else None,
            document_type=body.documentType,
        )
    except MediaValidationError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
