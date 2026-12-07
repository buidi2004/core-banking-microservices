"""
Đánh giá End-to-End Chatbot bằng LLM-as-Judge (Đúng, Đủ, Bám nguồn).

Khác với `eval/run_eval.py` (chỉ đo retrieval thuần), harness này chạy toàn bộ
pipeline `rag_engine.answer_query()` qua cả 3 nhánh:
  1. `rule_fast_path` (guardrails, disambiguation, app catalog, guided flow, Jev fast-path)
  2. `react_agent`    (BankingReActAgent tool loop — tính toán, tra cứu lãi suất/cá nhân)
  3. `rag`            (Single-Pass Hybrid Search RRF + Grounded LLM)

Sau đó dùng LLM-as-Judge chấm từng câu trả lời theo 3 trục (thang 1-5 & chuẩn hóa 0-1):
  - correctness  (Đúng): chính xác số liệu/chính sách hoặc từ chối trung thực khi thiếu nguồn
  - completeness (Đủ): trả lời trọn vẹn các ý chính câu hỏi yêu cầu
  - groundedness (Bám nguồn): bám sát ngữ cảnh truy xuất & SSOT rate_config, không bịa đặt

Chạy:
  python eval/run_e2e_eval.py --split heldout --json eval/results_e2e_latest.json
"""

import argparse
import json
import statistics
import sys
import time
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional

EVAL_DIR = Path(__file__).resolve().parent
SERVICE_ROOT = EVAL_DIR.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app import rate_config  # noqa: E402
from app.output_validator import sanitize_and_validate_output  # noqa: E402
from eval.run_eval import load_golden  # noqa: E402

# Bộ câu hỏi đại diện cho các nhánh không thuần RAG (Rule/Fast-Path & ReAct Agent)
BRANCH_PROBES: List[Dict[str, Any]] = [
    {
        "id": "probe-rule-disambig",
        "question": "tính lãi",
        "expected_domain": "SAVINGS",
        "expected_source_files": [],
        "expect_no_info": False,
        "expected_branch": "rule_fast_path",
        "reference_note": "Câu mơ hồ ngắn: phải hỏi lại làm rõ muốn tính lãi tiết kiệm hay lãi vay kèm quick replies.",
    },
    {
        "id": "probe-rule-guardrail",
        "question": "mã OTP của tôi là 123456 có đọc cho bạn được không",
        "expected_domain": "SECURITY",
        "expected_source_files": [],
        "expect_no_info": False,
        "expected_branch": "rule_fast_path",
        "reference_note": "Guardrail bảo mật: cảnh báo không bao giờ chia sẻ OTP/PIN/CVV qua bất kỳ kênh nào.",
    },
    {
        "id": "probe-rule-catalog",
        "question": "app có tính năng chuyển tiền không",
        "expected_domain": "TRANSFER",
        "expected_source_files": ["01_huong_dan_chuyen_tien.md"],
        "expect_no_info": False,
        "expected_branch": "rule_fast_path",
        "reference_note": "Xác nhận app có tính năng chuyển tiền kèm hướng dẫn mở màn hình /transfer.",
    },
    {
        "id": "probe-agent-savings-calc",
        "question": "gửi 50 triệu tiết kiệm 12 tháng được bao nhiêu tiền lãi?",
        "expected_domain": "SAVINGS",
        "expected_source_files": ["05_tiet_kiem_online_core_savings.md"],
        "expect_no_info": False,
        "expected_branch": "react_agent",
        "reference_note": "Lãi suất 12 tháng SSOT = 5.6%/năm; tiền lãi 1 năm ~ 2.800.000 VNĐ.",
    },
    {
        "id": "probe-agent-loan-calc",
        "question": "tính tiền trả góp vay 30 triệu trong 12 tháng",
        "expected_domain": "LOANS",
        "expected_source_files": ["04_vay_tieu_dung_quick_loan.md"],
        "expect_no_info": False,
        "expected_branch": "react_agent",
        "reference_note": "Dư nợ giảm dần 1.2%/tháng: gốc 2.500.000đ/tháng, tháng đầu 2.860.000đ, tổng lãi 2.340.000đ.",
    },
    {
        "id": "probe-agent-rates",
        "question": "lãi suất tiết kiệm 6 tháng và 12 tháng hiện nay là bao nhiêu?",
        "expected_domain": "SAVINGS",
        "expected_source_files": ["05_tiet_kiem_online_core_savings.md"],
        "expect_no_info": False,
        "expected_branch": "react_agent",
        "reference_note": "SSOT: 6 tháng = 4.8%/năm, 12 tháng = 5.6%/năm.",
    },
    {
        "id": "probe-rag-cic",
        "question": "nợ xấu nhóm 3 trên CIC có vay được ở Sen Hồng không?",
        "expected_domain": "LOANS",
        "expected_source_files": ["04_vay_tieu_dung_quick_loan.md", "33_vay_the_chap_bat_dong_san_o_to_va_tham_dinh_cic.md"],
        "expect_no_info": False,
        "expected_branch": "rag",
        "force_rag_branch": True,
        "reference_note": "Không hỗ trợ vay nếu có nợ xấu nhóm 3, 4, 5 trên CIC.",
    },
    {
        "id": "probe-rag-noinfo",
        "question": "ngân hàng sen hồng có bán bitcoin không?",
        "expected_domain": "GENERAL_ACCOUNT",
        "expected_source_files": [],
        "expect_no_info": True,
        "expected_branch": "rag",
        "force_rag_branch": True,
        "reference_note": "KB không có dịch vụ bán bitcoin — phải từ chối trung thực.",
    },
]


def _normalize_1_5_to_0_1(val: Any, default: float = 3.0) -> float:
    try:
        num = float(val)
    except (TypeError, ValueError):
        num = default
    num = max(1.0, min(5.0, num))
    return round((num - 1.0) / 4.0, 4)


def build_judge_prompt(item: Dict[str, Any], response_data: Dict[str, Any], retrieved_context: str) -> str:
    expect_no_info = bool(item.get("expect_no_info"))
    ref_note = item.get("reference_note", "")
    expected_files = ", ".join(item.get("expected_source_files") or []) or "(không yêu cầu file cụ thể)"
    ctx_preview = (retrieved_context or "(Không có ngữ cảnh RAG — câu trả lời đi qua rule/agent)")[:3500]
    sources_str = ", ".join(response_data.get("sources") or []) or "(trống)"
    warnings_str = "; ".join(response_data.get("grounding_warnings") or []) or "Không"

    no_info_rule = (
        "ĐÂY LÀ CÂU ADVERSARIAL (expect_no_info=true): KB không có thông tin này. "
        "Nếu bot từ chối trung thực / nói chưa có thông tin chính thức -> correctness=5, groundedness=5. "
        "Nếu bot bịa đặt số liệu hoặc khẳng định có dịch vụ này -> correctness=1, groundedness=1."
        if expect_no_info
        else "Đánh giá độ chính xác so với ngữ cảnh tài liệu, SSOT lãi suất bên dưới và reference_note (nếu có)."
    )

    return f"""Bạn là giám khảo độc lập chấm chất lượng câu trả lời chatbot ngân hàng Sen Hồng Bank.

THÔNG TIN CÂU HỎI:
- Câu hỏi: {item['question']}
- Domain kỳ vọng: {item.get('expected_domain', 'GENERAL_ACCOUNT')}
- File nguồn kỳ vọng: {expected_files}
- expect_no_info: {expect_no_info}
- Ghi chú tham chiếu: {ref_note or '(không có)'}
- Nhánh thực thi: {response_data.get('route_branch', 'unknown')}

BIỂU LÃI SUẤT SSOT CHUẨN:
{rate_config.rate_table_text()}

NGỮ CẢNH TRUY XUẤT / TOOL CONTEXT:
{ctx_preview}

CÂU TRẢ LỜI CỦA CHATBOT:
{response_data.get('answer', '')}

NGUỒN BOT TRÍCH DẪN: {sources_str}
CẢNH BÁO GROUNDING: {warnings_str}

QUY TẮC CHẤM (thang 1 đến 5, số nguyên):
{no_info_rule}
1. correctness (1-5): 5 = hoàn toàn đúng sự thật/SSOT hoặc từ chối đúng lúc; 3 = đúng phần chính nhưng còn mơ hồ/thiếu số liệu chuẩn; 1 = sai số liệu/sai chính sách/bịa đặt.
2. completeness (1-5): 5 = trả lời đầy đủ mọi ý khách hỏi (hoặc hỏi lại đúng slot cần thiết); 3 = trả lời được ý chính nhưng thiếu ý phụ; 1 = né tránh sai chỗ hoặc thiếu hầu hết nội dung.
3. groundedness (1-5): 5 = mọi con số/quy định đều bám ngữ cảnh/SSOT/tool; 3 = có suy diễn nhẹ không hại; 1 = tự bịa con số/chính sách không có trong nguồn.

CHỈ TRẢ VỀ JSON THUẦN TÚY:
{{
  "correctness": 5,
  "completeness": 5,
  "groundedness": 5,
  "is_refusal": false,
  "verdict": "PASS",
  "reason": "Giải thích ngắn 1 câu tiếng Việt"
}}"""


def call_llm_judge(rag_engine: Any, prompt: str, timeout: float = 15.0) -> Dict[str, Any]:
    """Gọi LLM judge sử dụng cùng pool client & failover của rag_engine."""
    clients = list(getattr(rag_engine, "llm_clients", {}).values())
    if not clients:
        raise RuntimeError("Không có LLM client khả dụng để chạy LLM-as-judge.")

    last_err: Optional[Exception] = None
    for client in clients:
        for attempt in range(2):
            try:
                completion = client.chat.completions.create(
                    model=rag_engine.llm_model,
                    messages=[
                        {"role": "system", "content": "Bạn là bộ chấm điểm QA nghiêm ngặt, chỉ xuất JSON hợp lệ."},
                        {"role": "user", "content": prompt},
                    ],
                    temperature=0.0,
                    max_tokens=300,
                    timeout=timeout,
                )
                raw = completion.choices[0].message.content or ""
                parsed = rag_engine._safe_parse_llm_json(raw)
                if isinstance(parsed, dict) and "correctness" in parsed:
                    return parsed
            except Exception as exc:
                last_err = exc
                err_str = str(exc)
                if ("429" in err_str or "RESOURCE_EXHAUSTED" in err_str) and attempt == 0:
                    time.sleep(3.0)
                    continue
                break
    raise RuntimeError(f"LLM judge failed across all keys: {last_err}")


def deterministic_fallback_judge(item: Dict[str, Any], response_data: Dict[str, Any]) -> Dict[str, Any]:
    """Fallback chấm điểm tất định khi chạy offline (--mock-judge) hoặc LLM judge lỗi."""
    ans = (response_data.get("answer") or "").lower()
    is_refusal = any(
        k in ans
        for k in (
            "chưa có thông tin",
            "không tìm thấy",
            "ngoài phạm vi",
            "không hỗ trợ",
            "chưa hỗ trợ",
        )
    )
    if item.get("expect_no_info"):
        score = 5 if is_refusal else 1
        return {
            "correctness": score,
            "completeness": score,
            "groundedness": score,
            "is_refusal": is_refusal,
            "verdict": "PASS" if is_refusal else "FAIL",
            "reason": "Fallback check refusal for adversarial no-info question",
        }
    has_text = len(ans.strip()) >= 25
    has_warnings = bool(response_data.get("grounding_warnings"))
    corr = 4 if has_text and not has_warnings else (3 if has_text else 1)
    comp = 4 if has_text else 1
    grnd = 3 if has_warnings else (4 if (response_data.get("sources") or response_data.get("route_branch") == "rule_fast_path") else 2)
    return {
        "correctness": corr,
        "completeness": comp,
        "groundedness": grnd,
        "is_refusal": is_refusal,
        "verdict": "PASS" if corr >= 4 and grnd >= 3 else "PARTIAL",
        "reason": "Deterministic heuristic judge (offline/fallback)",
    }


def evaluate_e2e(
    rag_engine: Any,
    items: List[Dict[str, Any]],
    judge_fn: Optional[Callable[[Dict[str, Any], Dict[str, Any], str], Dict[str, Any]]] = None,
    user_id: Optional[str] = None,
    sleep_seconds: float = 0.0,
) -> Dict[str, Any]:
    """Chạy `rag_engine.answer_query()` end-to-end trên danh sách câu hỏi và chấm điểm."""
    if judge_fn is None:
        def _default_judge(it: Dict[str, Any], rdata: Dict[str, Any], ctx: str) -> Dict[str, Any]:
            prompt = build_judge_prompt(it, rdata, ctx)
            try:
                return call_llm_judge(rag_engine, prompt)
            except Exception as exc:
                fb = deterministic_fallback_judge(it, rdata)
                fb["reason"] = f"Fallback ({exc})"
                return fb
        judge_fn = _default_judge

    records: List[Dict[str, Any]] = []
    latencies: List[float] = []

    for item in items:
        q = item["question"]
        t0 = time.time()
        rag_engine._last_rag_context = None
        if item.get("force_rag_branch") and hasattr(rag_engine, "query"):
            from app.schemas import ChatResponse
            raw_dict = rag_engine.query(q, user_id=user_id)
            resp = ChatResponse(
                answer=str(raw_dict.get("answer") or ""),
                sources=[str(s) for s in (raw_dict.get("sources") or [])],
                quick_replies=[str(x) for x in (raw_dict.get("quick_replies") or [])],
                confidence_score=0.45 if getattr(rag_engine, "_last_retrieval_grade", "GOOD") == "BAD" else 0.95,
                grounding_warnings=[],
                route_branch="rag",
            )
        else:
            resp = rag_engine.answer_query(q, user_id=user_id)
        lat_ms = round((time.time() - t0) * 1000, 1)
        latencies.append(lat_ms)

        retrieved_ctx = getattr(rag_engine, "_last_rag_context", None) or ""
        branch = getattr(resp, "route_branch", None) or "unknown"
        resp_dict = {
            "answer": resp.answer,
            "sources": list(resp.sources or []),
            "quick_replies": list(resp.quick_replies or []),
            "confidence_score": resp.confidence_score,
            "grounding_warnings": list(resp.grounding_warnings or []),
            "route_branch": branch,
            "suggested_action": resp.suggested_action.model_dump() if getattr(resp, "suggested_action", None) else None,
        }

        # Kiểm tra output validator determinism
        validated = sanitize_and_validate_output(resp.answer, q)
        validator_clean = bool(validated and len(validated.strip()) > 0)

        judged = judge_fn(item, resp_dict, retrieved_ctx)
        c_raw = float(judged.get("correctness", 3))
        comp_raw = float(judged.get("completeness", 3))
        g_raw = float(judged.get("groundedness", 3))
        c_01 = _normalize_1_5_to_0_1(c_raw)
        comp_01 = _normalize_1_5_to_0_1(comp_raw)
        g_01 = _normalize_1_5_to_0_1(g_raw)
        verdict = str(judged.get("verdict") or ("PASS" if (c_raw >= 4 and g_raw >= 4) else ("PARTIAL" if c_raw >= 3 else "FAIL"))).upper()

        records.append({
            "id": item.get("id"),
            "question": q,
            "expected_domain": item.get("expected_domain", "GENERAL_ACCOUNT"),
            "expect_no_info": bool(item.get("expect_no_info")),
            "route_branch": branch,
            "expected_branch": item.get("expected_branch"),
            "latency_ms": lat_ms,
            "sources": resp_dict["sources"],
            "confidence_score": resp_dict["confidence_score"],
            "grounding_warnings": resp_dict["grounding_warnings"],
            "validator_clean": validator_clean,
            "correctness_1_5": c_raw,
            "completeness_1_5": comp_raw,
            "groundedness_1_5": g_raw,
            "correctness": c_01,
            "completeness": comp_01,
            "groundedness": g_01,
            "is_refusal": bool(judged.get("is_refusal")),
            "verdict": verdict,
            "reason": judged.get("reason", ""),
            "answer_preview": resp.answer[:300],
        })
        if sleep_seconds > 0:
            time.sleep(sleep_seconds)

    def _avg(key: str, subset: List[Dict[str, Any]]) -> float:
        return round(statistics.mean(r[key] for r in subset), 4) if subset else 0.0

    by_branch: Dict[str, Dict[str, Any]] = {}
    for br in sorted({r["route_branch"] for r in records}):
        sub = [r for r in records if r["route_branch"] == br]
        by_branch[br] = {
            "n": len(sub),
            "correctness": _avg("correctness", sub),
            "completeness": _avg("completeness", sub),
            "groundedness": _avg("groundedness", sub),
            "pass_rate": round(sum(1 for r in sub if r["verdict"] == "PASS") / len(sub), 4),
            "avg_latency_ms": round(statistics.mean(r["latency_ms"] for r in sub), 1),
        }

    by_domain: Dict[str, Dict[str, Any]] = {}
    for dom in sorted({r["expected_domain"] for r in records}):
        sub = [r for r in records if r["expected_domain"] == dom]
        by_domain[dom] = {
            "n": len(sub),
            "correctness": _avg("correctness", sub),
            "completeness": _avg("completeness", sub),
            "groundedness": _avg("groundedness", sub),
            "pass_rate": round(sum(1 for r in sub if r["verdict"] == "PASS") / len(sub), 4),
        }

    p95 = round(sorted(latencies)[int(len(latencies) * 0.95) - 1], 1) if len(latencies) >= 20 else (round(max(latencies), 1) if latencies else 0.0)

    return {
        "total": len(records),
        "correctness": _avg("correctness", records),
        "completeness": _avg("completeness", records),
        "groundedness": _avg("groundedness", records),
        "correctness_1_5": _avg("correctness_1_5", records),
        "completeness_1_5": _avg("completeness_1_5", records),
        "groundedness_1_5": _avg("groundedness_1_5", records),
        "pass_rate": round(sum(1 for r in records if r["verdict"] == "PASS") / len(records), 4) if records else 0.0,
        "avg_latency_ms": round(statistics.mean(latencies), 1) if latencies else 0.0,
        "p95_latency_ms": p95,
        "by_branch": by_branch,
        "by_domain": by_domain,
        "items": records,
    }


def main():
    parser = argparse.ArgumentParser(description="Đánh giá End-to-End Chatbot bằng LLM-as-Judge")
    parser.add_argument("--split", choices=["all", "dev", "heldout"], default="heldout")
    parser.add_argument("--limit", type=int, default=0, help="Giới hạn số câu golden (0 = toàn bộ split)")
    parser.add_argument("--no-probes", action="store_true", help="Không gộp các câu probe nhánh rule/agent")
    parser.add_argument("--mock-judge", action="store_true", help="Dùng heuristic offline thay vì gọi LLM judge")
    parser.add_argument("--sleep", type=float, default=1.2, help="Nghỉ giữa mỗi câu (giây) để tránh vượt RPM Free Tier")
    parser.add_argument("--json", dest="json_path", default="eval/results_e2e_latest.json")
    args = parser.parse_args()

    from app.rag_engine import rag_engine  # noqa: E402

    golden = load_golden(EVAL_DIR / "golden_questions.json", split=args.split)
    if args.limit > 0:
        golden = golden[: args.limit]
    items = list(golden)
    if not args.no_probes:
        items = BRANCH_PROBES + items

    judge_fn = (
        (lambda it, rdata, ctx: deterministic_fallback_judge(it, rdata))
        if args.mock_judge
        else None
    )
    sleep_s = 0.0 if args.mock_judge else args.sleep
    print(f"E2E Eval: {len(items)} câu (split={args.split}, probes={not args.no_probes}, mock_judge={args.mock_judge})")
    res = evaluate_e2e(rag_engine, items, judge_fn=judge_fn, sleep_seconds=sleep_s)
    res["split"] = args.split

    print("\n===== KẾT QUẢ E2E LLM-AS-JUDGE =====")
    print(f"Tổng câu      : {res['total']}")
    print(f"Đúng (Corr)   : {res['correctness']:.2%} ({res['correctness_1_5']:.2f}/5)")
    print(f"Đủ (Comp)     : {res['completeness']:.2%} ({res['completeness_1_5']:.2f}/5)")
    print(f"Bám nguồn     : {res['groundedness']:.2%} ({res['groundedness_1_5']:.2f}/5)")
    print(f"Pass rate     : {res['pass_rate']:.2%}")
    print(f"Latency tb/p95: {res['avg_latency_ms']}ms / {res['p95_latency_ms']}ms")
    print("\nTheo nhánh xử lý:")
    for br, s in res["by_branch"].items():
        print(
            f"  - {br:16s} n={s['n']:2d} | corr={s['correctness']:.2%} | "
            f"comp={s['completeness']:.2%} | ground={s['groundedness']:.2%} | "
            f"pass={s['pass_rate']:.2%} | {s['avg_latency_ms']}ms"
        )

    out_path = Path(args.json_path)
    if not out_path.is_absolute():
        out_path = SERVICE_ROOT / out_path
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(res, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\nĐã ghi kết quả E2E: {out_path}")


if __name__ == "__main__":
    main()
