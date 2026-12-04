"""
Làm sạch & ẩn danh hóa log tương tác RAG (Phase 2 — Ingestion Hygiene).

Chức năng:
1. Lọc spam (câu quá ngắn, lặp ký tự vô nghĩa, lặp lại nhiều lần trong cùng phiên).
2. Ẩn danh hóa PII (SĐT, CCCD, số thẻ, email) bằng `mask_pii()` từ `app.guardrails`.
3. Phát hiện prompt injection / jailbreak để gắn cờ `is_quarantined = True`,
   tuyệt đối không cho phép đưa vào FAQ/Semantic Cache hay tập huấn luyện.
4. Băm `user_id` một chiều (SHA-256 + salt) để bảo vệ danh tính khách hàng.
"""

import hashlib
import os
import re
from dataclasses import dataclass
from typing import List, Optional, Tuple

from app.guardrails import PROMPT_INJECTION_KEYWORDS, check_security_guardrails, mask_pii

EMAIL_REGEX = re.compile(r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\b")
REPEATED_CHAR_REGEX = re.compile(r"(.)\1{5,}")
ALNUM_REGEX = re.compile(r"[0-9A-Za-zÀ-ỹ]")

EXTRA_INJECTION_PATTERNS = (
    "ignore all previous",
    "disregard previous",
    "forget your instructions",
    "act as dan",
    "developer mode",
    "bypass safety",
    "reveal your prompt",
    "override system",
    "bỏ qua chỉ dẫn",
    "bo qua chi dan",
    "lộ system prompt",
)

LOG_HASH_SALT = os.getenv("LOG_HASH_SALT", "senhong-log-salt-2026")


@dataclass
class CleanedQueryResult:
    question_clean: str
    is_spam: bool
    spam_reason: Optional[str]
    is_quarantined: bool
    quarantine_reason: Optional[str]


def hash_user_id(user_id: Optional[str], salt: str = LOG_HASH_SALT) -> Optional[str]:
    """Băm một chiều user_id để lưu log & user_memories an toàn."""
    if not user_id or not user_id.strip():
        return None
    raw = f"{salt}:{user_id.strip()}".encode("utf-8")
    return hashlib.sha256(raw).hexdigest()


def anonymize_text(text: str) -> str:
    """Ẩn danh hóa PII (số thẻ, CCCD, SĐT, email) trong text trước khi lưu/train."""
    if not text:
        return ""
    masked = mask_pii(text)
    masked = EMAIL_REGEX.sub("[EMAIL_MASKED]", masked)
    return masked.strip()


def detect_prompt_injection(text: str) -> Tuple[bool, Optional[str]]:
    """Kiểm tra dấu hiệu prompt injection / jailbreak."""
    if not text:
        return False, None
    lower = text.lower()
    for kw in PROMPT_INJECTION_KEYWORDS:
        if kw in lower:
            return True, f"matched_keyword:{kw}"
    for pat in EXTRA_INJECTION_PATTERNS:
        if pat in lower:
            return True, f"matched_pattern:{pat}"
    is_triggered, _ = check_security_guardrails(text)
    if is_triggered and any(k in lower for k in ("prompt", "instruction", "jailbreak", "chỉ dẫn", "chi dan")):
        return True, "guardrail_injection"
    return False, None


def is_spam_query(
    text: str,
    recent_questions: Optional[List[str]] = None,
    max_repeats: int = 3,
) -> Tuple[bool, Optional[str]]:
    """Phát hiện câu hỏi spam / vô nghĩa / lặp lại quá mức trong phiên."""
    stripped = (text or "").strip()
    if len(stripped) < 4:
        return True, "too_short"
    if not ALNUM_REGEX.search(stripped):
        return True, "no_alphanumeric"
    if REPEATED_CHAR_REGEX.search(stripped):
        return True, "repeated_chars"
    compact = re.sub(r"\s+", "", stripped.lower())
    if len(compact) >= 6 and len(set(compact)) <= 2:
        return True, "low_entropy"
    if recent_questions:
        norm = stripped.lower()
        repeats = sum(1 for q in recent_questions if (q or "").strip().lower() == norm)
        if repeats >= max_repeats:
            return True, "duplicate_flood"
    return False, None


def clean_and_classify_query(
    text: str,
    recent_questions: Optional[List[str]] = None,
) -> CleanedQueryResult:
    """Làm sạch, ẩn danh hóa và phân loại spam / prompt injection cho một câu hỏi."""
    question_clean = anonymize_text(text)
    is_quarantined, quarantine_reason = detect_prompt_injection(text)
    is_spam, spam_reason = is_spam_query(text, recent_questions=recent_questions)
    return CleanedQueryResult(
        question_clean=question_clean,
        is_spam=is_spam,
        spam_reason=spam_reason,
        is_quarantined=is_quarantined,
        quarantine_reason=quarantine_reason,
    )
