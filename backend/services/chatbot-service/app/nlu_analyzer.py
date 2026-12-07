"""
Structured LLM NLU Analyzer & Rolling Conversation Memory (Bước 4)
- Tách câu hỏi đa ý / so sánh thành sub_questions[], khử đại từ thay thế thành standalone_question.
- Phân tích JSON {intent, domain, slots, standalone_question, sub_questions[]} bằng LLM có timeout ngắn,
  kèm đường nhanh rule-based cho câu đơn rõ ràng và fallback deterministic khi LLM lỗi.
- Duy trì Rolling Conversation Summary + Entity Memory (số tiền, kỳ hạn, sản phẩm, người nhận).
"""

import json
import logging
import re
import threading
import time
from collections import OrderedDict
from dataclasses import dataclass, field
from typing import Any, Dict, List, Optional

from app.financial_calculator import (
    extract_amount_from_text,
    extract_term_months_from_text,
    extract_term_years_from_text,
)
from app.vietnamese_nlp import (
    detect_query_topic,
    normalize_vietnamese_query,
    strip_vietnamese_accents,
)

logger = logging.getLogger("nlu_analyzer")

VALID_NLU_DOMAINS = frozenset({
    "ACCOUNT_OPENING_DOCS",
    "BCA_VNEID_EKYC",
    "BILLS_TOPUP",
    "BIOMETRICS",
    "CARDS",
    "DISPUTE",
    "FINANCIAL_ADVISORY",
    "GENERAL_ACCOUNT",
    "INSURANCE",
    "LOANS",
    "MACRO_ECONOMICS",
    "PHI_HAN_MUC",
    "PROMOTIONS",
    "SAVINGS",
    "SECURITY",
    "SME_BUSINESS",
    "TERMS_OF_SERVICE",
    "TRANSFER",
})

PRONOUN_HINTS = (
    "nó", "đó", "này", "kia", "vậy", "thế còn", "của nó",
    "gói này", "thẻ này", "kỳ hạn này", "khoản đó", "sổ đó",
)

MULTI_INTENT_HINTS = (
    " và ", " với ", " hay ", " hoặc ", " so sánh ", " khác gì ",
    " vừa ", " đồng thời ", " ngoài ra ", " thêm ",
)


@dataclass
class NLUResult:
    intent: str = "POLICY_RAG"
    domain: str = "GENERAL_ACCOUNT"
    slots: Dict[str, Any] = field(default_factory=dict)
    standalone_question: str = ""
    sub_questions: List[str] = field(default_factory=list)
    used_llm: bool = False
    is_compound: bool = False
    rolling_summary: str = ""
    entity_memory: Dict[str, Any] = field(default_factory=dict)


class ConversationMemoryManager:
    """Bộ nhớ hội thoại rolling summary + entity memory (thay thế giới hạn 6 tin thô)."""

    def __init__(self, max_sessions: int = 512):
        self._lock = threading.Lock()
        self._sessions: "OrderedDict[str, Dict[str, Any]]" = OrderedDict()
        self._max_sessions = max_sessions

    @staticmethod
    def _session_key(session_id: Optional[str], user_id: Optional[str]) -> Optional[str]:
        if session_id and str(session_id).strip():
            return f"sess:{str(session_id).strip()}"
        if user_id and str(user_id).strip():
            return f"user:{str(user_id).strip()}"
        return None

    def get_state(self, session_id: Optional[str], user_id: Optional[str] = None) -> Dict[str, Any]:
        key = self._session_key(session_id, user_id)
        if not key:
            return {"rolling_summary": "", "entities": {}, "turn_count": 0}
        with self._lock:
            state = self._sessions.get(key)
            if state is not None:
                self._sessions.move_to_end(key)
                return {
                    "rolling_summary": state["rolling_summary"],
                    "entities": dict(state["entities"]),
                    "turn_count": state["turn_count"],
                }
        return {"rolling_summary": "", "entities": {}, "turn_count": 0}

    def update_from_turn(
        self,
        *,
        session_id: Optional[str],
        user_id: Optional[str],
        user_question: str,
        answer: str = "",
        detected_domain: Optional[str] = None,
        slots: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        """Cập nhật thực thể (số tiền, kỳ hạn, sản phẩm, người nhận) và rolling summary sau mỗi lượt."""
        extracted = dict(slots or {})
        amt = extracted.get("amount") or extract_amount_from_text(user_question)
        term_m = extracted.get("term_months") or extract_term_months_from_text(user_question)
        if not term_m:
            term_y = extract_term_years_from_text(user_question, default=None)
            if term_y:
                term_m = term_y * 12

        q_low = (user_question or "").lower()
        product = extracted.get("product")
        if not product:
            if any(k in q_low for k in ("tiết kiệm", "tiet kiem", "gửi góp")):
                product = "SAVINGS"
            elif any(k in q_low for k in ("vay", "quick loan", "trả góp")):
                product = "LOAN"
            elif any(k in q_low for k in ("visa", "thẻ")):
                product = "CARD"
            elif any(k in q_low for k in ("chuyển tiền", "chuyển khoản", "napas")):
                product = "TRANSFER"

        key = self._session_key(session_id, user_id)
        prev = self.get_state(session_id, user_id)
        entities = dict(prev.get("entities") or {})
        if amt:
            entities["amount"] = amt
        if term_m:
            entities["term_months"] = int(term_m)
        if product:
            entities["product"] = product
        if detected_domain and detected_domain != "GENERAL_ACCOUNT":
            entities["domain"] = detected_domain
        if extracted.get("recipient"):
            entities["recipient"] = str(extracted["recipient"])

        turn_num = int(prev.get("turn_count", 0)) + 1
        snippet = re.sub(r"\s+", " ", user_question or "").strip()[:110]
        prev_sum = prev.get("rolling_summary", "")
        parts = [p for p in prev_sum.split(" | ") if p]
        parts.append(f"Lượt {turn_num}: {snippet}")
        if len(parts) > 4:
            parts = parts[-4:]
        new_summary = " | ".join(parts)

        new_state = {
            "rolling_summary": new_summary,
            "entities": entities,
            "turn_count": turn_num,
        }
        if key:
            with self._lock:
                self._sessions[key] = new_state
                self._sessions.move_to_end(key)
                while len(self._sessions) > self._max_sessions:
                    self._sessions.popitem(last=False)
        return new_state


def _extract_entities_from_history(history: Optional[List[Any]]) -> Dict[str, Any]:
    entities: Dict[str, Any] = {}
    if not history:
        return entities
    for msg in history[-6:]:
        content = getattr(msg, "content", None) or (msg.get("content") if isinstance(msg, dict) else "")
        if not content:
            continue
        amt = extract_amount_from_text(content)
        if amt:
            entities["amount"] = amt
        tm = extract_term_months_from_text(content)
        if tm:
            entities["term_months"] = tm
        c_low = content.lower()
        if any(k in c_low for k in ("tiết kiệm", "tiet kiem")):
            entities["product"] = "SAVINGS"
        elif any(k in c_low for k in ("vay", "quick loan")):
            entities["product"] = "LOAN"
        elif any(k in c_low for k in ("visa", "thẻ")):
            entities["product"] = "CARD"
    return entities


def _heuristic_split_sub_questions(query: str) -> List[str]:
    """Tách câu hỏi đa ý đơn giản bằng luật dự phòng khi LLM không khả dụng."""
    q_clean = re.sub(r"\s+", " ", (query or "").strip())
    if not q_clean:
        return []
    # Tách theo dấu phẩy/chấm phẩy hoặc từ nối rõ ràng giữa 2 vế dài >= 3 từ
    parts = re.split(r"\s*(?:;|,\s*(?:và|rồi|với|còn|ngoài ra)|và cho tôi biết)\s*", q_clean, flags=re.IGNORECASE)
    valid = [p.strip(" ?.") for p in parts if len(p.strip().split()) >= 3]
    if len(valid) >= 2:
        return valid[:3]
    return [q_clean]


class StructuredNLUAnalyzer:
    """Phân tích cấu trúc câu hỏi bằng LLM (song song với embed) + đường nhanh & fallback deterministic."""

    def __init__(self, memory_manager: Optional[ConversationMemoryManager] = None):
        self.memory = memory_manager or ConversationMemoryManager()

    def should_use_llm_nlu(
        self,
        query: str,
        history: Optional[List[Any]] = None,
        rolling_summary: str = "",
    ) -> bool:
        """Chỉ gọi LLM NLU khi câu hỏi có đại từ ngữ cảnh, đa ý hoặc dài/phức tạp."""
        q_low = f" {(query or '').lower().strip()} "
        has_context = bool(history) or bool(rolling_summary)
        has_pronoun = has_context and any(p in q_low for p in PRONOUN_HINTS)
        has_compound = any(h in q_low for h in MULTI_INTENT_HINTS) or q_low.count("?") >= 2
        is_long_unstructured = len(q_low.split()) >= 12
        return has_pronoun or has_compound or is_long_unstructured

    def _heuristic_analyze(
        self,
        user_question: str,
        history: Optional[List[Any]] = None,
        session_id: Optional[str] = None,
        user_id: Optional[str] = None,
    ) -> NLUResult:
        norm_q = normalize_vietnamese_query(user_question.strip())
        q_low = norm_q.lower()
        q_no_acc = strip_vietnamese_accents(norm_q)

        sess_state = self.memory.get_state(session_id, user_id)
        hist_entities = _extract_entities_from_history(history)
        merged_entities = {**hist_entities, **(sess_state.get("entities") or {})}

        # Bổ sung ngữ cảnh đại từ nếu câu ngắn phụ thuộc lượt trước
        standalone = norm_q
        if (history or merged_entities) and any(p in f" {q_low} " for p in PRONOUN_HINTS):
            last_user_q = ""
            if history:
                last_user_q = next(
                    (
                        (getattr(h, "content", None) or (h.get("content") if isinstance(h, dict) else ""))
                        for h in reversed(history)
                        if (getattr(h, "role", None) or (h.get("role") if isinstance(h, dict) else "")) == "user"
                    ),
                    "",
                )
            context_prefix = last_user_q or sess_state.get("rolling_summary", "")
            if context_prefix and len(norm_q.split()) <= 10:
                standalone = f"{context_prefix} — {norm_q}".strip(" —")

        domain = detect_query_topic(standalone)
        slots: Dict[str, Any] = {}
        amt = extract_amount_from_text(norm_q) or merged_entities.get("amount")
        if amt:
            slots["amount"] = amt
        tm = extract_term_months_from_text(norm_q) or merged_entities.get("term_months")
        if not tm:
            ty = extract_term_years_from_text(norm_q, default=None)
            if ty:
                tm = ty * 12
        if tm:
            slots["term_months"] = tm
        if merged_entities.get("product"):
            slots["product"] = merged_entities["product"]

        # Intent mapping nhẹ
        intent = "POLICY_RAG"
        if any(k in q_no_acc for k in ("phan tich chi tieu", "co cau chi tieu", "thong ke chi tieu")):
            intent = "SPENDING_ANALYSIS"
        elif any(k in q_no_acc for k in ("dat han muc", "kiem soat chi tieu", "ngan sach thang")):
            intent = "SPENDING_CONTROL"
        elif re.search(r"\b(?:chuyen|gui)\s+[\d.,]+\s*(?:k|nghin|ngan|trieu|tr|d|vnd)?\s+(?:cho|toi|den)\b", q_no_acc):
            intent = "TRANSFER"
        elif any(k in q_no_acc for k in ("tinh lai", "lai kep", "tra gop", "lich tra no", "muc tieu")):
            intent = "CALCULATE"

        sub_qs = _heuristic_split_sub_questions(standalone)
        return NLUResult(
            intent=intent,
            domain=domain if domain in VALID_NLU_DOMAINS else "GENERAL_ACCOUNT",
            slots=slots,
            standalone_question=standalone,
            sub_questions=sub_qs,
            used_llm=False,
            is_compound=len(sub_qs) >= 2,
            rolling_summary=sess_state.get("rolling_summary", ""),
            entity_memory=merged_entities,
        )

    def analyze(
        self,
        user_question: str,
        *,
        history: Optional[List[Any]] = None,
        session_id: Optional[str] = None,
        user_id: Optional[str] = None,
        llm_clients: Optional[Dict[str, Any]] = None,
        llm_model: str = "gemini-3.5-flash-lite",
        force_llm: bool = False,
        timeout_seconds: float = 2.5,
    ) -> NLUResult:
        """Phân tích câu hỏi thành cấu trúc chuẩn (LLM structured output + rule fallback)."""
        base = self._heuristic_analyze(
            user_question, history=history, session_id=session_id, user_id=user_id
        )

        if not llm_clients:
            return base
        if not force_llm and not self.should_use_llm_nlu(
            user_question, history=history, rolling_summary=base.rolling_summary
        ):
            return base

        hist_lines: List[str] = []
        if base.rolling_summary:
            hist_lines.append(f"Tóm tắt hội thoại: {base.rolling_summary}")
        if base.entity_memory:
            hist_lines.append(f"Thực thể đã biết: {json.dumps(base.entity_memory, ensure_ascii=False)}")
        if history:
            for item in history[-3:]:
                role = getattr(item, "role", None) or (item.get("role") if isinstance(item, dict) else "user")
                content = getattr(item, "content", None) or (item.get("content") if isinstance(item, dict) else "")
                if content:
                    hist_lines.append(f"- {role}: {str(content)[:160]}")

        domains_str = ", ".join(sorted(VALID_NLU_DOMAINS))
        prompt = (
            "Phân tích câu hỏi ngân hàng tiếng Việt sang JSON thuần túy (không markdown):\n"
            f"Lịch sử & bộ nhớ:\n{chr(10).join(hist_lines) if hist_lines else '(Không có)'}\n\n"
            f"Câu hỏi hiện tại: {user_question}\n\n"
            "Trả JSON đúng cấu trúc:\n"
            "{\n"
            '  "intent": "POLICY_RAG|CALCULATE|SPENDING_ANALYSIS|TRANSFER|SPENDING_CONTROL|ACCOUNT_OVERVIEW|DISPUTE|SMALL_TALK",\n'
            f'  "domain": "<1 trong: {domains_str}>",\n'
            '  "slots": {"amount": null hoặc số VNĐ, "term_months": null hoặc số tháng, "product": null hoặc chuỗi, "recipient": null hoặc tên/SĐT},\n'
            '  "standalone_question": "Câu hỏi đã khử đại từ, đầy đủ ngữ cảnh",\n'
            '  "sub_questions": ["Danh sách 1-3 câu hỏi con độc lập nếu câu hỏi đa ý hoặc so sánh"]\n'
            "}"
        )

        start_ts = time.time()
        for key, client in list(llm_clients.items()):
            if time.time() - start_ts > timeout_seconds:
                break
            try:
                resp = client.chat.completions.create(
                    model=llm_model,
                    messages=[
                        {"role": "system", "content": "Bạn là bộ phân tích ngữ nghĩa NLU ngân hàng. Chỉ trả JSON."},
                        {"role": "user", "content": prompt},
                    ],
                    temperature=0.0,
                    max_tokens=280,
                    response_format={"type": "json_object"},
                )
                raw = (resp.choices[0].message.content or "").strip()
                raw = re.sub(r"^```(?:json)?\s*|\s*```$", "", raw, flags=re.DOTALL)
                parsed = json.loads(raw)
                if not isinstance(parsed, dict):
                    continue

                domain = str(parsed.get("domain") or base.domain).upper().strip()
                if domain not in VALID_NLU_DOMAINS:
                    domain = base.domain
                standalone = str(parsed.get("standalone_question") or "").strip() or base.standalone_question
                raw_subs = parsed.get("sub_questions")
                sub_qs = (
                    [str(s).strip() for s in raw_subs if str(s).strip()][:3]
                    if isinstance(raw_subs, list) and raw_subs
                    else base.sub_questions
                )
                raw_slots = parsed.get("slots") if isinstance(parsed.get("slots"), dict) else {}
                merged_slots = dict(base.slots)
                for sk, sv in raw_slots.items():
                    if sv is not None and sv != "":
                        merged_slots[sk] = sv

                return NLUResult(
                    intent=str(parsed.get("intent") or base.intent).upper().strip(),
                    domain=domain,
                    slots=merged_slots,
                    standalone_question=standalone,
                    sub_questions=sub_qs or [standalone],
                    used_llm=True,
                    is_compound=len(sub_qs) >= 2,
                    rolling_summary=base.rolling_summary,
                    entity_memory=base.entity_memory,
                )
            except Exception as e:
                logger.debug("LLM NLU failed on key ...%s: %s", str(key)[-4:], e)
                continue

        return base
