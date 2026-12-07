#!/usr/bin/env python3
"""TDD tests cho PAD L3: Flash-challenge color reflection & Temporal deepfake consistency."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(SERVICE_ROOT))

from app.services.face_pipeline import DetectedFace, FacePipeline  # noqa: E402


def _face_box() -> DetectedFace:
    kps = np.array(
        [[90.0, 90.0], [150.0, 90.0], [120.0, 125.0], [95.0, 160.0], [145.0, 160.0]],
        dtype=np.float32,
    )
    return DetectedFace(bbox=(60, 50, 180, 190), score=0.98, kps=kps)


def _skin_frame_bgr(b: int, g: int, r: int) -> np.ndarray:
    img = np.full((240, 240, 3), 120, dtype=np.uint8)
    img[60:180, 70:170, 0] = np.clip(b, 0, 255)
    img[60:180, 70:170, 1] = np.clip(g, 0, 255)
    img[60:180, 70:170, 2] = np.clip(r, 0, 255)
    return img


class TestPadLevel3FlashAndDeepfake(unittest.TestCase):
    def test_verify_flash_challenge_passes_when_skin_reflects_sequence_and_fails_on_static_replay(self):
        face = _face_box()
        baseline = _skin_frame_bgr(120, 130, 150)

        # Phản xạ đúng chuỗi RED -> GREEN -> BLUE
        f_red = _skin_frame_bgr(118, 128, 178)
        f_green = _skin_frame_bgr(118, 162, 148)
        f_blue = _skin_frame_bgr(152, 128, 148)
        ok = FacePipeline.verify_flash_challenge(
            baseline_frame=(baseline, face),
            flash_frames=[("RED", f_red, face), ("GREEN", f_green, face), ("BLUE", f_blue, face)],
        )
        self.assertTrue(ok["passed"])
        self.assertEqual(ok["matched_steps"], 3)

        # Video/ảnh tĩnh replay không đổi sắc thái phản xạ theo flash
        replay = FacePipeline.verify_flash_challenge(
            baseline_frame=(baseline, face),
            flash_frames=[("RED", baseline, face), ("GREEN", baseline, face), ("BLUE", baseline, face)],
        )
        self.assertFalse(replay["passed"])
        self.assertEqual(replay["error_code"], "EKYC_FLASH_CHALLENGE_FAILED")

    def test_assess_deepfake_temporal_flags_frozen_or_boundary_flicker_crops(self):
        rng = np.random.default_rng(123)
        base_crop = rng.integers(95, 165, size=(112, 112, 3), dtype=np.uint8)

        # Chuỗi tự nhiên có nhiễu cảm biến nhẹ và biến thiên mượt
        natural = []
        for i in range(4):
            noise = rng.integers(-4, 5, size=(112, 112, 3))
            natural.append(np.clip(base_crop.astype(np.int16) + noise, 0, 255).astype(np.uint8))
        res_ok = FacePipeline.assess_deepfake_temporal(natural)
        self.assertTrue(res_ok["passed"])

        # Chuỗi tổng hợp đóng băng pixel tuyệt đối (MAD = 0)
        frozen = [base_crop.copy(), base_crop.copy(), base_crop.copy()]
        res_frozen = FacePipeline.assess_deepfake_temporal(frozen)
        self.assertFalse(res_frozen["passed"])
        self.assertEqual(res_frozen["error_code"], "EKYC_DEEPFAKE_SUSPECTED")


if __name__ == "__main__":
    unittest.main()
