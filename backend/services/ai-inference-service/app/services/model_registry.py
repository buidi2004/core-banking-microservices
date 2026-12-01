"""Quản lý metadata & SHA-256 phiên bản model phục vụ truy vết tại ekyc-service."""
from __future__ import annotations

import hashlib
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class ModelDescriptor:
    capability: str          # face_detector | face_recognizer | liveness | ocr
    model_name: str
    model_version: str
    model_sha256: str
    execution_provider: str

    def to_dict(self) -> dict[str, str]:
        return {
            "capability": self.capability,
            "modelName": self.model_name,
            "modelVersion": self.model_version,
            "modelSha256": self.model_sha256,
            "executionProvider": self.execution_provider,
        }


def compute_sha256_short(path: Path) -> str:
    if not path.exists() or not path.is_file():
        return "missing"
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()[:16]


class ModelRegistry:
    """Lưu danh mục model đang chạy để gắn `model_versions` vào mọi response."""

    def __init__(self, descriptors: list[ModelDescriptor]) -> None:
        self._by_capability: dict[str, ModelDescriptor] = {d.capability: d for d in descriptors}

    def all(self) -> list[ModelDescriptor]:
        return list(self._by_capability.values())

    def for_capabilities(self, *capabilities: str) -> list[ModelDescriptor]:
        out: list[ModelDescriptor] = []
        for cap in capabilities:
            desc = self._by_capability.get(cap)
            if desc is not None:
                out.append(desc)
        return out
