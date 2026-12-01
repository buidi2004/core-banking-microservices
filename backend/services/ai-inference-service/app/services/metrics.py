"""Bộ ghi nhận chỉ số vận hành thuần suy luận AI (không chứa quyết định nghiệp vụ hay điểm sinh trắc)."""
from __future__ import annotations

import threading
import time
from collections import deque
from dataclasses import dataclass, field


@dataclass(frozen=True)
class InferenceRecord:
    ts: float
    operation: str
    latency_ms: int
    ok: bool
    error_code: str | None


@dataclass
class RpcWindow:
    total: int = 0
    succeeded: int = 0
    failed: int = 0
    latencies: list[int] = field(default_factory=list)
    by_operation: dict[str, int] = field(default_factory=dict)
    error_codes: dict[str, int] = field(default_factory=dict)


class InferenceMetricsRecorder:
    def __init__(self, window: int = 2000) -> None:
        self._records: deque[InferenceRecord] = deque(maxlen=window)
        self._lock = threading.Lock()
        self._started_at = time.time()

    def record(
        self,
        operation: str,
        latency_ms: int,
        ok: bool,
        error_code: str | None = None,
    ) -> None:
        rec = InferenceRecord(
            ts=time.time(),
            operation=operation,
            latency_ms=max(0, int(latency_ms)),
            ok=bool(ok),
            error_code=error_code,
        )
        with self._lock:
            self._records.append(rec)

    def snapshot(self) -> dict:
        with self._lock:
            records = list(self._records)
        w = RpcWindow()
        for r in records:
            w.total += 1
            if r.ok:
                w.succeeded += 1
            else:
                w.failed += 1
            w.latencies.append(r.latency_ms)
            w.by_operation[r.operation] = w.by_operation.get(r.operation, 0) + 1
            if r.error_code:
                w.error_codes[r.error_code] = w.error_codes.get(r.error_code, 0) + 1

        def pct(arr: list[int], p: float):
            if not arr:
                return None
            ordered = sorted(arr)
            return round(ordered[max(0, int(len(ordered) * p) - 1)], 3)

        return {
            "windowSize": len(records),
            "uptimeSeconds": int(time.time() - self._started_at),
            "requests": {
                "total": w.total,
                "succeeded": w.succeeded,
                "failed": w.failed,
                "byOperation": w.by_operation,
            },
            "latencyMs": {
                "p50": pct(w.latencies, 0.50),
                "p95": pct(w.latencies, 0.95),
                "max": max(w.latencies) if w.latencies else None,
            },
            "errorCodes": w.error_codes,
        }

    def reset(self) -> None:
        with self._lock:
            self._records.clear()
            self._started_at = time.time()
