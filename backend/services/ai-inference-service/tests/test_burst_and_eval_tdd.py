#!/usr/bin/env python3
"""TDD tests cho quality-weighted burst embedding fusion & offline eval/benchmark harness."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import cv2
import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SERVICE_ROOT))
sys.path.insert(0, str(SERVICE_ROOT / "app" / "grpc_gen"))

from app.eval.eval_harness import (  # noqa: E402
    LivenessSample,
    PairScore,
    benchmark_concurrency,
    compute_det_and_rates,
    compute_pad_metrics,
)
from app.services.face_pipeline import DetectedFace, FaceAnalysis, FacePipeline  # noqa: E402
from app.services.inference_engine import ImageSourceInput, InferenceEngine  # noqa: E402
from app.services.metrics import InferenceMetricsRecorder  # noqa: E402
from app.services.model_registry import ModelDescriptor, ModelRegistry  # noqa: E402
from app.services.ocr_pipeline import OcrPipeline  # noqa: E402


def _make_jpeg(sharp: bool = True, brightness: int = 135) -> bytes:
    img = np.full((320, 320, 3), brightness, dtype=np.uint8)
    if sharp:
        for y in range(60, 260, 4):
            for x in range(60, 260, 4):
                val = min(255, brightness + 40) if ((x // 4 + y // 4) % 2 == 0) else max(0, brightness - 40)
                img[y : y + 4, x : x + 4] = val
    ok, buf = cv2.imencode(".jpg", img)
    assert ok
    return buf.tobytes()


class _FakeBurstPipeline:
    provider_used = "CPUExecutionProvider"

    def __init__(self, swap_burst: bool = False) -> None:
        self.swap_burst = swap_burst
        self.embed_many_call_sizes: list[int] = []

    def detect(self, _img_bgr: np.ndarray, score_thresh: float = 0.40) -> list[DetectedFace]:
        kps = np.array(
            [[120.0, 130.0], [200.0, 130.0], [160.0, 170.0], [130.0, 210.0], [190.0, 210.0]],
            dtype=np.float32,
        )
        return [DetectedFace(bbox=(80, 70, 240, 250), score=0.98, kps=kps)]

    @staticmethod
    def select_primary_face(faces, _shape):
        return faces[0] if faces else None

    @staticmethod
    def has_competing_face(_faces, _primary) -> bool:
        return False

    @staticmethod
    def compute_face_quality_weight(img_bgr: np.ndarray, face: DetectedFace) -> float:
        return FacePipeline.compute_face_quality_weight(img_bgr, face)

    def embed_many(self, items: list[tuple[np.ndarray, DetectedFace]]) -> list[np.ndarray]:
        self.embed_many_call_sizes.append(len(items))
        out = []
        for idx, (img_bgr, _face) in enumerate(items):
            emb = np.zeros((512,), dtype=np.float32)
            if self.swap_burst and idx == 1:
                emb[1] = 1.0  # orthogonal impostor frame in burst
            else:
                emb[0] = 1.0
                emb[2] = 0.05 * idx
            emb = emb / np.linalg.norm(emb)
            out.append(emb)
        return out

    def analyze_many(self, images: list[np.ndarray]) -> list[FaceAnalysis]:
        faces = [self.detect(img)[0] for img in images]
        embs = self.embed_many(list(zip(images, faces)))
        return [FaceAnalysis(face=f, embedding=e, detect_ms=2.0, embed_ms=3.0) for f, e in zip(faces, embs)]

    def analyze(self, img_bgr: np.ndarray) -> FaceAnalysis:
        return self.analyze_many([img_bgr])[0]

    def _fuse_burst_with_selfie(self, selfie_img, selfie_analysis, burst_frames, burst_analyses):
        return FacePipeline._fuse_burst_with_selfie(self, selfie_img, selfie_analysis, burst_frames, burst_analyses)

    def match_multi(self, selfie, reference, aux_frames=None, selfie_analysis=None, ref_analysis=None, aux_analyses=None, burst_frames=None, burst_analyses=None):
        return FacePipeline.match_multi(
            self,
            selfie,
            reference,
            aux_frames=aux_frames,
            selfie_analysis=selfie_analysis,
            ref_analysis=ref_analysis,
            aux_analyses=aux_analyses,
            burst_frames=burst_frames,
            burst_analyses=burst_analyses,
        )

    def match(self, selfie, reference, selfie_analysis=None, ref_analysis=None):
        return FacePipeline.match(self, selfie, reference, selfie_analysis=selfie_analysis, ref_analysis=ref_analysis)

    def _check_aux_frames(self, aux_frames, ref_embedding, selfie_embedding=None, aux_analyses=None):
        return FacePipeline._check_aux_frames(self, aux_frames, ref_embedding, selfie_embedding=selfie_embedding, aux_analyses=aux_analyses)

    @staticmethod
    def cosine_similarity(a: np.ndarray, b: np.ndarray) -> float:
        return FacePipeline.cosine_similarity(a, b)


class TestBurstFusionAndEvalHarness(unittest.TestCase):
    def test_quality_weight_prefers_sharp_over_blurry(self):
        sharp_img = cv2.imdecode(np.frombuffer(_make_jpeg(sharp=True, brightness=135), np.uint8), cv2.IMREAD_COLOR)
        blurry_img = cv2.imdecode(np.frombuffer(_make_jpeg(sharp=False, brightness=135), np.uint8), cv2.IMREAD_COLOR)
        face = DetectedFace(
            bbox=(80, 70, 240, 250),
            score=0.98,
            kps=np.array([[120, 130], [200, 130], [160, 170], [130, 210], [190, 210]], dtype=np.float32),
        )
        w_sharp = FacePipeline.compute_face_quality_weight(sharp_img, face)
        w_blur = FacePipeline.compute_face_quality_weight(blurry_img, face)
        self.assertGreater(w_sharp, w_blur)
        self.assertGreaterEqual(w_blur, 0.05)
        self.assertLessEqual(w_sharp, 1.0)

    def test_match_face_uses_burst_frames_and_rejects_swap(self):
        registry = ModelRegistry(
            [
                ModelDescriptor("face_detector", "det_10g.onnx", "scrfd-10g@1.0.0", "abcd", "CPU"),
                ModelDescriptor("face_recognizer", "w600k_r50.onnx", "arcface-w600k-r50@1.0.0", "efgh", "CPU"),
            ]
        )
        sharp = _make_jpeg(sharp=True)
        blurry = _make_jpeg(sharp=False)

        pipe_ok = _FakeBurstPipeline(swap_burst=False)
        eng_ok = InferenceEngine(pipe_ok, OcrPipeline(SERVICE_ROOT / "none"), registry, InferenceMetricsRecorder())
        res_ok = eng_ok.match_face(
            "req-burst-ok",
            selfie_src=ImageSourceInput(raw_bytes=sharp),
            reference_src=ImageSourceInput(raw_bytes=sharp),
            burst_srcs=[ImageSourceInput(raw_bytes=blurry), ImageSourceInput(raw_bytes=sharp)],
            return_selfie_embedding=True,
        )
        self.assertTrue(res_ok["matched"])
        self.assertIn(3, pipe_ok.embed_many_call_sizes)
        self.assertEqual(len(res_ok["selfie_embedding"]), 512)

        pipe_swap = _FakeBurstPipeline(swap_burst=True)
        eng_swap = InferenceEngine(pipe_swap, OcrPipeline(SERVICE_ROOT / "none"), registry, InferenceMetricsRecorder())
        res_swap = eng_swap.match_face(
            "req-burst-swap",
            selfie_src=ImageSourceInput(raw_bytes=sharp),
            reference_src=ImageSourceInput(raw_bytes=sharp),
            burst_srcs=[ImageSourceInput(raw_bytes=sharp)],
        )
        self.assertFalse(res_swap["matched"])

    def test_eval_harness_computes_det_apcer_and_concurrency_benchmark(self):
        pairs = [
            PairScore(similarity=0.82, is_genuine=True, channel="onboarding", slice_tags={"device": "mid"}),
            PairScore(similarity=0.71, is_genuine=True, channel="onboarding", slice_tags={"device": "low"}),
            PairScore(similarity=0.22, is_genuine=False, channel="onboarding", slice_tags={"device": "mid"}),
            PairScore(similarity=0.31, is_genuine=False, channel="onboarding", slice_tags={"device": "low"}),
        ]
        det = compute_det_and_rates(pairs, target_fmr=0.05, n_bootstrap=50, seed=7)
        self.assertIn("recommended_threshold", det)
        self.assertIn("det_curve", det)
        self.assertGreater(det["recommended_threshold"], 0.30)
        self.assertLessEqual(det["fnmr_at_target_fmr"], 0.5)

        pad_samples = [
            LivenessSample(score=0.92, is_live=True, attack_type="bonafide"),
            LivenessSample(score=0.85, is_live=True, attack_type="bonafide"),
            LivenessSample(score=0.20, is_live=False, attack_type="print"),
            LivenessSample(score=0.68, is_live=False, attack_type="oled_replay"),
        ]
        pad = compute_pad_metrics(pad_samples, threshold=0.60)
        self.assertAlmostEqual(pad["bpcer"], 0.0, places=4)
        self.assertAlmostEqual(pad["apcer_by_attack"]["print"], 0.0, places=4)
        self.assertAlmostEqual(pad["apcer_by_attack"]["oled_replay"], 1.0, places=4)
        self.assertAlmostEqual(pad["apcer_worst"], 1.0, places=4)

        bench = benchmark_concurrency(lambda: 1 + 1, concurrency=4, total_requests=12, sla_p95_ms=1500.0)
        self.assertEqual(bench["total_requests"], 12)
        self.assertTrue(bench["sla_passed"])
        self.assertLess(bench["p95_ms"], 1500.0)


if __name__ == "__main__":
    unittest.main()
