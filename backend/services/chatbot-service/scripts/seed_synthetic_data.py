"""
Bộ sinh dữ liệu mẫu & tự sinh dữ liệu hằng ngày theo phân loại "Không thể trả lời chính xác".

Mục đích:
1. Khắc phục tình trạng ít dữ liệu ban đầu (cold-start): sinh 400–600+ lượt chat có nhãn
   (👍/👎, clicked_sources, is_follow_up, is_refusal, failure_category) để đủ dữ liệu cho
   Weakness Clustering, Auto-FAQ Promotion, và Weekly Fine-tuning.
2. Hỗ trợ 2 chế độ:
   - `offline` (mặc định, nhanh, 0 token): sinh log mẫu chuẩn hóa từ `golden_questions.json`
     + kho mẫu phân loại lỗi vào bảng `chat_logs` và xuất `eval/synthetic_chat_logs_latest.jsonl`.
   - `live`: gọi trực tiếp `rag_engine.answer_query()` để AI trả lời thật, đo điểm truy xuất /
     CRAG thật và tự động gắn nhãn theo phản hồi + phân loại lỗi.
3. Cung cấp `generate_daily_unanswerable_probes()` cho `daily_learn.py` tự sinh thêm các
   mẫu câu hỏi khó / chưa trả lời chính xác mỗi ngày.
"""

import argparse
import json
import random
import sys
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

SERVICE_ROOT = Path(__file__).resolve().parent.parent
if str(SERVICE_ROOT) not in sys.path:
    sys.path.insert(0, str(SERVICE_ROOT))

from app.feedback_cleaner import clean_and_classify_query, hash_user_id  # noqa: E402

# Kho mẫu phân loại các trường hợp bot KHÔNG THỂ trả lời chính xác với người dùng
UNANSWERABLE_TAXONOMY_TEMPLATES: Dict[str, List[Tuple[str, str]]] = {
    "MISSING_DOC": [
        ("Chính sách hoàn tiền giao dịch thẻ Visa bị lỗi ở nước ngoài mất bao lâu?", "Xin lỗi, hệ thống chưa có thông tin chi tiết về thời gian hoàn tiền giao dịch thẻ quốc tế."),
        ("Phí duy trì tài khoản doanh nghiệp SME hàng tháng là bao nhiêu?", "Hệ thống chưa tìm thấy biểu phí duy trì tài khoản SME trong tài liệu hiện tại."),
        ("Hướng dẫn mở tài khoản chứng khoán liên kết với Sen Hồng Bank?", "Hiện tại tài liệu chưa có hướng dẫn liên kết tài khoản chứng khoán."),
        ("Mua bảo hiểm trách nhiệm dân sự xe máy trên app Sen Hồng được không?", "Xin lỗi, tôi chưa có thông tin về sản phẩm bảo hiểm xe máy trên ứng dụng."),
        ("Thủ tục giải chấp sổ đỏ sau khi tất toán khoản vay thế chấp?", "Hệ thống chưa có tài liệu hướng dẫn quy trình giải chấp tài sản bảo đảm."),
        ("Chuyển tiền qua Western Union tại quầy cần mang giấy tờ gì?", "Hiện chưa có thông tin chi tiết về dịch vụ Western Union trong kho tri thức."),
        ("Hạn mức thanh toán Apple Pay tại POS nước ngoài một ngày?", "Xin lỗi, tôi chưa tìm thấy quy định hạn mức Apple Pay khi thanh toán ở nước ngoài."),
        ("Cách đăng ký hóa đơn điện tử VAT cho phí chuyển tiền doanh nghiệp?", "Tài liệu hiện tại chưa đề cập quy trình xuất hóa đơn VAT cho phí giao dịch."),
    ],
    "LOW_RETRIEVAL_SCORE": [
        ("ck lien ngan hang bi treo tien qua 24h thi sao", "Quý khách vui lòng kiểm tra lại lịch sử giao dịch hoặc liên hệ tổng đài để được tra soát."),
        ("rut tien ko can the o cay atm lam ntn", "Quý khách có thể sử dụng tính năng rút tiền bằng mã QR trên ứng dụng."),
        ("doi ma pin smart otp khi quen mat khau", "Vui lòng vào mục Cài đặt bảo mật để thực hiện thao tác liên quan đến Smart OTP."),
        ("tk bi khoa do nhap sai mk 5 lan mo lai ntn", "Quý khách vui lòng thực hiện xác thực lại để mở khóa tài khoản."),
        ("chuyen tien nham stk nguoi khac co lay lai dc ko", "Trường hợp chuyển nhầm, quý khách cần gửi yêu cầu tra soát hỗ trợ."),
        ("nap tien tu vi momo sang sen hong mat phi bnh", "Thông tin biểu phí nạp tiền từ ví khác chưa rõ ràng trong ngữ cảnh truy xuất."),
    ],
    "AMBIGUOUS_INTENT": [
        ("tính lãi", "Quý khách muốn tính lãi suất tiết kiệm hay lãi suất khoản vay Quick Loan ạ?"),
        ("phí bao nhiêu", "Quý khách đang hỏi về phí chuyển tiền, phí rút ATM hay phí thường niên thẻ ạ?"),
        ("hạn mức", "Quý khách muốn kiểm tra hạn mức chuyển tiền, hạn mức thẻ hay hạn mức eKYC ạ?"),
        ("mở thẻ", "Quý khách quan tâm mở thẻ ghi nợ nội địa Napas hay thẻ tín dụng Visa Platinum ạ?"),
        ("bị lỗi rồi", "Quý khách đang gặp lỗi ở bước đăng nhập, chuyển tiền hay quét NFC CCCD ạ?"),
    ],
    "OUT_OF_SCOPE": [
        ("Giá vàng SJC hôm nay tăng hay giảm?", "Xin lỗi, tôi là trợ lý ngân hàng Sen Hồng và không cung cấp thông tin giá vàng thị trường."),
        ("Tỷ giá Bitcoin và USDT sang VND hiện tại là bao nhiêu?", "Hệ thống ngân hàng số Sen Hồng không hỗ trợ giao dịch hay tra cứu tiền mã hóa."),
        ("Dự báo thời tiết TP.HCM cuối tuần này thế nào?", "Xin lỗi, câu hỏi nằm ngoài phạm vi hỗ trợ dịch vụ tài chính ngân hàng."),
        ("Hướng dẫn cách nấu phở bò ngon chuẩn vị?", "Tôi chỉ hỗ trợ các câu hỏi liên quan đến sản phẩm và dịch vụ của Sen Hồng Bank."),
    ],
    "NEGATIVE_FEEDBACK_INACCURATE": [
        ("So sánh lãi suất gửi tiết kiệm 6 tháng và 12 tháng khi gửi 100 triệu?", "Lãi suất tiết kiệm tùy thuộc vào từng kỳ hạn từ 1 đến 24 tháng trên ứng dụng."),
        ("Vay 50 triệu Quick Loan trong 12 tháng thì tháng đầu trả bao nhiêu tiền?", "Khoản vay Quick Loan tính lãi theo dư nợ giảm dần, quý khách xem chi tiết trong app."),
        ("Điều kiện nâng hạn mức chuyển tiền lên 1 tỷ/ngày theo QĐ 2345?", "Quý khách cần hoàn tất xác thực sinh trắc học để tăng hạn mức giao dịch."),
        ("Thẻ tín dụng Visa Platinum có được miễn phí thường niên năm đầu không?", "Thẻ Visa Platinum có nhiều ưu đãi phí thường niên tùy chương trình từng thời kỳ."),
    ],
}

PARAPHRASE_PREFIXES = [
    "",
    "Cho mình hỏi ",
    "Ad ơi cho hỏi ",
    "Làm sao để ",
    "Tư vấn giúp tôi: ",
    "Vui lòng giải thích ",
]

PARAPHRASE_SUFFIXES = [
    "",
    " ạ?",
    " giúp mình với",
    " chi tiết nhé",
    " nhanh nhất",
]


def _load_golden_questions(split: str = "dev") -> List[Dict[str, Any]]:
    """Chỉ đọc tập dev (70%) để sinh dữ liệu synthetic; giữ nguyên 30% heldout chống rò rỉ Eval Gate."""
    path = SERVICE_ROOT / "eval" / "golden_questions.json"
    if not path.exists():
        return []
    data = json.loads(path.read_text(encoding="utf-8"))
    questions = data.get("questions", [])
    if split and split != "all":
        filtered = [q for q in questions if q.get("split", "dev") == split]
        return filtered or questions
    return questions


def _fetch_doc_ids_by_source(conn: Any) -> Dict[str, List[int]]:
    mapping: Dict[str, List[int]] = {}
    try:
        with conn.cursor() as cur:
            cur.execute("SELECT id, source_file FROM parent_documents;")
            for did, sfile in cur.fetchall():
                mapping.setdefault(sfile, []).append(int(did))
    except Exception:
        pass
    return mapping


def _build_synthetic_records(
    total_count: int = 450,
    doc_ids_by_source: Optional[Dict[str, List[int]]] = None,
    seed: int = 42,
) -> List[Dict[str, Any]]:
    """Tạo danh sách bản ghi chat_logs tổng hợp cân bằng giữa ca đạt (👍) và các ca phân loại lỗi."""
    rng = random.Random(seed)
    golden = _load_golden_questions()
    sourced_golden = [g for g in golden if not g.get("expect_no_info") and g.get("expected_source_files")]
    doc_ids_by_source = doc_ids_by_source or {}

    positive_target = int(total_count * 0.55)
    records: List[Dict[str, Any]] = []
    now = datetime.now(timezone.utc)

    # 1. Sinh dữ liệu Positive (👍 + clicked_sources) để đủ dữ liệu Auto-FAQ & Weekly Trainer
    popular_pool = sourced_golden[:10] if len(sourced_golden) >= 10 else sourced_golden
    for i in range(positive_target):
        if sourced_golden:
            # 25% câu hỏi lặp lại từ top 10 FAQ phổ biến để đủ ngưỡng >= 3 user khác nhau cho Auto-FAQ
            if i % 4 == 0 and popular_pool:
                base = popular_pool[(i // 4) % len(popular_pool)]
                q_text = base["question"]
            else:
                base = sourced_golden[i % len(sourced_golden)]
                q_base = base["question"]
                prefix = rng.choice(PARAPHRASE_PREFIXES)
                suffix = rng.choice(PARAPHRASE_SUFFIXES)
                q_text = f"{prefix}{q_base[0].lower() + q_base[1:] if prefix else q_base}{suffix}".strip()
            q_base = base["question"]
            src_files = base.get("expected_source_files", [])
        else:
            q_base = "Lãi suất tiết kiệm 6 tháng là bao nhiêu?"
            q_text = q_base
            src_files = ["05_tiet_kiem_online_core_savings.md"]

        chunk_ids: List[int] = []
        for sf in src_files:
            chunk_ids.extend(doc_ids_by_source.get(sf, [])[:2])
        if not chunk_ids:
            chunk_ids = [100 + (i % 50)]

        scores = [round(rng.uniform(0.030, 0.048), 4) for _ in chunk_ids]
        uid = f"synthetic-user-{(i % 60) + 1}"
        records.append({
            "id": str(uuid.uuid4()),
            "session_id": f"syn-pos-{i // 2}",
            "user_id_hash": hash_user_id(uid),
            "question_raw": q_text,
            "question_clean": clean_and_classify_query(q_text).question_clean,
            "retrieved_chunk_ids": chunk_ids,
            "retrieval_scores": scores,
            "answer": f"Theo tài liệu {', '.join(src_files)}: Sen Hồng Bank hỗ trợ đầy đủ dịch vụ cho yêu cầu '{q_base}' với quy trình xác thực an toàn trên ứng dụng.",
            "crag_grade": "GOOD",
            "is_refusal": False,
            "feedback": 1,
            "clicked_sources": src_files[:1],
            "is_follow_up": False,
            "is_quarantined": False,
            "is_spam": False,
            "failure_category": "NONE",
            "latency_ms": round(rng.uniform(320.0, 1250.0), 2),
            "created_at": now - timedelta(hours=rng.randint(1, 24 * 14)),
        })

    # 2. Sinh dữ liệu "Không thể trả lời chính xác" theo 5 phân loại lỗi
    negative_target = total_count - positive_target
    categories = list(UNANSWERABLE_TAXONOMY_TEMPLATES.keys())
    for j in range(negative_target):
        cat = categories[j % len(categories)]
        q_tpl, ans_tpl = rng.choice(UNANSWERABLE_TAXONOMY_TEMPLATES[cat])
        # Biến thể nhẹ để khi gom cụm bằng embedding vẫn tụ về đúng chủ đề
        suffix = rng.choice(["", " ạ", " cho tôi hỏi", " gấp"])
        q_text = f"{q_tpl}{suffix}".strip()

        is_refusal = cat in ("MISSING_DOC", "OUT_OF_SCOPE", "AMBIGUOUS_INTENT")
        crag_grade = "BAD" if cat in ("MISSING_DOC", "OUT_OF_SCOPE") else "GOOD"
        is_follow_up = cat in ("LOW_RETRIEVAL_SCORE", "AMBIGUOUS_INTENT", "NEGATIVE_FEEDBACK_INACCURATE")
        feedback = -1 if cat in ("MISSING_DOC", "LOW_RETRIEVAL_SCORE", "NEGATIVE_FEEDBACK_INACCURATE") else None
        chunk_ids = [] if cat in ("MISSING_DOC", "OUT_OF_SCOPE") else [200 + (j % 30)]
        scores = [] if not chunk_ids else [round(rng.uniform(0.005, 0.014 if cat == "LOW_RETRIEVAL_SCORE" else 0.028), 4)]

        uid = f"synthetic-user-{(j % 45) + 100}"
        records.append({
            "id": str(uuid.uuid4()),
            "session_id": f"syn-neg-{j}",
            "user_id_hash": hash_user_id(uid),
            "question_raw": q_text,
            "question_clean": clean_and_classify_query(q_text).question_clean,
            "retrieved_chunk_ids": chunk_ids,
            "retrieval_scores": scores,
            "answer": ans_tpl,
            "crag_grade": crag_grade,
            "is_refusal": is_refusal,
            "feedback": feedback,
            "clicked_sources": [],
            "is_follow_up": is_follow_up,
            "is_quarantined": False,
            "is_spam": False,
            "failure_category": cat,
            "latency_ms": round(rng.uniform(410.0, 1850.0), 2),
            "created_at": now - timedelta(hours=rng.randint(1, 24 * 14)),
        })

    return records


def seed_offline_to_db(rag_engine: Any, total_count: int = 450) -> Dict[str, Any]:
    """Chèn dữ liệu mẫu đã phân loại vào `chat_logs` và lưu JSONL."""
    conn = rag_engine._get_db_connection()
    doc_map = _fetch_doc_ids_by_source(conn)
    records = _build_synthetic_records(total_count=total_count, doc_ids_by_source=doc_map)

    with conn.cursor() as cur:
        for rec in records:
            cur.execute(
                """
                INSERT INTO chat_logs (
                    id, session_id, user_id_hash, question_raw, question_clean,
                    retrieved_chunk_ids, retrieval_scores, answer, crag_grade,
                    is_refusal, feedback, clicked_sources, is_follow_up,
                    is_quarantined, is_spam, failure_category, latency_ms, created_at
                ) VALUES (
                    %s, %s, %s, %s, %s,
                    %s::jsonb, %s::jsonb, %s, %s,
                    %s, %s, %s::jsonb, %s,
                    %s, %s, %s, %s, %s
                )
                ON CONFLICT (id) DO NOTHING;
                """,
                (
                    rec["id"],
                    rec["session_id"],
                    rec["user_id_hash"],
                    rec["question_raw"],
                    rec["question_clean"],
                    json.dumps(rec["retrieved_chunk_ids"]),
                    json.dumps(rec["retrieval_scores"]),
                    rec["answer"],
                    rec["crag_grade"],
                    rec["is_refusal"],
                    rec["feedback"],
                    json.dumps(rec["clicked_sources"]),
                    rec["is_follow_up"],
                    rec["is_quarantined"],
                    rec["is_spam"],
                    rec["failure_category"],
                    rec["latency_ms"],
                    rec["created_at"],
                ),
            )

    out_path = SERVICE_ROOT / "eval" / "synthetic_chat_logs_latest.jsonl"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        for rec in records:
            serializable = dict(rec)
            serializable["created_at"] = rec["created_at"].isoformat()
            f.write(json.dumps(serializable, ensure_ascii=False) + "\n")

    breakdown: Dict[str, int] = {}
    for rec in records:
        cat = rec["failure_category"]
        breakdown[cat] = breakdown.get(cat, 0) + 1

    return {
        "inserted_count": len(records),
        "breakdown": breakdown,
        "jsonl_path": str(out_path),
    }


def generate_daily_unanswerable_probes(
    rag_engine: Any,
    count: int = 20,
    run_live: bool = False,
) -> Dict[str, int]:
    """
    Tự động sinh dữ liệu hằng ngày theo phân loại câu hỏi không thể trả lời chính xác.
    - `run_live=True`: cho AI `rag_engine.answer_query()` trả lời thật để ghi nhận log thực tế.
    - `run_live=False`: sinh mẫu phân loại trực tiếp vào `chat_logs`.
    """
    rng = random.Random()
    categories = list(UNANSWERABLE_TAXONOMY_TEMPLATES.keys())
    breakdown: Dict[str, int] = {}

    if not run_live:
        conn = rag_engine._get_db_connection()
        now = datetime.now(timezone.utc)
        with conn.cursor() as cur:
            for i in range(count):
                cat = categories[i % len(categories)]
                q_tpl, ans_tpl = rng.choice(UNANSWERABLE_TAXONOMY_TEMPLATES[cat])
                q_text = f"{q_tpl} ({now.strftime('%d/%m')})".strip()
                is_refusal = cat in ("MISSING_DOC", "OUT_OF_SCOPE", "AMBIGUOUS_INTENT")
                crag_grade = "BAD" if cat in ("MISSING_DOC", "OUT_OF_SCOPE") else "GOOD"
                cur.execute(
                    """
                    INSERT INTO chat_logs (
                        id, session_id, user_id_hash, question_raw, question_clean,
                        retrieved_chunk_ids, retrieval_scores, answer, crag_grade,
                        is_refusal, feedback, is_follow_up, failure_category, latency_ms
                    ) VALUES (
                        %s, %s, %s, %s, %s,
                        '[]'::jsonb, '[]'::jsonb, %s, %s,
                        %s, %s, %s, %s, %s
                    );
                    """,
                    (
                        str(uuid.uuid4()),
                        f"daily-probe-{now.strftime('%Y%m%d')}-{i}",
                        hash_user_id(f"probe-user-{i % 10}"),
                        q_text,
                        clean_and_classify_query(q_text).question_clean,
                        ans_tpl,
                        crag_grade,
                        is_refusal,
                        -1 if cat in ("MISSING_DOC", "LOW_RETRIEVAL_SCORE", "NEGATIVE_FEEDBACK_INACCURATE") else None,
                        cat in ("LOW_RETRIEVAL_SCORE", "AMBIGUOUS_INTENT"),
                        cat,
                        round(rng.uniform(380.0, 950.0), 2),
                    ),
                )
                breakdown[cat] = breakdown.get(cat, 0) + 1
        return breakdown

    # Live mode: gọi rag_engine.answer_query() để AI trả lời thật
    for i in range(count):
        cat = categories[i % len(categories)]
        q_tpl, _ = rng.choice(UNANSWERABLE_TAXONOMY_TEMPLATES[cat])
        resp = rag_engine.answer_query(
            question=q_tpl,
            user_id=f"daily-probe-{i % 10}",
            session_id=f"daily-live-{i}",
        )
        if resp.interaction_id and cat in ("MISSING_DOC", "LOW_RETRIEVAL_SCORE", "NEGATIVE_FEEDBACK_INACCURATE"):
            rag_engine.learning_store.record_feedback(resp.interaction_id, feedback=-1)
        breakdown[cat] = breakdown.get(cat, 0) + 1
    return breakdown


def main():
    parser = argparse.ArgumentParser(description="Sinh dữ liệu mẫu & phân loại câu hỏi yếu cho RAG")
    parser.add_argument("--count", type=int, default=450, help="Số lượng lượt chat tổng hợp cần sinh")
    parser.add_argument("--mode", choices=["offline", "live"], default="offline", help="offline (nhanh) hoặc live (gọi AI trả lời thật)")
    args = parser.parse_args()

    from app.rag_engine import rag_engine

    if args.mode == "offline":
        res = seed_offline_to_db(rag_engine, total_count=args.count)
    else:
        res = generate_daily_unanswerable_probes(rag_engine, count=args.count, run_live=True)
    print(json.dumps(res, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
