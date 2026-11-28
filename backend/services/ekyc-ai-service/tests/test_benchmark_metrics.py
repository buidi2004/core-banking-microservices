"""Regression tests for confidence bounds in the eKYC benchmark report."""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

import cv2
import numpy as np

SERVICE_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SERVICE_ROOT))

from scripts.benchmark import _cluster_bootstrap_ci, _wilson_ci, evaluate_pairs  # noqa: E402


class _StubPipeline:
    def analyze(self, image: np.ndarray) -> SimpleNamespace:
        marker = int(image[0, 0, 0])
        embedding = np.array([1.0, 0.0] if marker == 10 else [0.0, 1.0], dtype=np.float32)
        return SimpleNamespace(embedding=embedding)

    @staticmethod
    def cosine_similarity(left: np.ndarray, right: np.ndarray) -> float:
        return float(np.dot(left, right))


class BenchmarkConfidenceTests(unittest.TestCase):
    def test_wilson_interval_is_two_sided_95_percent(self) -> None:
        self.assertEqual(_wilson_ci(0, 576), [0.0, 0.00662502])
        self.assertEqual(_wilson_ci(5, 72), [0.03002538, 0.15247979])

    def test_zero_false_accepts_do_not_report_bootstrap_upper_bound_as_zero(self) -> None:
        rows = [
            {"same": True, "score": 0.9, "subject1": "a", "subject2": "a"},
            {"same": False, "score": 0.1, "subject1": "a", "subject2": "b"},
        ]
        interval = _cluster_bootstrap_ci(rows, threshold=0.42, replicates=100)
        self.assertIsNotNone(interval)
        self.assertEqual(interval["far95Percentile"], [0.0, 0.0])
        self.assertIsNone(interval["far95OneSidedUpperBootstrap"])
        self.assertFalse(interval["farUpperBoundInformative"])

    def test_report_labels_independence_only_bounds_and_effective_n_unknown(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            image_a = np.full((8, 8, 3), 10, dtype=np.uint8)
            image_b = np.full((8, 8, 3), 20, dtype=np.uint8)
            path_a, path_b = root / "a.jpg", root / "b.jpg"
            self.assertTrue(cv2.imwrite(str(path_a), image_a))
            self.assertTrue(cv2.imwrite(str(path_b), image_b))
            manifest = root / "pairs.json"
            manifest.write_text(
                json.dumps([
                    {"selfie": str(path_a), "reference": str(path_a), "same": True,
                     "subject1": "a", "subject2": "a"},
                    {"selfie": str(path_a), "reference": str(path_b), "same": False,
                     "subject1": "a", "subject2": "b"},
                ]),
                encoding="utf-8",
            )
            report = evaluate_pairs(_StubPipeline(), manifest, thresholds=[0.42], bootstrap_replicates=100)

        self.assertEqual(report["effective_impostor_sample_size"], None)
        self.assertEqual(report["far_exact_95_one_sided_if_zero_pair_independent_only"], 0.95)
        self.assertEqual(report["false_accepts_at_configured_threshold"], 0)
        self.assertEqual(report["far_gate_status"], "INSUFFICIENT_EVIDENCE")
        self.assertIsNone(report["configured_threshold_cluster_ci"]["far95OneSidedUpperBootstrap"])
        self.assertEqual(report["frr_wilson_95_two_sided_pair_independent_only"], [0.0, 0.79345069])


if __name__ == "__main__":
    unittest.main()
