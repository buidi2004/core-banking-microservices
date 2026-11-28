#!/usr/bin/env python3
"""Unit tests cho ImageQualityAssessment, SessionStore, Crypto proof và API routes."""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import sys
import unittest
from fastapi import HTTPException
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import cv2
import numpy as np
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

SERVICE_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SERVICE_ROOT))

from app.api import routes  # noqa: E402
from app.core.crypto import sign_biometric_proof  # noqa: E402
from app.core.session_store import SessionError, SessionStore  # noqa: E402
from app.services.face_pipeline import DetectedFace, FaceAnalysis, FacePipeline  # noqa: E402
from app.services.image_quality import ImageQualityAssessment  # noqa: E402


def _make_sharp_face_image(width: int = 400, height: int = 400, bbox=(100, 100, 260, 280)) -> np.ndarray:
    img = np.full((height, width, 3), 140, dtype=np.uint8)
    x1, y1, x2, y2 = bbox
    rng = np.random.default_rng(42)
    noise = rng.integers(80, 200, size=(y2 - y1, x2 - x1, 3), dtype=np.uint8)
    img[y1:y2, x1:x2] = noise
    return img


def _encrypt_payload(session_id: str, nonce: str, payload: dict) -> dict:
    pub_pem = (SERVICE_ROOT / "certs" / "ekyc_public.pem").read_bytes()
    pub_key = serialization.load_pem_public_key(pub_pem)
    aes_key = b"\x07" * 32
    gcm_nonce = b"\x09" * 12
    aad = f"ekyc-session:{session_id}".encode("utf-8")
    ct = AESGCM(aes_key).encrypt(gcm_nonce, json.dumps(payload).encode("utf-8"), aad)
    wrapped = pub_key.encrypt(
        aes_key,
        padding.OAEP(mgf=padding.MGF1(hashes.SHA256()), algorithm=hashes.SHA256(), label=None),
    )
    return {
        "sessionId": session_id,
        "nonce": nonce,
        "wrappedKey": base64.b64encode(wrapped).decode("utf-8"),
        "nonceB64": base64.b64encode(gcm_nonce).decode("utf-8"),
        "ciphertext": base64.b64encode(ct).decode("utf-8"),
    }


def _dummy_jpeg_b64() -> str:
    img = _make_sharp_face_image()
    ok, buf = cv2.imencode(".jpg", img)
    assert ok
    return base64.b64encode(buf.tobytes()).decode("utf-8")


class _StubPipeline:
    provider_used = "CPUExecutionProvider"

    def __init__(self, sim: float = 0.85, liveness_live: bool = True, liveness_score: float = 0.95):
        self.sim = sim
        self.liveness_live = liveness_live
        self.liveness_score = liveness_score

    def analyze(self, img_bgr: np.ndarray) -> FaceAnalysis:
        emb = np.zeros((512,), dtype=np.float32)
        emb[0] = 1.0
        kps = np.array(
            [[145.0, 165.0], [215.0, 165.0], [180.0, 200.0], [150.0, 240.0], [210.0, 240.0]],
            dtype=np.float32,
        )
        face = SimpleNamespace(bbox=(100, 100, 260, 280), score=0.99, kps=kps)
        return FaceAnalysis(face=face, embedding=emb, detect_ms=5.0, embed_ms=6.0)

    def detect_liveness(self, img_bgr: np.ndarray, face) -> dict:
        return {
            "is_live": self.liveness_live,
            "score": self.liveness_score,
            "threshold": 0.60,
            "latency_ms": 3.0,
        }

    def match_multi(self, selfie, reference, aux_frames=None, selfie_analysis=None, ref_analysis=None) -> dict:
        return {
            "matched": self.sim >= 0.42,
            "similarity": self.sim,
            "threshold": 0.42,
            "reason": "So khớp thành công" if self.sim >= 0.42 else "Độ khớp dưới ngưỡng",
            "selfie": {"bbox": (100, 100, 260, 280), "score": 0.99},
            "reference": {"bbox": (100, 100, 260, 280), "score": 0.99},
            "auxFrames": [],
            "latency": {"detect_ms": 10.0, "embed_ms": 12.0},
        }

    def match_embedding(self, selfie, ref_embedding, aux_frames=None, selfie_analysis=None) -> dict:
        return {
            "matched": self.sim >= 0.42,
            "similarity": self.sim,
            "threshold": 0.42,
            "reason": "So khớp thành công" if self.sim >= 0.42 else "Độ khớp dưới ngưỡng",
            "selfie": {"bbox": (100, 100, 260, 280), "score": 0.99},
            "reference": {"storedTemplate": True},
            "auxFrames": [],
            "latency": {"detect_ms": 5.0, "embed_ms": 6.0},
        }


class TestImageQualityAndDecisions(unittest.TestCase):
    def test_image_quality_thresholds_match_messages(self):
        img = _make_sharp_face_image(400, 400, (10, 10, 380, 380))  # face_ratio = 370/400 = 0.925 > 0.85
        res = ImageQualityAssessment.assess_face(img, (10, 10, 380, 380))
        self.assertFalse(res["passed"])
        self.assertEqual(res["error_code"], "EKYC_FACE_TOO_CLOSE")
        self.assertIn("0.85", res["issues"][0])

        # Kiểm tra ngưỡng vùng biên 0.80 (trước đây từng bị nhánh > 0.75 xử lý sai)
        img_ok = _make_sharp_face_image(400, 400, (40, 40, 360, 360))  # 320/400 = 0.80 <= 0.85
        res_ok = ImageQualityAssessment.assess_face(img_ok, (40, 40, 360, 360))
        self.assertTrue(res_ok["passed"], f"Expected passed=True, got {res_ok}")

    def test_expiry_date_formats(self):
        self.assertTrue(routes._is_document_expired("200101"))
        self.assertTrue(routes._is_document_expired("01/01/2020"))
        self.assertTrue(routes._is_document_expired("2020-01-01"))
        self.assertFalse(routes._is_document_expired("351231"))
        self.assertFalse(routes._is_document_expired("31/12/2035"))
        self.assertFalse(routes._is_document_expired("2035-12-31"))

    def test_manual_review_zone_040_to_052_is_reachable(self):
        face = SimpleNamespace(bbox=(100, 100, 260, 280), score=0.99)
        decision, err_code, _, _ = routes._evaluate_onboarding_decision(
            selfie_primary=face,
            quality={"passed": True},
            is_doc_expired=False,
            liveness={"is_live": True, "score": 0.92},
            result={"matched": False, "similarity": 0.41, "reference": {"bbox": (0, 0, 1, 1)}, "auxFrames": []},
            challenges_ok=True,
        )
        self.assertEqual(decision, "MANUAL_REVIEW")
        self.assertEqual(err_code, "EKYC_MANUAL_REVIEW")

    def test_multiple_faces_are_rejected_before_face_matching(self):
        face = SimpleNamespace(bbox=(100, 100, 260, 280), score=0.99)
        decision, err_code, _, retry_step = routes._evaluate_onboarding_decision(
            selfie_primary=face,
            quality={"passed": True},
            is_doc_expired=False,
            liveness={"is_live": True, "score": 0.92},
            result={"matched": True, "similarity": 0.90, "auxFrames": []},
            challenges_ok=True,
            has_competing_face=True,
        )
        self.assertEqual(decision, "REJECTED")
        self.assertEqual(err_code, "EKYC_MULTIPLE_FACES")
        self.assertEqual(retry_step, "SELFIE")

    def test_session_store_fail_closed_without_redis(self):
        store = SessionStore(redis_url="redis://127.0.0.1:6399/15", allow_inmemory_fallback=False)
        self.assertFalse(store.redis_backed)
        with self.assertRaises(SessionError):
            store.create("user-123456")

    def test_session_store_inmemory_enforces_user_and_replay(self):
        store = SessionStore(redis_url="redis://127.0.0.1:6399/15", allow_inmemory_fallback=True)
        sess = store.create("user-123456")
        with self.assertRaises(SessionError):
            store.validate_and_consume(sess.session_id, sess.nonce, expected_user_id="attacker-999")
        uid = store.validate_and_consume(sess.session_id, sess.nonce, expected_user_id="user-123456")
        self.assertEqual(uid, "user-123456")
        with self.assertRaises(SessionError):
            store.validate_and_consume(sess.session_id, sess.nonce, expected_user_id="user-123456")

    def test_sign_biometric_proof_hmac(self):
        secret = "test-secret-key-for-hmac-32bytes!"
        token = sign_biometric_proof(secret, "user-1", "sess-1", 0.8765, 0.9812, ttl_seconds=60)
        payload_b64, sig_b64 = token.split(".", 1)
        expected_sig = base64.urlsafe_b64encode(
            hmac.new(secret.encode(), payload_b64.encode(), hashlib.sha256).digest()
        ).rstrip(b"=").decode("ascii")
        self.assertEqual(sig_b64, expected_sig)
        padded = payload_b64 + "=" * (-len(payload_b64) % 4)
        claims = json.loads(base64.urlsafe_b64decode(padded))
        self.assertEqual(claims["userId"], "user-1")
        self.assertEqual(claims["sessionId"], "sess-1")


class TestEkycRoutes(unittest.TestCase):
    def _init_routes(self, stub_pipeline: _StubPipeline) -> None:
        store = SessionStore(redis_url="redis://127.0.0.1:6399/15", allow_inmemory_fallback=True)
        routes.init_state(store, stub_pipeline, SERVICE_ROOT / "certs" / "ekyc_private.pem")

    def test_session_enforces_x_user_id_header_match(self):
        self._init_routes(_StubPipeline())
        with self.assertRaises(HTTPException) as ctx:
            routes.create_session(
                routes.SessionRequest(userId="other-user-999"),
                x_user_id="real-user-001",
            )
        self.assertEqual(ctx.exception.status_code, 403)

        r_ok = routes.create_session(
            routes.SessionRequest(),
            x_user_id="real-user-001",
        )
        self.assertEqual(len(r_ok.challenges), 3)

    def test_verify_manual_review_triggers_manual_review_callback(self):
        self._init_routes(_StubPipeline(sim=0.45, liveness_live=True, liveness_score=0.90))
        sess = routes.create_session(routes.SessionRequest(), x_user_id="real-user-001")
        img_b64 = _dummy_jpeg_b64()
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {
                "selfie": img_b64,
                "chipPhoto": img_b64,
                "auxFrames": [img_b64],
                "challengesCompleted": sess.challenges,
            },
        )
        with patch.object(routes, "_post_identity_internal", return_value=True) as mock_cb:
            body = routes.verify(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "MANUAL_REVIEW")
        mock_cb.assert_called_once()
        self.assertEqual(mock_cb.call_args[0][0], "/api/v1/kyc/internal/manual-review")

    def test_face_verify_issues_biometric_proof(self):
        self._init_routes(_StubPipeline(sim=0.88, liveness_live=True, liveness_score=0.96))
        sess = routes.create_session(
            routes.SessionRequest(purpose="TRANSACTION_QD2345"),
            x_user_id="real-user-001",
        )
        self.assertEqual(len(sess.challenges), 2)
        self.assertIn(sess.challenges[0], ("blink", "smile"))
        self.assertIn(sess.challenges[1], ("turn_left", "turn_right"))
        img_b64 = _dummy_jpeg_b64()
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {"selfie": img_b64, "auxFrames": [img_b64], "challengesCompleted": sess.challenges},
        )
        template = np.zeros((512,), dtype=np.float32)
        template[0] = 1.0
        with patch.object(routes, "_fetch_biometric_template", return_value=template), \
             patch.object(FacePipeline, "verify_active_liveness_frames", return_value=(True, None)), \
             patch.object(routes, "BIOMETRIC_PROOF_SIGNING_KEY", "test-proof-signing-key-32-bytes-minimum!"):
            body = routes.face_verify_transaction(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "APPROVED")
        self.assertIsNotNone(body.biometricProof)
        self.assertIn(".", body.biometricProof)

    def test_face_verify_rejects_missing_aux_frames(self):
        self._init_routes(_StubPipeline(sim=0.88, liveness_live=True, liveness_score=0.96))
        sess = routes.create_session(
            routes.SessionRequest(purpose="TRANSACTION_QD2345"),
            x_user_id="real-user-001",
        )
        img_b64 = _dummy_jpeg_b64()
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {"selfie": img_b64, "challengesCompleted": sess.challenges},
        )
        template = np.zeros((512,), dtype=np.float32)
        template[0] = 1.0
        with patch.object(routes, "_fetch_biometric_template", return_value=template):
            body = routes.face_verify_transaction(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "REJECTED")
        self.assertEqual(body.errorCode, "EKYC_LIVENESS_CHALLENGE_FAILED")

    def test_face_verify_rejects_when_no_enrolled_template(self):
        """Không có mẫu eKYC gốc → từ chối, KHÔNG tự ghi danh selfie/nâng hạng KYC."""
        self._init_routes(_StubPipeline(sim=0.88, liveness_live=True, liveness_score=0.96))
        sess = routes.create_session(
            routes.SessionRequest(purpose="TRANSACTION_QD2345"),
            x_user_id="real-user-001",
        )
        img_b64 = _dummy_jpeg_b64()
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {"selfie": img_b64, "auxFrames": [img_b64], "challengesCompleted": sess.challenges},
        )
        with patch.object(routes, "_fetch_biometric_template", return_value=None), \
             patch.object(routes, "_post_identity_internal", return_value=True) as mock_cb:
            body = routes.face_verify_transaction(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "REJECTED")
        self.assertEqual(body.errorCode, "EKYC_TEMPLATE_NOT_ENROLLED")
        self.assertIsNone(body.biometricProof)
        self.assertIn("chưa có dữ liệu khuôn mặt", body.errorMessage)
        mock_cb.assert_not_called()

    def test_verify_forwards_nfc_data_and_rejects_on_409_conflict(self):
        self._init_routes(_StubPipeline(sim=0.90, liveness_live=True, liveness_score=0.95))
        sess = routes.create_session(routes.SessionRequest(), x_user_id="real-user-001")
        img_b64 = _dummy_jpeg_b64()
        nfc = {"source": "NFC_CHIP", "fullName": "NGUYEN VAN A", "documentNumber": "087204012155"}
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {
                "selfie": img_b64,
                "chipPhoto": img_b64,
                "auxFrames": [img_b64],
                "documentNumber": "087204012155",
                "nfcData": nfc,
                "challengesCompleted": sess.challenges,
            },
        )
        with patch.object(
            routes,
            "_post_identity_internal",
            side_effect=routes._IdentityCallbackError(409, "Số CCCD/CMND đã được liên kết với một tài khoản khác"),
        ) as mock_cb:
            body = routes.verify(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "REJECTED")
        self.assertEqual(body.errorCode, "EKYC_DOCUMENT_ALREADY_REGISTERED")
        self.assertEqual(mock_cb.call_args[0][1]["nfcData"], nfc)

    def test_verify_rejects_when_identity_sync_returns_false(self):
        self._init_routes(_StubPipeline(sim=0.90, liveness_live=True, liveness_score=0.95))
        sess = routes.create_session(routes.SessionRequest(), x_user_id="real-user-001")
        img_b64 = _dummy_jpeg_b64()
        env = _encrypt_payload(
            sess.sessionId,
            sess.nonce,
            {
                "selfie": img_b64,
                "chipPhoto": img_b64,
                "auxFrames": [img_b64],
                "challengesCompleted": sess.challenges,
            },
        )
        with patch.object(routes, "_post_identity_internal", return_value=False):
            body = routes.verify(routes.HybridPayload(**env), x_user_id="real-user-001")
        self.assertEqual(body.decision, "REJECTED")
        self.assertEqual(body.errorCode, "EKYC_IDENTITY_SYNC_FAILED")


class TestAlgorithmOptimizations(unittest.TestCase):
    def test_competing_face_requires_material_second_subject(self):
        kps = np.zeros((5, 2), np.float32)
        primary = DetectedFace(bbox=(100, 100, 300, 300), score=0.99, kps=kps)
        tiny_background = DetectedFace(bbox=(5, 5, 60, 60), score=0.99, kps=kps)
        second_subject = DetectedFace(bbox=(10, 10, 120, 120), score=0.85, kps=kps)
        self.assertFalse(FacePipeline.has_competing_face([primary, tiny_background], primary))
        self.assertTrue(FacePipeline.has_competing_face([primary, second_subject], primary))

    def test_letterbox_centered_with_neutral_padding_and_exact_roundtrip(self):
        img = np.full((240, 180, 3), 200, dtype=np.uint8)
        canvas, scale, pad_x, pad_y = FacePipeline._letterbox(img, target=640)
        self.assertEqual(canvas.shape, (640, 640, 3))
        self.assertGreater(pad_x, 0)
        self.assertEqual(pad_y, 0)
        # Vùng padding trái/phải dùng giá trị trung tính 127 thay vì đen 0
        self.assertEqual(int(canvas[10, 0, 0]), 127)
        # Ánh xạ ngược điểm giữa về tọa độ gốc
        cx_canvas = pad_x + 90 * scale
        cy_canvas = pad_y + 120 * scale
        self.assertAlmostEqual((cx_canvas - pad_x) / scale, 90.0, places=4)
        self.assertAlmostEqual((cy_canvas - pad_y) / scale, 120.0, places=4)

    def test_liveness_crop_keeps_square_symmetry_near_edge(self):
        img = np.zeros((300, 300, 3), dtype=np.uint8)
        # Khuôn mặt nằm sát góc trên trái (0..100, 0..120) — trước đây bị clamp lệch tâm
        img[0:120, 0:100] = [20, 180, 240]
        face = DetectedFace(bbox=(0, 0, 100, 120), score=0.98, kps=np.zeros((5, 2), np.float32))
        crop_80 = FacePipeline._extract_liveness_crop(img, face)
        self.assertIsNotNone(crop_80)
        self.assertEqual(crop_80.shape, (80, 80, 3))
        # Tâm crop (40, 40) vẫn phải chứa đúng màu tâm khuôn mặt [20, 180, 240]
        center_px = crop_80[40, 40]
        self.assertGreater(int(center_px[2]), 200)

    def test_image_quality_rejects_upside_down_eyes(self):
        img = _make_sharp_face_image(400, 400, (100, 100, 280, 300))
        # Kps đảo ngược trái/phải (người lộn ngược) -> roll_deg phải ~180° và bị từ chối
        kps_inverted = np.array(
            [
                [220.0, 170.0],  # mắt trái nằm bên phải
                [150.0, 170.0],  # mắt phải nằm bên trái
                [185.0, 200.0],
                [210.0, 235.0],
                [160.0, 235.0],
            ],
            dtype=np.float32,
        )
        res = ImageQualityAssessment.assess_face(img, (100, 100, 280, 300), kps=kps_inverted)
        self.assertFalse(res["passed"])
        self.assertEqual(res["error_code"], "EKYC_HEAD_TILTED")
        self.assertGreater(res["roll_deg"], 90.0)

    def test_pose_aware_aux_frames_tolerates_turn_but_blocks_impostor(self):
        pl = object.__new__(FacePipeline)
        ref = np.zeros((512,), dtype=np.float32)
        ref[0] = 1.0

        # Selfie chuẩn khít với chip ~0.72
        selfie_emb = np.zeros((512,), dtype=np.float32)
        selfie_emb[0] = 0.72
        selfie_emb[1] = float(np.sqrt(1.0 - 0.72**2))

        # Aux frame lúc quay đầu 20°: sim vs chip ~0.37 (<0.42), nhưng sim vs selfie ~0.75 -> người thật
        aux_turn = np.zeros((512,), dtype=np.float32)
        aux_turn[0] = 0.37
        aux_turn[1] = 0.70
        aux_turn[2] = float(np.sqrt(max(0.0, 1.0 - 0.37**2 - 0.70**2)))

        # Kẻ giả mạo chen vào khung phụ: trực giao hoàn toàn (sim ~0.0)
        aux_impostor = np.zeros((512,), dtype=np.float32)
        aux_impostor[3] = 1.0

        dummy_face = DetectedFace(bbox=(10, 10, 90, 110), score=0.95, kps=np.zeros((5, 2), np.float32))
        ok_res, ok_flag = pl._check_aux_frames(
            None,
            ref,
            selfie_embedding=selfie_emb,
            aux_analyses=[FaceAnalysis(face=dummy_face, embedding=aux_turn, detect_ms=1, embed_ms=1)],
        )
        self.assertTrue(ok_flag, f"Expected genuine head turn to pass anti-swap: {ok_res}")

        bad_res, bad_flag = pl._check_aux_frames(
            None,
            ref,
            selfie_embedding=selfie_emb,
            aux_analyses=[
                FaceAnalysis(face=dummy_face, embedding=aux_turn, detect_ms=1, embed_ms=1),
                FaceAnalysis(face=dummy_face, embedding=aux_impostor, detect_ms=1, embed_ms=1),
            ],
        )
        self.assertFalse(bad_flag)
        self.assertFalse(bad_res[1]["matched"])

    def test_occlusion_detects_sunglasses_and_mask(self):
        # Ảnh da mặt sáng tự nhiên, nhưng vùng mắt tối sẫm (kính râm)
        img_glass = np.full((400, 400, 3), (150, 175, 210), dtype=np.uint8)
        rng = np.random.default_rng(7)
        img_glass[100:300, 100:300] = np.clip(
            img_glass[100:300, 100:300].astype(np.int16) + rng.integers(-15, 15, (200, 200, 3)),
            0,
            255,
        ).astype(np.uint8)
        kps = np.array(
            [[160.0, 170.0], [240.0, 170.0], [200.0, 210.0], [170.0, 250.0], [230.0, 250.0]],
            dtype=np.float32,
        )
        img_glass[155:185, 145:175] = (15, 15, 15)
        img_glass[155:185, 225:255] = (15, 15, 15)
        res_glass = ImageQualityAssessment.assess_face(img_glass, (100, 100, 300, 300), kps=kps)
        self.assertFalse(res_glass["passed"])
        self.assertEqual(res_glass["error_code"], "EKYC_OCCLUDED_EYES")

        # Ảnh mặt có khẩu trang xanh y tế đồng nhất ở nửa dưới
        img_mask = np.full((400, 400, 3), (150, 175, 210), dtype=np.uint8)
        img_mask[100:300, 100:300] = np.clip(
            img_mask[100:300, 100:300].astype(np.int16) + rng.integers(-15, 15, (200, 200, 3)),
            0,
            255,
        ).astype(np.uint8)
        img_mask[210:295, 120:280] = (220, 180, 90)
        res_mask = ImageQualityAssessment.assess_face(img_mask, (100, 100, 300, 300), kps=kps)
        self.assertFalse(res_mask["passed"])
        self.assertEqual(res_mask["error_code"], "EKYC_OCCLUDED_MASK")

        # Ảnh mặt có khẩu trang trắng y tế & khẩu trang đen
        for mask_bgr in ((235, 235, 235), (25, 25, 25)):
            img_m = np.full((400, 400, 3), (150, 175, 210), dtype=np.uint8)
            img_m[100:300, 100:300] = np.clip(
                img_m[100:300, 100:300].astype(np.int16) + rng.integers(-15, 15, (200, 200, 3)),
                0,
                255,
            ).astype(np.uint8)
            img_m[210:295, 120:280] = mask_bgr
            res_m = ImageQualityAssessment.assess_face(img_m, (100, 100, 300, 300), kps=kps)
            self.assertFalse(res_m["passed"], f"Expected mask {mask_bgr} to fail")
            self.assertEqual(res_m["error_code"], "EKYC_OCCLUDED_MASK")

        # Kính cận gọng mảnh trong suốt KHÔNG được bắt nhầm là kính râm
        img_clear_glasses = np.full((400, 400, 3), (150, 175, 210), dtype=np.uint8)
        img_clear_glasses[100:300, 100:300] = np.clip(
            img_clear_glasses[100:300, 100:300].astype(np.int16) + rng.integers(-15, 15, (200, 200, 3)),
            0,
            255,
        ).astype(np.uint8)
        cv2.rectangle(img_clear_glasses, (140, 158), (180, 182), (30, 30, 30), 2)
        cv2.rectangle(img_clear_glasses, (220, 158), (260, 182), (30, 30, 30), 2)
        res_clear = ImageQualityAssessment.assess_face(img_clear_glasses, (100, 100, 300, 300), kps=kps)
        self.assertTrue(res_clear["passed"], f"Clear glasses should pass: {res_clear}")

        # Râu quai nón tối màu có kết cấu sợi KHÔNG được bắt nhầm là khẩu trang
        img_beard = np.full((400, 400, 3), (150, 175, 210), dtype=np.uint8)
        img_beard[100:300, 100:300] = np.clip(
            img_beard[100:300, 100:300].astype(np.int16) + rng.integers(-15, 15, (200, 200, 3)),
            0,
            255,
        ).astype(np.uint8)
        img_beard[215:295, 120:280] = np.clip(
            45 + rng.integers(-22, 22, (80, 160, 3)),
            10,
            95,
        ).astype(np.uint8)
        res_beard = ImageQualityAssessment.assess_face(img_beard, (100, 100, 300, 300), kps=kps)
        self.assertTrue(res_beard["passed"], f"Textured beard should pass: {res_beard}")

    def test_pad_level2_rejects_static_duplicate_frames(self):
        pl = object.__new__(FacePipeline)
        img = _make_sharp_face_image(400, 400, (100, 100, 280, 300))
        kps = np.array(
            [[160.0, 170.0], [220.0, 170.0], [190.0, 205.0], [165.0, 245.0], [215.0, 245.0]],
            dtype=np.float32,
        )
        face = DetectedFace(bbox=(100, 100, 280, 300), score=0.99, kps=kps)
        res = pl.assess_pad_level2([(img, face), (img.copy(), face)])
        self.assertFalse(res["passed"])
        self.assertEqual(res["error_code"], "EKYC_STATIC_SPOOF")

    def test_verify_active_liveness_frames_checks_head_turn_and_smile(self):
        kps_frontal = np.array(
            [[160.0, 170.0], [240.0, 170.0], [200.0, 205.0], [178.0, 245.0], [222.0, 245.0]],
            dtype=np.float32,
        )
        # Quay đầu: mũi lệch hẳn sang phải (+18px)
        kps_turn = np.array(
            [[160.0, 170.0], [240.0, 170.0], [218.0, 205.0], [178.0, 245.0], [222.0, 245.0]],
            dtype=np.float32,
        )
        # Mỉm cười: khóe miệng rộng ra (+14px)
        kps_smile = np.array(
            [[160.0, 170.0], [240.0, 170.0], [200.0, 205.0], [170.0, 245.0], [230.0, 245.0]],
            dtype=np.float32,
        )
        f_front = DetectedFace(bbox=(100, 100, 300, 300), score=0.99, kps=kps_frontal)
        f_turn = DetectedFace(bbox=(100, 100, 300, 300), score=0.99, kps=kps_turn)
        f_smile = DetectedFace(bbox=(100, 100, 300, 300), score=0.99, kps=kps_smile)

        ok, _ = FacePipeline.verify_active_liveness_frames(["turn_left", "smile"], f_front, [f_turn, f_smile])
        self.assertTrue(ok)
        fail_turn, _ = FacePipeline.verify_active_liveness_frames(["turn_left"], f_front, [f_front])
        self.assertFalse(fail_turn)


if __name__ == "__main__":
    unittest.main()
