"""Stateless inference coordinator cho Liveness, Face Match và OCR.

Không chứa state phiên, không lưu ảnh, không ghi DB, không chứa rule nghiệp vụ ngân hàng.
Mọi response luôn gắn danh sách `model_versions` và `execution_provider`.
"""
from __future__ import annotations

import time
from dataclasses import dataclass

import numpy as np

from ..config import FACE_MATCH_THRESHOLD, LIVENESS_THRESHOLD
from .face_pipeline import FaceAnalysis, FacePipeline
from .image_quality import ImageQualityAssessment
from .media_loader import load_image_source
from .metrics import InferenceMetricsRecorder
from .model_registry import ModelRegistry
from .ocr_pipeline import OcrPipeline


@dataclass(frozen=True)
class ImageSourceInput:
    raw_bytes: bytes | None = None
    presigned_url: str | None = None
    sha256: str | None = None


class InferenceEngine:
    def __init__(
        self,
        face_pipeline: FacePipeline,
        ocr_pipeline: OcrPipeline,
        registry: ModelRegistry,
        metrics: InferenceMetricsRecorder,
    ) -> None:
        self.face_pipeline = face_pipeline
        self.ocr_pipeline = ocr_pipeline
        self.registry = registry
        self.metrics = metrics

    def check_liveness(
        self,
        request_id: str,
        selfie_src: ImageSourceInput,
        aux_srcs: list[ImageSourceInput] | None = None,
        issued_challenges: list[str] | None = None,
        check_quality: bool = True,
    ) -> dict:
        t0 = time.perf_counter()
        selfie_img: np.ndarray | None = None
        aux_imgs: list[np.ndarray] = []
        try:
            selfie_img = load_image_source(selfie_src.raw_bytes, selfie_src.presigned_url, selfie_src.sha256)
            for src in (aux_srcs or [])[:3]:
                aux_imgs.append(load_image_source(src.raw_bytes, src.presigned_url, src.sha256))

            selfie_faces = self.face_pipeline.detect(selfie_img)
            selfie_primary = self.face_pipeline.select_primary_face(selfie_faces, selfie_img.shape)
            selfie_competing = self.face_pipeline.has_competing_face(selfie_faces, selfie_primary)

            aux_primaries = []
            aux_competing = False
            for frame in aux_imgs:
                faces = self.face_pipeline.detect(frame)
                primary = self.face_pipeline.select_primary_face(faces, frame.shape)
                aux_primaries.append(primary)
                if self.face_pipeline.has_competing_face(faces, primary):
                    aux_competing = True

            has_competing = selfie_competing or aux_competing
            diagnostics: dict[str, str] = {}

            if selfie_primary is None:
                liveness_res = {
                    "is_live": False,
                    "score": 0.0,
                    "threshold": LIVENESS_THRESHOLD,
                    "pad_level2_passed": True,
                    "pad_error_code": "",
                    "pad_error_message": "",
                }
                quality_res = {
                    "passed": False,
                    "error_code": "EKYC_NO_FACE",
                    "error_message": "Không tìm thấy khuôn mặt trong ảnh selfie.",
                }
            else:
                liv_inputs = [(selfie_img, selfie_primary)] + [
                    (frame, face) for frame, face in zip(aux_imgs, aux_primaries) if face is not None
                ]
                if len(liv_inputs) > 1:
                    liv_raw = self.face_pipeline.detect_liveness_multi(liv_inputs)
                else:
                    liv_raw = self.face_pipeline.detect_liveness(selfie_img, selfie_primary)

                pad_l2 = (
                    self.face_pipeline.assess_pad_level2(liv_inputs)
                    if hasattr(self.face_pipeline, "assess_pad_level2")
                    else {"passed": True}
                )
                pad_passed = bool(pad_l2.get("passed", True))
                liveness_res = {
                    "is_live": bool(liv_raw.get("is_live")) and pad_passed,
                    "score": float(liv_raw.get("score") or 0.0),
                    "threshold": float(liv_raw.get("threshold", LIVENESS_THRESHOLD)),
                    "pad_level2_passed": pad_passed,
                    "pad_error_code": str(pad_l2.get("error_code") or ""),
                    "pad_error_message": str(pad_l2.get("error_message") or ""),
                }
                for k, v in (pad_l2.get("checks") or {}).items():
                    if v is not None:
                        diagnostics[f"pad_{k}"] = str(v)

                if check_quality:
                    q = ImageQualityAssessment.assess_face(selfie_img, selfie_primary.bbox, kps=selfie_primary.kps)
                    quality_res = {
                        "passed": bool(q.get("passed")),
                        "error_code": str(q.get("error_code") or ""),
                        "error_message": str(q.get("error_message") or ""),
                    }
                    for qk in ("sharpness", "brightness", "symmetry_diff", "saturation", "face_ratio", "roll_deg"):
                        if q.get(qk) is not None:
                            diagnostics[f"quality_{qk}"] = str(q[qk])
                else:
                    quality_res = {"passed": True, "error_code": "", "error_message": ""}

            challenges = [c for c in (issued_challenges or []) if c]
            active_ok = True
            challenge_msg = ""
            if challenges and not aux_imgs:
                active_ok = False
                challenge_msg = "Thiếu khung hình thử thách cử động khuôn mặt (auxFrames) theo chuẩn QĐ 2345."
            elif challenges and aux_imgs:
                active_ok, reason = self.face_pipeline.verify_active_liveness_frames(
                    challenges, selfie_primary, aux_primaries
                )
                challenge_msg = reason or ""

            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("check_liveness", latency_ms, ok=True)
            return {
                "request_id": request_id,
                "face_detected": selfie_primary is not None,
                "face_count": len(selfie_faces),
                "has_competing_face": has_competing,
                "is_live": liveness_res["is_live"],
                "liveness_score": liveness_res["score"],
                "threshold": liveness_res["threshold"],
                "pad_level2_passed": liveness_res["pad_level2_passed"],
                "pad_error_code": liveness_res["pad_error_code"],
                "pad_error_message": liveness_res["pad_error_message"],
                "quality_passed": quality_res["passed"],
                "quality_error_code": quality_res["error_code"],
                "quality_error_message": quality_res["error_message"],
                "active_challenges_passed": active_ok,
                "challenge_error_message": challenge_msg,
                "latency_ms": latency_ms,
                "model_versions": [d.to_dict() for d in self.registry.for_capabilities("face_detector", "liveness")],
                "diagnostics": diagnostics,
            }
        except Exception as exc:
            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("check_liveness", latency_ms, ok=False, error_code=type(exc).__name__)
            raise
        finally:
            del selfie_img
            aux_imgs.clear()

    def match_face(
        self,
        request_id: str,
        selfie_src: ImageSourceInput,
        reference_src: ImageSourceInput | None = None,
        reference_embedding: list[float] | None = None,
        aux_srcs: list[ImageSourceInput] | None = None,
        burst_srcs: list[ImageSourceInput] | None = None,
        return_selfie_embedding: bool = False,
        return_fused_embedding: bool = False,
    ) -> dict:
        t0 = time.perf_counter()
        selfie_img: np.ndarray | None = None
        ref_img: np.ndarray | None = None
        aux_imgs: list[np.ndarray] = []
        burst_imgs: list[np.ndarray] = []
        try:
            selfie_img = load_image_source(selfie_src.raw_bytes, selfie_src.presigned_url, selfie_src.sha256)
            for src in (burst_srcs or [])[:3]:
                burst_imgs.append(load_image_source(src.raw_bytes, src.presigned_url, src.sha256))
            for src in (aux_srcs or [])[:3]:
                aux_imgs.append(load_image_source(src.raw_bytes, src.presigned_url, src.sha256))

            if burst_imgs or aux_imgs:
                analyses = self.face_pipeline.analyze_many([selfie_img, *burst_imgs, *aux_imgs])
                selfie_analysis: FaceAnalysis = analyses[0]
                b_end = 1 + len(burst_imgs)
                burst_analyses: list[FaceAnalysis] | None = analyses[1:b_end] if burst_imgs else None
                aux_analyses: list[FaceAnalysis] | None = analyses[b_end:] if aux_imgs else None
            else:
                selfie_analysis = self.face_pipeline.analyze(selfie_img)
                burst_analyses = None
                aux_analyses = None

            ref_analysis: FaceAnalysis | None = None
            has_ref_embedding = bool(reference_embedding)
            if has_ref_embedding:
                stored_emb = np.asarray(reference_embedding, dtype=np.float32)
                if burst_analyses:
                    raw_res = self.face_pipeline.match_embedding(
                        selfie_img,
                        stored_emb,
                        aux_imgs,
                        selfie_analysis=selfie_analysis,
                        aux_analyses=aux_analyses,
                        burst_frames=burst_imgs,
                        burst_analyses=burst_analyses,
                    )
                else:
                    raw_res = self.face_pipeline.match_embedding(
                        selfie_img,
                        stored_emb,
                        aux_imgs,
                        selfie_analysis=selfie_analysis,
                        aux_analyses=aux_analyses,
                    )
                ref_face_detected = True
            else:
                if reference_src is None or (not reference_src.raw_bytes and not reference_src.presigned_url):
                    raise ValueError("Cần cung cấp reference_image hoặc reference_embedding")
                ref_img = load_image_source(
                    reference_src.raw_bytes, reference_src.presigned_url, reference_src.sha256
                )
                ref_analysis = self.face_pipeline.analyze(ref_img)
                if burst_analyses:
                    raw_res = self.face_pipeline.match_multi(
                        selfie_img,
                        ref_img,
                        aux_imgs,
                        selfie_analysis=selfie_analysis,
                        ref_analysis=ref_analysis,
                        aux_analyses=aux_analyses,
                        burst_frames=burst_imgs,
                        burst_analyses=burst_analyses,
                    )
                else:
                    raw_res = self.face_pipeline.match_multi(
                        selfie_img,
                        ref_img,
                        aux_imgs,
                        selfie_analysis=selfie_analysis,
                        ref_analysis=ref_analysis,
                        aux_analyses=aux_analyses,
                    )
                ref_face_detected = ref_analysis.face is not None

            has_competing = (
                selfie_analysis.has_competing_face
                or any(b.has_competing_face for b in (burst_analyses or []))
                or any(a.has_competing_face for a in (aux_analyses or []))
            )

            eff_selfie_emb = raw_res.get("effectiveSelfieEmbedding")
            if eff_selfie_emb is None:
                eff_selfie_emb = selfie_analysis.embedding

            selfie_emb_out: list[float] = []
            if return_selfie_embedding and eff_selfie_emb is not None:
                selfie_emb_out = [round(float(x), 6) for x in eff_selfie_emb.tolist()]

            fused_emb_out: list[float] = []
            if return_fused_embedding:
                if eff_selfie_emb is not None and ref_analysis is not None and ref_analysis.embedding is not None:
                    fused = 0.70 * eff_selfie_emb + 0.30 * ref_analysis.embedding
                    fused = fused / max(float(np.linalg.norm(fused)), 1e-9)
                    fused_emb_out = [round(float(x), 6) for x in fused.tolist()]
                elif eff_selfie_emb is not None:
                    fused_emb_out = [round(float(x), 6) for x in eff_selfie_emb.tolist()]
                elif ref_analysis is not None and ref_analysis.embedding is not None:
                    fused_emb_out = [round(float(x), 6) for x in ref_analysis.embedding.tolist()]

            aux_entries: list[dict] = []
            for entry in raw_res.get("auxFrames") or []:
                sim_val = entry.get("similarity")
                aux_entries.append(
                    {
                        "frame_index": int(entry.get("index", 0)),
                        "face_detected": sim_val is not None,
                        "matched": bool(entry.get("matched", False)),
                        "similarity": float(sim_val) if sim_val is not None else 0.0,
                        "reason": str(entry.get("reason") or ""),
                    }
                )

            sim_raw = raw_res.get("similarity")
            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("match_face", latency_ms, ok=True)
            return {
                "request_id": request_id,
                "matched": bool(raw_res.get("matched", False)),
                "has_similarity": sim_raw is not None,
                "similarity": float(sim_raw) if sim_raw is not None else 0.0,
                "threshold": float(raw_res.get("threshold", FACE_MATCH_THRESHOLD)),
                "reason": str(raw_res.get("reason") or ""),
                "selfie_face_detected": selfie_analysis.face is not None,
                "reference_face_detected": ref_face_detected,
                "has_competing_face": has_competing,
                "aux_frames": aux_entries,
                "selfie_embedding": selfie_emb_out,
                "fused_embedding": fused_emb_out,
                "latency_ms": latency_ms,
                "model_versions": [
                    d.to_dict() for d in self.registry.for_capabilities("face_detector", "face_recognizer")
                ],
            }
        except Exception as exc:
            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("match_face", latency_ms, ok=False, error_code=type(exc).__name__)
            raise
        finally:
            del selfie_img, ref_img
            burst_imgs.clear()
            aux_imgs.clear()

    def ocr_document(
        self,
        request_id: str,
        front_src: ImageSourceInput | None = None,
        back_src: ImageSourceInput | None = None,
        document_type: str = "CCCD_VN",
    ) -> dict:
        t0 = time.perf_counter()
        front_img: np.ndarray | None = None
        back_img: np.ndarray | None = None
        try:
            if front_src is not None and (front_src.raw_bytes or front_src.presigned_url):
                front_img = load_image_source(front_src.raw_bytes, front_src.presigned_url, front_src.sha256)
            if back_src is not None and (back_src.raw_bytes or back_src.presigned_url):
                back_img = load_image_source(back_src.raw_bytes, back_src.presigned_url, back_src.sha256)

            res = self.ocr_pipeline.extract_document(front_img=front_img, back_img=back_img, document_type=document_type)
            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("ocr_document", latency_ms, ok=res.success, error_code=res.error_code or None)
            fields = res.fields
            return {
                "request_id": request_id,
                "success": res.success,
                "document_number": str(fields.get("document_number") or ""),
                "full_name": str(fields.get("full_name") or ""),
                "date_of_birth": str(fields.get("date_of_birth") or ""),
                "gender": str(fields.get("gender") or ""),
                "nationality": str(fields.get("nationality") or ""),
                "place_of_origin": str(fields.get("place_of_origin") or ""),
                "place_of_residence": str(fields.get("place_of_residence") or ""),
                "expiry_date": str(fields.get("expiry_date") or ""),
                "issue_date": str(fields.get("issue_date") or ""),
                "issuing_authority": str(fields.get("issuing_authority") or ""),
                "mrz_lines": [str(x) for x in (fields.get("mrz_lines") or [])],
                "confidence": float(res.confidence),
                "error_code": res.error_code,
                "error_message": res.error_message,
                "latency_ms": latency_ms,
                "model_versions": [d.to_dict() for d in self.registry.for_capabilities("ocr")],
            }
        except Exception as exc:
            latency_ms = int((time.perf_counter() - t0) * 1000)
            self.metrics.record("ocr_document", latency_ms, ok=False, error_code=type(exc).__name__)
            raise
        finally:
            del front_img, back_img
