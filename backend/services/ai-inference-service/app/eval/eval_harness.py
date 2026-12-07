"""Offline evaluation & concurrency benchmark harness cho eKYC Face Recognition và PAD."""
from __future__ import annotations

import math
import random
import time
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from typing import Callable


@dataclass(frozen=True)
class PairScore:
    similarity: float
    is_genuine: bool
    channel: str = "onboarding"
    slice_tags: dict[str, str] | None = None


@dataclass(frozen=True)
class LivenessSample:
    score: float
    is_live: bool
    attack_type: str = "bonafide"
    slice_tags: dict[str, str] | None = None


def _rates_at_threshold(pairs: list[PairScore], thresh: float) -> tuple[float, float]:
    genuine = [p for p in pairs if p.is_genuine]
    impostor = [p for p in pairs if not p.is_genuine]
    fmr = (sum(1 for p in impostor if p.similarity >= thresh) / len(impostor)) if impostor else 0.0
    fnmr = (sum(1 for p in genuine if p.similarity < thresh) / len(genuine)) if genuine else 0.0
    return fmr, fnmr


def compute_det_and_rates(
    pairs: list[PairScore],
    target_fmr: float = 1e-4,
    n_bootstrap: int = 200,
    seed: int = 42,
) -> dict:
    """Tính đường DET, EER, ngưỡng tại FMR mục tiêu và khoảng tin cậy bootstrap."""
    if not pairs:
        return {
            "recommended_threshold": 0.42,
            "fmr_at_recommended": 0.0,
            "fnmr_at_target_fmr": 1.0,
            "eer": 1.0,
            "det_curve": [],
            "fnmr_ci_95": [1.0, 1.0],
        }

    thresholds = [round(0.10 + i * 0.02, 4) for i in range(41)]
    det_curve: list[dict[str, float]] = []
    best_thresh = thresholds[-1]
    best_fnmr = 1.0
    eer = 1.0
    min_gap = 2.0

    for t in thresholds:
        fmr, fnmr = _rates_at_threshold(pairs, t)
        det_curve.append({"threshold": t, "fmr": round(fmr, 6), "fnmr": round(fnmr, 6)})
        gap = abs(fmr - fnmr)
        if gap < min_gap:
            min_gap = gap
            eer = (fmr + fnmr) / 2.0
        if fmr <= target_fmr and fnmr < best_fnmr:
            best_fnmr = fnmr
            best_thresh = t

    if best_fnmr == 1.0:
        # Nếu bộ mẫu nhỏ chưa đạt FMR rất thấp, lấy ngưỡng nhỏ nhất cho FMR <= target hoặc ngưỡng tối đa
        fmr_pass = [pt for pt in det_curve if pt["fmr"] <= target_fmr]
        if fmr_pass:
            chosen = min(fmr_pass, key=lambda x: x["fnmr"])
            best_thresh = chosen["threshold"]
            best_fnmr = chosen["fnmr"]

    fmr_rec, fnmr_rec = _rates_at_threshold(pairs, best_thresh)
    rng = random.Random(seed)
    boot_fnmr: list[float] = []
    n = len(pairs)
    for _ in range(max(1, n_bootstrap)):
        sample = [pairs[rng.randrange(n)] for _ in range(n)]
        _, fnmr_b = _rates_at_threshold(sample, best_thresh)
        boot_fnmr.append(fnmr_b)
    boot_fnmr.sort()
    lo_idx = min(len(boot_fnmr) - 1, max(0, int(math.floor(0.025 * len(boot_fnmr)))))
    hi_idx = min(len(boot_fnmr) - 1, max(0, int(math.ceil(0.975 * len(boot_fnmr))) - 1))

    return {
        "recommended_threshold": round(best_thresh, 4),
        "fmr_at_recommended": round(fmr_rec, 6),
        "fnmr_at_target_fmr": round(fnmr_rec, 6),
        "eer": round(eer, 6),
        "fnmr_ci_95": [round(boot_fnmr[lo_idx], 6), round(boot_fnmr[hi_idx], 6)],
        "det_curve": det_curve,
    }


def compute_pad_metrics(samples: list[LivenessSample], threshold: float = 0.60) -> dict:
    """Tính APCER/BPCER/ACER theo ISO/IEC 30107-3."""
    bonafide = [s for s in samples if s.is_live]
    attacks = [s for s in samples if not s.is_live]

    bpcer = (sum(1 for s in bonafide if s.score < threshold) / len(bonafide)) if bonafide else 0.0
    by_attack: dict[str, list[LivenessSample]] = {}
    for a in attacks:
        by_attack.setdefault(a.attack_type, []).append(a)

    apcer_by_attack: dict[str, float] = {}
    for attack_name, items in by_attack.items():
        apcer_by_attack[attack_name] = round(
            sum(1 for s in items if s.score >= threshold) / len(items),
            6,
        )

    apcer_worst = max(apcer_by_attack.values(), default=0.0)
    acer = (apcer_worst + bpcer) / 2.0
    return {
        "threshold": threshold,
        "bpcer": round(bpcer, 6),
        "apcer_by_attack": apcer_by_attack,
        "apcer_worst": round(apcer_worst, 6),
        "acer": round(acer, 6),
    }


def benchmark_concurrency(
    fn: Callable[[], object],
    concurrency: int = 8,
    total_requests: int = 32,
    sla_p95_ms: float = 1500.0,
) -> dict:
    """Đo p50/p95/p99 latency dưới tải đồng thời so với SLA."""
    latencies_ms: list[float] = []

    def _run_one(_idx: int) -> float:
        t0 = time.perf_counter()
        fn()
        return (time.perf_counter() - t0) * 1000.0

    t_start = time.perf_counter()
    with ThreadPoolExecutor(max_workers=max(1, concurrency)) as pool:
        for lat in pool.map(_run_one, range(max(1, total_requests))):
            latencies_ms.append(lat)
    wall_ms = (time.perf_counter() - t_start) * 1000.0

    latencies_ms.sort()

    def _pct(p: float) -> float:
        idx = min(len(latencies_ms) - 1, max(0, int(math.ceil(p * len(latencies_ms))) - 1))
        return round(latencies_ms[idx], 3)

    p95 = _pct(0.95)
    return {
        "concurrency": concurrency,
        "total_requests": len(latencies_ms),
        "wall_ms": round(wall_ms, 2),
        "p50_ms": _pct(0.50),
        "p95_ms": p95,
        "p99_ms": _pct(0.99),
        "sla_p95_ms": sla_p95_ms,
        "sla_passed": p95 <= sla_p95_ms,
    }
