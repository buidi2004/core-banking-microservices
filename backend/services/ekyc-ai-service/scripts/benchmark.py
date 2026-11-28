#!/usr/bin/env python3
"""Benchmark có thể lặp lại cho eKYC FacePipeline.

Đo hiệu năng (sau warm-up, không tính lúc nạp model): p50/p95/p99, throughput,
VRAM và lợi ích thực tế của ``analyze_many`` (selfie + tối đa 3 aux frame).

Ví dụ dùng ảnh thật đã được phép sử dụng (không ghi ảnh hay embedding ra output):
  python scripts/benchmark.py --image /data/consented-selfie.jpg --rounds 100 \
    --warmup 15 --json-out artifacts/ekyc-benchmark.json

So sánh GPU/CPU:
  python scripts/benchmark.py --image /data/consented-selfie.jpg --cpu

Đo accuracy với manifest JSON *đã gán nhãn*, ví dụ:
  [
    {"selfie": "/data/a-selfie.jpg", "reference": "/data/a-cccd.jpg", "same": true,
     "subject1": "person-a", "subject2": "person-a", "stratum": "genuine"},
    {"selfie": "/data/a-selfie.jpg", "reference": "/data/b-cccd.jpg", "same": false,
     "subject1": "person-a", "subject2": "person-b", "stratum": "random_impostor"}
  ]
  python scripts/benchmark.py --image /data/consented-selfie.jpg \
    --pairs-manifest /data/face-pairs.json

Đo PAD với các ảnh/chuỗi khung hình tấn công đã được phép sử dụng:
  [{"attack": true, "attack_type": "screen_replay", "frames": ["/data/replay-1.jpg", "/data/replay-2.jpg"]},
   {"attack": false, "frames": ["/data/consented-live-1.jpg", "/data/consented-live-2.jpg"]}]
  python scripts/benchmark.py --image /data/consented-selfie.jpg --pad-manifest /data/pad-cases.json

Không dùng ảnh CCCD/selfie thật không có sự đồng ý để benchmark.
"""
from __future__ import annotations

import argparse
import json
import math
import statistics
import subprocess
import sys
import time
from pathlib import Path
from typing import Callable, TypeVar

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

import cv2
import numpy as np

from app.config import FACE_MATCH_THRESHOLD, model_paths
from app.services.face_pipeline import FacePipeline

T = TypeVar("T")


def gpu_memory_mib() -> float | None:
    """Trả về VRAM đang dùng; None khi không có NVIDIA runtime."""
    try:
        out = subprocess.run(
            ["nvidia-smi", "--query-gpu=memory.used", "--format=csv,noheader,nounits"],
            capture_output=True,
            text=True,
            timeout=5,
            check=True,
        )
        return float(out.stdout.strip().splitlines()[0])
    except Exception:  # noqa: BLE001 - CPU host không có nvidia-smi là hợp lệ
        return None


def make_synthetic_image(seed: int = 7) -> np.ndarray:
    """Ảnh 1080p chỉ phục vụ benchmark detector khi chưa cấp ảnh có consent.

    Nó không đủ điều kiện để kết luận về ArcFace/liveness hay accuracy. Script
    sẽ cảnh báo nếu SCRFD không nhận được mặt từ ảnh tổng hợp này.
    """
    rng = np.random.default_rng(seed)
    return rng.integers(0, 255, (1080, 1920, 3), dtype=np.uint8)


def load_image(image_path: Path | None) -> tuple[np.ndarray, str]:
    if image_path is None:
        return make_synthetic_image(), "synthetic-no-face-guarantee"
    image = cv2.imread(str(image_path), cv2.IMREAD_COLOR)
    if image is None or image.size == 0:
        raise ValueError(f"Không đọc được ảnh benchmark: {image_path}")
    return image, str(image_path)


def percentile(samples: list[float], value: float) -> float:
    if len(samples) == 1:
        return samples[0]
    ordered = sorted(samples)
    position = (len(ordered) - 1) * value
    lower, upper = math.floor(position), math.ceil(position)
    if lower == upper:
        return ordered[lower]
    return ordered[lower] + (ordered[upper] - ordered[lower]) * (position - lower)


def latency_stats(samples: list[float]) -> dict[str, float | int | None]:
    if not samples:
        return {
            "samples": 0,
            "mean_ms": None,
            "p50_ms": None,
            "p95_ms": None,
            "p99_ms": None,
            "min_ms": None,
            "max_ms": None,
            "throughput_per_second": None,
        }
    mean = statistics.fmean(samples)
    return {
        "samples": len(samples),
        "mean_ms": round(mean, 3),
        "p50_ms": round(percentile(samples, 0.50), 3),
        "p95_ms": round(percentile(samples, 0.95), 3),
        "p99_ms": round(percentile(samples, 0.99), 3),
        "min_ms": round(min(samples), 3),
        "max_ms": round(max(samples), 3),
        "throughput_per_second": round(1000.0 / mean, 3) if mean else None,
    }


def measure(operation: Callable[[], T], rounds: int) -> tuple[list[float], T]:
    """Đo wall-clock từng invocation. Warm-up phải được gọi trước hàm này."""
    timings: list[float] = []
    last: T | None = None
    for _ in range(rounds):
        started = time.perf_counter()
        last = operation()
        timings.append((time.perf_counter() - started) * 1000)
    assert last is not None
    return timings, last


def warmup(operation: Callable[[], object], iterations: int) -> None:
    for _ in range(iterations):
        operation()


def benchmark_pipeline(
    pipeline: FacePipeline,
    image: np.ndarray,
    rounds: int,
    warmup_rounds: int,
    aux_frames: int,
) -> dict:
    """Đo từng model và luồng active-liveness đầy đủ, cùng số frame như app."""
    warmup(lambda: pipeline.detect(image), warmup_rounds)
    detect_timings, faces = measure(lambda: pipeline.detect(image), rounds)
    report: dict = {
        "detect": latency_stats(detect_timings),
        "faces_detected": len(faces),
        "arcface_single": latency_stats([]),
        "liveness_single": latency_stats([]),
        "liveness_multi": latency_stats([]),
        "active_liveness_sequential": latency_stats([]),
        "active_liveness_batched": latency_stats([]),
        "batch_speedup_p50": None,
    }
    if not faces:
        report["warning"] = "SCRFD không phát hiện mặt. Cấp --image là selfie thật có consent để đo toàn bộ pipeline."
        return report

    face = pipeline.select_primary_face(faces, image.shape)
    assert face is not None
    frames = [image] * (aux_frames + 1)  # selfie + aux; chỉ đo timing, không lưu dữ liệu sinh trắc
    liveness_inputs = [(frame, face) for frame in frames]

    warmup(lambda: pipeline.embed(image, face), warmup_rounds)
    embed_timings, _ = measure(lambda: pipeline.embed(image, face), rounds)
    warmup(lambda: pipeline.detect_liveness(image, face), warmup_rounds)
    liveness_timings, _ = measure(lambda: pipeline.detect_liveness(image, face), rounds)
    warmup(lambda: pipeline.detect_liveness_multi(liveness_inputs), warmup_rounds)
    liveness_multi_timings, _ = measure(lambda: pipeline.detect_liveness_multi(liveness_inputs), rounds)

    # Đây là baseline trước tối ưu: N lần detect + N lần ArcFace.
    warmup(lambda: [pipeline.analyze(frame) for frame in frames], warmup_rounds)
    sequential_timings, _ = measure(lambda: [pipeline.analyze(frame) for frame in frames], rounds)
    # Đây là đường thực tế mới: N detect, nhưng chỉ một ArcFace batch.
    warmup(lambda: pipeline.analyze_many(frames), warmup_rounds)
    batch_timings, _ = measure(lambda: pipeline.analyze_many(frames), rounds)

    sequential = latency_stats(sequential_timings)
    batched = latency_stats(batch_timings)
    sequential_p50 = sequential["p50_ms"]
    batched_p50 = batched["p50_ms"]
    if isinstance(sequential_p50, float) and isinstance(batched_p50, float) and batched_p50 > 0:
        report["batch_speedup_p50"] = round(sequential_p50 / batched_p50, 3)
    report.update(
        {
            "arcface_single": latency_stats(embed_timings),
            "liveness_single": latency_stats(liveness_timings),
            "liveness_multi": latency_stats(liveness_multi_timings),
            "active_liveness_sequential": sequential,
            "active_liveness_batched": batched,
        }
    )
    return report


def _cluster_bootstrap_ci(rows: list[dict], threshold: float, replicates: int = 500, seed: int = 2026) -> dict | None:
    """Participant-level bootstrap for dyadic comparisons, weighting both endpoints."""
    if replicates <= 0 or not rows or any(row["subject1"] is None or row["subject2"] is None for row in rows):
        return None
    participants = sorted({row["subject1"] for row in rows} | {row["subject2"] for row in rows})
    if len(participants) < 2:
        return None

    index_by_subject = {subject: index for index, subject in enumerate(participants)}
    left = np.fromiter((index_by_subject[row["subject1"]] for row in rows), dtype=np.int32)
    right = np.fromiter((index_by_subject[row["subject2"]] for row in rows), dtype=np.int32)
    same_person = left == right
    genuine = np.fromiter((row["same"] for row in rows), dtype=np.bool_)
    accepted = np.fromiter((row["score"] >= threshold for row in rows), dtype=np.bool_)
    impostor = ~genuine
    rng = np.random.default_rng(seed)
    far_values: list[float] = []
    frr_values: list[float] = []

    for _ in range(replicates):
        draw = rng.integers(0, len(participants), size=len(participants))
        multiplicity = np.bincount(draw, minlength=len(participants))
        weights = multiplicity[left] * multiplicity[right]
        weights[same_person] = multiplicity[left[same_person]]
        impostor_total = int(weights[impostor].sum())
        genuine_total = int(weights[genuine].sum())
        if impostor_total == 0 or genuine_total == 0:
            continue
        far_values.append(int(weights[impostor & accepted].sum()) / impostor_total)
        frr_values.append(int(weights[genuine & ~accepted].sum()) / genuine_total)

    if not far_values:
        return None
    far_upper = float(np.quantile(far_values, 0.95))
    far_upper_is_informative = far_upper > 0.0
    return {
        "method": "participant-cluster bootstrap; impostor dyads weighted by endpoint multiplicities",
        "replicatesRequested": replicates,
        "replicatesUsed": len(far_values),
        "far95Percentile": [round(float(value), 8) for value in np.quantile(far_values, [0.025, 0.975])],
        # If the observed sample has no false accepts, percentile resampling
        # produces an all-zero distribution and cannot bound an unseen rare tail.
        "far95OneSidedUpperBootstrap": round(far_upper, 8) if far_upper_is_informative else None,
        "farUpperBoundInformative": far_upper_is_informative,
        "frr95Percentile": [round(float(value), 8) for value in np.quantile(frr_values, [0.025, 0.975])],
    }


def evaluate_pairs(
    pipeline: FacePipeline,
    manifest_path: Path,
    thresholds: list[float],
    bootstrap_replicates: int = 500,
) -> dict:
    """Compute FAR/FRR with participant-cluster intervals; embeddings stay in memory only.

    Manifest rows may include ``subject1``/``subject2`` IDs and an optional
    ``stratum`` (for example ``random_impostor`` or ``hard_impostor``).
    """
    try:
        pairs = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ValueError(f"Manifest pairs không hợp lệ: {exc}") from exc
    if not isinstance(pairs, list) or not pairs:
        raise ValueError("Manifest pairs phải là JSON array không rỗng")

    rows: list[dict] = []
    embedding_cache: dict[str, np.ndarray | None] = {}
    skipped = 0
    for index, pair in enumerate(pairs):
        if not isinstance(pair, dict) or not isinstance(pair.get("same"), bool):
            raise ValueError(f"Pair #{index} phải có selfie, reference và same (boolean)")
        subject1 = str(pair["subject1"]) if pair.get("subject1") is not None else None
        subject2 = str(pair["subject2"]) if pair.get("subject2") is not None else None
        if subject1 is not None and subject2 is not None:
            if pair["same"] != (subject1 == subject2):
                raise ValueError(f"Pair #{index}: nhãn same không khớp subject1/subject2")
        pair_embeddings: list[np.ndarray | None] = []
        for field in ("selfie", "reference"):
            image_path = str(Path(str(pair.get(field, ""))).expanduser().resolve())
            if image_path not in embedding_cache:
                image = cv2.imread(image_path, cv2.IMREAD_COLOR)
                if image is None:
                    raise ValueError(f"Không đọc được ảnh ở pair #{index}: {field}")
                embedding_cache[image_path] = pipeline.analyze(image).embedding
            pair_embeddings.append(embedding_cache[image_path])
        if pair_embeddings[0] is None or pair_embeddings[1] is None:
            skipped += 1
            continue
        rows.append({
            "same": pair["same"],
            "score": pipeline.cosine_similarity(pair_embeddings[0], pair_embeddings[1]),
            "subject1": subject1,
            "subject2": subject2,
            "stratum": str(pair.get("stratum", "all")),
        })

    positives = sum(1 for row in rows if row["same"])
    negatives = len(rows) - positives
    if not positives or not negatives:
        raise ValueError("Manifest cần tối thiểu một cặp cùng người và một cặp khác người")

    sweep: list[dict] = []
    threshold_values = sorted(set(thresholds) | {FACE_MATCH_THRESHOLD})
    for threshold in threshold_values:
        false_rejects = sum(1 for row in rows if row["same"] and row["score"] < threshold)
        false_accepts = sum(1 for row in rows if not row["same"] and row["score"] >= threshold)
        far, frr = false_accepts / negatives, false_rejects / positives
        sweep.append({
            "threshold": float(threshold),
            "far": round(far, 8),
            "frr": round(frr, 8),
            "balanced_error": round((far + frr) / 2, 8),
        })
    eer_point = min(sweep, key=lambda row: abs(float(row["far"]) - float(row["frr"])))
    configured = next(row for row in sweep if float(row["threshold"]) == FACE_MATCH_THRESHOLD)
    cluster_ci = _cluster_bootstrap_ci(rows, float(configured["threshold"]), bootstrap_replicates)
    configured_false_accepts = sum(
        1 for row in rows if not row["same"] and row["score"] >= configured["threshold"]
    )
    configured_false_rejects = sum(
        1 for row in rows if row["same"] and row["score"] < configured["threshold"]
    )
    configured_far = configured_false_accepts / negatives
    configured_frr = configured_false_rejects / positives
    exact_zero_event_far_upper = (
        1.0 - math.pow(0.05, 1.0 / negatives) if configured_false_accepts == 0 else None
    )
    proposed_far_target = 1e-5
    proposed_frr_target = 0.02
    strata: dict[str, dict] = {}
    for stratum in sorted({row["stratum"] for row in rows}):
        subset = [row for row in rows if row["stratum"] == stratum]
        impostors = [row for row in subset if not row["same"]]
        genuines = [row for row in subset if row["same"]]
        false_accepts = sum(1 for row in impostors if row["score"] >= configured["threshold"])
        false_rejects = sum(1 for row in genuines if row["score"] < configured["threshold"])
        strata[stratum] = {
            "impostorPairs": len(impostors),
            "genuinePairs": len(genuines),
            "far": false_accepts / len(impostors) if impostors else None,
            "frr": false_rejects / len(genuines) if genuines else None,
        }
    return {
        "evaluated_pairs": len(rows),
        "skipped_no_face": skipped,
        "genuine_pairs": positives,
        "impostor_pairs": negatives,
        "unique_participants": len({row["subject1"] for row in rows if row["subject1"] is not None} | {row["subject2"] for row in rows if row["subject2"] is not None}),
        "unique_impostor_subject_dyads": len({
            tuple(sorted((row["subject1"], row["subject2"])))
            for row in rows
            if not row["same"] and row["subject1"] is not None and row["subject2"] is not None
        }),
        "effective_impostor_sample_size": None,
        "effective_impostor_sample_size_note": (
            "Not estimated: repeated image pairs share participants and dyads; use a statistician-approved "
            "cluster sampling design before interpreting an effective sample size."
        ),
        "cluster_ci_available": cluster_ci is not None,
        "configured_threshold_cluster_ci": cluster_ci,
        "false_accepts_at_configured_threshold": configured_false_accepts,
        "false_rejects_at_configured_threshold": configured_false_rejects,
        "proposed_targets": {
            "far": proposed_far_target,
            "frr": proposed_frr_target,
            "risk_owner_approval_required": True,
        },
        "far_gate_status": (
            "OBSERVED_RATE_ABOVE_PROPOSED_TARGET"
            if configured_far > proposed_far_target
            else "INSUFFICIENT_EVIDENCE"
        ),
        "frr_point_status": (
            "OBSERVED_RATE_ABOVE_PROPOSED_TARGET"
            if configured_frr > proposed_frr_target
            else "POINT_ESTIMATE_WITHIN_TARGET_BUT_NOT_VALIDATED"
        ),
        "far_wilson_95_two_sided_pair_independent_only": _wilson_ci(configured_false_accepts, negatives),
        "frr_wilson_95_two_sided_pair_independent_only": _wilson_ci(configured_false_rejects, positives),
        "far_exact_95_one_sided_if_zero_pair_independent_only": (
            round(exact_zero_event_far_upper, 8) if exact_zero_event_far_upper is not None else None
        ),
        "rule_of_three_upper_95_if_zero_false_accepts_pair_independent_only": (
            round(min(1.0, 3.0 / negatives), 8) if configured_false_accepts == 0 else None
        ),
        "strata_at_configured_threshold": strata,
        "configured_threshold": FACE_MATCH_THRESHOLD,
        "threshold_sweep": sweep,
        "approximate_eer": round((float(eer_point["far"]) + float(eer_point["frr"])) / 2, 8),
        "eer_threshold": eer_point["threshold"],
        "ci_note": (
            "Wilson, exact-binomial, and rule-of-three pair bounds assume independent pairs and are diagnostics only. "
            "Cluster bootstrap requires subject1/subject2 on every pair. With zero false accepts its percentile "
            "upper bound is unavailable, not zero evidence of risk. Effective sample size requires a statistician-"
            "approved sampling design; zero observed false accepts do not prove FAR meets target."
        ),
    }


def _wilson_ci(successes: int, total: int) -> list[float] | None:
    if total <= 0:
        return None
    z = 1.959963984540054
    rate = successes / total
    denominator = 1.0 + z * z / total
    center = (rate + z * z / (2.0 * total)) / denominator
    margin = z * math.sqrt(rate * (1.0 - rate) / total + z * z / (4.0 * total * total)) / denominator
    return [round(max(0.0, center - margin), 8), round(min(1.0, center + margin), 8)]


def evaluate_pad(pipeline: FacePipeline, manifest_path: Path) -> dict:
    """Measure APCER/BPCER on labeled PAD attempts without saving images or scores per image."""
    try:
        cases = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise ValueError(f"PAD manifest không hợp lệ: {exc}") from exc
    if not isinstance(cases, list) or not cases:
        raise ValueError("PAD manifest phải là JSON array không rỗng")

    outcomes: list[dict] = []
    for index, case in enumerate(cases):
        if not isinstance(case, dict) or not isinstance(case.get("attack"), bool):
            raise ValueError(f"PAD case #{index} cần attack (boolean)")
        paths = case.get("frames") or ([case.get("image")] if case.get("image") else [])
        if not isinstance(paths, list) or not paths or len(paths) > 4:
            raise ValueError(f"PAD case #{index} cần image hoặc 1..4 paths trong frames")
        frames: list[np.ndarray] = []
        face_inputs: list[tuple[np.ndarray, object]] = []
        for frame_index, frame_path in enumerate(paths):
            resolved = str(Path(str(frame_path)).expanduser().resolve())
            image = cv2.imread(resolved, cv2.IMREAD_COLOR)
            if image is None:
                raise ValueError(f"Không đọc được ảnh PAD case #{index}, frame #{frame_index}")
            frames.append(image)
            faces = pipeline.detect(image)
            face = pipeline.select_primary_face(faces, image.shape)
            if face is None:
                break
            face_inputs.append((image, face))

        passed = False
        if len(face_inputs) == len(frames):
            liveness = pipeline.detect_liveness_multi(face_inputs)
            supplemental_pad = pipeline.assess_pad_level2(face_inputs)
            passed = bool(liveness.get("is_live")) and bool(supplemental_pad.get("passed"))
        outcomes.append({
            "attack": case["attack"],
            "attack_type": str(case.get("attack_type", "unspecified")) if case["attack"] else "bona_fide",
            "passed": passed,
        })

    attacks = [row for row in outcomes if row["attack"]]
    bona_fide = [row for row in outcomes if not row["attack"]]
    false_accepts = sum(1 for row in attacks if row["passed"])
    false_rejects = sum(1 for row in bona_fide if not row["passed"])
    by_type: dict[str, dict] = {}
    for attack_type in sorted({row["attack_type"] for row in attacks}):
        subset = [row for row in attacks if row["attack_type"] == attack_type]
        accepted = sum(1 for row in subset if row["passed"])
        by_type[attack_type] = {
            "attempts": len(subset),
            "accepted": accepted,
            "apcer": accepted / len(subset),
            "wilson95Diagnostic": _wilson_ci(accepted, len(subset)),
        }
    return {
        "attempts": len(outcomes),
        "attackAttempts": len(attacks),
        "bonaFideAttempts": len(bona_fide),
        "apcer": false_accepts / len(attacks) if attacks else None,
        "apcerWilson95Diagnostic": _wilson_ci(false_accepts, len(attacks)),
        "bpcer": false_rejects / len(bona_fide) if bona_fide else None,
        "bpcerWilson95Diagnostic": _wilson_ci(false_rejects, len(bona_fide)),
        "apcerByAttackType": by_type,
        "metricNote": "Wilson intervals assume independent attempts; this is an internal benchmark, not PAD certification.",
    }


def parse_thresholds(value: str) -> list[float]:
    try:
        parsed = [float(item.strip()) for item in value.split(",") if item.strip()]
    except ValueError as exc:
        raise argparse.ArgumentTypeError("--thresholds phải là các số cách nhau bằng dấu phẩy") from exc
    if not parsed or any(not 0.0 <= threshold <= 1.0 for threshold in parsed):
        raise argparse.ArgumentTypeError("--thresholds phải nằm trong [0, 1]")
    return parsed


def main() -> None:
    parser = argparse.ArgumentParser(description="Benchmark latency/accuracy cho eKYC FacePipeline")
    parser.add_argument("--image", type=Path, help="Selfie có consent; nên dùng để đo full pipeline")
    parser.add_argument("--rounds", type=int, default=100, help="Số mẫu đo sau warm-up (mặc định: 100)")
    parser.add_argument("--warmup", type=int, default=15, help="Số vòng warm-up không tính kết quả (mặc định: 15)")
    parser.add_argument("--aux-frames", type=int, default=3, choices=range(0, 4), help="Số aux frame mô phỏng (0..3, mặc định: 3)")
    parser.add_argument("--cpu", action="store_true", help="Chạy thêm benchmark CPU để so sánh")
    parser.add_argument("--pairs-manifest", type=Path, help="JSON cặp ảnh gán nhãn để tính FAR/FRR/EER")
    parser.add_argument("--pad-manifest", type=Path, help="JSON ảnh/chuỗi khung hình PAD đã gán nhãn để tính APCER/BPCER")
    parser.add_argument("--bootstrap-replicates", type=int, default=500, help="Số vòng bootstrap theo người tham gia (mặc định: 500)")
    parser.add_argument("--thresholds", type=parse_thresholds, default=parse_thresholds("0.35,0.38,0.40,0.42,0.45,0.48,0.50,0.52,0.55,0.58,0.60"))
    parser.add_argument("--json-out", type=Path, help="Ghi report JSON (không gồm ảnh/vector)")
    args = parser.parse_args()
    if args.rounds < 2 or args.warmup < 0 or args.bootstrap_replicates < 0:
        parser.error("--rounds phải >= 2, --warmup và --bootstrap-replicates phải >= 0")

    image, image_source = load_image(args.image)
    det, rec, liv = model_paths()
    print(f"Models: {det.name} ({det.stat().st_size // 1024 // 1024}MB) + {rec.name} ({rec.stat().st_size // 1024 // 1024}MB) + {liv.name} ({liv.stat().st_size // 1024 // 1024}MB)")
    print(f"Input: {image_source} | rounds={args.rounds}, warmup={args.warmup}, aux_frames={args.aux_frames}")

    variants = [("cuda", ["CUDAExecutionProvider", "CPUExecutionProvider"])]
    if args.cpu:
        variants.append(("cpu", ["CPUExecutionProvider"]))

    report: dict = {
        "benchmark": "ekyc-face-pipeline",
        "image_source": image_source,
        "rounds": args.rounds,
        "warmup_rounds": args.warmup,
        "aux_frames": args.aux_frames,
        "results": {},
    }
    for label, providers in variants:
        print(f"\n=== {label.upper()} ===")
        pipeline = FacePipeline(providers=providers)
        vram_before = gpu_memory_mib()
        result = benchmark_pipeline(pipeline, image, args.rounds, args.warmup, args.aux_frames)
        result["provider_used"] = pipeline.provider_used
        result["vram_before_mib"] = vram_before
        result["vram_after_mib"] = gpu_memory_mib()
        if args.pairs_manifest:
            result["accuracy"] = evaluate_pairs(
                pipeline, args.pairs_manifest, args.thresholds, args.bootstrap_replicates
            )
        if args.pad_manifest:
            result["pad"] = evaluate_pad(pipeline, args.pad_manifest)
        report["results"][label] = result
        print(json.dumps(result, ensure_ascii=False, indent=2))
        if label == "cuda" and "CUDA" not in pipeline.provider_used:
            print("⚠️ CUDA ExecutionProvider không hoạt động; kết quả là CPU fallback.")

    rendered = json.dumps(report, ensure_ascii=False, indent=2)
    if args.json_out:
        args.json_out.parent.mkdir(parents=True, exist_ok=True)
        args.json_out.write_text(rendered + "\n", encoding="utf-8")
        print(f"\nĐã ghi report: {args.json_out}")


if __name__ == "__main__":
    main()
