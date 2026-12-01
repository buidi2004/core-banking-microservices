"""Giải mã ảnh hoàn toàn trong RAM (không lưu đĩa, chống Image Bomb & SSRF).

Hỗ trợ 2 kênh truyền từ ekyc-service:
  1. raw_bytes trực tiếp (selfie, chip DG2, auxFrames).
  2. presigned_url nội bộ (MinIO/S3) có kiểm tra allowlist host/bucket, cấm redirect và verify SHA-256.
"""
from __future__ import annotations

import hashlib
import io
import ipaddress
import urllib.error
import urllib.parse
import urllib.request

import cv2
import numpy as np

from ..config import (
    ALLOWED_MEDIA_URL_PREFIXES,
    MAX_IMAGE_BYTES,
    MAX_IMAGE_DIM,
    MAX_IMAGE_PIXELS,
    MEDIA_FETCH_TIMEOUT_SEC,
)


class MediaValidationError(ValueError):
    """Dữ liệu ảnh không hợp lệ, URL ngoài allowlist, hoặc vượt giới hạn kích thước."""


class _NoRedirectHandler(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise MediaValidationError("Từ chối redirect khi tải ảnh từ presigned URL")


def validate_presigned_url(url: str, allowed_prefixes: tuple[str, ...] = ALLOWED_MEDIA_URL_PREFIXES) -> str:
    if not url or not isinstance(url, str):
        raise MediaValidationError("Presigned URL rỗng")
    cleaned = url.strip()
    parsed = urllib.parse.urlsplit(cleaned)
    if parsed.scheme not in ("http", "https"):
        raise MediaValidationError("Scheme presigned URL phải là http hoặc https")
    if not parsed.netloc:
        raise MediaValidationError("Presigned URL thiếu host")

    host = (parsed.hostname or "").lower()
    # Chặn dải metadata cloud (169.254.169.254)
    try:
        ip_obj = ipaddress.ip_address(host)
        if ip_obj.is_link_local or ip_obj.is_multicast:
            raise MediaValidationError("Từ chối địa chỉ IP link-local/multicast trong presigned URL")
    except ValueError:
        pass

    if not any(cleaned.startswith(prefix) for prefix in allowed_prefixes):
        raise MediaValidationError("Presigned URL không nằm trong bucket/host nội bộ được cấp phép")
    return cleaned


def fetch_presigned_bytes(
    url: str,
    expected_sha256: str | None = None,
    allowed_prefixes: tuple[str, ...] = ALLOWED_MEDIA_URL_PREFIXES,
    max_bytes: int = MAX_IMAGE_BYTES,
    timeout_sec: float = MEDIA_FETCH_TIMEOUT_SEC,
) -> bytes:
    safe_url = validate_presigned_url(url, allowed_prefixes=allowed_prefixes)
    opener = urllib.request.build_opener(_NoRedirectHandler())
    req = urllib.request.Request(safe_url, method="GET")
    try:
        with opener.open(req, timeout=timeout_sec) as resp:
            if getattr(resp, "status", 200) != 200:
                raise MediaValidationError(f"Không thể tải media từ storage (HTTP {resp.status})")
            chunks: list[bytes] = []
            total = 0
            while True:
                chunk = resp.read(64 * 1024)
                if not chunk:
                    break
                total += len(chunk)
                if total > max_bytes:
                    raise MediaValidationError(f"Dung lượng ảnh vượt giới hạn {max_bytes // (1024 * 1024)}MB")
                chunks.append(chunk)
            raw = b"".join(chunks)
    except MediaValidationError:
        raise
    except (urllib.error.URLError, TimeoutError, OSError) as exc:
        raise MediaValidationError(f"Lỗi kết nối storage khi tải media: {type(exc).__name__}") from exc

    if expected_sha256:
        actual = hashlib.sha256(raw).hexdigest().lower()
        if actual != expected_sha256.strip().lower():
            raise MediaValidationError("Checksum SHA-256 ảnh tải từ presigned URL không khớp")
    return raw


def decode_image_bytes(raw: bytes, max_bytes: int = MAX_IMAGE_BYTES) -> np.ndarray:
    """Giải mã JPEG/PNG/JPEG2000 hoàn toàn trong RAM sang ma trận BGR."""
    if not raw:
        raise MediaValidationError("Dữ liệu ảnh rỗng")
    if len(raw) > max_bytes:
        raise MediaValidationError(f"Dung lượng ảnh vượt quá {max_bytes // (1024 * 1024)}MB")

    img = cv2.imdecode(np.frombuffer(raw, np.uint8), cv2.IMREAD_COLOR)
    if img is not None:
        h, w = img.shape[:2]
        if h > MAX_IMAGE_DIM or w > MAX_IMAGE_DIM or (h * w) > MAX_IMAGE_PIXELS:
            raise MediaValidationError(
                f"Kích thước ảnh ({w}x{h}px) vượt giới hạn an toàn {MAX_IMAGE_DIM}x{MAX_IMAGE_DIM}px (Image Bomb Protection)"
            )
        return img

    try:
        from PIL import Image, ImageOps

        Image.MAX_IMAGE_PIXELS = MAX_IMAGE_PIXELS
        with Image.open(io.BytesIO(raw)) as pil_img:
            pil_img = ImageOps.exif_transpose(pil_img)
            if pil_img.width > MAX_IMAGE_DIM or pil_img.height > MAX_IMAGE_DIM:
                raise MediaValidationError(
                    f"Kích thước ảnh ({pil_img.width}x{pil_img.height}px) vượt giới hạn an toàn {MAX_IMAGE_DIM}x{MAX_IMAGE_DIM}px (Image Bomb Protection)"
                )
            if pil_img.mode != "RGB":
                pil_img = pil_img.convert("RGB")
            return cv2.cvtColor(np.array(pil_img), cv2.COLOR_RGB2BGR)
    except MediaValidationError:
        raise
    except Exception as exc:
        raise MediaValidationError(f"Ảnh không giải mã được (JPEG/PNG/JP2 hỏng): {type(exc).__name__}") from exc


def load_image_source(
    raw_bytes: bytes | None = None,
    presigned_url: str | None = None,
    expected_sha256: str | None = None,
) -> np.ndarray:
    if raw_bytes:
        return decode_image_bytes(raw_bytes)
    if presigned_url:
        fetched = fetch_presigned_bytes(presigned_url, expected_sha256=expected_sha256)
        return decode_image_bytes(fetched)
    raise MediaValidationError("Thiếu nguồn ảnh (raw_bytes hoặc presigned_url)")
