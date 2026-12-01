#!/usr/bin/env python3
"""Unit & gRPC integration tests cho ai-inference-service (stateless)."""
from __future__ import annotations

import base64
import hashlib
import http.server
import logging
import socketserver
import sys
import threading
import unittest
from pathlib import Path
from types import SimpleNamespace

import cv2
import grpc
import numpy as np
from fastapi.testclient import TestClient

SERVICE_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SERVICE_ROOT))
sys.path.insert(0, str(SERVICE_ROOT / "app" / "grpc_gen"))

from ekyc.v1 import ekyc_inference_pb2 as pb2  # noqa: E402
from ekyc.v1 import ekyc_inference_pb2_grpc as pb2_grpc  # noqa: E402

from app.api import routes  # noqa: E402
from app.grpc_server import EkycInferenceServicer  # noqa: E402
from app.main import _PiiRedactingFilter, app  # noqa: E402
from app.services.face_pipeline import DetectedFace, FaceAnalysis  # noqa: E402
from app.services.inference_engine import ImageSourceInput, InferenceEngine  # noqa: E402
from app.services.media_loader import MediaValidationError, fetch_presigned_bytes, validate_presigned_url  # noqa: E402
from app.services.metrics import InferenceMetricsRecorder  # noqa: E402
from app.services.model_registry import ModelDescriptor, ModelRegistry  # noqa: E402
from app.services.ocr_pipeline import OcrPipeline, parse_cccd_text, parse_mrz_td1  # noqa: E402


def _make_face_jpeg(seed: int = 11) -> bytes:
    img = np.full((400, 400, 3), 135, dtype=np.uint8)
    rng = np.random.default_rng(seed)
    img[90:290, 110:290] = rng.integers(75, 205, size=(200, 180, 3), dtype=np.uint8)
    ok, buf = cv2.imencode(".jpg", img)
    assert ok
    return buf.tobytes()


class _StubFacePipeline:
    provider_used = "CPUExecutionProvider"

    def __init__(self, sim: float = 0.88, live: bool = True, live_score: float = 0.94):
        self.sim = sim
        self.live = live
        self.live_score = live_score

    def detect(self, img_bgr: np.ndarray, score_thresh: float = 0.40) -> list[DetectedFace]:
        kps = np.array(
            [[145.0, 165.0], [215.0, 165.0], [180.0, 200.0], [150.0, 240.0], [210.0, 240.0]],
            dtype=np.float32,
        )
        return [DetectedFace(bbox=(110, 90, 290, 290), score=0.99, kps=kps)]

    @staticmethod
    def select_primary_face(faces, _shape):
        return faces[0] if faces else None

    @staticmethod
    def has_competing_face(_faces, _primary) -> bool:
        return False

    def detect_liveness(self, _img_bgr, _face) -> dict:
        return {"is_live": self.live, "score": self.live_score, "threshold": 0.60, "latency_ms": 4.0}

    def detect_liveness_multi(self, _frames) -> dict:
        return {"is_live": self.live, "score": self.live_score, "threshold": 0.60, "latency_ms": 6.0}

    @staticmethod
    def assess_pad_level2(_frames) -> dict:
        return {"passed": True, "checks": {"min_frame_mad": 5.2}}

    @staticmethod
    def verify_active_liveness_frames(_challenges, _selfie_face, _aux_faces):
        return True, None

    def analyze(self, _img_bgr: np.ndarray) -> FaceAnalysis:
        face = self.detect(_img_bgr)[0]
        emb = np.zeros((512,), dtype=np.float32)
        emb[0] = 1.0
        return FaceAnalysis(face=face, embedding=emb, detect_ms=4.0, embed_ms=5.0)

    def analyze_many(self, images: list[np.ndarray]) -> list[FaceAnalysis]:
        return [self.analyze(img) for img in images]

    def match_multi(self, _selfie, _ref, aux_frames=None, selfie_analysis=None, ref_analysis=None, aux_analyses=None) -> dict:
        return {
            "matched": self.sim >= 0.42,
            "similarity": self.sim,
            "threshold": 0.42,
            "reason": "So khớp thành công",
            "auxFrames": [],
        }

    def match_embedding(self, _selfie, _ref_emb, aux_frames=None, selfie_analysis=None, aux_analyses=None) -> dict:
        return {
            "matched": self.sim >= 0.42,
            "similarity": self.sim,
            "threshold": 0.42,
            "reason": "So khớp thành công",
            "auxFrames": [],
        }


def _build_stub_engine() -> InferenceEngine:
    registry = ModelRegistry(
        [
            ModelDescriptor("face_detector", "det_10g.onnx", "scrfd-10g@1.0.0", "abcd1234", "CPUExecutionProvider"),
            ModelDescriptor("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "efgh5678", "CPUExecutionProvider"),
            ModelDescriptor("liveness", "minifasnet_v2.onnx", "minifasnet-v2+pad-l2@1.0.0", "ijkl9012", "CPUExecutionProvider"),
            ModelDescriptor("ocr", "ocr_det_vi.onnx", "vn-cccd-ocr@1.0.0", "unloaded", "UNLOADED"),
        ]
    )
    ocr = OcrPipeline(model_dir=SERVICE_ROOT / "nonexistent_models")
    return InferenceEngine(_StubFacePipeline(), ocr, registry, InferenceMetricsRecorder())


class TestMediaLoaderAndOcr(unittest.TestCase):
    def test_ssrf_blocks_disallowed_urls_and_metadata_ip(self):
        with self.assertRaises(MediaValidationError):
            validate_presigned_url("http://169.254.169.254/latest/meta-data")
        with self.assertRaises(MediaValidationError):
            validate_presigned_url("file:///etc/passwd")
        with self.assertRaises(MediaValidationError):
            validate_presigned_url("http://evil.example.com/ekyc-documents/a.jpg")
        ok_url = validate_presigned_url("http://minio:9000/ekyc-documents/u1/front.jpg?X-Amz-Signature=abc")
        self.assertTrue(ok_url.startswith("http://minio:9000/ekyc-documents/"))

    def test_presigned_fetch_verifies_sha256(self):
        payload = _make_face_jpeg()
        digest = hashlib.sha256(payload).hexdigest()

        class _Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                self.send_response(200)
                self.send_header("Content-Length", str(len(payload)))
                self.end_headers()
                self.wfile.write(payload)

            def log_message(self, *_args):
                pass

        with socketserver.TCPServer(("127.0.0.1", 0), _Handler) as httpd:
            port = httpd.server_address[1]
            t = threading.Thread(target=httpd.serve_forever, daemon=True)
            t.start()
            try:
                prefix = (f"http://127.0.0.1:{port}/ekyc-documents/",)
                got = fetch_presigned_bytes(
                    f"http://127.0.0.1:{port}/ekyc-documents/test.jpg",
                    expected_sha256=digest,
                    allowed_prefixes=prefix,
                )
                self.assertEqual(got, payload)
                with self.assertRaises(MediaValidationError):
                    fetch_presigned_bytes(
                        f"http://127.0.0.1:{port}/ekyc-documents/test.jpg",
                        expected_sha256="0" * 64,
                        allowed_prefixes=prefix,
                    )
            finally:
                httpd.shutdown()

    def test_mrz_td1_and_cccd_text_parser(self):
        # Line 1: IDVNM + 9-digit doc + check(7) + 12-digit CCCD + <<<
        # "099000123": 0*7+9*3+9*1+0*7+0*3+0*1+1*7+2*3+3*1 = 0+27+9+0+0+0+7+6+3 = 52 -> check 2
        l1 = "IDVNM0990001232079099000123<<<"
        # dob "990101": 9*7+9*3+0*1+1*7+0*3+1*1 = 63+27+0+7+0+1 = 98 -> check 8
        # exp "350101": 3*7+5*3+0*1+1*7+0*3+1*1 = 21+15+0+7+0+1 = 44 -> check 4
        l2 = "9901018M3501014VNM<<<<<<<<<<<8"
        l3 = "NGUYEN<<VAN<A<<<<<<<<<<<<<<<<<"
        parsed = parse_mrz_td1([l1, l2, l3])
        self.assertTrue(parsed["checksum_valid"])
        self.assertEqual(parsed["document_number"], "079099000123")
        self.assertEqual(parsed["full_name"], "NGUYEN VAN A")
        self.assertEqual(parsed["gender"], "MALE")

        combined = parse_cccd_text(
            ["Số / No.: 079099000123", "Họ và tên / Full name:", "NGUYỄN VĂN A", "Quê quán: Hà Nội", "Nơi thường trú: TP.HCM"],
            [l1, l2, l3],
        )
        self.assertEqual(combined["document_number"], "079099000123")
        self.assertEqual(combined["place_of_origin"], "Hà Nội")
        self.assertEqual(combined["place_of_residence"], "TP.HCM")

        # Kiểm tra tự sửa lỗi lóa sáng O/0, I/1, B/8 như E2E 25 Scenario 12
        glare_l1 = "IDVNM079099128" + "7" + "079099000123<<<"
        # "079099128" -> check digit = (0*7+7*3+9*1+0*7+9*3+9*1+1*7+2*3+8*1) % 10 = (0+21+9+0+27+9+7+6+8)%10 = 87%10 = 7
        glare_corrupted = "IDVNMO79O99I2B7079O99000123<<<"
        parsed_glare = parse_mrz_td1([glare_corrupted, l2, l3])
        self.assertTrue(parsed_glare["checksum_valid"])
        self.assertTrue(parsed_glare["was_auto_corrected"])
        self.assertEqual(parsed_glare["mrz_document_number"], "079099128")

    def test_image_bomb_protection_error_text(self):
        from app.services.media_loader import decode_image_bytes

        oversized = np.zeros((100, 4200, 3), dtype=np.uint8)
        ok, buf = cv2.imencode(".jpg", oversized)
        self.assertTrue(ok)
        with self.assertRaises(MediaValidationError) as ctx:
            decode_image_bytes(buf.tobytes())
        self.assertIn("Image Bomb Protection", str(ctx.exception))

    def test_pii_filter_redacts_presigned_signature(self):
        filt = _PiiRedactingFilter()
        rec = logging.LogRecord(
            name="test",
            level=logging.INFO,
            pathname=__file__,
            lineno=1,
            msg="fetch http://minio:9000/ekyc-documents/a.jpg?X-Amz-Signature=supersecret123&X-Amz-Credential=minio",
            args=(),
            exc_info=None,
        )
        filt.filter(rec)
        self.assertNotIn("supersecret123", rec.msg)
        self.assertIn("[REDACTED]", rec.msg)


class TestInferenceEngineAndApis(unittest.TestCase):
    def test_engine_returns_model_versions_and_fused_embedding(self):
        eng = _build_stub_engine()
        img = _make_face_jpeg()

        liv = eng.check_liveness("req-1", ImageSourceInput(raw_bytes=img), issued_challenges=["blink"])
        self.assertFalse(liv["active_challenges_passed"])
        self.assertEqual({m["capability"] for m in liv["model_versions"]}, {"face_detector", "liveness"})

        liv_with_aux = eng.check_liveness(
            "req-2",
            ImageSourceInput(raw_bytes=img),
            aux_srcs=[ImageSourceInput(raw_bytes=img)],
            issued_challenges=["blink"],
        )
        self.assertTrue(liv_with_aux["is_live"])
        self.assertTrue(liv_with_aux["active_challenges_passed"])

        match = eng.match_face(
            "req-3",
            ImageSourceInput(raw_bytes=img),
            reference_src=ImageSourceInput(raw_bytes=img),
            return_fused_embedding=True,
        )
        self.assertTrue(match["matched"])
        self.assertEqual(len(match["fused_embedding"]), 512)
        self.assertEqual({m["capability"] for m in match["model_versions"]}, {"face_detector", "face_recognizer"})

        ocr = eng.ocr_document("req-4", front_src=ImageSourceInput(raw_bytes=img))
        self.assertFalse(ocr["success"])
        self.assertEqual(ocr["error_code"], "OCR_MODEL_NOT_CONFIGURED")
        self.assertEqual(ocr["model_versions"][0]["capability"], "ocr")

    def test_http_internal_routes(self):
        eng = _build_stub_engine()
        routes.init_engine(eng)
        client = TestClient(app)

        health = client.get("/internal/v1/health").json()
        self.assertEqual(health["service"], "ai-inference-service")
        self.assertEqual(len(health["models"]), 4)

        b64 = base64.b64encode(_make_face_jpeg()).decode("ascii")
        res = client.post(
            "/internal/v1/infer/face-match",
            json={
                "requestId": "http-1",
                "selfie": {"rawBase64": b64},
                "referenceImage": {"rawBase64": b64},
                "returnFusedEmbedding": True,
            },
        )
        self.assertEqual(res.status_code, 200)
        body = res.json()
        self.assertTrue(body["matched"])
        self.assertEqual(len(body["model_versions"]), 2)


class TestGrpcServerAsync(unittest.IsolatedAsyncioTestCase):
    async def test_grpc_roundtrip_all_capabilities(self):
        eng = _build_stub_engine()
        server = grpc.aio.server()
        pb2_grpc.add_EkycInferenceServiceServicer_to_server(EkycInferenceServicer(eng), server)
        port = server.add_insecure_port("127.0.0.1:0")
        await server.start()
        try:
            async with grpc.aio.insecure_channel(f"127.0.0.1:{port}") as channel:
                stub = pb2_grpc.EkycInferenceServiceStub(channel)
                health = await stub.Health(pb2.HealthRequest())
                self.assertEqual(health.status, "SERVING")
                self.assertEqual(len(health.loaded_models), 4)

                img = _make_face_jpeg()
                liv = await stub.CheckLiveness(
                    pb2.CheckLivenessRequest(
                        request_id="grpc-liv-1",
                        selfie=pb2.ImageInput(raw_bytes=img),
                        aux_frames=[pb2.ImageInput(raw_bytes=img)],
                        issued_challenges=["blink"],
                        check_quality=True,
                    )
                )
                self.assertTrue(liv.is_live)
                self.assertTrue(liv.active_challenges_passed)
                self.assertEqual(len(liv.model_versions), 2)

                match = await stub.MatchFace(
                    pb2.MatchFaceRequest(
                        request_id="grpc-match-1",
                        selfie=pb2.ImageInput(raw_bytes=img),
                        reference_image=pb2.ImageInput(raw_bytes=img),
                        return_fused_embedding=True,
                    )
                )
                self.assertTrue(match.matched)
                self.assertAlmostEqual(match.similarity, 0.88, places=2)
                self.assertEqual(len(match.fused_embedding), 512)

                with self.assertRaises(grpc.aio.AioRpcError) as ctx:
                    await stub.CheckLiveness(
                        pb2.CheckLivenessRequest(
                            request_id="grpc-ssrf",
                            selfie=pb2.ImageInput(presigned_url="http://169.254.169.254/latest/meta-data"),
                        )
                    )
                self.assertEqual(ctx.exception.code(), grpc.StatusCode.INVALID_ARGUMENT)
        finally:
            await server.stop(grace=1)


if __name__ == "__main__":
    unittest.main()
