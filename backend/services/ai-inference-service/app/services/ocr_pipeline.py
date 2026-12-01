"""OCR & CCCD/MRZ Parser tự host cho ai-inference-service.

Thiết kế:
  - Tải model ONNX OCR (detector + recognizer) nếu tồn tại trong MODEL_DIR.
  - Chuẩn hóa kết quả text thô qua bộ parse ICAO 9303 TD1 MRZ (có verify check digit)
    và regex CCCD Việt Nam mặt trước/mặt sau.
  - Khi chưa nạp weights ONNX OCR trên đĩa, trả về `available=False` (không chặn
    face/liveness pipeline khởi động) và mã lỗi `OCR_MODEL_NOT_CONFIGURED`.
"""
from __future__ import annotations

import logging
import re
import time
from dataclasses import dataclass, field
from pathlib import Path

import cv2
import numpy as np
import onnxruntime as ort

from ..config import MODEL_DIR, OCR_DET_MODEL, OCR_DICT_FILE, OCR_REC_MODEL, ONNX_PROVIDERS

logger = logging.getLogger("ai.ocr_pipeline")

_MRZ_WEIGHTS = (7, 3, 1)
_MRZ_DIGIT_CORRECTION = str.maketrans({
    "O": "0", "D": "0", "Q": "0",
    "I": "1", "L": "1",
    "Z": "2",
    "S": "5",
    "B": "8",
})


def _force_mrz_digits(raw: str) -> str:
    return raw.translate(_MRZ_DIGIT_CORRECTION)


def _mrz_char_value(ch: str) -> int:
    if ch == "<":
        return 0
    if "0" <= ch <= "9":
        return ord(ch) - ord("0")
    if "A" <= ch <= "Z":
        return ord(ch) - ord("A") + 10
    return 0


def compute_mrz_check_digit(field_str: str) -> str:
    total = 0
    for idx, ch in enumerate(field_str):
        total += _mrz_char_value(ch) * _MRZ_WEIGHTS[idx % 3]
    return str(total % 10)


def parse_mrz_td1(lines: list[str]) -> dict[str, object]:
    """Parse 3 dòng MRZ chuẩn ICAO 9303 TD1 (CCCD gắn chip VN), có tự sửa lỗi lóa sáng."""
    cleaned = [re.sub(r"[^A-Z0-9<]", "", line.upper().strip()) for line in lines if line and line.strip()]
    td1_lines = [line for line in cleaned if len(line) >= 28 and ("<" in line or line.startswith(("ID", "I<")))]
    if len(td1_lines) < 3:
        return {}

    l1, l2, l3 = (td1_lines[-3][:30].ljust(30, "<"), td1_lines[-2][:30].ljust(30, "<"), td1_lines[-1][:30].ljust(30, "<"))
    raw_doc_9 = l1[5:14]
    raw_doc_check = l1[14]
    doc_9_corr = _force_mrz_digits(raw_doc_9)
    doc_check_corr = _force_mrz_digits(raw_doc_check)
    was_corrected = (doc_9_corr != raw_doc_9) or (doc_check_corr != raw_doc_check)

    doc_9 = doc_9_corr.replace("<", "")
    optional_1 = _force_mrz_digits(l1[15:30].replace("<", ""))
    cccd_12 = optional_1[:12] if len(optional_1) >= 12 and optional_1[:12].isdigit() else None

    raw_dob = l2[0:6]
    raw_dob_check = l2[6]
    dob = _force_mrz_digits(raw_dob)
    dob_check = _force_mrz_digits(raw_dob_check)
    gender_raw = l2[7]
    raw_expiry = l2[8:14]
    raw_expiry_check = l2[14]
    expiry = _force_mrz_digits(raw_expiry)
    expiry_check = _force_mrz_digits(raw_expiry_check)
    was_corrected = was_corrected or (dob != raw_dob) or (dob_check != raw_dob_check) or (expiry != raw_expiry) or (expiry_check != raw_expiry_check)
    nationality = l2[15:18].replace("<", "")

    valid_checks = (
        doc_check_corr == compute_mrz_check_digit(doc_9_corr)
        and dob_check == compute_mrz_check_digit(dob)
        and expiry_check == compute_mrz_check_digit(expiry)
    )

    name_parts = [p.replace("<", " ").strip() for p in l3.split("<<") if p.replace("<", " ").strip()]
    full_name = " ".join(name_parts).strip()

    gender = "MALE" if gender_raw == "M" else ("FEMALE" if gender_raw == "F" else "")
    return {
        "document_number": cccd_12 or doc_9,
        "mrz_document_number": doc_9,
        "full_name": full_name,
        "date_of_birth": dob,
        "expiry_date": expiry,
        "gender": gender,
        "nationality": nationality,
        "mrz_lines": [l1, l2, l3],
        "checksum_valid": valid_checks,
        "was_auto_corrected": was_corrected,
    }


def parse_cccd_text(front_lines: list[str], back_lines: list[str] | None = None) -> dict[str, object]:
    """Trích xuất trường chuẩn hóa từ các dòng text mặt trước / mặt sau CCCD VN."""
    combined_front = "\n".join(front_lines)
    doc_match = re.search(r"\b(0\d{11})\b", combined_front)
    dob_match = re.search(r"\b(\d{2}/\d{2}/\d{4})\b", combined_front)

    mrz_parsed = parse_mrz_td1(back_lines or [])
    result: dict[str, object] = {
        "document_number": mrz_parsed.get("document_number") or (doc_match.group(1) if doc_match else ""),
        "full_name": mrz_parsed.get("full_name") or "",
        "date_of_birth": mrz_parsed.get("date_of_birth") or (dob_match.group(1) if dob_match else ""),
        "gender": mrz_parsed.get("gender") or "",
        "nationality": mrz_parsed.get("nationality") or "",
        "place_of_origin": "",
        "place_of_residence": "",
        "expiry_date": mrz_parsed.get("expiry_date") or "",
        "issue_date": "",
        "issuing_authority": "",
        "mrz_lines": mrz_parsed.get("mrz_lines") or [],
    }

    for idx, line in enumerate(front_lines):
        low = line.lower()
        if not result["full_name"] and ("họ và tên" in low or "full name" in low):
            if idx + 1 < len(front_lines):
                result["full_name"] = front_lines[idx + 1].strip()
        elif not result["place_of_origin"] and ("quê quán" in low or "place of origin" in low):
            val = line.split(":", 1)[-1].strip() if ":" in line else ""
            if not val and idx + 1 < len(front_lines):
                val = front_lines[idx + 1].strip()
            result["place_of_origin"] = val
        elif not result["place_of_residence"] and ("thường trú" in low or "nơi cư trú" in low or "residence" in low):
            val = line.split(":", 1)[-1].strip() if ":" in line else ""
            if not val and idx + 1 < len(front_lines):
                val = front_lines[idx + 1].strip()
            result["place_of_residence"] = val
        elif not result["gender"] and ("giới tính" in low or "sex" in low):
            if "nam" in low:
                result["gender"] = "MALE"
            elif "nữ" in low or "nu" in low:
                result["gender"] = "FEMALE"

    for line in back_lines or []:
        low = line.lower()
        if not result["issue_date"] and ("ngày, tháng, năm" in low or "date of issue" in low):
            m = re.search(r"\b(\d{2}/\d{2}/\d{4})\b", line)
            if m:
                result["issue_date"] = m.group(1)

    return result


@dataclass
class OcrExtractionResult:
    success: bool
    fields: dict[str, object] = field(default_factory=dict)
    confidence: float = 0.0
    error_code: str = ""
    error_message: str = ""
    latency_ms: int = 0


class OcrPipeline:
    """Pipeline OCR ONNX tùy chọn (nạp khi có weights trong MODEL_DIR)."""

    def __init__(self, model_dir: Path = MODEL_DIR, providers: list[str] | None = None) -> None:
        self.det_path = model_dir / OCR_DET_MODEL
        self.rec_path = model_dir / OCR_REC_MODEL
        self.dict_path = model_dir / OCR_DICT_FILE
        self.providers = list(providers or ONNX_PROVIDERS)
        self.available = False
        self.provider_used = "UNLOADED"
        self._det: ort.InferenceSession | None = None
        self._rec: ort.InferenceSession | None = None
        self._vocab: list[str] = []

        if self.det_path.exists() and self.rec_path.exists():
            opts = ort.SessionOptions()
            opts.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
            # Ưu tiên CPU hoặc shared provider để tránh chiếm hết VRAM 4GB của GTX 1650
            self._det = ort.InferenceSession(str(self.det_path), opts, providers=self.providers)
            self._rec = ort.InferenceSession(str(self.rec_path), opts, providers=self.providers)
            if self.dict_path.exists():
                self._vocab = [line.rstrip("\r\n") for line in self.dict_path.read_text(encoding="utf-8").splitlines()]
            self.provider_used = self._det.get_providers()[0]
            self.available = True
            logger.info("Nạp OCR ONNX thành công (%s)", self.provider_used)
        else:
            logger.info("Chưa gắn weights OCR ONNX (%s, %s) — capability OcrDocument ở trạng thái standby", self.det_path.name, self.rec_path.name)

    def extract_document(
        self,
        front_img: np.ndarray | None = None,
        back_img: np.ndarray | None = None,
        document_type: str = "CCCD_VN",
    ) -> OcrExtractionResult:
        t0 = time.perf_counter()
        if not self.available or self._det is None or self._rec is None:
            return OcrExtractionResult(
                success=False,
                error_code="OCR_MODEL_NOT_CONFIGURED",
                error_message="Model OCR ONNX chưa được gắn trong MODEL_DIR; sử dụng fallback OCR phía client hoặc bổ sung weights ocr_det_vi.onnx & ocr_rec_vi.onnx.",
                latency_ms=int((time.perf_counter() - t0) * 1000),
            )
        if front_img is None and back_img is None:
            return OcrExtractionResult(
                success=False,
                error_code="OCR_MISSING_IMAGE",
                error_message="Cần ít nhất ảnh mặt trước hoặc mặt sau giấy tờ.",
                latency_ms=int((time.perf_counter() - t0) * 1000),
            )

        front_lines = self._run_onnx_ocr_lines(front_img) if front_img is not None else []
        back_lines = self._run_onnx_ocr_lines(back_img) if back_img is not None else []
        parsed = parse_cccd_text(front_lines, back_lines)
        has_any = bool(parsed.get("document_number") or parsed.get("full_name") or parsed.get("mrz_lines"))
        return OcrExtractionResult(
            success=has_any,
            fields=parsed,
            confidence=0.90 if has_any else 0.0,
            error_code="" if has_any else "OCR_NO_TEXT_EXTRACTED",
            error_message="" if has_any else "Không bóc tách được trường dữ liệu CCCD hợp lệ",
            latency_ms=int((time.perf_counter() - t0) * 1000),
        )

    def _run_onnx_ocr_lines(self, img_bgr: np.ndarray) -> list[str]:
        """Chạy detect + CTC decode trên model PaddleOCR ONNX chuẩn hóa."""
        assert self._det is not None and self._rec is not None
        h, w = img_bgr.shape[:2]
        resized = cv2.resize(img_bgr, (640, 640), interpolation=cv2.INTER_AREA)
        blob = ((resized.astype(np.float32) / 255.0) - 0.5) / 0.5
        blob = blob.transpose(2, 0, 1)[None, ...]
        det_in = self._det.get_inputs()[0].name
        prob_map = self._det.run(None, {det_in: blob})[0][0, 0]
        mask = (prob_map > 0.3).astype(np.uint8) * 255
        contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)

        boxes: list[tuple[int, int, int, int]] = []
        sx, sy = w / 640.0, h / 640.0
        for cnt in contours:
            x, y, bw, bh = cv2.boundingRect(cnt)
            if bw < 10 or bh < 6:
                continue
            x1 = max(0, int(x * sx) - 2)
            y1 = max(0, int(y * sy) - 2)
            x2 = min(w, int((x + bw) * sx) + 2)
            y2 = min(h, int((y + bh) * sy) + 2)
            boxes.append((y1, x1, x2, y2))

        boxes.sort(key=lambda b: (b[0] // 16, b[1]))
        rec_in = self._rec.get_inputs()[0].name
        lines: list[str] = []
        for y1, x1, x2, y2 in boxes:
            crop = img_bgr[y1:y2, x1:x2]
            if crop.size == 0:
                continue
            target_w = max(32, min(320, int(crop.shape[1] * (48.0 / max(crop.shape[0], 1)))))
            rec_img = cv2.resize(crop, (target_w, 48), interpolation=cv2.INTER_LINEAR)
            rec_blob = ((rec_img.astype(np.float32) / 255.0) - 0.5) / 0.5
            rec_blob = rec_blob.transpose(2, 0, 1)[None, ...]
            logits = self._rec.run(None, {rec_in: rec_blob})[0][0]
            text = self._ctc_decode(logits)
            if text:
                lines.append(text)
        return lines

    def _ctc_decode(self, logits: np.ndarray) -> str:
        indices = np.argmax(logits, axis=-1).tolist()
        chars: list[str] = []
        prev = -1
        for idx in indices:
            if idx != 0 and idx != prev and 0 < idx <= len(self._vocab):
                chars.append(self._vocab[idx - 1])
            prev = idx
        return "".join(chars).strip()
