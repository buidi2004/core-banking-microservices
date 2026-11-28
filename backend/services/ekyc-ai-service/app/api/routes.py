"""API contract của ekyc-ai-service (Chuẩn ngân hàng QĐ 2345/QĐ-NHNN).

  POST /api/v1/ekyc/ai/session      → {sessionId, nonce, ttlSeconds, challenges}
  POST /api/v1/ekyc/ai/verify       → mã hóa lai; eKYC onboarding (selfie ↔ chipPhoto + auxFrames)
  POST /api/v1/ekyc/ai/face-verify  → mã hóa lai; xác thực 1:1 cho giao dịch >= 10tr (cấp biometricProof)
  GET  /api/v1/ekyc/ai/health       → trạng thái GPU/model/redis
  GET  /api/v1/ekyc/ai/metrics      → chỉ số vận hành p50/p95

Flow bảo mật: SDK gọi /session trước, dùng (sessionId, nonce) làm AAD khi
mã hóa AES-256-GCM → payload mã hóa cho phiên nào chỉ giải được ở phiên đó,
nonce tiêu một lần trên Redis → chống Replay Attack.
"""
from __future__ import annotations

import base64
import hmac
from datetime import datetime
import json
import logging
import secrets
import time
import urllib.error
import urllib.request

import cv2
import numpy as np
from fastapi import APIRouter, Header, HTTPException
from pydantic import BaseModel, Field

from ..config import (
    AUTO_APPROVE_THRESHOLD,
    BIOMETRIC_PROOF_SIGNING_KEY,
    BIOMETRIC_PROOF_TTL_SECONDS,
    FACE_MATCH_THRESHOLD,
    IDENTITY_SERVICE_URL,
    INTERNAL_API_KEY,
    LIVENESS_THRESHOLD,
    MANUAL_REVIEW_THRESHOLD,
    MAX_DECRYPTED_BYTES,
    REQUIRE_AUTH_HEADER,
    SESSION_TTL_SECONDS,
)
from ..core.crypto import (
    EkycCryptoError,
    bind_session_aad,
    decrypt_payload,
    load_private_key,
    sign_biometric_proof,
    unwrap_aes_key,
)
from ..core.session_store import SessionError, SessionRateLimitError, SessionStore
from ..services.face_pipeline import FaceAnalysis, FacePipeline
from ..services.image_quality import ImageQualityAssessment
from ..services.metrics import EkycMetricsRecorder

logger = logging.getLogger("ekyc.api")

router = APIRouter(prefix="/api/v1/ekyc/ai")

# Được main.py gán lúc startup (scope service nhỏ, không cần DI framework)
session_store: SessionStore
pipeline: FacePipeline
metrics: EkycMetricsRecorder = EkycMetricsRecorder()
_private_key = None


def init_state(store: SessionStore, pl: FacePipeline, private_key_path) -> None:
    global session_store, pipeline, _private_key
    session_store = store
    pipeline = pl
    _private_key = load_private_key(private_key_path)


# ---------------------------------------------------------------------------
# Request / Response models
# ---------------------------------------------------------------------------


class SessionRequest(BaseModel):
    userId: str | None = Field(default=None, max_length=64, description="userId (ưu tiên X-User-Id từ Gateway)")
    purpose: str = Field(default="EKYC_ONBOARDING", max_length=32, description="EKYC_ONBOARDING | TRANSACTION_QD2345")


class SessionResponse(BaseModel):
    sessionId: str
    nonce: str
    ttlSeconds: int
    cryptoScheme: str = "RSA-OAEP-SHA256 + AES-256-GCM"
    challenges: list[str] = Field(default_factory=list)


class HybridPayload(BaseModel):
    sessionId: str
    nonce: str
    wrappedKey: str  # base64 — khóa AES-256 bọc RSA-OAEP-SHA256
    nonceB64: str  # base64 — nonce GCM 12 byte
    ciphertext: str  # base64 — JSON {selfie, chipPhoto, auxFrames, ...} + GCM tag; AAD = session binding


class VerifyResult(BaseModel):
    sessionId: str
    liveness: dict
    faceMatch: dict
    decision: str  # APPROVED / REJECTED / MANUAL_REVIEW
    latencyMs: int
    errorCode: str | None = None
    errorMessage: str | None = None
    retryStep: str | None = None
    biometricProof: str | None = None


# ---------------------------------------------------------------------------
# Helpers dùng chung
# ---------------------------------------------------------------------------


def _resolve_user_id(body_user_id: str | None, x_user_id: str | None) -> str:
    header_uid = (x_user_id or "").strip()
    body_uid = (body_user_id or "").strip()
    if header_uid:
        if body_uid and body_uid != header_uid:
            raise HTTPException(status_code=403, detail="userId không khớp danh tính JWT")
        return header_uid
    if REQUIRE_AUTH_HEADER:
        raise HTTPException(status_code=401, detail="Thiếu header X-User-Id xác thực từ API Gateway")
    if len(body_uid) < 6:
        raise HTTPException(status_code=400, detail="userId không hợp lệ (tối thiểu 6 ký tự)")
    return body_uid


def _require_gateway_key(supplied_key: str | None) -> None:
    if not REQUIRE_AUTH_HEADER:
        return
    if (
        len(INTERNAL_API_KEY) < 32
        or not isinstance(supplied_key, str)
        or not hmac.compare_digest(INTERNAL_API_KEY, supplied_key)
    ):
        raise HTTPException(status_code=401, detail="Yêu cầu xác thực từ API Gateway")


def _decrypt_and_consume_session(body: HybridPayload, x_user_id: str | None) -> tuple[str, dict, list[str]]:
    expected_uid = (x_user_id or "").strip() or None
    if REQUIRE_AUTH_HEADER and not expected_uid:
        raise HTTPException(status_code=401, detail="Thiếu header X-User-Id xác thực từ API Gateway")

    issued_challenges = session_store.get_challenges(body.sessionId)
    try:
        user_id = session_store.validate_and_consume(body.sessionId, body.nonce, expected_user_id=expected_uid)
        session_store.check_rate_limit(user_id)
    except SessionRateLimitError as exc:
        raise HTTPException(
            status_code=429,
            detail="Quá nhiều lần xác thực chưa thành công. Vui lòng chờ rồi thử lại.",
            headers={"Retry-After": str(exc.retry_after)},
        ) from exc
    except SessionError as exc:
        raise HTTPException(status_code=401, detail=str(exc)) from exc

    aad = bind_session_aad(body.sessionId)
    try:
        aes_key = unwrap_aes_key(_private_key, body.wrappedKey)
        plaintext = decrypt_payload(aes_key, body.nonceB64, body.ciphertext, aad)
        if len(plaintext) > MAX_DECRYPTED_BYTES:
            raise EkycCryptoError(f"Payload vượt giới hạn dung lượng {MAX_DECRYPTED_BYTES // (1024 * 1024)}MB")
    except EkycCryptoError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    try:
        inner = json.loads(plaintext.decode("utf-8"))
        if not isinstance(inner, dict):
            raise ValueError("Payload JSON phải là object")
    except (ValueError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=400, detail=f"Payload nội bộ không hợp lệ: {exc}") from exc

    return user_id, inner, issued_challenges


def _analyze_selfie(
    selfie: np.ndarray,
    aux_frames: list[np.ndarray] | None = None,
) -> tuple[FaceAnalysis, dict, dict | None, list[FaceAnalysis] | None]:
    # Gộp ArcFace inference của selfie và các frame liveness trong một batch
    # khi dùng pipeline mới; fallback giữ tương thích với stub/triển khai cũ.
    if aux_frames and hasattr(pipeline, "analyze_many"):
        analyses = pipeline.analyze_many([selfie, *aux_frames])
        selfie_analysis = analyses[0]
        aux_analyses: list[FaceAnalysis] | None = analyses[1:]
    else:
        selfie_analysis = pipeline.analyze(selfie)
        aux_analyses = None
    selfie_primary = selfie_analysis.face

    if selfie_primary is None:
        liveness = {
            "engine": "MiniFASNetV2",
            "is_live": False,
            "score": 0.0,
            "reason": "Không tìm thấy khuôn mặt trong ảnh selfie",
            "latency_ms": 0.0,
        }
        quality = None
    else:
        if aux_frames and hasattr(pipeline, "detect_liveness_multi"):
            if aux_analyses is None:
                aux_analyses = [pipeline.analyze(f) for f in aux_frames]
            liv_inputs = [(selfie, selfie_primary)] + [
                (frame, a.face)
                for frame, a in zip(aux_frames, aux_analyses)
                if a.face is not None
            ]
            liveness_raw = pipeline.detect_liveness_multi(liv_inputs)
            pad_l2 = pipeline.assess_pad_level2(liv_inputs) if hasattr(pipeline, "assess_pad_level2") else {"passed": True}
        else:
            liveness_raw = pipeline.detect_liveness(selfie, selfie_primary)
            pad_l2 = pipeline.assess_pad_level2([(selfie, selfie_primary)]) if hasattr(pipeline, "assess_pad_level2") else {"passed": True}
        is_live_final = bool(liveness_raw["is_live"]) and bool(pad_l2.get("passed", True))
        liveness = {
            "engine": "MiniFASNetV2+PAD-L2",
            "is_live": is_live_final,
            "score": liveness_raw["score"],
            "threshold": liveness_raw.get("threshold", LIVENESS_THRESHOLD),
            "details": liveness_raw,
            "padLevel2": pad_l2,
            "latency_ms": liveness_raw["latency_ms"],
        }
        if not pad_l2.get("passed", True):
            liveness["pad_error_code"] = pad_l2.get("error_code")
            liveness["pad_error_message"] = pad_l2.get("error_message")
        quality = ImageQualityAssessment.assess_face(
            selfie,
            selfie_primary.bbox,
            kps=selfie_primary.kps,
        )
    return selfie_analysis, liveness, quality, aux_analyses


def _is_document_expired(expiry_str: str | None) -> bool:
    """Kiểm tra hạn CCCD: hỗ trợ YYMMDD (MRZ), DD/MM/YYYY (NFC/chip) và YYYY-MM-DD."""
    if not expiry_str or not isinstance(expiry_str, str):
        return False
    raw = expiry_str.strip()
    if not raw:
        return False
    try:
        exp_date: datetime | None = None
        if "/" in raw or "-" in raw:
            for fmt in ("%d/%m/%Y", "%d-%m-%Y", "%Y-%m-%d", "%Y/%m/%d", "%y%m%d"):
                try:
                    exp_date = datetime.strptime(raw, fmt)
                    break
                except ValueError:
                    continue
        if exp_date is None:
            digits = "".join(ch for ch in raw if ch.isdigit())
            if len(digits) == 6:
                exp_date = datetime(2000 + int(digits[:2]), int(digits[2:4]), int(digits[4:6]))
            elif len(digits) == 8:
                # Hỗ trợ DDMMYYYY (như 15052035) hoặc YYYYMMDD (20350515)
                if digits.startswith(("19", "20")):
                    exp_date = datetime(int(digits[:4]), int(digits[4:6]), int(digits[6:8]))
                else:
                    exp_date = datetime(int(digits[4:8]), int(digits[2:4]), int(digits[:2]))
        if exp_date is None:
            return False
        end_of_expiry = exp_date.replace(hour=23, minute=59, second=59)
        return datetime.now() > end_of_expiry
    except Exception:
        return False


class _IdentityCallbackError(Exception):
    def __init__(self, status_code: int | None, detail: str | None = None) -> None:
        super().__init__(detail or f"HTTP {status_code}")
        self.status_code = status_code
        self.detail = detail


def _post_identity_internal(path: str, payload: dict) -> bool:
    try:
        cb_payload = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            f"{IDENTITY_SERVICE_URL}{path}",
            data=cb_payload,
            headers={
                "Content-Type": "application/json",
                "X-Internal-Key": INTERNAL_API_KEY,
            },
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=10) as cb_resp:
            return cb_resp.status in (200, 201)
    except urllib.error.HTTPError as exc:
        detail: str | None = None
        try:
            raw_body = exc.read().decode("utf-8", errors="ignore")
            if raw_body:
                parsed = json.loads(raw_body)
                if isinstance(parsed, dict):
                    detail = parsed.get("message") or parsed.get("detail") or parsed.get("error")
        except Exception:
            detail = None
        logger.warning("Callback %s sang identity-service thất bại (HTTP %s): %s", path, exc.code, detail or exc)
        raise _IdentityCallbackError(exc.code, detail) from exc
    except Exception as exc:
        logger.warning("Không thể gọi callback %s sang identity-service: %s", path, exc)
        raise _IdentityCallbackError(None, str(exc)) from exc


def _fetch_biometric_template(user_id: str) -> np.ndarray | None:
    req = urllib.request.Request(
        f"{IDENTITY_SERVICE_URL}/api/v1/kyc/internal/biometric-template/{user_id}",
        headers={"X-Internal-Key": INTERNAL_API_KEY},
        method="GET",
    )
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            if resp.status != 200:
                return None
            payload = json.loads(resp.read().decode("utf-8"))
            data = payload.get("data") if isinstance(payload, dict) else None
            emb = data.get("embedding") if isinstance(data, dict) else None
            if not emb or not isinstance(emb, list):
                return None
            return np.asarray(emb, dtype=np.float32)
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            return None
        logger.warning("Lỗi lấy biometric template từ identity-service (HTTP %s): %s", exc.code, exc)
        raise HTTPException(status_code=502, detail="Không thể truy xuất dữ liệu khuôn mặt gốc từ Identity Service") from exc
    except Exception as exc:
        logger.warning("Không thể kết nối identity-service lấy biometric template: %s", exc)
        raise HTTPException(status_code=502, detail="Lỗi kết nối Identity Service khi kiểm tra khuôn mặt gốc") from exc


def _challenges_satisfied(issued: list[str], completed: object) -> bool:
    if not issued or completed is None:
        return True
    if not isinstance(completed, list):
        return False
    completed_set = {str(c).strip().lower() for c in completed if c}
    return all(ch.lower() in completed_set for ch in issued)


def _evaluate_onboarding_decision(
    selfie_primary,
    quality: dict | None,
    is_doc_expired: bool,
    liveness: dict,
    result: dict,
    challenges_ok: bool,
    has_competing_face: bool = False,
    challenge_reason: str | None = None,
) -> tuple[str, str | None, str | None, str | None]:
    if selfie_primary is None:
        return (
            "REJECTED",
            "EKYC_NO_FACE",
            "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng.",
            "SELFIE",
        )
    if has_competing_face:
        return (
            "REJECTED",
            "EKYC_MULTIPLE_FACES",
            "Phát hiện nhiều khuôn mặt trong khung xác thực. Vui lòng thực hiện lại ở nơi chỉ có một người.",
            "SELFIE",
        )
    if quality and not quality.get("passed"):
        return (
            "REJECTED",
            quality.get("error_code") or "EKYC_POOR_QUALITY",
            quality.get("error_message") or "Chất lượng ảnh không đạt tiêu chuẩn sinh trắc học.",
            "SELFIE",
        )
    if is_doc_expired:
        return (
            "REJECTED",
            "EKYC_EXPIRED_DOCUMENT",
            "Thẻ Căn cước công dân của bạn đã hết hạn sử dụng theo quy định của pháp luật.",
            "NONE",
        )
    if not challenges_ok:
        return (
            "REJECTED",
            "EKYC_LIVENESS_CHALLENGE_FAILED",
            challenge_reason or "Chưa hoàn thành đủ thử thách cử động khuôn mặt theo phiên xác thực.",
            "SELFIE",
        )
    liveness_score = float(liveness.get("score") or 0.0)
    if liveness.get("pad_error_code"):
        return (
            "REJECTED",
            liveness["pad_error_code"],
            liveness.get("pad_error_message") or "Cảnh báo bảo mật PAD Level 2: Phát hiện dấu hiệu giả mạo.",
            "SELFIE",
        )
    if not liveness.get("is_live") and liveness_score <= 0.40:
        return (
            "REJECTED",
            "EKYC_SPOOF_DETECTED",
            "Cảnh báo bảo mật: Phát hiện dấu hiệu giả mạo màn hình hoặc ảnh in.",
            "SELFIE",
        )
    if result.get("similarity") is None:
        if result.get("reference") is None:
            return (
                "REJECTED",
                "EKYC_DOCUMENT_NO_FACE",
                "Không tìm thấy ảnh chân dung trên thẻ CCCD hoặc chip. Vui lòng chụp rõ nét mặt trước thẻ hoặc đọc chip NFC.",
                "CARD_FRONT",
            )
        return (
            "REJECTED",
            "EKYC_NO_FACE",
            "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng.",
            "SELFIE",
        )

    aux_failed = any(not a.get("matched") for a in (result.get("auxFrames") or []))
    if aux_failed:
        # Khung phụ chỉ fail khi embedding tồn tại và similarity thấp rõ rệt
        # (frame không tách được embedding đã được đánh dấu inconclusive ở
        # _check_aux_frames). Nếu selfie↔chip đã khớp ở mức auto-approve thì
        # KHÔNG từ chối thẳng — chuyển hậu kiểm để chuyên viên đối chiếu, tránh
        # từ chối oan khách do góc quay/chất lượng khung phụ.
        sim_aux = float(result.get("similarity") or 0.0)
        if sim_aux >= AUTO_APPROVE_THRESHOLD:
            return (
                "MANUAL_REVIEW",
                "EKYC_AUX_FRAME_INCONCLUSIVE",
                "Ảnh selfie khớp với CCCD nhưng khung hình thử thách chưa đủ độ tin cậy. Hồ sơ chuyển chuyên viên hậu kiểm.",
                "NONE",
            )
        return (
            "REJECTED",
            "EKYC_IDENTITY_SWAP_SUSPECTED",
            result.get("reason") or "Phát hiện khung hình phụ không khớp chủ thể.",
            "SELFIE",
        )

    sim = float(result.get("similarity") or 0.0)
    if sim < MANUAL_REVIEW_THRESHOLD:
        return (
            "REJECTED",
            "EKYC_FACE_MISMATCH",
            f"Khuôn mặt selfie không trùng khớp với ảnh CCCD (Độ tương đồng: {sim:.2f}).",
            "SELFIE",
        )

    if sim >= AUTO_APPROVE_THRESHOLD and liveness.get("is_live"):
        result["matched"] = True
        return "APPROVED", None, None, None

    # Vùng ranh giới [MANUAL_REVIEW_THRESHOLD, AUTO_APPROVE_THRESHOLD) hoặc liveness 0.40 < score < LIVENESS_THRESHOLD
    return (
        "MANUAL_REVIEW",
        "EKYC_MANUAL_REVIEW",
        "Hồ sơ chuyển sang chuyên viên hậu kiểm do tín hiệu sinh trắc ở mức ranh giới.",
        "NONE",
    )


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@router.post("/session", response_model=SessionResponse)
def create_session(
    body: SessionRequest,
    x_user_id: str | None = Header(default=None, alias="X-User-Id"),
    gateway_key: str | None = Header(default=None, alias="X-Ekyc-Gateway-Key"),
):
    _require_gateway_key(gateway_key)
    user_id = _resolve_user_id(body.userId, x_user_id)
    try:
        session = session_store.create(user_id)
        if body.purpose == "TRANSACTION_QD2345":
            challenges = [secrets.choice(["blink", "smile"]), secrets.choice(["turn_left", "turn_right"])]
        else:
            challenges = ["blink", secrets.choice(["turn_left", "turn_right"]), "smile"]
        session_store.issue_challenge(session.session_id, ",".join(challenges))
    except SessionError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc

    return SessionResponse(
        sessionId=session.session_id,
        nonce=session.nonce,
        ttlSeconds=SESSION_TTL_SECONDS,
        challenges=challenges,
    )


@router.post("/verify", response_model=VerifyResult)
def verify(
    body: HybridPayload,
    x_user_id: str | None = Header(default=None, alias="X-User-Id"),
    gateway_key: str | None = Header(default=None, alias="X-Ekyc-Gateway-Key"),
):
    _require_gateway_key(gateway_key)
    t_start = time.perf_counter()
    user_id, inner, issued_challenges = _decrypt_and_consume_session(body, x_user_id)

    # Envelope JSON: selfie (khung chính) + chipPhoto (DG2/CCCD) + auxFrames
    try:
        selfie = _decode_image(inner.get("selfie", ""))
        chip = _decode_image(inner.get("chipPhoto", ""))
        aux_frames = [
            _decode_image(b64)
            for b64 in (inner.get("auxFrames") or [])[:3]
            if isinstance(b64, str) and b64
        ]
    except (ValueError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=400, detail=f"Payload nội bộ không hợp lệ: {exc}") from exc

    selfie_analysis, liveness, quality, aux_analyses = _analyze_selfie(selfie, aux_frames=aux_frames)
    is_doc_expired = _is_document_expired(inner.get("expiryDate"))
    ref_analysis = pipeline.analyze(chip)
    if aux_analyses is not None:
        result = pipeline.match_multi(
            selfie,
            chip,
            aux_frames,
            selfie_analysis=selfie_analysis,
            ref_analysis=ref_analysis,
            aux_analyses=aux_analyses,
        )
    else:
        result = pipeline.match_multi(
            selfie,
            chip,
            aux_frames,
            selfie_analysis=selfie_analysis,
            ref_analysis=ref_analysis,
        )
    latency_ms = int((time.perf_counter() - t_start) * 1000)

    challenges_ok = _challenges_satisfied(issued_challenges, inner.get("challengesCompleted"))
    challenge_fail_reason: str | None = None
    if challenges_ok and issued_challenges and not aux_frames:
        # Đồng bộ với /face-verify: phiên đã phát hành thử thách thì bắt buộc có
        # khung hình thực chứng, không tin riêng danh sách client tự báo.
        challenges_ok = False
        challenge_fail_reason = "Thiếu khung hình thử thách cử động khuôn mặt (auxFrames) theo chuẩn QĐ 2345."
    elif challenges_ok and aux_frames and aux_analyses:
        challenges_ok, challenge_fail_reason = FacePipeline.verify_active_liveness_frames(
            issued_challenges,
            selfie_analysis.face,
            [a.face for a in aux_analyses],
        )
    has_competing_face = selfie_analysis.has_competing_face or any(
        analysis.has_competing_face for analysis in (aux_analyses or [])
    )
    decision, error_code, error_message, retry_step = _evaluate_onboarding_decision(
        selfie_analysis.face,
        quality,
        is_doc_expired,
        liveness,
        result,
        challenges_ok,
        has_competing_face=has_competing_face,
        challenge_reason=challenge_fail_reason,
    )

    if decision == "REJECTED":
        session_store.record_failure(user_id)
    else:
        session_store.reset_failure(user_id)

    auto_approved = False
    nfc_data = inner.get("nfcData") if isinstance(inner.get("nfcData"), dict) else None
    if decision in ("APPROVED", "MANUAL_REVIEW"):
        if selfie_analysis.embedding is not None and ref_analysis.embedding is not None:
            fused_emb = 0.70 * selfie_analysis.embedding + 0.30 * ref_analysis.embedding
            template_emb = fused_emb / max(float(np.linalg.norm(fused_emb)), 1e-9)
        else:
            template_emb = selfie_analysis.embedding if selfie_analysis.embedding is not None else ref_analysis.embedding
        cb_path = (
            "/api/v1/kyc/internal/auto-approve"
            if decision == "APPROVED"
            else "/api/v1/kyc/internal/manual-review"
        )
        cb_payload: dict = {
            "userId": user_id,
            "sessionId": body.sessionId,
            "livenessScore": liveness.get("score"),
            "similarity": result.get("similarity"),
            # Gửi đúng số giấy tờ thật (null nếu OCR+NFC đều không có) — không
            # bịa sentinel tại biên giới dịch vụ; phía identity tự quản giá trị
            # không-null theo ràng buộc DB của nó.
            "documentNumber": inner.get("documentNumber"),
            "faceEmbedding": [round(float(x), 6) for x in template_emb.tolist()] if template_emb is not None else None,
        }
        if nfc_data:
            cb_payload["nfcData"] = nfc_data
        for src_key, dst_key in (
            ("chipPhoto", "chipPhotoBase64"),
            ("frontImage", "frontImageBase64"),
            ("backImage", "backImageBase64"),
            ("selfie", "selfieBase64"),
        ):
            val = inner.get(src_key)
            if isinstance(val, str) and val:
                cb_payload[dst_key] = val
        if decision == "APPROVED":
            cb_payload["verifiedBy"] = "AI_EKYC_PIPELINE"
        else:
            cb_payload["reason"] = error_message

        try:
            cb_ok = _post_identity_internal(cb_path, cb_payload)
        except _IdentityCallbackError as cb_exc:
            cb_ok = False
            decision = "REJECTED"
            if cb_exc.status_code == 409:
                error_code = "EKYC_DOCUMENT_ALREADY_REGISTERED"
                error_message = cb_exc.detail or "Số CCCD/CMND này đã được liên kết với một tài khoản khác."
                retry_step = "NONE"
            elif cb_exc.status_code in (401, 403):
                # Khóa nội bộ sai/thiếu — lỗi cấu hình vận hành, không phải lỗi
                # của khách; khách không thể tự khắc phục bằng cách thử lại.
                logger.critical(
                    "Callback identity-service bị từ chối xác thực (HTTP %s) — kiểm tra "
                    "EKYC_INTERNAL_API_KEY/ekyc.internal.api.key ở cả 2 service.",
                    cb_exc.status_code,
                )
                error_code = "EKYC_INTERNAL_KEY_MISCONFIGURED"
                error_message = "Không thể lưu hồ sơ sinh trắc học lên hệ thống định danh. Vui lòng thử lại."
                retry_step = "SELFIE"
            else:
                error_code = "EKYC_IDENTITY_SYNC_FAILED"
                error_message = "Không thể lưu hồ sơ sinh trắc học lên hệ thống định danh. Vui lòng thử lại."
                retry_step = "SELFIE"
        else:
            if not cb_ok:
                decision = "REJECTED"
                error_code = "EKYC_IDENTITY_SYNC_FAILED"
                error_message = "Không thể lưu hồ sơ sinh trắc học lên hệ thống định danh. Vui lòng thử lại."
                retry_step = "SELFIE"
            elif decision == "APPROVED":
                auto_approved = True

    logger.info(
        "eKYC verify decision=%s err=%s retry=%s auto_approved=%s latency=%dms",
        decision,
        error_code,
        retry_step,
        auto_approved,
        latency_ms,
    )
    metrics.record_verify(
        decision=decision,
        latency_ms=latency_ms,
        error_code=error_code,
        auto_approved=auto_approved,
    )
    return VerifyResult(
        sessionId=body.sessionId,
        liveness=liveness,
        faceMatch=result,
        decision=decision,
        latencyMs=latency_ms,
        errorCode=error_code,
        errorMessage=error_message,
        retryStep=retry_step,
    )


@router.post("/face-verify", response_model=VerifyResult)
def face_verify_transaction(
    body: HybridPayload,
    x_user_id: str | None = Header(default=None, alias="X-User-Id"),
    gateway_key: str | None = Header(default=None, alias="X-Ekyc-Gateway-Key"),
):
    """Xác thực khuôn mặt 1:1 cho giao dịch >= 10.000.000 VND theo QĐ 2345/QĐ-NHNN.

    So khớp selfie với vector 512-d đã lưu trong identity-service và cấp `biometricProof`
    ký HMAC-SHA256 để đổi lấy `biometricToken`.
    """
    _require_gateway_key(gateway_key)
    t_start = time.perf_counter()
    user_id, inner, issued_challenges = _decrypt_and_consume_session(body, x_user_id)

    try:
        selfie = _decode_image(inner.get("selfie", ""))
        aux_frames = [
            _decode_image(b64)
            for b64 in (inner.get("auxFrames") or [])[:3]
            if isinstance(b64, str) and b64
        ]
    except (ValueError, UnicodeDecodeError, json.JSONDecodeError) as exc:
        raise HTTPException(status_code=400, detail=f"Payload nội bộ không hợp lệ: {exc}") from exc

    stored_emb = _fetch_biometric_template(user_id)
    if stored_emb is None:
        # Chưa có mẫu khuôn mặt eKYC gốc: TUYỆT ĐỐI không tự "ghi danh" selfie hiện tại
        # làm mẫu (selfie tự so với chính nó luôn khớp → ai biết PIN cũng qua
        # được bước QD 2345 và còn ghi đè mẫu/nâng hạng KYC). Buộc khách thực
        # hiện eKYC (CCCD + chip NFC + khuôn mặt) trước. Không tính là lần thử
        # sai vì không phải lỗi sinh trắc của khách.
        latency_ms = int((time.perf_counter() - t_start) * 1000)
        metrics.record_verify(
            decision="REJECTED",
            latency_ms=latency_ms,
            error_code="EKYC_TEMPLATE_NOT_ENROLLED",
            auto_approved=False,
        )
        return VerifyResult(
            sessionId=body.sessionId,
            liveness={},
            faceMatch={"matched": False, "similarity": None, "threshold": FACE_MATCH_THRESHOLD},
            decision="REJECTED",
            latencyMs=latency_ms,
            errorCode="EKYC_TEMPLATE_NOT_ENROLLED",
            errorMessage=(
                "Tài khoản chưa có dữ liệu khuôn mặt eKYC. Vui lòng vào Cài đặt → Bảo mật → “Cập nhật lại "
                "khuôn mặt & chip CCCD” để đăng ký trước khi giao dịch."
            ),
            retryStep="NONE",
        )
    selfie_analysis, liveness, quality, aux_analyses = _analyze_selfie(selfie, aux_frames=aux_frames)

    if aux_analyses is not None:
        result = pipeline.match_embedding(
            selfie,
            stored_emb,
            aux_frames,
            selfie_analysis=selfie_analysis,
            aux_analyses=aux_analyses,
        )
    else:
        result = pipeline.match_embedding(
            selfie,
            stored_emb,
            aux_frames,
            selfie_analysis=selfie_analysis,
        )
    latency_ms = int((time.perf_counter() - t_start) * 1000)
    challenges_ok = _challenges_satisfied(issued_challenges, inner.get("challengesCompleted"))
    challenge_reason: str | None = None
    if challenges_ok and issued_challenges and not aux_frames:
        challenges_ok = False
        challenge_reason = "Thiếu khung hình thử thách cử động khuôn mặt (auxFrames) theo chuẩn QĐ 2345."
    elif challenges_ok and aux_frames and aux_analyses:
        challenges_ok, challenge_reason = FacePipeline.verify_active_liveness_frames(
            issued_challenges,
            selfie_analysis.face,
            [a.face for a in aux_analyses],
        )

    error_code = None
    error_message = None
    retry_step = None
    biometric_proof = None

    if selfie_analysis.face is None:
        decision = "REJECTED"
        error_code = "EKYC_NO_FACE"
        error_message = "Không tìm thấy khuôn mặt trong ảnh selfie. Vui lòng nhìn thẳng và giữ đủ sáng."
        retry_step = "SELFIE"
    elif selfie_analysis.has_competing_face or any(
        analysis.has_competing_face for analysis in (aux_analyses or [])
    ):
        decision = "REJECTED"
        error_code = "EKYC_MULTIPLE_FACES"
        error_message = "Phát hiện nhiều khuôn mặt trong khung xác thực. Vui lòng thực hiện lại ở nơi chỉ có một người."
        retry_step = "SELFIE"
    elif quality and not quality.get("passed"):
        decision = "REJECTED"
        error_code = quality.get("error_code") or "EKYC_POOR_QUALITY"
        error_message = quality.get("error_message") or "Chất lượng ảnh không đạt tiêu chuẩn sinh trắc học."
        retry_step = "SELFIE"
    elif not challenges_ok:
        decision = "REJECTED"
        error_code = "EKYC_LIVENESS_CHALLENGE_FAILED"
        error_message = challenge_reason or "Chưa hoàn thành đủ thử thách cử động khuôn mặt."
        retry_step = "SELFIE"
    elif not liveness.get("is_live"):
        decision = "REJECTED"
        error_code = liveness.get("pad_error_code") or "EKYC_SPOOF_DETECTED"
        error_message = liveness.get("pad_error_message") or "Không vượt qua kiểm tra người thật (anti-spoofing). Vui lòng thực hiện lại trong ánh sáng tự nhiên."
        retry_step = "SELFIE"
    elif not result.get("matched"):
        decision = "REJECTED"
        aux_failed = any(not a.get("matched") for a in (result.get("auxFrames") or []))
        if aux_failed:
            error_code = "EKYC_IDENTITY_SWAP_SUSPECTED"
            error_message = result.get("reason") or "Phát hiện khung hình phụ không khớp chủ thể."
        else:
            error_code = "EKYC_FACE_MISMATCH"
            sim = float(result.get("similarity") or 0.0)
            error_message = f"Khuôn mặt không trùng khớp với dữ liệu eKYC đã đăng ký (Độ tương đồng: {sim:.2f})."
        retry_step = "SELFIE"
    else:
        decision = "APPROVED"
        try:
            biometric_proof = sign_biometric_proof(
                BIOMETRIC_PROOF_SIGNING_KEY,
                user_id=user_id,
                session_id=body.sessionId,
                similarity=float(result.get("similarity") or 0.0),
                liveness_score=float(liveness.get("score") or 0.0),
                ttl_seconds=BIOMETRIC_PROOF_TTL_SECONDS,
            )
        except ValueError as exc:
            # Lỗi cấu hình khóa ký (vận hành), không phải lỗi của khách — trả
            # 503 rõ ràng thay vì 500 mù mờ để gateway/mobile xử lý nhất quán.
            logger.critical("Không ký được biometricProof: %s", exc)
            raise HTTPException(
                status_code=503,
                detail="Khóa ký biometricProof chưa cấu hình đúng (EKYC_PROOF_SIGNING_KEY).",
            ) from exc

    if decision == "REJECTED":
        session_store.record_failure(user_id)
    else:
        session_store.reset_failure(user_id)

    metrics.record_verify(
        decision=decision,
        latency_ms=latency_ms,
        error_code=error_code,
        auto_approved=False,
    )
    return VerifyResult(
        sessionId=body.sessionId,
        liveness=liveness,
        faceMatch=result,
        decision=decision,
        latencyMs=latency_ms,
        errorCode=error_code,
        errorMessage=error_message,
        retryStep=retry_step,
        biometricProof=biometric_proof,
    )


@router.get("/health")
def health():
    return {
        "service": "ekyc-ai-service",
        "status": "UP",
        "provider": pipeline.provider_used,
        "redisBacked": session_store.redis_backed,
        "faceMatchThreshold": FACE_MATCH_THRESHOLD,
        "sessionTtlSeconds": SESSION_TTL_SECONDS,
    }


@router.get("/metrics")
def get_metrics(
    gateway_key: str | None = Header(default=None, alias="X-Ekyc-Gateway-Key"),
):
    """Chỉ số vận hành; yêu cầu khóa gateway và không trả điểm sinh trắc học."""
    _require_gateway_key(gateway_key)
    return {"service": "ekyc-ai-service", **metrics.snapshot()}


def _decode_image(b64: str) -> np.ndarray:
    """Giải mã ảnh an toàn từ base64:
    1. Bảo vệ chống Decompression Bomb (giới hạn tối đa 4096x4096px / 10MP).
    2. Thử giải mã bằng cv2.imdecode (trả về hệ màu BGR chuẩn OpenCV/InsightFace).
    3. Fallback qua Pillow để xử lý định dạng JPEG 2000 (.jp2 / J2K) từ chip CCCD DG2,
       sau đó chuyển hệ màu RGB -> BGR để không làm tụt điểm so khớp ArcFace.
    """
    if not b64:
        raise ValueError("Thiếu ảnh (selfie/chipPhoto)")
    raw = base64.b64decode(b64)
    if len(raw) > 6 * 1024 * 1024:
        raise ValueError("Dung lượng file ảnh vượt quá 6MB")

    # 1. Thử giải mã OpenCV BGR
    img = cv2.imdecode(np.frombuffer(raw, np.uint8), cv2.IMREAD_COLOR)
    if img is not None:
        h, w = img.shape[:2]
        if h > 4096 or w > 4096 or (h * w) > 10_000_000:
            raise ValueError(f"Kích thước ảnh ({w}x{h}px) vượt giới hạn an toàn 4096x4096px (Image Bomb Protection)")
        return img

    # 2. Fallback sang Pillow (xử lý JPEG 2000 từ vùng nhớ chip CCCD DG2 + chuẩn hóa EXIF)
    try:
        from PIL import Image, ImageOps
        import io
        Image.MAX_IMAGE_PIXELS = 10_000_000
        pil_img = Image.open(io.BytesIO(raw))
        pil_img = ImageOps.exif_transpose(pil_img)
        if pil_img.width > 4096 or pil_img.height > 4096:
            raise ValueError(f"Kích thước ảnh ({pil_img.width}x{pil_img.height}px) vượt giới hạn an toàn 4096x4096px (Image Bomb Protection)")
        if pil_img.mode != "RGB":
            pil_img = pil_img.convert("RGB")
        # QUAN TRỌNG: Đổi RGB (Pillow) sang BGR (InsightFace)
        return cv2.cvtColor(np.array(pil_img), cv2.COLOR_RGB2BGR)
    except Exception as exc:
        raise ValueError(f"Ảnh không giải mã được (JPEG/PNG/JP2 hỏng): {exc}") from exc
