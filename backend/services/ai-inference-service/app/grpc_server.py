"""gRPC Server (`ekyc.v1.EkycInferenceService`) cho ai-inference-service.

Hỗ trợ mTLS (client cert bắt buộc trong production) và kiểm tra metadata token nội bộ.
"""
from __future__ import annotations

import hmac
import logging
import sys
from pathlib import Path

import grpc

_GRPC_GEN_DIR = str(Path(__file__).resolve().parent / "grpc_gen")
if _GRPC_GEN_DIR not in sys.path:
    sys.path.insert(0, _GRPC_GEN_DIR)

from ekyc.v1 import ekyc_inference_pb2 as pb2  # noqa: E402
from ekyc.v1 import ekyc_inference_pb2_grpc as pb2_grpc  # noqa: E402

from .config import (  # noqa: E402
    GRPC_MAX_MESSAGE_BYTES,
    GRPC_PORT,
    INTERNAL_SERVICE_TOKEN,
    MTLS_ENABLED,
    SERVICE_NAME,
    TLS_CERT_PATH,
    TLS_CLIENT_CA_PATH,
    TLS_KEY_PATH,
)
from .services.inference_engine import ImageSourceInput, InferenceEngine  # noqa: E402
from .services.media_loader import MediaValidationError  # noqa: E402

logger = logging.getLogger("ai.grpc")


def _to_source_input(msg: pb2.ImageInput | None) -> ImageSourceInput | None:
    if msg is None:
        return None
    which = msg.WhichOneof("source")
    if which == "raw_bytes":
        return ImageSourceInput(raw_bytes=bytes(msg.raw_bytes), sha256=msg.sha256 or None)
    if which == "presigned_url":
        return ImageSourceInput(presigned_url=msg.presigned_url, sha256=msg.sha256 or None)
    return None


def _to_proto_models(items: list[dict[str, str]]) -> list[pb2.ModelVersionInfo]:
    return [
        pb2.ModelVersionInfo(
            capability=m.get("capability", ""),
            model_name=m.get("modelName", ""),
            model_version=m.get("modelVersion", ""),
            model_sha256=m.get("modelSha256", ""),
            execution_provider=m.get("executionProvider", ""),
        )
        for m in items
    ]


class EkycInferenceServicer(pb2_grpc.EkycInferenceServiceServicer):
    def __init__(self, engine: InferenceEngine) -> None:
        self._engine = engine

    @staticmethod
    def _authorize(context: grpc.aio.ServicerContext) -> None:
        if not INTERNAL_SERVICE_TOKEN:
            return
        meta = dict(context.invocation_metadata() or ())
        supplied = str(meta.get("x-internal-service-token", ""))
        if not hmac.compare_digest(INTERNAL_SERVICE_TOKEN, supplied):
            raise PermissionError("Invalid internal service token")

    async def CheckLiveness(
        self, request: pb2.CheckLivenessRequest, context: grpc.aio.ServicerContext
    ) -> pb2.CheckLivenessResponse:
        try:
            self._authorize(context)
            selfie_src = _to_source_input(request.selfie)
            if selfie_src is None:
                raise MediaValidationError("Thiếu ảnh selfie")
            aux_srcs = [s for s in (_to_source_input(f) for f in request.aux_frames) if s is not None]
            res = self._engine.check_liveness(
                request_id=request.request_id,
                selfie_src=selfie_src,
                aux_srcs=aux_srcs,
                issued_challenges=list(request.issued_challenges),
                check_quality=bool(request.check_quality),
            )
            return pb2.CheckLivenessResponse(
                face_detected=res["face_detected"],
                face_count=res["face_count"],
                has_competing_face=res["has_competing_face"],
                is_live=res["is_live"],
                liveness_score=res["liveness_score"],
                threshold=res["threshold"],
                pad_level2_passed=res["pad_level2_passed"],
                pad_error_code=res["pad_error_code"],
                pad_error_message=res["pad_error_message"],
                quality_passed=res["quality_passed"],
                quality_error_code=res["quality_error_code"],
                quality_error_message=res["quality_error_message"],
                active_challenges_passed=res["active_challenges_passed"],
                challenge_error_message=res["challenge_error_message"],
                latency_ms=res["latency_ms"],
                model_versions=_to_proto_models(res["model_versions"]),
                diagnostics=res["diagnostics"],
            )
        except PermissionError as exc:
            await context.abort(grpc.StatusCode.UNAUTHENTICATED, str(exc))
        except MediaValidationError as exc:
            await context.abort(grpc.StatusCode.INVALID_ARGUMENT, str(exc))
        except Exception as exc:
            logger.exception("CheckLiveness inference error req=%s", request.request_id)
            await context.abort(grpc.StatusCode.INTERNAL, f"Inference failure: {type(exc).__name__}")

    async def MatchFace(
        self, request: pb2.MatchFaceRequest, context: grpc.aio.ServicerContext
    ) -> pb2.MatchFaceResponse:
        try:
            self._authorize(context)
            selfie_src = _to_source_input(request.selfie)
            if selfie_src is None:
                raise MediaValidationError("Thiếu ảnh selfie")
            ref_src = _to_source_input(request.reference_image)
            aux_srcs = [s for s in (_to_source_input(f) for f in request.aux_frames) if s is not None]
            burst_srcs = [s for s in (_to_source_input(f) for f in request.burst_frames) if s is not None]
            kwargs = {
                "request_id": request.request_id,
                "selfie_src": selfie_src,
                "reference_src": ref_src,
                "reference_embedding": list(request.reference_embedding) or None,
                "aux_srcs": aux_srcs,
                "return_selfie_embedding": bool(request.return_selfie_embedding),
                "return_fused_embedding": bool(request.return_fused_embedding),
            }
            if burst_srcs:
                kwargs["burst_srcs"] = burst_srcs
            res = self._engine.match_face(**kwargs)
            return pb2.MatchFaceResponse(
                matched=res["matched"],
                has_similarity=res["has_similarity"],
                similarity=res["similarity"],
                threshold=res["threshold"],
                reason=res["reason"],
                selfie_face_detected=res["selfie_face_detected"],
                reference_face_detected=res["reference_face_detected"],
                has_competing_face=res["has_competing_face"],
                aux_frames=[
                    pb2.AuxFrameMatchResult(
                        frame_index=a["frame_index"],
                        face_detected=a["face_detected"],
                        matched=a["matched"],
                        similarity=a["similarity"],
                        reason=a["reason"],
                    )
                    for a in res["aux_frames"]
                ],
                selfie_embedding=res["selfie_embedding"],
                fused_embedding=res["fused_embedding"],
                latency_ms=res["latency_ms"],
                model_versions=_to_proto_models(res["model_versions"]),
            )
        except PermissionError as exc:
            await context.abort(grpc.StatusCode.UNAUTHENTICATED, str(exc))
        except (MediaValidationError, ValueError) as exc:
            await context.abort(grpc.StatusCode.INVALID_ARGUMENT, str(exc))
        except Exception as exc:
            logger.exception("MatchFace inference error req=%s", request.request_id)
            await context.abort(grpc.StatusCode.INTERNAL, f"Inference failure: {type(exc).__name__}")

    async def OcrDocument(
        self, request: pb2.OcrDocumentRequest, context: grpc.aio.ServicerContext
    ) -> pb2.OcrDocumentResponse:
        try:
            self._authorize(context)
            res = self._engine.ocr_document(
                request_id=request.request_id,
                front_src=_to_source_input(request.front_image),
                back_src=_to_source_input(request.back_image),
                document_type=request.document_type or "CCCD_VN",
            )
            return pb2.OcrDocumentResponse(
                success=res["success"],
                document_number=res["document_number"],
                full_name=res["full_name"],
                date_of_birth=res["date_of_birth"],
                gender=res["gender"],
                nationality=res["nationality"],
                place_of_origin=res["place_of_origin"],
                place_of_residence=res["place_of_residence"],
                expiry_date=res["expiry_date"],
                issue_date=res["issue_date"],
                issuing_authority=res["issuing_authority"],
                mrz_lines=res["mrz_lines"],
                confidence=res["confidence"],
                error_code=res["error_code"],
                error_message=res["error_message"],
                latency_ms=res["latency_ms"],
                model_versions=_to_proto_models(res["model_versions"]),
            )
        except PermissionError as exc:
            await context.abort(grpc.StatusCode.UNAUTHENTICATED, str(exc))
        except MediaValidationError as exc:
            await context.abort(grpc.StatusCode.INVALID_ARGUMENT, str(exc))
        except Exception as exc:
            logger.exception("OcrDocument inference error req=%s", request.request_id)
            await context.abort(grpc.StatusCode.INTERNAL, f"Inference failure: {type(exc).__name__}")

    async def Health(
        self, request: pb2.HealthRequest, context: grpc.aio.ServicerContext
    ) -> pb2.HealthResponse:
        return pb2.HealthResponse(
            service_name=SERVICE_NAME,
            status="SERVING",
            execution_provider=self._engine.face_pipeline.provider_used,
            loaded_models=_to_proto_models([d.to_dict() for d in self._engine.registry.all()]),
        )


def create_grpc_server(engine: InferenceEngine, port: int = GRPC_PORT) -> grpc.aio.Server:
    options = [
        ("grpc.max_receive_message_length", GRPC_MAX_MESSAGE_BYTES),
        ("grpc.max_send_message_length", GRPC_MAX_MESSAGE_BYTES),
    ]
    server = grpc.aio.server(options=options)
    pb2_grpc.add_EkycInferenceServiceServicer_to_server(EkycInferenceServicer(engine), server)

    bind_addr = f"0.0.0.0:{port}"
    if MTLS_ENABLED:
        if not (TLS_CERT_PATH.exists() and TLS_KEY_PATH.exists() and TLS_CLIENT_CA_PATH.exists()):
            raise RuntimeError("AI_MTLS_ENABLED=true nhưng thiếu server.crt / server.key / ca.crt")
        creds = grpc.ssl_server_credentials(
            [(TLS_KEY_PATH.read_bytes(), TLS_CERT_PATH.read_bytes())],
            root_certificates=TLS_CLIENT_CA_PATH.read_bytes(),
            require_client_auth=True,
        )
        server.add_secure_port(bind_addr, creds)
        logger.info("gRPC server listening on %s with mTLS", bind_addr)
    else:
        server.add_insecure_port(bind_addr)
        logger.info("gRPC server listening on %s (plaintext dev mode)", bind_addr)
    return server
